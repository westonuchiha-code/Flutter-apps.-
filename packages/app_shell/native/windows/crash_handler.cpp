// app_shell's native crash catcher for a Flutter Windows runner; see
// crash_handler.h. Built into each app's runner by its
// windows/runner/CMakeLists.txt (tool/add_crash_handler.sh adds it).
//
// How it works: at start it makes a worker thread (with its own stack)
// that waits. When a thread crashes, the handler copies the exception and
// the thread's registers into static memory, wakes the worker and waits
// for it (up to 30 s). The worker writes the text report and the minidump,
// so a crash on an overflowed or corrupted stack still gets one. Nothing
// here allocates on the heap after start: the text goes through a static
// buffer straight to Win32 file calls, and every read of memory that may
// be bad (the stack walk, DbgHelp, version resources) is inside __try.
// After the report the crash goes on to Windows as before (Windows Error
// Reporting, the Event Log).
//
// Not caught (nothing in-process can catch them): __fastfail (stack
// buffer overruns, CFG, some heap corruption), TerminateProcess and
// ExitProcess from a DLL. The Dart side then reads the Event Log's
// "Application Error" entry instead (see crash_catcher.dart).
#include "crash_handler.h"

#include <windows.h>

#include <dbghelp.h>
#include <eh.h>
#include <psapi.h>
#include <tlhelp32.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <wchar.h>

