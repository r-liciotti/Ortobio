#!/usr/bin/env python3
"""
Generates Stardew Valley-style 80x96 pixel-art Town Hall (Municipio) for Ortobio:
  - assets/tiles/town_hall.png (80x96, 3/4 top-down matching village_atlas cottages)
  - Warm cream-limestone facade, dark terracotta-slate hipped roof with central clock pediment,
    golden village clock face, arched oak double doors, stone steps, civic flower boxes & flags!
"""

import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_PATH = os.path.join(ROOT, "assets", "tiles", "town_hall.png")

W, H = 80, 96


def write_png(path: str, width: int, height: int, pixels: list[tuple[int, int, int, int]]) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    raw = bytearray()
    for y in range(height):
        raw.append(0)
        base = y * width
        for x in range(width):
            raw.extend(pixels[base + x])

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), 9)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def rect(px, x0, y0, x1, y1, col):
    for y in range(max(0, y0), min(H, y1)):
        for x in range(max(0, x0), min(W, x1)):
            px[y * W + x] = col


def put(px, x, y, col):
    if 0 <= x < W and 0 <= y < H:
        px[y * W + x] = col


def main() -> None:
    px = [(0, 0, 0, 0)] * (W * H)

    # Palette (Stardew warm civic architecture)
    OUT = (46, 30, 22, 255)
    SHADOW = (24, 16, 12, 92)
    ROOF_DARK = (118, 42, 34, 255)
    ROOF_MID = (164, 62, 46, 255)
    ROOF_HI = (198, 86, 62, 255)
    ROOF_TRIM = (228, 198, 146, 255)

    WALL_HI = (244, 232, 204, 255)
    WALL_MID = (224, 206, 174, 255)
    WALL_SH = (188, 168, 136, 255)

    STONE_HI = (192, 186, 174, 255)
    STONE_MID = (146, 140, 130, 255)
    STONE_DARK = (98, 92, 86, 255)

    WOOD_DARK = (86, 52, 28, 255)
    WOOD_MID = (138, 88, 48, 255)
    WOOD_HI = (182, 126, 74, 255)

    GOLD_DARK = (158, 108, 26, 255)
    GOLD_HI = (244, 204, 72, 255)
    CLOCK_FACE = (252, 248, 232, 255)

    WIN_GLASS = (114, 178, 212, 255)
    WIN_GLINT = (196, 236, 252, 255)
    LEAF_DARK = (42, 96, 44, 255)
    LEAF_HI = (94, 164, 64, 255)
    FLOWER_R = (226, 72, 68, 255)
    FLOWER_Y = (248, 208, 66, 255)
    BANNER_BLUE = (46, 98, 164, 255)
    BANNER_GOLD = (242, 196, 64, 255)

    # 1. Soft ground shadow
    rect(px, 5, 86, 75, 93, SHADOW)

    # 2. Main limestone building body (x=8..72, y=42..86)
    rect(px, 7, 42, 73, 87, OUT)
    rect(px, 8, 43, 72, 86, WALL_MID)
    rect(px, 9, 44, 71, 50, WALL_SH)   # Under-eave cast shadow
    rect(px, 9, 50, 71, 78, WALL_HI)   # Sunlit upper plaster
    # Stone plinth foundation (y=78..86)
    rect(px, 8, 78, 72, 86, STONE_MID)
    rect(px, 8, 78, 72, 80, STONE_HI)
    rect(px, 8, 84, 72, 86, STONE_DARK)
    # Corner stone quoins (Stardew civic detail!)
    for qy in range(46, 78, 6):
        rect(px, 8, qy, 13, qy + 4, STONE_HI)
        rect(px, 67, qy, 72, qy + 4, STONE_HI)
        rect(px, 8, qy + 3, 13, qy + 4, STONE_MID)
        rect(px, 67, qy + 3, 72, qy + 4, STONE_MID)

    # 3. Hipped terracotta tiled roof (y=16..44)
    for ry in range(16, 44):
        t = (ry - 16) / 27.0
        inset = int((1.0 - t) * 14)
        x0 = 4 + inset
        x1 = 76 - inset
        rect(px, x0 - 1, ry, x1 + 1, ry + 1, OUT)
        for rx in range(x0, x1):
            shingle = ((rx + (ry // 3) * 2) % 4 == 0) or (ry % 4 == 0)
            col = ROOF_DARK if shingle else (ROOF_HI if ry < 26 else ROOF_MID)
            put(px, rx, ry, col)
    # Roof ridge beam + eave fascia trim
    rect(px, 18, 15, 62, 18, OUT)
    rect(px, 19, 16, 61, 17, ROOF_TRIM)
    rect(px, 4, 42, 76, 45, OUT)
    rect(px, 5, 43, 75, 44, ROOF_TRIM)

    # 4. Central Clock Tower Pediment (x=28..52, y=6..44) — iconic Town Hall silhouette!
    # Triangular gable roof
    for py in range(6, 20):
        half = (py - 6) + 2
        cx = 40
        rect(px, cx - half - 1, py, cx + half + 1, py + 1, OUT)
        rect(px, cx - half, py, cx + half, py + 1, ROOF_HI if py < 12 else ROOF_MID)
    # Pediment face
    rect(px, 28, 19, 52, 43, OUT)
    rect(px, 29, 20, 51, 42, WALL_HI)
    rect(px, 29, 20, 51, 22, ROOF_TRIM)
    # Golden roof finial on peak
    rect(px, 39, 2, 41, 7, OUT)
    put(px, 39, 3, GOLD_HI)
    put(px, 40, 3, GOLD_HI)
    put(px, 39, 4, GOLD_DARK)
    put(px, 40, 4, GOLD_DARK)

    # Round golden-rimmed Village Clock Face (center 40, 31, r=6)
    for dy in range(-7, 8):
        for dx in range(-7, 8):
            d2 = dx * dx + dy * dy
            if d2 <= 49:
                col = OUT if d2 >= 40 else (GOLD_HI if d2 >= 28 else CLOCK_FACE)
                put(px, 40 + dx, 31 + dy, col)
    # Clock hands (pointing to 10:10)
    rect(px, 40, 27, 41, 32, OUT)
    rect(px, 40, 31, 44, 32, OUT)
    put(px, 40, 31, GOLD_DARK)

    # 5. Central Civic Portico & Arched Oak Double Doors (x=31..49, y=58..86)
    # Stone columns flanking entrance
    rect(px, 28, 52, 32, 84, OUT)
    rect(px, 29, 53, 31, 83, STONE_HI)
    rect(px, 48, 52, 52, 84, OUT)
    rect(px, 49, 53, 51, 83, STONE_HI)
    # Portico lintel sign plaque ("MUNICIPIO" golden emblem bar)
    rect(px, 27, 49, 53, 55, OUT)
    rect(px, 28, 50, 52, 54, WOOD_DARK)
    rect(px, 31, 51, 49, 53, GOLD_HI)
    # Arched double oak doors
    rect(px, 32, 56, 48, 84, OUT)
    rect(px, 33, 57, 47, 83, WOOD_MID)
    rect(px, 34, 58, 39, 82, WOOD_HI)
    rect(px, 41, 58, 46, 82, WOOD_HI)
    rect(px, 39, 57, 41, 83, WOOD_DARK) # Center door seam
    put(px, 38, 70, GOLD_HI) # Left brass handle
    put(px, 41, 70, GOLD_HI) # Right brass handle

    # Stone entrance steps (y=83..90)
    rect(px, 29, 83, 51, 90, OUT)
    rect(px, 30, 84, 50, 86, STONE_HI)
    rect(px, 30, 86, 50, 89, STONE_MID)

    # 6. Tall Civic Windows with Flower Boxes (Left x=14..24, Right x=56..66)
    for wx in [14, 56]:
        rect(px, wx - 1, 54, wx + 11, 71, OUT)
        rect(px, wx, 55, wx + 10, 70, WOOD_MID)
        rect(px, wx + 1, 56, wx + 9, 69, WIN_GLASS)
        # Window muntins (cross bars)
        rect(px, wx + 4, 56, wx + 6, 69, WOOD_DARK)
        rect(px, wx + 1, 62, wx + 9, 64, WOOD_DARK)
        # Specular glass glints
        put(px, wx + 2, 57, WIN_GLINT)
        put(px, wx + 3, 57, WIN_GLINT)
        put(px, wx + 2, 58, WIN_GLINT)
        put(px, wx + 7, 57, WIN_GLINT)
        # Wooden flower box under each window
        rect(px, wx - 1, 70, wx + 11, 75, OUT)
        rect(px, wx, 71, wx + 10, 74, WOOD_MID)
        for bx in range(wx, wx + 10):
            put(px, bx, 69, LEAF_DARK if bx % 2 == 0 else LEAF_HI)
            put(px, bx, 70, LEAF_HI if bx % 2 == 0 else LEAF_DARK)
        put(px, wx + 2, 69, FLOWER_R)
        put(px, wx + 5, 68, FLOWER_Y)
        put(px, wx + 8, 69, FLOWER_R)

    # 7. Civic Blue & Gold Banners flanking the doors!
    for bx in [24, 53]:
        rect(px, bx, 55, bx + 3, 66, OUT)
        rect(px, bx + 1, 56, bx + 2, 65, BANNER_BLUE)
        put(px, bx + 1, 59, BANNER_GOLD)
        put(px, bx + 1, 60, BANNER_GOLD)

    write_png(OUT_PATH, W, H, px)
    print(f"Generated Town Hall sprite at {OUT_PATH} ({W}x{H})")


if __name__ == "__main__":
    main()
