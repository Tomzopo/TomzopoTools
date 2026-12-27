"""Draws the export icon, an arrow leaving a tray, as the white TGA the addon tints. The game has none.
Usage: build_icon.py out.tga [preview.png]"""
import struct, sys, zlib

SIZE, SUB = 64, 4
def box(x, y, x0, y0, x1, y1): return x0 <= x <= x1 and y0 <= y <= y1
def inside(x, y):
    tray = box(x, y, 9, 34, 16, 56) or box(x, y, 48, 34, 55, 56) or box(x, y, 9, 49, 55, 56)
    head = 6 <= y <= 24 and abs(x - 32) <= (y - 6) * 0.85
    return tray or head or box(x, y, 28.5, 22, 35.5, 42)
def alpha(px, py):
    hits = sum(inside(px + (i + .5) / SUB, py + (j + .5) / SUB) for i in range(SUB) for j in range(SUB))
    return round(255 * hits / SUB ** 2)
rows = [bytes(b for x in range(SIZE) for b in (255, 255, 255, alpha(x, y))) for y in range(SIZE)]

with open(sys.argv[1], "wb") as out:  # uncompressed, 32 bit, bottom row first
    out.write(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 8) + b"".join(reversed(rows)))
if len(sys.argv) > 2:  # on dark, as it looks in game
    def chunk(k, d): return struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d))
    grey = b"".join(b"\0" + bytes(30 + r[i] * 200 // 255 for i in range(3, len(r), 4)) for r in rows)
    with open(sys.argv[2], "wb") as out:
        out.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 0, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(grey)) + chunk(b"IEND", b""))
