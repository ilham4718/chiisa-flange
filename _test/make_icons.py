"""Buat ikon toolbar Chiisa Flange (flange tampak atas) tanpa library luar.

Output: chiisa_flange/icons/flange24.png dan flange32.png (RGBA, anti-alias
lewat supersampling 4x).
"""
import math
import os
import struct
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ICON_DIR = os.path.join(os.path.dirname(HERE), "chiisa_flange", "icons")

STEEL = (150, 166, 178)
RIM = (108, 126, 140)
EDGE = (46, 58, 68)


def render(size):
    ss = 4
    w = size * ss
    cx = (w - 1) / 2.0
    cy = (w - 1) / 2.0
    r_out = w * 0.46
    r_bore = w * 0.155
    pcd = w * 0.305
    r_hole = w * 0.060
    holes = []
    for k in range(6):
        angle = math.pi / 3.0 * k + math.pi / 6.0
        holes.append((cx + pcd * math.cos(angle), cy + pcd * math.sin(angle)))

    pixels = []
    for y in range(w):
        row = []
        for x in range(w):
            dx = x - cx
            dy = y - cy
            d = math.hypot(dx, dy)
            if d > r_out:
                row.append((0, 0, 0, 0))
                continue
            if d > r_out * 0.90:
                base = EDGE
            elif d > r_out * 0.80:
                base = RIM
            else:
                base = STEEL
            # bayangan lembut: kiri atas lebih terang
            shade = 1.0 + 0.12 * (-(dx + dy) / (2.0 * r_out))
            col = tuple(min(255, int(c * shade)) for c in base)
            if d <= r_bore:
                row.append((0, 0, 0, 0))
                continue
            in_hole = False
            for hx, hy in holes:
                if math.hypot(x - hx, y - hy) <= r_hole:
                    in_hole = True
                    break
            if in_hole:
                row.append((0, 0, 0, 0))
            else:
                row.append((col[0], col[1], col[2], 255))
        pixels.append(row)

    # downsampling dengan bobot alpha (hindari pinggiran gelap)
    out = []
    for y in range(size):
        row = []
        for x in range(size):
            r = g = b = a = 0
            for sy in range(ss):
                for sx in range(ss):
                    p = pixels[y * ss + sy][x * ss + sx]
                    alpha = p[3]
                    r += p[0] * alpha
                    g += p[1] * alpha
                    b += p[2] * alpha
                    a += alpha
            count = ss * ss
            alpha_out = int(round(a / float(count)))
            if a == 0:
                row.append((0, 0, 0, 0))
            else:
                row.append((int(r / a), int(g / a), int(b / a), alpha_out))
        out.append(row)
    return out


def write_png(path, pixels):
    height = len(pixels)
    width = len(pixels[0])
    raw = bytearray()
    for row in pixels:
        raw.append(0)
        for pixel in row:
            raw.extend(pixel)
    def chunk(tag, data):
        body = tag + data
        return (struct.pack(">I", len(data)) + body +
                struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF))
    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 9))
    png += chunk(b"IEND", b"")
    with open(path, "wb") as handle:
        handle.write(png)


def main():
    os.makedirs(ICON_DIR, exist_ok=True)
    for size in (24, 32):
        path = os.path.join(ICON_DIR, "flange%d.png" % size)
        write_png(path, render(size))
        print("tulis %s (%d byte)" % (path, os.path.getsize(path)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
