import 'dart:ui' show Offset, Rect, Size;

import 'package:PiliPlus/utils/desktop/window_bounds.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nativeapi/nativeapi.dart' as nativeapi;

void main() {
  group('fitWindowSizeToWorkArea', () {
    test('窗口小于工作区时保持不变', () {
      expect(
        fitWindowSizeToWorkArea(
          const Size(1180, 720),
          const Rect.fromLTWH(0, 0, 1920, 1080),
        ),
        const Size(1180, 720),
      );
    });

    test('窗口大于工作区时收敛到工作区', () {
      expect(
        fitWindowSizeToWorkArea(
          const Size(1180, 720),
          const Rect.fromLTWH(0, 0, 1024, 640),
        ),
        const Size(1024, 640),
      );
    });
  });

  group('fitMinSizeToWorkArea', () {
    test('最小尺寸在工作区足够大时保持原值', () {
      final result = fitMinSizeToWorkArea(
        const nativeapi.Size(width: 400, height: 720),
        const Rect.fromLTWH(0, 0, 1920, 1080),
      );
      expect(result.width, 400);
      expect(result.height, 720);
    });

    test('最小高度超过工作区高度时收敛，小屏上窗口才能收缩进屏幕', () {
      final result = fitMinSizeToWorkArea(
        const nativeapi.Size(width: 400, height: 720),
        const Rect.fromLTWH(0, 0, 1024, 640),
      );
      expect(result.width, 400);
      expect(result.height, 640);
    });
  });

  group('calcWindowOffset', () {
    test('没有保存位置时在工作区内居中', () {
      expect(
        calcWindowOffset(
          windowSize: const Size(1180, 720),
          workArea: const Rect.fromLTWH(0, 0, 1920, 1080),
        ),
        const Offset(370, 180),
      );
    });

    test('保存的位置完全在工作区内时保持不变', () {
      expect(
        calcWindowOffset(
          windowSize: const Size(1180, 720),
          workArea: const Rect.fromLTWH(0, 0, 1920, 1080),
          savedPosition: const Offset(100, 150),
        ),
        const Offset(100, 150),
      );
    });

    test('保存的位置贴着工作区左上角时保持不动', () {
      expect(
        calcWindowOffset(
          windowSize: const Size(1180, 720),
          workArea: const Rect.fromLTWH(0, 0, 1920, 1080),
          savedPosition: Offset.zero,
        ),
        Offset.zero,
      );
    });

    test('保存的位置完全不在工作区时重新居中', () {
      expect(
        calcWindowOffset(
          windowSize: const Size(1180, 720),
          workArea: const Rect.fromLTWH(0, 0, 1920, 1080),
          savedPosition: const Offset(5000, 5000),
        ),
        const Offset(370, 180),
      );
    });

    test('可见宽度不足时重新居中', () {
      expect(
        calcWindowOffset(
          windowSize: const Size(1180, 720),
          workArea: const Rect.fromLTWH(0, 0, 1920, 1080),
          savedPosition: const Offset(1900, 120),
        ),
        const Offset(370, 180),
      );
    });

    test('副屏工作区原点是绝对坐标时，保存的位置不会被误判为越界', () {
      // 右侧副屏：工作区原点 x=1920。旧实现拿 dx 与工作区宽度比较，
      // 1920 起始的位置必然落在 (width - 30) 之外而被丢弃。
      expect(
        calcWindowOffset(
          windowSize: const Size(1180, 720),
          workArea: const Rect.fromLTWH(1920, 0, 1920, 1080),
          savedPosition: const Offset(2000, 100),
        ),
        const Offset(2000, 100),
      );
    });

    test('副屏上超出右边界的位置被夹回工作区内', () {
      expect(
        calcWindowOffset(
          windowSize: const Size(1180, 720),
          workArea: const Rect.fromLTWH(1920, 0, 1920, 1080),
          savedPosition: const Offset(3000, 100),
        ),
        const Offset(2660, 100),
      );
    });

    test('负坐标工作区也能拉回左侧和上侧越界的窗口', () {
      expect(
        calcWindowOffset(
          windowSize: const Size(800, 600),
          workArea: const Rect.fromLTWH(-1280, -100, 1280, 800),
          savedPosition: const Offset(-1320, -120),
        ),
        const Offset(-1280, -100),
      );
    });

    test('1024x640 小屏上窗口居中且不越界', () {
      const workArea = Rect.fromLTWH(0, 0, 1024, 640);
      final windowSize = fitWindowSizeToWorkArea(
        const Size(1180, 720),
        workArea,
      );
      final offset = calcWindowOffset(
        windowSize: windowSize,
        workArea: workArea,
        savedPosition: const Offset(5000, 5000),
      );
      expect(offset, Offset.zero);
      expect(offset.dx + windowSize.width, lessThanOrEqualTo(workArea.right));
      expect(
        offset.dy + windowSize.height,
        lessThanOrEqualTo(workArea.bottom),
      );
    });
  });
}
