#!/usr/bin/env python3
"""生成任务栏缩略图工具栏用的 16x16 .ico 图标。

不依赖 Pillow——ICO 容器 + 内嵌 BMP 是可以手写的简单格式。
每个图标是单色（白色前景，透明背景），与 Windows 任务栏按钮的观感一致。

用法: python tool/gen_taskbar_icons.py
"""
import os
import struct

SIZE = 16
# 前景为白色，背景透明。用 32bpp BGRA。
FG = (255, 255, 255, 255)
BG = (0, 0, 0, 0)


def _blank():
    return [[BG for _ in range(SIZE)] for _ in range(SIZE)]


def _set(px, x, y):
    if 0 <= x < SIZE and 0 <= y < SIZE:
        px[y][x] = FG


def draw_play(px):
    """实心右向三角形。"""
    for y in range(3, 13):
        half = (y - 2) if y <= 7 else (12 - y)
        for x in range(5, 5 + half + 1):
            _set(px, x, y)


def draw_pause(px):
    """两个竖条。"""
    for y in range(3, 13):
        for x in (5, 6, 9, 10):
            _set(px, x, y)


def draw_prev(px):
    """左向三角形 + 左侧竖条（上一首）。"""
    for y in range(4, 12):
        half = (y - 3) if y <= 7 else (11 - y)
        for x in range(8, 8 + half + 1):
            _set(px, x, y)
    for y in range(3, 13):
        for x in (5, 6):
            _set(px, x, y)


def draw_next(px):
    """右向三角形 + 右侧竖条（下一首）。"""
    for y in range(4, 12):
        half = (y - 3) if y <= 7 else (11 - y)
        for x in range(4, 4 + half + 1):
            _set(px, x, y)
    for y in range(3, 13):
        for x in (10, 11):
            _set(px, x, y)


def write_ico(path, pixels):
    """把 BGRA 像素写成单图 .ico（32bpp + AND 掩码）。"""
    # DIB: BITMAPINFOHEADER + BGRA 像素(自下而上) + AND 掩码
    header = struct.pack(
        "<IiiHHIIiiII",
        40,          # biSize
        SIZE,        # biWidth
        SIZE * 2,    # biHeight（图像 + 掩码）
        1,           # biPlanes
        32,          # biBitCount
        0,           # biCompression (BI_RGB)
        0,           # biSizeImage
        0,           # biXPelsPerMeter
        0,           # biYPelsPerMeter
        0,           # biClrUsed
        0,           # biClrImportant
    )
    # 像素自下而上存储
    body = bytearray()
    for row in reversed(pixels):
        for b, g, r, a in row:
            body += bytes((b, g, r, a))

    # AND 掩码：1 位/像素，行按 4 字节对齐。全部 0 表示用 alpha 通道。
    mask_stride = ((SIZE + 31) // 32) * 4  # 每行字节数
    mask = bytes(mask_stride * SIZE)

    dib = header + bytes(body) + mask

    # ICONDIR + ICONDIRENTRY
    icondir = struct.pack("<HHH", 0, 1, 1)
    offset = 6 + 16
    entry = struct.pack(
        "<BBBBHHII",
        SIZE,        # width
        SIZE,        # height
        0,           # colors
        0,           # reserved
        1,           # planes
        32,          # bit count
        len(dib),
        offset,
    )
    with open(path, "wb") as f:
        f.write(icondir + entry + dib)
    print(f"wrote {path} ({os.path.getsize(path)} bytes)")


def main():
    out_dir = os.path.join(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
        "assets", "images", "taskbar",
    )
    os.makedirs(out_dir, exist_ok=True)
    for name, drawer in (
        ("play", draw_play),
        ("pause", draw_pause),
        ("prev", draw_prev),
        ("next", draw_next),
    ):
        px = _blank()
        drawer(px)
        write_ico(os.path.join(out_dir, f"{name}.ico"), px)


if __name__ == "__main__":
    main()
