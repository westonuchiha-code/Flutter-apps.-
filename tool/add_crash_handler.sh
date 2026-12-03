#!/usr/bin/env bash
# Wires app_shell's native crash catcher (packages/app_shell/native/windows)
# into an app's Windows runner: main.cpp installs it, the runner's
# CMakeLists.txt compiles it and links DbgHelp/version/psapi.
# Usage: tool/add_crash_handler.sh <app_name>   (safe to run twice)
set -euo pipefail

name="${1:-}"
root="$(cd "$(dirname "$0")/.." && pwd)"
runner="$root/apps/$name/windows/runner"
if [[ -z "$name" || ! -f "$runner/main.cpp" || ! -f "$runner/CMakeLists.txt" ]]; then
  echo "Usage: tool/add_crash_handler.sh <app_name> (an app with windows/runner)" >&2
  exit 1
fi
main="$runner/main.cpp"
cmake="$runner/CMakeLists.txt"

if ! grep -q 'crash_handler.h' "$main"; then
  # The app id is the folder name (AppShellConfig.id by convention).
  sed -i \
    -e 's|^#include "utils.h"|#include "utils.h"\n#include "crash_handler.h"|' \
    -e "s|^\(.*_In_ int show_command) {\)\$|\1\n  // app_shell's crash catcher: native crash reports for the next start.\n  InstallCrashHandler(L\"$name\");\n|" \
    -e 's|^\(  window.SetQuitOnClose(true);\)$|\1\n  ReinstallCrashHandler();|' \
    -e 's|^\(  ::CoUninitialize();\)$|  CrashHandlerCleanExit();\n\1|' \
    "$main"
fi

if ! grep -q 'APP_SHELL_WINDOWS' "$cmake"; then
  sed -i \
    -e 's|^\(add_executable(${BINARY_NAME} WIN32\)$|# app_shell'"'"'s native crash catcher (one copy for every app).\nget_filename_component(APP_SHELL_WINDOWS\n  "${CMAKE_CURRENT_SOURCE_DIR}/../../../../packages/app_shell/native/windows"\n  ABSOLUTE)\n\n\1|' \
    -e 's|^\(  "main.cpp"\)$|\1\n  "${APP_SHELL_WINDOWS}/crash_handler.cpp"|' \
    -e 's|^\(target_include_directories(${BINARY_NAME} PRIVATE "${CMAKE_SOURCE_DIR}")\)$|\1\ntarget_include_directories(${BINARY_NAME} PRIVATE "${APP_SHELL_WINDOWS}")\ntarget_link_libraries(${BINARY_NAME} PRIVATE "dbghelp.lib" "version.lib" "psapi.lib")|' \
    "$cmake"
fi

# Each step must have landed (a runner that was changed by hand may not
# match the template's lines).
ok=1
for want in 'crash_handler.h' 'InstallCrashHandler' 'ReinstallCrashHandler' 'CrashHandlerCleanExit'; do
  grep -q "$want" "$main" || { echo "main.cpp: could not add $want" >&2; ok=0; }
done
for want in 'get_filename_component(APP_SHELL_WINDOWS' 'crash_handler.cpp' 'PRIVATE "${APP_SHELL_WINDOWS}"' 'dbghelp.lib'; do
  grep -qF "$want" "$cmake" || { echo "CMakeLists.txt: could not add $want" >&2; ok=0; }
done
[[ "$ok" == 1 ]] || { echo "Add the missing lines by hand (see CLAUDE.md)." >&2; exit 1; }
echo "Crash catcher added to apps/$name/windows/runner."
