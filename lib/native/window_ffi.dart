import 'dart:ffi';

/// 极小的窗口控制 FFI：只做“最大化 ↔ 还原”，用于播放页的全屏快捷键。
///
/// 不引 platform channel 插件，符合项目“原生能力只用 dart:ffi”的约束。
class WindowFfi {
  WindowFfi._();

  static final WindowFfi instance = WindowFfi._();

  late final DynamicLibrary _user32 = DynamicLibrary.open('user32.dll');
  late final int Function() _getForegroundWindow = _user32
      .lookupFunction<IntPtr Function(), int Function()>('GetForegroundWindow');
  late final int Function(int, int) _showWindow = _user32
      .lookupFunction<Int32 Function(IntPtr, Int32), int Function(int, int)>(
        'ShowWindow',
      );
  late final int Function(int) _isZoomed = _user32
      .lookupFunction<Int32 Function(IntPtr), int Function(int)>('IsZoomed');

  static const int _swMaximize = 3;
  static const int _swRestore = 9;

  bool get isMaximized {
    final handle = _getForegroundWindow();
    return handle != 0 && _isZoomed(handle) != 0;
  }

  /// 返回切换后的状态：true 表示现在处于最大化。
  bool toggleMaximize() {
    final handle = _getForegroundWindow();
    if (handle == 0) return false;
    final maximized = _isZoomed(handle) != 0;
    _showWindow(handle, maximized ? _swRestore : _swMaximize);
    return !maximized;
  }

  void restore() {
    final handle = _getForegroundWindow();
    if (handle != 0) _showWindow(handle, _swRestore);
  }
}
