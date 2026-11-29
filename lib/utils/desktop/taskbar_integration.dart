import 'dart:io' show Platform;

import 'package:PiliPlus/pages/common/common_intro_controller.dart';
import 'package:PiliPlus/pages/video/introduction/local/controller.dart';
import 'package:PiliPlus/pages/video/introduction/pgc/controller.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/controller.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:get/get.dart';
import 'package:windows_taskbar/windows_taskbar.dart';

/// Windows 任务栏集成。
///
/// 提供两样东西：
/// - 缩略图工具栏：鼠标悬停任务栏图标时，缩略图下方出现播放/暂停、
///   上一集、下一集三个按钮。相当于 SMTC 在 Linux 上通过 MPRIS
///   提供的媒体控制能力的 Windows 对应物。
/// - 任务栏进度条：播放时显示播放进度。
///
/// 只在 Windows 上有效，其他平台所有调用都是空操作。
abstract final class TaskbarIntegration {
  /// 缩略图工具栏按钮上限（Windows 限制为 7）。
  static const _maxButtons = 3;

  static bool get _supported => Platform.isWindows;

  /// 播放/暂停切换，供缩略图按钮调用。
  static Future<void> togglePlayPause() async {
    final player = PlPlayerController.instance;
    if (player == null) return;
    await player.onDoubleTapCenter();
  }

  /// 上一集/下一集，供缩略图按钮调用。
  ///
  /// 通过 `PlPlayerController.playOwner` 定位当前视频对应的 intro 控制器，
  /// 与 audio_handler 的 skipToPrevious/skipToNext 走同一套入口。
  static void _previous() {
    _findIntroController()?.prevPlay();
  }

  static void _next() {
    _findIntroController()?.nextPlay();
  }

  static CommonIntroController? _findIntroController() {
    final playOwner = PlPlayerController.playOwner;
    if (playOwner == null) return null;
    final tag = playOwner.tag;
    try {
      return switch (playOwner.type) {
        UgcIntroController _ => Get.find<UgcIntroController>(tag: tag),
        PgcIntroController _ => Get.find<PgcIntroController>(tag: tag),
        LocalIntroController _ => Get.find<LocalIntroController>(tag: tag),
        _ => null,
      };
    } catch (e) {
      if (kDebugMode) rethrow;
      return null;
    }
  }

  /// 根据播放器当前状态刷新缩略图工具栏的按钮与任务栏进度条。
  ///
  /// 播放器在播放状态变化与进度变化时调用。非 Windows 平台直接返回。
  static Future<void> updateFromPlayer(PlPlayerController player) async {
    if (!_supported) return;
    await Future.wait([
      _updateThumbnailToolbar(player),
      _updateProgress(player),
    ]);
  }

  static Future<void> _updateThumbnailToolbar(
    PlPlayerController player,
  ) async {
    try {
      final isPlaying = player.playerStatus.isPlaying;
      final buttons = <ThumbnailToolbarButton>[
        ThumbnailToolbarButton(
          ThumbnailToolbarAssetIcon(
            isPlaying
                ? 'assets/images/taskbar/pause.ico'
                : 'assets/images/taskbar/play.ico',
          ),
          isPlaying ? '暂停' : '播放',
          togglePlayPause,
        ),
        ThumbnailToolbarButton(
          ThumbnailToolbarAssetIcon('assets/images/taskbar/prev.ico'),
          '上一集',
          _previous,
        ),
        ThumbnailToolbarButton(
          ThumbnailToolbarAssetIcon('assets/images/taskbar/next.ico'),
          '下一集',
          _next,
        ),
      ];
      if (buttons.length > _maxButtons) {
        buttons.removeRange(_maxButtons, buttons.length);
      }
      await WindowsTaskbar.setThumbnailToolbar(buttons);
    } catch (_) {
      // 任务栏接口失败不影响播放。
    }
  }

  static Future<void> _updateProgress(PlPlayerController player) async {
    try {
      final total = player.durationInMilliseconds;
      final position = player.positionInMilliseconds;
      if (total <= 0 || position < 0) {
        await WindowsTaskbar.setProgressMode(
          TaskbarProgressMode.indeterminate,
        );
        return;
      }
      await WindowsTaskbar.setProgressMode(TaskbarProgressMode.normal);
      await WindowsTaskbar.setProgress(position, total);
    } catch (_) {
      // 忽略。
    }
  }

  /// 清除缩略图工具栏。
  static Future<void> resetThumbnailToolbar() async {
    if (!_supported) return;
    try {
      await WindowsTaskbar.resetThumbnailToolbar();
    } catch (_) {
      // 忽略。
    }
  }

  /// 清除任务栏进度条。
  static Future<void> resetProgress() async {
    if (!_supported) return;
    try {
      await WindowsTaskbar.setProgressMode(TaskbarProgressMode.noProgress);
    } catch (_) {
      // 忽略。
    }
  }
}
