#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter_windows.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

namespace {

// Returns a logical-pixel origin that centers a window of |size| (logical
// pixels) inside the primary monitor's work area. Create() scales both origin
// and size by the monitor DPI, so the centering math uses physical pixels.
Win32Window::Point CenteredOrigin(const Win32Window::Size& size) {
  POINT probe = {0, 0};
  HMONITOR monitor = ::MonitorFromPoint(probe, MONITOR_DEFAULTTOPRIMARY);
  MONITORINFO info = {};
  info.cbSize = sizeof(MONITORINFO);
  if (monitor == nullptr || !::GetMonitorInfo(monitor, &info)) {
    return Win32Window::Point(10, 10);
  }
  const double scale = ::FlutterDesktopGetDpiForMonitor(monitor) / 96.0;
  const int work_width = info.rcWork.right - info.rcWork.left;
  const int work_height = info.rcWork.bottom - info.rcWork.top;
  const int window_width = static_cast<int>(size.width * scale);
  const int window_height = static_cast<int>(size.height * scale);
  const int physical_x =
      info.rcWork.left + (work_width - window_width) / 2;
  const int physical_y =
      info.rcWork.top + (work_height - window_height) / 2;
  const int logical_x = static_cast<int>(physical_x / scale);
  const int logical_y = static_cast<int>(physical_y / scale);
  return Win32Window::Point(
      static_cast<unsigned int>(logical_x < 0 ? 0 : logical_x),
      static_cast<unsigned int>(logical_y < 0 ? 0 : logical_y));
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Size size(1280, 800);
  Win32Window::Point origin = CenteredOrigin(size);
  // Use \u escapes for the Chinese window title so this file stays ASCII-only
  // (MSVC treats unrepresentable characters in the source as build errors).
  if (!window.Create(L"\u7C73\u5BB6\u56DE\u770B", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
