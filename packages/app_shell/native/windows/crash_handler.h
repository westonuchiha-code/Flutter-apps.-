// app_shell's native crash catcher for a Flutter Windows runner.
//
// When the app dies below Dart (an access violation in a DLL, abort(), a
// pure virtual call, the CRT's invalid parameter check, std::terminate),
// this writes a short text report (exception, address, faulting module +
// offset, thread, memory, a module+offset stack walk, the loaded modules
// with their versions) and a minidump to
//   %LOCALAPPDATA%\<app_id>\crash\native-<date>-<time>-<pid>.txt / .dmp
// The Dart side (packages/app_shell, CrashCatcher) finds them on the next
// start through the APP_SHELL_CRASH_DIR environment variable this sets,
// turns them into a CrashLog entry and shows them with a QR code.
//
// How to add it to an app: tool/add_crash_handler.sh <app> (see CLAUDE.md).
#ifndef APP_SHELL_CRASH_HANDLER_H_
#define APP_SHELL_CRASH_HANDLER_H_

// Installs the handlers. Call first thing in wWinMain. |app_id| is the
// app's folder name (AppShellConfig.id), e.g. L"character_creator".
void InstallCrashHandler(const wchar_t* app_id);

// Puts the exception filter back in case a DLL replaced it, and keeps
// putting it back every few seconds (a thread timer on this thread's
// message loop). Call after the Flutter window and its plugins exist.
void ReinstallCrashHandler();

// The app is closing normally: removes the "running" marker the Dart side
// writes at start, so the next start knows this run ended cleanly. Call
// after the message loop ends.
void CrashHandlerCleanExit();

// Writes a hang report (every thread's stack, a minidump) as
// hang-<date>-<time>-<pid>.txt/.dmp next to the crash reports. Called by
// the Dart side (dart:ffi, DynamicLibrary.executable()) when frames stop
// being drawn while input still arrives. Returns 1 when written, 2 when
// it took too long (still going), 0 when it could not start.
extern "C" __declspec(dllexport) int AppShellWriteHangReport();

#endif  // APP_SHELL_CRASH_HANDLER_H_
