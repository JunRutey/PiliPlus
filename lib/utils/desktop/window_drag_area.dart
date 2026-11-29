import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/widgets.dart';
import 'package:window_manager/window_manager.dart';

/// 窗口标题栏拖动区域。
///
/// 隐藏原生标题栏后，Windows 不再提供拖动窗口的能力，
/// 窗口会完全无法移动（见 issue #3367）。此时需要由界面提供拖动区域，
/// 行为与原生标题栏一致：拖动、双击最大化/还原、右键系统窗口菜单。
///
/// 单独成文件是为了不把播放器控制器拖进所有页面 Scaffold 的依赖链。
abstract final class WindowDragArea {
  /// 当前是否处于「隐藏原生标题栏」状态。
  static bool get isTitleBarHidden =>
      PlatformUtils.isDesktop && !Pref.showWindowTitleBar;

  /// 把 [child] 包装成窗口拖动区域。
  ///
  /// 仅在桌面端隐藏原生标题栏时生效。放在按钮等可交互控件的**外层**即可：
  /// 手势由内层控件优先消费，空白区域才会落到拖动区。
  static Widget wrap(Widget child) {
    if (!isTitleBarHidden) return child;
    return DragToMoveArea(child: child);
  }
}