namespace {

// Codes for crashes that are not SEH exceptions (no exception record).
constexpr DWORD kCodeAbort = 0xE0000001u;
constexpr DWORD kCodePureCall = 0xE0000002u;
constexpr DWORD kCodeInvalidParameter = 0xE0000003u;
constexpr DWORD kCodeTerminate = 0xE0000004u;

constexpr int kMaxFrames = 64;
constexpr int kMaxModules = 384;

struct CrashState {
  EXCEPTION_RECORD record;
  CONTEXT context;
  EXCEPTION_POINTERS pointers;
  DWORD thread_id;
  const char* kind;
};

struct ModuleInfo {
  DWORD64 base;
  DWORD64 size;
  wchar_t path[MAX_PATH];
};

using GetThreadDescriptionFn = HRESULT(WINAPI*)(HANDLE, PWSTR*);

CrashState g_state;
CONTEXT g_walk;
DWORD64 g_frames[kMaxFrames];
int g_frame_count = 0;
ModuleInfo g_modules[kMaxModules];
int g_module_count = 0;
unsigned char g_version_buf[32 * 1024];

wchar_t g_app[64];
wchar_t g_dir[MAX_PATH];
wchar_t g_windir[MAX_PATH];
wchar_t g_txt_path[MAX_PATH + 64];
wchar_t g_dmp_path[MAX_PATH + 64];

volatile LONG g_handling = 0;
DWORD g_crash_thread = 0;
DWORD g_main_thread = 0;
DWORD g_worker_id = 0;
HANDLE g_worker = nullptr;
HANDLE g_request = nullptr;
HANDLE g_done = nullptr;
ULONGLONG g_start_tick = 0;
bool g_installed = false;
GetThreadDescriptionFn g_get_thread_description = nullptr;

// ---------------------------------------------------------------- text out

char g_text[32 * 1024];
size_t g_text_len = 0;
HANDLE g_file = INVALID_HANDLE_VALUE;

void Flush() {
  if (g_file != INVALID_HANDLE_VALUE && g_text_len > 0) {
    DWORD written = 0;
    WriteFile(g_file, g_text, static_cast<DWORD>(g_text_len), &written,
              nullptr);
  }
  g_text_len = 0;
}

void Put(const char* s) {
  if (s == nullptr) return;
  for (; *s != '\0'; ++s) {
    if (g_text_len >= sizeof(g_text)) Flush();
    g_text[g_text_len++] = *s;
  }
}

// Unsigned decimal, padded with zeros to |width| digits.
void PutDec(unsigned long long v, int width) {
  char tmp[24];
  int n = 0;
  do {
    tmp[n++] = static_cast<char>('0' + (v % 10));
    v /= 10;
  } while (v != 0 && n < 20);
  while (n < width && n < 20) tmp[n++] = '0';
  char out[24];
  int k = 0;
  while (n > 0) out[k++] = tmp[--n];
  out[k] = '\0';
  Put(out);
}

// "0x" and upper-case hex, padded with zeros to |width| digits.
void PutHex(unsigned long long v, int width) {
  static const char kDigits[] = "0123456789ABCDEF";
  char tmp[20];
  int n = 0;
  do {
    tmp[n++] = kDigits[v & 0xF];
    v >>= 4;
  } while (v != 0 && n < 16);
  while (n < width && n < 16) tmp[n++] = '0';
  char out[20];
  int k = 0;
  out[k++] = '0';
  out[k++] = 'x';
  while (n > 0) out[k++] = tmp[--n];
  out[k] = '\0';
  Put(out);
}

// A wide string as UTF-8.
void PutW(const wchar_t* s) {
  if (s == nullptr) return;
  char tmp[MAX_PATH * 3 + 4];
  const int n = WideCharToMultiByte(CP_UTF8, 0, s, -1, tmp,
                                    static_cast<int>(sizeof(tmp)), nullptr,
                                    nullptr);
  if (n > 0) {
    tmp[sizeof(tmp) - 1] = '\0';
    Put(tmp);
  }
}

const wchar_t* BaseName(const wchar_t* path) {
  const wchar_t* name = path;
  for (const wchar_t* p = path; *p != L'\0'; ++p) {
    if (*p == L'\\' || *p == L'/') name = p + 1;
  }
  return name;
}

// ------------------------------------------------------------- what it is

const char* ExceptionName(DWORD code) {
  switch (code) {
    case 0xC0000005u: return "EXCEPTION_ACCESS_VIOLATION";
    case 0xC0000006u: return "EXCEPTION_IN_PAGE_ERROR";
    case 0xC0000008u: return "EXCEPTION_INVALID_HANDLE";
    case 0xC0000017u: return "STATUS_NO_MEMORY";
    case 0xC000001Du: return "EXCEPTION_ILLEGAL_INSTRUCTION";
    case 0xC0000025u: return "EXCEPTION_NONCONTINUABLE_EXCEPTION";
    case 0xC0000026u: return "EXCEPTION_INVALID_DISPOSITION";
    case 0xC000008Cu: return "EXCEPTION_ARRAY_BOUNDS_EXCEEDED";
    case 0xC000008Du: return "EXCEPTION_FLT_DENORMAL_OPERAND";
    case 0xC000008Eu: return "EXCEPTION_FLT_DIVIDE_BY_ZERO";
    case 0xC000008Fu: return "EXCEPTION_FLT_INEXACT_RESULT";
    case 0xC0000090u: return "EXCEPTION_FLT_INVALID_OPERATION";
    case 0xC0000091u: return "EXCEPTION_FLT_OVERFLOW";
    case 0xC0000092u: return "EXCEPTION_FLT_STACK_CHECK";
    case 0xC0000093u: return "EXCEPTION_FLT_UNDERFLOW";
    case 0xC0000094u: return "EXCEPTION_INT_DIVIDE_BY_ZERO";
    case 0xC0000095u: return "EXCEPTION_INT_OVERFLOW";
    case 0xC0000096u: return "EXCEPTION_PRIV_INSTRUCTION";
    case 0xC00000FDu: return "EXCEPTION_STACK_OVERFLOW";
    case 0xC0000374u: return "STATUS_HEAP_CORRUPTION";
    case 0xC0000409u: return "STATUS_STACK_BUFFER_OVERRUN";
    case 0xC0000420u: return "STATUS_ASSERTION_FAILURE";
    case 0x80000001u: return "EXCEPTION_GUARD_PAGE";
    case 0x80000002u: return "EXCEPTION_DATATYPE_MISALIGNMENT";
    case 0x80000003u: return "EXCEPTION_BREAKPOINT";
    case 0x80000004u: return "EXCEPTION_SINGLE_STEP";
    case 0x40000015u: return "STATUS_FATAL_APP_EXIT";
    case 0xE06D7363u: return "CPP_EXCEPTION (uncaught C++ throw)";
    case kCodeAbort: return "SIGABRT (abort)";
    case kCodePureCall: return "PURE_VIRTUAL_CALL";
    case kCodeInvalidParameter: return "CRT_INVALID_PARAMETER";
    case kCodeTerminate: return "STD_TERMINATE";
    default: return "UNKNOWN_EXCEPTION";
  }
}

DWORD64 ContextPc(const CONTEXT& c) {
#if defined(_M_X64)
  return c.Rip;
#elif defined(_M_ARM64)
  return c.Pc;
#else
  return c.Eip;
#endif
}

// ---------------------------------------------------------------- modules

BOOL CALLBACK OnModule(PCWSTR name, DWORD64 base, ULONG size, PVOID) {
  if (g_module_count >= kMaxModules) return FALSE;
  ModuleInfo& m = g_modules[g_module_count++];
  m.base = base;
  m.size = size;
  wcsncpy_s(m.path, ARRAYSIZE(m.path), name != nullptr ? name : L"?",
            _TRUNCATE);
  return TRUE;
}

void SnapshotModules() {
  g_module_count = 0;
  __try {
    EnumerateLoadedModulesW64(GetCurrentProcess(), OnModule, nullptr);
  } __except (EXCEPTION_EXECUTE_HANDLER) {
  }
}

int FindModule(DWORD64 address) {
  for (int i = 0; i < g_module_count; ++i) {
    const ModuleInfo& m = g_modules[i];
    if (address >= m.base && address < m.base + m.size) return i;
  }
  return -1;
}

// "module.dll+0x1234", or the bare address outside every module.
void PutAddress(DWORD64 address) {
  const int i = FindModule(address);
  if (i < 0) {
    PutHex(address, 16);
    Put(" (no module)");
    return;
  }
  PutW(BaseName(g_modules[i].path));
  Put("+");
  PutHex(address - g_modules[i].base, 1);
}

bool IsSystemModule(const wchar_t* path) {
  const size_t n = wcslen(g_windir);
  return n > 0 && _wcsnicmp(path, g_windir, n) == 0;
}

bool ReadVersion(const wchar_t* path, DWORD* ms, DWORD* ls) {
  BOOL ok = FALSE;
  __try {
    DWORD ignored = 0;
    const DWORD size = GetFileVersionInfoSizeW(path, &ignored);
    if (size > 0 && size <= sizeof(g_version_buf) &&
        GetFileVersionInfoW(path, 0, size, g_version_buf)) {
      VS_FIXEDFILEINFO* info = nullptr;
      UINT len = 0;
      if (VerQueryValueW(g_version_buf, L"\\",
                         reinterpret_cast<LPVOID*>(&info), &len) &&
          info != nullptr && len >= sizeof(VS_FIXEDFILEINFO)) {
        *ms = info->dwFileVersionMS;
        *ls = info->dwFileVersionLS;
        ok = TRUE;
      }
    }
  } __except (EXCEPTION_EXECUTE_HANDLER) {
    ok = FALSE;
  }
  return ok != FALSE;
}

void PutModule(const ModuleInfo& m, bool version) {
  PutW(BaseName(m.path));
  Put(" ");
  PutHex(m.base, 16);
  Put(" size ");
  PutHex(m.size, 1);
  DWORD ms = 0;
  DWORD ls = 0;
  if (version && ReadVersion(m.path, &ms, &ls)) {
    Put(" v");
    PutDec(HIWORD(ms), 0);
    Put(".");
    PutDec(LOWORD(ms), 0);
    Put(".");
    PutDec(HIWORD(ls), 0);
    Put(".");
    PutDec(LOWORD(ls), 0);
  }
  if (version) {
    Put(" | ");
    PutW(m.path);
  }
  Put("\n");
}

// -------------------------------------------------------------- the stack

// Walks a thread's stack from its registers ([start]; [scratch] is
// overwritten) with the unwind tables (Windows' own and those registered
// at run time, e.g. Dart's AOT code), recording each frame's address in
// [out]. Returns how many.
int WalkStack(const CONTEXT& start, CONTEXT* scratch, DWORD64* out, int max) {
  int count = 0;
  *scratch = start;
  __try {
#if defined(_M_X64)
    DWORD64 last_sp = 0;
    while (count < max) {
      out[count++] = scratch->Rip;
      DWORD64 image_base = 0;
      PRUNTIME_FUNCTION fn =
          RtlLookupFunctionEntry(scratch->Rip, &image_base, nullptr);
      if (fn == nullptr) {
        // A leaf function (or a call to a bad address): the return
        // address is on top of the stack.
        scratch->Rip = *reinterpret_cast<const DWORD64*>(scratch->Rsp);
        scratch->Rsp += 8;
      } else {
        PVOID handler_data = nullptr;
        DWORD64 establisher = 0;
        RtlVirtualUnwind(UNW_FLAG_NHANDLER, image_base, scratch->Rip, fn,
                         scratch, &handler_data, &establisher, nullptr);
      }
      if (scratch->Rip == 0 || scratch->Rsp <= last_sp) break;
      last_sp = scratch->Rsp;
    }
#else
    if (count < max) out[count++] = ContextPc(*scratch);
#endif
  } __except (EXCEPTION_EXECUTE_HANDLER) {
  }
  return count;
}

// ---------------------------------------------------------------- minidump

// A minidump; with [crash], of the crash recorded in g_state.
bool WriteDump(const wchar_t* path, bool crash) {
  HANDLE f = CreateFileW(path, GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS,
                         FILE_ATTRIBUTE_NORMAL, nullptr);
  if (f == INVALID_HANDLE_VALUE) return false;
  MINIDUMP_EXCEPTION_INFORMATION info;
  info.ThreadId = g_state.thread_id;
  info.ExceptionPointers = &g_state.pointers;
  info.ClientPointers = FALSE;
  const MINIDUMP_TYPE type = static_cast<MINIDUMP_TYPE>(
      MiniDumpNormal | MiniDumpWithThreadInfo | MiniDumpWithUnloadedModules);
  BOOL ok = FALSE;
  __try {
    ok = MiniDumpWriteDump(GetCurrentProcess(), GetCurrentProcessId(), f, type,
                           crash ? &info : nullptr, nullptr, nullptr);
  } __except (EXCEPTION_EXECUTE_HANDLER) {
    ok = FALSE;
  }
  CloseHandle(f);
  return ok != FALSE;
}

// ------------------------------------------------------------- the report

void PutThreadName(DWORD thread_id) {
  if (g_get_thread_description == nullptr) return;
  HANDLE t = OpenThread(THREAD_QUERY_LIMITED_INFORMATION, FALSE, thread_id);
  if (t == nullptr) return;
  PWSTR name = nullptr;
  if (SUCCEEDED(g_get_thread_description(t, &name)) && name != nullptr) {
    if (name[0] != L'\0') {
      Put(" \"");
      PutW(name);
      Put("\"");
    }
    LocalFree(name);
  }
  CloseHandle(t);
}

void PutMemory() {
  PROCESS_MEMORY_COUNTERS_EX pmc;
  ZeroMemory(&pmc, sizeof(pmc));
  pmc.cb = static_cast<DWORD>(sizeof(pmc));
  Put("memory:");
  if (GetProcessMemoryInfo(GetCurrentProcess(),
                           reinterpret_cast<PROCESS_MEMORY_COUNTERS*>(&pmc),
                           static_cast<DWORD>(sizeof(pmc)))) {
    Put(" private ");
    PutDec(pmc.PrivateUsage >> 20, 0);
    Put(" MB, working set ");
    PutDec(pmc.WorkingSetSize >> 20, 0);
    Put(" MB (peak ");
    PutDec(pmc.PeakWorkingSetSize >> 20, 0);
    Put(" MB);");
  }
  MEMORYSTATUSEX ms;
  ZeroMemory(&ms, sizeof(ms));
  ms.dwLength = static_cast<DWORD>(sizeof(ms));
  if (GlobalMemoryStatusEx(&ms)) {
    Put(" system ");
    PutDec(ms.dwMemoryLoad, 0);
    Put("% used, ");
    PutDec(ms.ullAvailPhys >> 20, 0);
    Put(" MB free, page file free ");
    PutDec(ms.ullAvailPageFile >> 20, 0);
    Put(" MB");
  }
  Put("\n");
  DWORD handles = 0;
  GetProcessHandleCount(GetCurrentProcess(), &handles);
  Put("handles: ");
  PutDec(handles, 0);
  Put(", gdi ");
  PutDec(GetGuiResources(GetCurrentProcess(), GR_GDIOBJECTS), 0);
  Put(", user ");
  PutDec(GetGuiResources(GetCurrentProcess(), GR_USEROBJECTS), 0);
  Put("\n");
}

void PutException() {
  const EXCEPTION_RECORD& r = g_state.record;
  Put("exception: ");
  Put(ExceptionName(r.ExceptionCode));
  Put(" (");
  PutHex(r.ExceptionCode, 8);
  Put(")\n");
  if ((r.ExceptionCode == 0xC0000005u || r.ExceptionCode == 0xC0000006u) &&
      r.NumberParameters >= 2) {
    const ULONG_PTR how = r.ExceptionInformation[0];
    Put("detail: ");
    Put(how == 0 ? "reading" : how == 1 ? "writing" : how == 8 ? "executing"
                                                                : "touching");
    Put(" ");
    PutHex(r.ExceptionInformation[1], 16);
    if (r.ExceptionCode == 0xC0000006u && r.NumberParameters >= 3) {
      Put(" (status ");
      PutHex(r.ExceptionInformation[2], 8);
      Put(")");
    }
    Put("\n");
  } else if (r.NumberParameters > 0) {
    Put("params:");
    for (DWORD i = 0; i < r.NumberParameters && i < EXCEPTION_MAXIMUM_PARAMETERS;
         ++i) {
      Put(" ");
      PutHex(r.ExceptionInformation[i], 1);
    }
    Put("\n");
  }
  Put("at: ");
  PutAddress(reinterpret_cast<ULONG_PTR>(r.ExceptionAddress));
  Put("\n");
}

void WriteReport() {
  SYSTEMTIME st;
  GetLocalTime(&st);
  wchar_t base[MAX_PATH + 48];
  swprintf_s(base, ARRAYSIZE(base), L"%ls\\native-%04u%02u%02u-%02u%02u%02u-%lu",
             g_dir, static_cast<unsigned>(st.wYear),
             static_cast<unsigned>(st.wMonth), static_cast<unsigned>(st.wDay),
             static_cast<unsigned>(st.wHour),
             static_cast<unsigned>(st.wMinute),
             static_cast<unsigned>(st.wSecond), GetCurrentProcessId());
  wcscpy_s(g_txt_path, ARRAYSIZE(g_txt_path), base);
  wcscat_s(g_txt_path, ARRAYSIZE(g_txt_path), L".txt");
  wcscpy_s(g_dmp_path, ARRAYSIZE(g_dmp_path), base);
  wcscat_s(g_dmp_path, ARRAYSIZE(g_dmp_path), L".dmp");

  SnapshotModules();
  g_frame_count = WalkStack(g_state.context, &g_walk, g_frames, kMaxFrames);

  g_file = CreateFileW(g_txt_path, GENERIC_WRITE, FILE_SHARE_READ, nullptr,
                       CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (g_file == INVALID_HANDLE_VALUE) return;

  Put("app_shell native crash report v1\n");
  Put("app: ");
  PutW(g_app);
  Put("\ntime: ");
  PutDec(st.wYear, 4);
  Put("-");
  PutDec(st.wMonth, 2);
  Put("-");
  PutDec(st.wDay, 2);
  Put(" ");
  PutDec(st.wHour, 2);
  Put(":");
  PutDec(st.wMinute, 2);
  Put(":");
  PutDec(st.wSecond, 2);
  Put(" (running ");
  PutDec((GetTickCount64() - g_start_tick) / 1000, 0);
  Put(" s)\nkind: ");
  Put(g_state.kind);
  Put("\n");
  PutException();
  Put("thread: ");
  PutDec(g_state.thread_id, 0);
  PutThreadName(g_state.thread_id);
  Put(g_state.thread_id == g_main_thread ? " (main thread)\n" : "\n");
  PutMemory();
  Put("[stack]\n");
  for (int i = 0; i < g_frame_count; ++i) {
    Put("#");
    PutDec(static_cast<unsigned long long>(i), 2);
    Put(" ");
    PutAddress(g_frames[i]);
    Put("\n");
  }
  Flush();  // The most useful part is on disk before the slower steps.

  // The app's own modules first (with versions), then Windows' own.
  Put("[modules]\n");
  for (int i = 0; i < g_module_count; ++i) {
    if (!IsSystemModule(g_modules[i].path)) PutModule(g_modules[i], true);
  }
  for (int i = 0; i < g_module_count; ++i) {
    if (IsSystemModule(g_modules[i].path)) PutModule(g_modules[i], false);
  }
  Flush();

  const bool dumped = WriteDump(g_dmp_path, true);
  Put("[dump]\n");
  PutW(BaseName(g_dmp_path));
  Put(dumped ? " written\n" : " failed\n");
  Put("[end]\n");
  Flush();
  FlushFileBuffers(g_file);
  CloseHandle(g_file);
  g_file = INVALID_HANDLE_VALUE;
}

DWORD WINAPI CrashWorker(LPVOID) {
  WaitForSingleObject(g_request, INFINITE);
  WriteReport();
  SetEvent(g_done);
  return 0;
}

// Records a crash once: copies what is known, then has the worker (or,
// without one, this thread) write it all down.
void Report(const char* kind, DWORD code, const EXCEPTION_RECORD* record,
            const CONTEXT* context) {
  const DWORD me = GetCurrentThreadId();
  if (InterlockedCompareExchange(&g_handling, 1, 0) != 0) {
    // Already reporting: a second thread crashing waits for the first
    // report to finish; the same thread (abort() after a report) or the
    // worker goes straight on.
    if (me != g_crash_thread && me != g_worker_id) Sleep(15000);
    return;
  }
  g_crash_thread = me;
  g_state.kind = kind;
  g_state.thread_id = me;
  if (context != nullptr) {
    g_state.context = *context;
  } else {
    RtlCaptureContext(&g_state.context);
  }
  if (record != nullptr) {
    g_state.record = *record;
  } else {
    ZeroMemory(&g_state.record, sizeof(g_state.record));
    g_state.record.ExceptionCode = code;
    g_state.record.ExceptionAddress = reinterpret_cast<PVOID>(
        static_cast<ULONG_PTR>(ContextPc(g_state.context)));
  }
  g_state.record.ExceptionRecord = nullptr;
  g_state.pointers.ExceptionRecord = &g_state.record;
  g_state.pointers.ContextRecord = &g_state.context;

  if (g_worker != nullptr && g_request != nullptr && g_done != nullptr) {
    SetEvent(g_request);
    WaitForSingleObject(g_done, 30000);
  } else {
    WriteReport();
  }
}

// ---------------------------------------------------------------- handlers

LONG WINAPI OnException(EXCEPTION_POINTERS* info) {
  if (info != nullptr) {
    Report("unhandled exception", 0, info->ExceptionRecord,
           info->ContextRecord);
  }
  return EXCEPTION_CONTINUE_SEARCH;  // Windows' own reporting goes on.
}

void __cdecl OnAbort(int) {
  Report("abort() / SIGABRT", kCodeAbort, nullptr, nullptr);
  // Returning lets abort() finish (and Windows record it).
}

void __cdecl OnPureCall() {
  Report("pure virtual function call", kCodePureCall, nullptr, nullptr);
  abort();
}

void __cdecl OnInvalidParameter(const wchar_t*, const wchar_t*,
                                const wchar_t*, unsigned int, uintptr_t) {
  Report("CRT invalid parameter", kCodeInvalidParameter, nullptr, nullptr);
  abort();
}

void __cdecl OnTerminate() {
  Report("std::terminate", kCodeTerminate, nullptr, nullptr);
  abort();
}

VOID CALLBACK OnTimer(HWND, UINT, UINT_PTR, DWORD) {
  SetUnhandledExceptionFilter(OnException);
}

void AppendDir(const wchar_t* part) {
  wcscat_s(g_dir, ARRAYSIZE(g_dir), L"\\");
  wcscat_s(g_dir, ARRAYSIZE(g_dir), part);
  CreateDirectoryW(g_dir, nullptr);  // Fails harmlessly if it is there.
}

// --------------------------------------------------------- hang reports

constexpr int kHangFrames = 24;
CONTEXT g_hang_context;
CONTEXT g_hang_walk;
DWORD64 g_hang_frames[kHangFrames];
volatile LONG g_hang_busy = 0;

// Each thread of the process (but this one): its name, then its stack,
// read while it is suspended for a moment.
void PutThreads() {
  HANDLE snap = CreateToolhelp32Snapshot(TH32CS_SNAPTHREAD, 0);
  if (snap == INVALID_HANDLE_VALUE) return;
  THREADENTRY32 te;
  ZeroMemory(&te, sizeof(te));
  te.dwSize = static_cast<DWORD>(sizeof(te));
  const DWORD pid = GetCurrentProcessId();
  const DWORD me = GetCurrentThreadId();
  for (BOOL more = Thread32First(snap, &te); more;
       more = Thread32Next(snap, &te)) {
    if (te.th32OwnerProcessID != pid || te.th32ThreadID == me) continue;
    Put("thread ");
    PutDec(te.th32ThreadID, 0);
    PutThreadName(te.th32ThreadID);
    if (te.th32ThreadID == g_main_thread) Put(" (main thread)");
    if (te.th32ThreadID == g_worker_id) Put(" (crash worker)");
    Put("\n");
    if (te.th32ThreadID == g_worker_id) continue;
    HANDLE t = OpenThread(THREAD_SUSPEND_RESUME | THREAD_GET_CONTEXT |
                              THREAD_QUERY_INFORMATION,
                          FALSE, te.th32ThreadID);
    if (t == nullptr) continue;
    int frames = 0;
    if (SuspendThread(t) != static_cast<DWORD>(-1)) {
      ZeroMemory(&g_hang_context, sizeof(g_hang_context));
      g_hang_context.ContextFlags = CONTEXT_FULL;
      if (GetThreadContext(t, &g_hang_context)) {
        // Nothing here takes a lock the suspended thread could hold
        // except the unwind table lookups (rare; the caller only waits a
        // few seconds for this thread).
        frames = WalkStack(g_hang_context, &g_hang_walk, g_hang_frames,
                           kHangFrames);
      }
      ResumeThread(t);
    }
    CloseHandle(t);
    for (int i = 0; i < frames; ++i) {
      Put("  #");
      PutDec(static_cast<unsigned long long>(i), 2);
      Put(" ");
      PutAddress(g_hang_frames[i]);
      Put("\n");
    }
  }
  CloseHandle(snap);
}

DWORD WINAPI HangWorker(LPVOID) {
  SYSTEMTIME st;
  GetLocalTime(&st);
  wchar_t base[MAX_PATH + 48];
  swprintf_s(base, ARRAYSIZE(base), L"%ls\\hang-%04u%02u%02u-%02u%02u%02u-%lu",
             g_dir, static_cast<unsigned>(st.wYear),
             static_cast<unsigned>(st.wMonth), static_cast<unsigned>(st.wDay),
             static_cast<unsigned>(st.wHour),
             static_cast<unsigned>(st.wMinute),
             static_cast<unsigned>(st.wSecond), GetCurrentProcessId());
  wchar_t txt[MAX_PATH + 64];
  wchar_t dmp[MAX_PATH + 64];
  wcscpy_s(txt, ARRAYSIZE(txt), base);
  wcscat_s(txt, ARRAYSIZE(txt), L".txt");
  wcscpy_s(dmp, ARRAYSIZE(dmp), base);
  wcscat_s(dmp, ARRAYSIZE(dmp), L".dmp");

  SnapshotModules();
  g_file = CreateFileW(txt, GENERIC_WRITE, FILE_SHARE_READ, nullptr,
                       CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (g_file == INVALID_HANDLE_VALUE) return 1;
  Put("app_shell hang report v1 (the picture stopped updating)\napp: ");
  PutW(g_app);
  Put("\ntime: ");
  PutDec(st.wYear, 4);
  Put("-");
  PutDec(st.wMonth, 2);
  Put("-");
  PutDec(st.wDay, 2);
  Put(" ");
  PutDec(st.wHour, 2);
  Put(":");
  PutDec(st.wMinute, 2);
  Put(":");
  PutDec(st.wSecond, 2);
  Put(" (running ");
  PutDec((GetTickCount64() - g_start_tick) / 1000, 0);
  Put(" s)\n");
  PutMemory();
  Put("[threads]\n");
  Flush();
  PutThreads();
  Flush();
  Put("[modules]\n");
  for (int i = 0; i < g_module_count; ++i) {
    if (!IsSystemModule(g_modules[i].path)) PutModule(g_modules[i], true);
  }
  Flush();
  const bool dumped = WriteDump(dmp, false);
  Put("[dump]\n");
  PutW(BaseName(dmp));
  Put(dumped ? " written\n" : " failed\n");
  Put("[end]\n");
  Flush();
  FlushFileBuffers(g_file);
  CloseHandle(g_file);
  g_file = INVALID_HANDLE_VALUE;
  return 0;
}

}  // namespace

void InstallCrashHandler(const wchar_t* app_id) {
  if (g_installed) return;
  g_installed = true;
  g_main_thread = GetCurrentThreadId();
  g_start_tick = GetTickCount64();
  wcsncpy_s(g_app, ARRAYSIZE(g_app), app_id != nullptr ? app_id : L"app",
            _TRUNCATE);
  if (GetWindowsDirectoryW(g_windir, static_cast<UINT>(ARRAYSIZE(g_windir))) == 0) {
    g_windir[0] = L'\0';
  }

  // %LOCALAPPDATA%\<app_id>\crash (the temp folder if that is missing).
  const DWORD n =
      GetEnvironmentVariableW(L"LOCALAPPDATA", g_dir,
                              static_cast<DWORD>(ARRAYSIZE(g_dir)));
  if (n == 0 || n >= ARRAYSIZE(g_dir) - 80) {
    const DWORD t = GetTempPathW(static_cast<DWORD>(ARRAYSIZE(g_dir)), g_dir);
    if (t == 0 || t >= ARRAYSIZE(g_dir) - 80) g_dir[0] = L'\0';
    // GetTempPathW ends with a backslash; AppendDir adds its own.
    const size_t len = wcslen(g_dir);
    if (len > 0 && g_dir[len - 1] == L'\\') g_dir[len - 1] = L'\0';
  }
  if (g_dir[0] == L'\0') return;
  AppendDir(g_app);
  AppendDir(L"crash");
  // The Dart side looks here (CrashCatcher; Platform.environment).
  SetEnvironmentVariableW(L"APP_SHELL_CRASH_DIR", g_dir);

  HMODULE kernel = GetModuleHandleW(L"kernel32.dll");
  if (kernel != nullptr) {
    g_get_thread_description = reinterpret_cast<GetThreadDescriptionFn>(
        reinterpret_cast<void*>(GetProcAddress(kernel, "GetThreadDescription")));
  }

  g_request = CreateEventW(nullptr, FALSE, FALSE, nullptr);
  g_done = CreateEventW(nullptr, TRUE, FALSE, nullptr);
  if (g_request != nullptr && g_done != nullptr) {
    g_worker = CreateThread(nullptr, 512 * 1024, CrashWorker, nullptr, 0,
                            &g_worker_id);
  }

  // Room for the handler to run after a stack overflow on this thread.
  ULONG guarantee = 64 * 1024;
  SetThreadStackGuarantee(&guarantee);

  SetUnhandledExceptionFilter(OnException);
  _set_invalid_parameter_handler(OnInvalidParameter);
  _set_purecall_handler(OnPureCall);
  _set_abort_behavior(0, _WRITE_ABORT_MSG);
  signal(SIGABRT, OnAbort);
  set_terminate(OnTerminate);
}

void ReinstallCrashHandler() {
  if (!g_installed) return;
  SetUnhandledExceptionFilter(OnException);
  SetTimer(nullptr, 0, 5000, OnTimer);
}

void CrashHandlerCleanExit() {
  if (g_dir[0] == L'\0') return;
  wchar_t marker[MAX_PATH + 16];
  wcscpy_s(marker, ARRAYSIZE(marker), g_dir);
  wcscat_s(marker, ARRAYSIZE(marker), L"\\running");
  DeleteFileW(marker);
}

extern "C" __declspec(dllexport) int AppShellWriteHangReport() {
  if (!g_installed || g_dir[0] == L'\0' || g_handling != 0) return 0;
  if (InterlockedCompareExchange(&g_hang_busy, 1, 0) != 0) return 0;
  // On a thread of its own (a big stack, and the caller can stop waiting).
  HANDLE t = CreateThread(nullptr, 512 * 1024, HangWorker, nullptr, 0, nullptr);
  if (t == nullptr) {
    InterlockedExchange(&g_hang_busy, 0);
    return 0;
  }
  const bool finished = WaitForSingleObject(t, 8000) == WAIT_OBJECT_0;
  CloseHandle(t);
  // A worker that is still going (stuck) keeps the report busy for good.
  if (finished) InterlockedExchange(&g_hang_busy, 0);
  return finished ? 1 : 2;
}
