import 'package:PiliPlus/utils/desktop/window_bounds.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:collection/collection.dart';
import 'package:flutter/rendering.dart' show Offset, Rect;
import 'package:nativeapi/nativeapi.dart' as nativeapi;
import 'package:screen_retriever/screen_retriever.dart';

/// 最小窗口尺寸。不能直接写死使用，需按当前显示器工作区收敛，
/// 否则在逻辑分辨率较小的屏幕上窗口无法收缩到屏幕内。
const _kMinSize = nativeapi.Size(width: 400, height: 720);

const _displayManager = nativeapi.DisplayManager.instance;

/// 计算窗口最小尺寸与初始/恢复尺寸。
///
/// 两者都需要按当前显示器工作区收敛：最小尺寸过大会让窗口无法收缩进屏幕，
/// 初始尺寸过大会让标题栏与底栏落在屏幕之外。
(nativeapi.Size minSize, nativeapi.Rectangle bounds) calcWindowBounds() {
  final workArea = _currentWorkArea;

  if (workArea == null) {
    final windowSize = Pref.windowSize;
    return (
      _kMinSize,
      nativeapi.Rectangle(
        x: 0,
        y: 0,
        width: windowSize.width,
        height: windowSize.height,
      ),
    );
  }

  final windowSize = fitWindowSizeToWorkArea(Pref.windowSize, workArea);
  final offset = calcWindowOffset(
    windowSize: windowSize,
    workArea: workArea,
    savedPosition: _savedWindowPosition,
  );

  return (
    fitMinSizeToWorkArea(_kMinSize, workArea),
    nativeapi.Rectangle(
      x: offset.dx,
      y: offset.dy,
      width: windowSize.width,
      height: windowSize.height,
    ),
  );
}

Rect? get _currentWorkArea => _currentDisplay?.workArea.toRect();

Offset? get _savedWindowPosition {
  final position = Pref.windowPosition;
  if (position == null || position.length < 2) return null;
  return Offset(position[0], position[1]);
}

nativeapi.Display? get _currentDisplay {
  final displays = _displayManager.getAll();
  final cursorPosition = _displayManager.getCursorPosition().toOffset();
  return displays.firstWhereOrNull(
        (display) => (display.position.toOffset() & display.size.toSize())
            .contains(cursorPosition),
      ) ??
      _displayManager.getPrimary();
}
