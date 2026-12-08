"""Draw a simple original app icon (three ascending chart bars) without PIL."""
import struct, sys, zlib, math

def png(path, w, h, pixels):
    raw = b''.join(b'\x00' + bytes(row) for row in pixels)
    def chunk(t, d):
        c = t + d
        return struct.pack('>I', len(d)) + c + struct.pack('>I', zlib.crc32(c) & 0xffffffff)
    data = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0))
    data += chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b'')
    open(path, 'wb').write(data)

def rrect_sd(px, py, x0, y0, x1, y1, r):
    # signed distance to a rounded rectangle
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    hx, hy = (x1 - x0) / 2 - r, (y1 - y0) / 2 - r
    qx, qy = abs(px - cx) - hx, abs(py - cy) - hy
    return math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - r

def bars(size, x0, span):
    # three bottom-aligned bars inside the square [x0, x0+span]
    bw, gap = span * 0.24, span * 0.14
    heights = (0.48, 0.74, 1.0)
    rs = []
    for i, hf in enumerate(heights):
        bx = x0 + i * (bw + gap)
        rs.append((bx * size, (x0 + span - span * hf) * size, (bx + bw) * size, (x0 + span) * size, bw * size * 0.3))
    return rs

def draw(path, size, bg, fg, x0, span):
    rects = bars(size, x0, span)
    rows = []
    for y in range(size):
        row = bytearray()
        py = y + 0.5
        for x in range(size):
            px = x + 0.5
            cov = 0.0
            for (a, b, c, d, r) in rects:
                if a - 2 <= px <= c + 2 and b - 2 <= py <= d + 2:
                    cov = max(cov, min(1.0, max(0.0, 0.5 - rrect_sd(px, py, a, b, c, d, r))))
            if bg is None:
                row += bytes((fg[0], fg[1], fg[2], round(255 * cov)))
            else:
                row += bytes(round(bg[k] * (1 - cov) + fg[k] * cov) for k in range(3)) + b'\xff'
        rows.append(row)
    png(path, size, size, rows)

out = sys.argv[1]
BLUE, WHITE = (0x3F, 0x3F, 0xFF), (0xFF, 0xFF, 0xFF)
# Full icon (iOS, web, legacy Android): opaque blue square, bars in the middle half.
draw(out + '/icon.png', 1024, BLUE, WHITE, 0.25, 0.5)
# Adaptive / monochrome foreground: the launcher XML adds a 16% inset, so the bars
# only need to stay inside the circle inscribed in the image.
draw(out + '/icon_foreground.png', 1024, None, WHITE, 0.2, 0.6)
# Splash (Android 12 rule: content inside a circle of 2/3 of the image width).
draw(out + '/splash.png', 1024, None, WHITE, 0.29, 0.42)
