"""Desktop icon variants (macOS, Windows) of assets/icon/icon.png, no PIL.

Same art as assets/icon/make_icons.py (three ascending white bars on #3F3FFF),
drawn on a rounded square with transparent margins as desktop icons expect.
Usage, from the repo root:

    python3 assets/icon/make_desktop_icons.py [OUT_DIR]

OUT_DIR defaults to assets/icon (the folder of this script). It writes
icon_macos_1024.png and icon_windows_256.png there.
"""
import math
import os
import struct
import sys
import zlib


def png(path, w, h, rows):
    raw = b''.join(b'\x00' + bytes(r) for r in rows)

    def chunk(t, d):
        c = t + d
        return struct.pack('>I', len(d)) + c + struct.pack('>I', zlib.crc32(c) & 0xffffffff)

    data = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0))
    data += chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b'')
    with open(path, 'wb') as f:
        f.write(data)


def rrect_sd(px, py, x0, y0, x1, y1, r):
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    hx, hy = (x1 - x0) / 2 - r, (y1 - y0) / 2 - r
    qx, qy = abs(px - cx) - hx, abs(py - cy) - hy
    return math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - r


def bars(x0, y0, span):
    # Same proportions as make_icons.py: bar 24%, gap 14%, heights 48/74/100%.
    bw, gap = span * 0.24, span * 0.14
    out = []
    for i, hf in enumerate((0.48, 0.74, 1.0)):
        bx = x0 + i * (bw + gap)
        out.append((bx, y0 + span - span * hf, bx + bw, y0 + span, bw * 0.3))
    return out


def draw(path, size, body, radius):
    """body: rounded square side as a fraction of size, radius as a fraction of body."""
    blue, white = (0x3F, 0x3F, 0xFF), (0xFF, 0xFF, 0xFF)
    side = size * body
    o = (size - side) / 2
    r = side * radius
    # Bars take the middle half of the body, like icon.png does on its square.
    rects = bars(o + side * 0.25, o + side * 0.25, side * 0.5)
    rows = []
    for y in range(size):
        row = bytearray()
        py = y + 0.5
        for x in range(size):
            px = x + 0.5
            a = min(1.0, max(0.0, 0.5 - rrect_sd(px, py, o, o, o + side, o + side, r)))
            cov = 0.0
            for (x0, y0, x1, y1, br) in rects:
                if x0 - 2 <= px <= x1 + 2 and y0 - 2 <= py <= y1 + 2:
                    cov = max(cov, min(1.0, max(0.0, 0.5 - rrect_sd(px, py, x0, y0, x1, y1, br))))
            c = [round(blue[k] * (1 - cov) + white[k] * cov) for k in range(3)]
            row += bytes(c) + bytes((round(255 * a),))
        rows.append(row)
    png(path, size, size, rows)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))
    # macOS Big Sur grid: 824/1024 body, corner radius about 22.4% of the body.
    draw(os.path.join(out, 'icon_macos_1024.png'), 1024, 824 / 1024, 0.224)
    # Windows: nearly full-bleed rounded square so small sizes stay readable.
    draw(os.path.join(out, 'icon_windows_256.png'), 256, 0.94, 0.18)


if __name__ == '__main__':
    main()
