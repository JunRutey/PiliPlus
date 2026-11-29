import 'dart:io' show Platform;

import 'package:PiliPlus/utils/desktop/window_appearance.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';

/// 开机自启。
///
/// 用户的意图存在 Hive 里，真实状态在 Windows 注册表
/// （`HKCU\...\Run`）里。两者可能不一致——例如用户手动在任务管理器里
/// 禁用了启动项，或卸载重装。所以启动时以注册表为准回填 Hive，
/// 再把 Hive 的值写回注册表。
abstract final class AutoStart {
  /// 开机自启时携带的启动参数。
  ///
  /// 带这个参数启动表示是开机自启，应用会静默进入托盘不弹主窗口。
  /// 原生侧写入注册表时也用这个值，两边必须一致。
  static const startupArgument = '--startup';

  /// 同步开机自启状态。
  ///
  /// 应在应用启动时调用一次。
  static Future<void> sync() async {
    if (!Platform.isWindows) return;
    try {
      final actual = await WindowAppearance.isAutoStartEnabled();
      final stored = GStorage.setting.get(
        SettingBoxKey.autoStart,
        defaultValue: false,
      );
      if (actual != stored) {
        // 注册表是真实状态，以它为准回填设置项。
        await GStorage.setting.put(SettingBoxKey.autoStart, actual);
      }
    } catch (_) {
      // 读取失败时保持原样，不影响应用运行。
    }
  }

  /// 设置开机自启。
  static Future<void> setEnabled(bool enabled) async {
    if (!Platform.isWindows) return;
    await WindowAppearance.setAutoStart(enabled);
    await GStorage.setting.put(SettingBoxKey.autoStart, enabled);
  }
}
