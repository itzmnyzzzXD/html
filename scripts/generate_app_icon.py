#!/usr/bin/env python3
"""Generate the 1024px Blueprint Suite app icon without third-party packages."""
import math
import os
import struct
import zlib

SIZE = 1024
PIXELS = bytearray(SIZE * SIZE * 4)

def blend(x, y, color, alpha=1.0):
    if not (0 <= x < SIZE and 0 <= y < SIZE):
        return
    i = (y * SIZE + x) * 4
    a = max(0.0, min(1.0, alpha))
    for c in range(3):
        PIXELS[i + c] = int(PIXELS[i + c] * (1 - a) + color[c] * a)
    PIXELS[i + 3] = 255

# Deep navy radial background with a restrained blueprint glow.
for y in range(SIZE):
    for x in range(SIZE):
        dx = (x - 512) / 740
        dy = (y - 512) / 740
        glow = max(0.0, 1.0 - math.sqrt(dx * dx + dy * dy))
        i = (y * SIZE + x) * 4
        PIXELS[i:i+4] = bytes((int(5 + 5*glow), int(13 + 27*glow), int(28 + 54*glow), 255))

def rect(x0, y0, x1, y1, color, radius=0):
    for y in range(max(0, y0), min(SIZE, y1)):
        for x in range(max(0, x0), min(SIZE, x1)):
            if radius:
                cx = min(max(x, x0 + radius), x1 - radius - 1)
                cy = min(max(y, y0 + radius), y1 - radius - 1)
                if (x-cx)**2 + (y-cy)**2 > radius**2:
                    continue
            blend(x, y, color)

def line(x0, y0, x1, y1, color, width=2):
    dx, dy = x1-x0, y1-y0
    steps = max(abs(dx), abs(dy), 1)
    r = max(0, width//2)
    for n in range(steps + 1):
        x = int(x0 + dx*n/steps)
        y = int(y0 + dy*n/steps)
        for yy in range(y-r, y+r+1):
            for xx in range(x-r, x+r+1):
                blend(xx, yy, color, 0.28)

# Fine grid.
grid = (72, 155, 230)
for p in range(64, SIZE, 64):
    line(p, 0, p, SIZE-1, grid, 1)
    line(0, p, SIZE-1, p, grid, 1)

# Four technical corner marks.
for x, y, sx, sy in ((220,220,1,1),(804,220,-1,1),(220,804,1,-1),(804,804,-1,-1)):
    line(x, y, x+sx*76, y, (105,190,255), 12)
    line(x, y, x, y+sy*76, (105,190,255), 12)

# Bold geometric B mark.
white = (232, 246, 255)
blue = (83, 174, 255)
rect(326, 258, 402, 766, white, 28)
rect(370, 258, 642, 334, white, 34)
rect(370, 474, 614, 550, blue, 34)
rect(370, 690, 642, 766, white, 34)
# Curved right side, rasterized as thick arc strokes.
for y in range(258, 550):
    for x in range(500, 720):
        d = math.sqrt((x-520)**2 + (y-404)**2)
        if 150 <= d <= 222 and x >= 520:
            blend(x, y, white)
for y in range(474, 766):
    for x in range(480, 720):
        d = math.sqrt((x-510)**2 + (y-620)**2)
        if 150 <= d <= 222 and x >= 510:
            blend(x, y, white)

# Small registration points.
for cx, cy in ((258,512),(766,512),(512,180),(512,844)):
    for y in range(cy-9, cy+10):
        for x in range(cx-9, cx+10):
            if (x-cx)**2 + (y-cy)**2 <= 81:
                blend(x, y, (120, 202, 255))

def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xffffffff)

raw = b"".join(b"\x00" + bytes(PIXELS[y*SIZE*4:(y+1)*SIZE*4]) for y in range(SIZE))
png = b"\x89PNG\r\n\x1a\n"
png += chunk(b"IHDR", struct.pack(">2I5B", SIZE, SIZE, 8, 6, 0, 0, 0))
png += chunk(b"IDAT", zlib.compress(raw, 9))
png += chunk(b"IEND", b"")

asset_dir = "Sources/App/Assets.xcassets/AppIcon.appiconset"
os.makedirs(asset_dir, exist_ok=True)
with open(os.path.join(asset_dir, "AppIcon.png"), "wb") as f:
    f.write(png)
with open(os.path.join(asset_dir, "Contents.json"), "w", encoding="utf-8") as f:
    f.write('{"images":[{"filename":"AppIcon.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}\n')
print("Generated 1024x1024 AppIcon asset.")
