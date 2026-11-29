import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// 原生窗口外观与系统集成控制。
///
/// 通过 MethodChannel 与 Windows 原生侧通信。
/// 只在 Windows 上有效，其他平台调用会被忽略。
abstract final class WindowAppearance {
  static const _channel = MethodChannel('com.example.piliplus/window');

  /// 设置原生标题栏为深色。
  ///
  /// [dark] 为 true 时使用深色标题栏。
  ///
  /// Windows 的原生标题栏默认只跟随系统主题，应用内切换深浅色时不会跟着变，
  /// 于是暗色应用会配着浅色标题栏。应用侧在主题变化时调用这里保持一致。
  static Future<void> setDarkTitleBar(bool dark) async {
    if (!Platform.isWindows) return;
    try {
      await _channel.invokeMethod<void>('setDarkTitleBar', dark);
    } catch (_) {
      // 原生侧不支持时静默忽略，不影响应用运行。
    }
  }

  /// 设置开机自启。
  ///
  /// 写入 `HKCU\Software\Microsoft\Windows\CurrentVersion\Run`，
  /// 不需要管理员权限，且会出现在任务管理器的「启动应用」列表里。
  static Future<void> setAutoStart(bool enabled) async {
    if (!Platform.isWindows) return;
    try {
      await _channel.invokeMethod<void>('setAutoStart', enabled);
    } catch (_) {
      // 原生侧不支持时静默忽略。
    }
  }

  /// 查询开机自启是否已开启。
  static Future<bool> isAutoStartEnabled() async {
    if (!Platform.isWindows) return false;
    try {
      return await _channel.invokeMethod<bool>('isAutoStartEnabled') ?? false;
    } catch (_) {
      return false;
    }
  }
}
