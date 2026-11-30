#!/usr/bin/env python3
"""
Stardew Valley-inspired 3/4 top-down 2.5D pixel-art Village tileset, 80x96 multi-volume
buildings (with receding roof depth, gables, porches & side annexes), terraced stone walls,
steps, market stall, 3/4 props, lush layered trees, and NPCs for Ortobio.

Generates:
  - assets/tiles/village_atlas.png   (512x320)
  - assets/tiles/village_atlas_n.png (512x320 sculpted 2.5D normal map)
"""

import math
import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_PATH = os.path.join(ROOT, "assets", "tiles", "village_atlas.png")
OUT_NORMAL_PATH = os.path.join(ROOT, "assets", "tiles", "village_atlas_n.png")

W, H = 512, 320


class Canvas:
    def __init__(self, w: int, h: int) -> None:
        self.w = w
        self.h = h
        self.data = bytearray(w * h * 4)

    def px(self, x: int, y: int, col: tuple[int, int, int, int]) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            i = (y * self.w + x) * 4
            a = col[3]
            if a == 255:
                self.data[i : i + 4] = bytes(col)
            elif a > 0:
                dst_a = self.data[i + 3]
                if dst_a == 0:
                    self.data[i : i + 4] = bytes(col)
                else:
                    fa = a / 255.0
                    inv = 1.0 - fa
                    self.data[i] = int(col[0] * fa + self.data[i] * inv)
                    self.data[i + 1] = int(col[1] * fa + self.data[i + 1] * inv)
                    self.data[i + 2] = int(col[2] * fa + self.data[i + 2] * inv)
                    self.data[i + 3] = min(255, int(a + dst_a * inv))

    def rect(self, x: int, y: int, w: int, h: int, col: tuple[int, int, int, int]) -> None:
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.px(xx, yy, col)

    def box(self, x: int, y: int, w: int, h: int, col: tuple[int, int, int, int]) -> None:
        for xx in range(x, x + w):
            self.px(xx, y, col)
            self.px(xx, y + h - 1, col)
        for yy in range(y, y + h):
            self.px(x, yy, col)
            self.px(x + w - 1, yy, col)

    def circle(self, cx: int, cy: int, r: int, col: tuple[int, int, int, int]) -> None:
        r2 = r * r
        for yy in range(cy - r, cy + r + 1):
            for xx in range(cx - r, cx + r + 1):
                if (xx - cx) ** 2 + (yy - cy) ** 2 <= r2:
                    self.px(xx, yy, col)

    def ellipse(self, cx: int, cy: int, rx: float, ry: float, col: tuple[int, int, int, int]) -> None:
        if rx <= 0 or ry <= 0:
            return
        for yy in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for xx in range(int(cx - rx) - 1, int(cx + rx) + 2):
                nx = (xx - cx) / rx
                ny = (yy - cy) / ry
                if nx * nx + ny * ny <= 1.0:
                    self.px(xx, yy, col)

    def save_png(self, path: str) -> None:
        os.makedirs(os.path.dirname(path), exist_ok=True)
        raw = bytearray()
        stride = self.w * 4
        for y in range(self.h):
            raw.append(0)
            raw.extend(self.data[y * stride : (y + 1) * stride])

        def chunk(tag: bytes, payload: bytes) -> bytes:
            crc = zlib.crc32(tag + payload) & 0xFFFFFFFF
            return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", crc)

        ihdr = struct.pack(">IIBBBBB", self.w, self.h, 8, 6, 0, 0, 0)
        idat = zlib.compress(bytes(raw), 9)
        png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
        with open(path, "wb") as f:
            f.write(png)


def shade(col: tuple[int, int, int, int], f: float) -> tuple[int, int, int, int]:
    return (
        max(0, min(255, int(col[0] * f))),
        max(0, min(255, int(col[1] * f))),
        max(0, min(255, int(col[2] * f))),
        col[3],
    )


# Warm Stardew / Mediterranean Village Palette
OUT = (30, 20, 16, 255)
SH = (18, 11, 8, 92)
SH_DEEP = (16, 10, 8, 140)
EAVE_SH = (22, 13, 10, 128)

# Meadow Grass (5 tones)
G0 = (36, 76, 36, 255)
G1 = (56, 110, 48, 255)
G2 = (90, 146, 62, 255)
G3 = (124, 178, 78, 255)
G4 = (170, 212, 110, 255)

# Pine / Emerald Roof Greens
P0 = (24, 58, 46, 255)
P1 = (38, 88, 66, 255)
P2 = (58, 124, 88, 255)
P3 = (96, 166, 116, 255)
EM0 = (18, 58, 50, 255)
EM1 = (30, 90, 74, 255)
EM2 = (46, 130, 102, 255)
EM3 = (76, 166, 130, 255)
EM4 = (124, 204, 164, 255)

# Dark Charcoal / Slate Shingles (Stardew dark cabins)
DK0 = (26, 28, 36, 255)
DK1 = (42, 46, 58, 255)
DK2 = (64, 70, 84, 255)
DK3 = (92, 100, 118, 255)
DK4 = (130, 140, 158, 255)

# Aged Dark Walnut Timber
DW0 = (42, 26, 18, 255)
DW1 = (68, 42, 28, 255)
DW2 = (96, 62, 40, 255)
DW3 = (128, 86, 54, 255)
DW4 = (162, 114, 72, 255)

# Golden-Ochre Cobblestone
CB0 = (122, 88, 48, 255)
CB1 = (166, 124, 66, 255)
CB2 = (202, 160, 88, 255)
CB3 = (228, 190, 116, 255)
CB4 = (246, 216, 148, 255)

# Warm Terracotta Brick Paving & Walls
BR0 = (112, 54, 40, 255)
BR1 = (152, 76, 54, 255)
BR2 = (186, 100, 68, 255)
BR3 = (216, 132, 92, 255)

# Grey-Blue Stone & Slate
ST0 = (64, 70, 84, 255)
ST1 = (98, 106, 122, 255)
ST2 = (142, 150, 166, 255)
ST3 = (188, 196, 210, 255)
SL0 = (44, 52, 68, 255)
SL1 = (68, 78, 98, 255)
SL2 = (96, 110, 134, 255)

# Dirt Road & Sand Bank
D0 = (126, 88, 52, 255)
D1 = (168, 126, 78, 255)
D2 = (200, 160, 106, 255)
D3 = (226, 192, 136, 255)

# Crystal Pond Water & Greenhouse Glass
WA0 = (32, 100, 148, 255)
WA1 = (56, 146, 196, 255)
WA2 = (108, 192, 228, 255)
WA3 = (200, 242, 255, 255)
GL0 = (70, 148, 174, 255)
GL1 = (118, 196, 218, 255)
GL2 = (178, 230, 242, 255)
GL3 = (228, 250, 255, 255)
GL_IN = (50, 98, 104, 255)
GL_PL0 = (38, 96, 62, 255)
GL_PL1 = (66, 138, 82, 255)
GL_PL2 = (114, 182, 106, 255)

# Warm Cottage Wood & Timber
W0 = (54, 30, 18, 255)
W1 = (94, 54, 30, 255)
W2 = (138, 84, 46, 255)
W3 = (182, 122, 68, 255)
W4 = (220, 164, 100, 255)
W5 = (244, 206, 144, 255)

# Red Shingle Roof & Awnings
R0 = (96, 24, 22, 255)
R1 = (146, 38, 32, 255)
R2 = (188, 56, 44, 255)
R3 = (224, 94, 72, 255)
R4 = (244, 146, 116, 255)

# Plaster, Cream & Accents
PL0 = (196, 182, 156, 255)
PL1 = (228, 218, 194, 255)
PL2 = (248, 242, 224, 255)
CR0 = (188, 174, 148, 255)
CR1 = (228, 218, 192, 255)
CR2 = (252, 248, 236, 255)
YEL = (250, 212, 78, 255)
ORG = (244, 134, 36, 255)
PNK = (240, 126, 154, 255)
BLU = (74, 144, 214, 255)
SKIN0 = (202, 144, 106, 255)
SKIN1 = (240, 192, 152, 255)
SKIN2 = (252, 218, 186, 255)


def draw_terrain(c: Canvas) -> None:
    # (0..3, 0): 4 lush warm sunlit Stardew spring meadow grass variants
    # Harmonized 1:1 with field_atlas.png so Field & Village feel like one unified world!
    MG1 = (68, 120, 48, 255)
    MG2 = (102, 156, 60, 255)
    MG3 = (128, 180, 74, 255)
    MG4 = (166, 208, 94, 255)
    dapple_sets = [
        [(2, 2), (3, 2), (2, 3), (11, 10), (12, 10), (11, 11)],
        [(7, 3), (8, 3), (8, 4), (1, 12), (2, 12)],
        [(10, 2), (11, 2), (4, 9), (5, 9), (5, 10)],
        [(3, 4), (4, 4), (12, 12), (13, 12), (12, 13)],
    ]
    tuft_sets = [
        [(5, 6), (12, 13)],
        [(3, 9), (11, 4)],
        [(8, 12), (2, 4)],
        [(9, 6), (4, 13)],
    ]
    for v in range(4):
        ox = v * 16
        c.rect(ox, 0, 16, 16, MG2)
        for dx, dy in dapple_sets[v]:
            c.px(ox + dx, dy, MG3)
        for tx, ty in tuft_sets[v]:
            c.px(ox + tx, ty, MG1)
            if tx + 1 < 16:
                c.px(ox + tx + 1, ty, MG1)
            if ty - 1 >= 0:
                c.px(ox + tx, ty - 1, MG3)
            if ty - 1 >= 0 and tx + 2 < 16:
                c.px(ox + tx + 2, ty - 1, MG1)
        if v == 1:
            c.px(ox + 10, 12, MG1)
            c.px(ox + 11, 12, MG1)
            c.px(ox + 10, 11, MG3)
            c.px(ox + 11, 11, (176, 198, 92, 255))
        elif v == 2:
            c.px(ox + 12, 6, MG1)
            c.px(ox + 11, 5, MG3)
            c.px(ox + 13, 5, MG3)
        elif v == 3:
            c.px(ox + 6, 10, MG1)
            c.px(ox + 7, 10, MG1)
            c.px(ox + 6, 9, MG4)
            c.px(ox + 7, 9, MG3)

    # (4..5, 0): Calm Stardew-style warm sandstone flagstone paving (soft low contrast so props & NPCs pop!)
    PV_M = (150, 126, 94, 255)   # gentle warm mortar (not dark brown!)
    PV_0 = (176, 152, 116, 255)  # subtle shaded stone
    PV_1 = (190, 166, 128, 255)  # mid warm flagstone
    PV_2 = (202, 178, 138, 255)  # sunlit flagstone
    PV_H = (214, 192, 152, 255)  # soft top bevel catch
    for v in range(2):
        ox = (4 + v) * 16
        c.rect(ox, 0, 16, 16, PV_M)
        stones = [
            (0, 0, 7, 7), (8, 0, 8, 7),
            (0, 8, 4, 7), (5, 8, 7, 7), (13, 8, 3, 7),
        ] if v == 0 else [
            (0, 0, 9, 7), (10, 0, 6, 7),
            (0, 8, 6, 7), (7, 8, 9, 7),
        ]
        for idx, (sx, sy, sw, sh) in enumerate(stones):
            base = PV_1 if (idx + v) % 3 == 0 else (PV_2 if (idx + v) % 3 == 1 else PV_0)
            c.rect(ox + sx, sy, sw, sh, base)
            c.rect(ox + sx, sy, sw, 1, PV_H if base == PV_2 else PV_2)
            c.rect(ox + sx, sy + sh - 1, sw, 1, PV_0 if base != PV_0 else PV_M)
            # Soft rounded corner nicks
            c.px(ox + sx, sy, PV_M)
            c.px(ox + sx + sw - 1, sy + sh - 1, PV_M)
        if v == 1:
            c.px(ox + 6, 7, G1)
            c.px(ox + 7, 7, G2)

    # (6, 0): Soft beveled village stone curb
    ox = 6 * 16
    c.rect(ox, 0, 16, 16, ST1)
    for row in range(2):
        ry = row * 8
        shift = 0 if row == 0 else 4
        for bi in range(-1, 3):
            bx = bi * 8 + shift
            for xx in range(max(0, bx + 1), min(16, bx + 8)):
                c.px(ox + xx, ry + 1, ST3)
                c.rect(ox + xx, ry + 2, 1, 4, ST2)
                c.px(ox + xx, ry + 6, ST1)

    # (7, 0): Warm Stardew country dirt path (soft dappled warm ochre & smooth pebbles)
    ox = 7 * 16
    c.rect(ox, 0, 16, 16, D1)
    c.rect(ox, 2, 16, 4, D2)
    c.rect(ox, 9, 16, 4, D2)
    c.rect(ox + 2, 3, 6, 1, D3)
    c.rect(ox + 9, 10, 5, 1, D3)
    for px0, py0 in [(3, 1), (11, 6), (5, 14), (13, 11), (1, 8)]:
        c.px(ox + px0, py0, D0)
        if px0 + 1 < 16:
            c.px(ox + px0 + 1, py0, D2)

    # (8, 0): Sparkling Stardew turquoise-cobalt pond water (calm layered ripples)
    ox = 8 * 16
    c.rect(ox, 0, 16, 16, WA1)
    c.rect(ox + 2, 3, 5, 1, WA2)
    c.px(ox + 4, 3, WA3)
    c.rect(ox + 3, 4, 3, 1, WA0)
    c.rect(ox + 9, 10, 5, 1, WA2)
    c.px(ox + 11, 10, WA3)
    c.rect(ox + 10, 11, 3, 1, WA0)
    c.rect(ox + 1, 13, 3, 1, WA2)

    # (9, 0): Pond water with lush layered lily pad & sunlit lotus blossom
    ox = 9 * 16
    c.rect(ox, 0, 16, 16, WA1)
    c.rect(ox + 1, 2, 3, 1, WA2)
    c.rect(ox + 12, 13, 3, 1, WA2)
    c.ellipse(ox + 8, 9.5, 4.5, 3.4, WA0)
    c.ellipse(ox + 8, 8.2, 4.3, 3.2, G0)
    c.ellipse(ox + 7.5, 7.6, 3.3, 2.3, G2)
    c.px(ox + 6, 6, G3)
    c.px(ox + 7, 6, G4)
    c.px(ox + 11, 8, WA1)
    c.px(ox + 12, 8, WA1)
    c.rect(ox + 7, 5, 3, 2, PNK)
    c.px(ox + 8, 4, (252, 186, 212, 255))
    c.px(ox + 8, 5, CR2)
    c.px(ox + 8, 6, YEL)

    # (10, 0): Wooden pier planks
    ox = 10 * 16
    c.rect(ox, 0, 16, 16, W0)
    for row in range(4):
        ry = row * 4
        c.rect(ox + 1, ry, 14, 3, W3 if row % 2 == 0 else W2)
        c.rect(ox + 1, ry, 14, 1, W4)
        c.px(ox + 2, ry + 1, W0)
        c.px(ox + 13, ry + 1, W0)

    # (11, 0): Warm 3/4 Top-Down Raised Timber Flowerbed
    ox = 11 * 16
    c.rect(ox, 13, 16, 3, SH)
    c.rect(ox, 1, 16, 14, OUT)
    c.rect(ox, 2, 16, 2, W3)
    c.rect(ox, 2, 16, 1, W4)
    c.rect(ox, 10, 16, 4, W2)
    c.rect(ox, 10, 16, 1, W4)
    c.rect(ox, 13, 16, 1, W1)
    for px0 in (3, 11):
        c.rect(ox + px0, 10, 1, 4, W0)
    c.rect(ox, 3, 16, 7, G0)
    c.rect(ox + 1, 2, 14, 7, G1)
    c.rect(ox + 1, 2, 14, 5, G2)
    for cx0 in (3, 8, 12):
        c.circle(ox + cx0, 5, 3, G2)
        c.circle(ox + cx0, 4, 2, G3)
    for fx, fy, fc in [(2, 3, R3), (6, 6, YEL), (10, 3, PNK), (13, 6, CR2), (4, 7, YEL)]:
        c.rect(ox + fx, fy, 2, 2, fc)
        c.px(ox + fx, fy, CR2 if fc != CR2 else YEL)

    # (12, 0): Weathered Stone Retaining Wall with subtle mossy grass lip (16x16)
    ox = 12 * 16
    c.rect(ox, 0, 16, 16, ST0)
    c.rect(ox, 0, 16, 4, ST2)
    c.rect(ox, 0, 16, 1, ST3)
    c.rect(ox, 3, 16, 1, ST3)
    # Subtle grass & moss tufts hanging over top edge
    for mx in (2, 3, 11, 12):
        c.px(ox + mx, 0, G1)
        c.px(ox + mx, 1, G2)
    c.rect(ox, 4, 16, 1, OUT)
    for row in range(2):
        ry = 5 + row * 5
        shift = 0 if row == 0 else 4
        for bi in range(-1, 3):
            bx = bi * 8 + shift
            for xx in range(max(0, bx + 1), min(16, bx + 8)):
                c.px(ox + xx, ry, ST2)
                c.rect(ox + xx, ry + 1, 1, 2, ST1)
                c.px(ox + xx, ry + 3, ST0)
    c.rect(ox, 15, 16, 1, OUT)

    # (13, 0): Stone Terrace Steps (16x16, 4 descending steps)
    ox = 13 * 16
    c.rect(ox, 0, 16, 16, ST0)
    for s in range(4):
        sy = s * 4
        c.rect(ox + 1, sy, 14, 1, ST3)
        c.rect(ox + 1, sy + 1, 14, 2, ST2)
        c.rect(ox + 1, sy + 3, 14, 1, ST0)
    c.rect(ox, 0, 1, 16, ST1)
    c.rect(ox + 15, 0, 1, 16, ST1)

    # (14, 0): Soft Warm Terracotta Brick Shop Apron Paving (16x16 — calmer mortar)
    ox = 14 * 16
    c.rect(ox, 0, 16, 16, BR1)
    for row in range(4):
        ry = row * 4
        shift = 0 if row % 2 == 0 else 4
        for bi in range(-1, 3):
            bx = bi * 8 + shift
            for xx in range(max(0, bx + 1), min(16, bx + 8)):
                c.px(ox + xx, ry, BR3)
                c.rect(ox + xx, ry + 1, 1, 2, BR2 if (bi + row) % 2 == 0 else shade(BR2, 0.90))

    # (15, 0): Tasteful Inlaid Plaza Stone Medallion (replaces harsh prison-bar grates!)
    ox = 15 * 16
    c.rect(ox, 0, 16, 16, PV_1)
    c.box(ox + 1, 1, 14, 14, PV_M)
    c.rect(ox + 2, 2, 12, 12, PV_2)
    c.box(ox + 3, 3, 10, 10, PV_0)
    c.rect(ox + 4, 4, 8, 8, ST2)
    c.rect(ox + 5, 5, 6, 6, PV_H)
    c.rect(ox + 7, 6, 2, 4, PV_0)
    c.rect(ox + 6, 7, 4, 2, PV_0)
    c.rect(ox + 7, 7, 2, 2, ST2)


def draw_props(c: Canvas) -> None:
    y1 = 16
    OW = (54, 30, 18, 255)   # Warm umber wood outline (Stardew soft outline!)
    OG = (22, 52, 24, 255)   # Deep botanical forest outline
    OS = (42, 48, 60, 255)   # Cool slate stone/iron outline
    OB = (78, 30, 24, 255)   # Deep terracotta/brick outline

    # (0, 1): Stardew 3/4 Top-Down Wooden Fence (warm wood outline, rounded post caps)
    c.rect(0, y1 + 12, 16, 3, SH)
    c.rect(0, y1 + 5, 16, 4, OW)
    c.rect(0, y1 + 6, 16, 2, W2)
    c.rect(0, y1 + 6, 16, 1, W4)
    c.rect(0, y1 + 10, 16, 3, OW)
    c.rect(0, y1 + 11, 16, 1, W2)
    for px0 in [1, 11]:
        c.rect(px0, y1 + 1, 4, 14, OW)
        c.rect(px0 + 1, y1 + 2, 2, 2, W4)
        c.rect(px0 + 1, y1 + 4, 2, 10, W2)
        c.px(px0 + 1, y1 + 2, W5)
        c.rect(px0 + 2, y1 + 4, 1, 10, W1)

    # (1, 1): Stardew 3/4 Top-Down Terracotta Potted Bush (soft colored outlines!)
    ox = 16
    c.ellipse(ox + 8, y1 + 13, 5.5, 2.2, SH)
    c.rect(ox + 4, y1 + 8, 8, 6, OB)
    c.rect(ox + 5, y1 + 9, 6, 4, BR2)
    c.rect(ox + 5, y1 + 9, 2, 4, BR3)
    c.rect(ox + 4, y1 + 8, 8, 2, BR3)
    c.circle(ox + 8, y1 + 6, 5, OG)
    c.circle(ox + 8, y1 + 6, 4, G0)
    c.circle(ox + 7, y1 + 5, 3, G2)
    c.circle(ox + 9, y1 + 6, 2, G1)
    c.px(ox + 6, y1 + 4, G4)
    c.px(ox + 7, y1 + 3, G3)
    c.px(ox + 10, y1 + 5, YEL)
    c.px(ox + 6, y1 + 6, PNK)

    # (2, 1..2): 3/4 Top-Down Wrought-Iron & Brass Street Lantern Post (16x32)
    ox = 32
    c.ellipse(ox + 8, y1 + 28, 4.5, 2.0, SH)
    c.rect(ox + 5, y1 + 24, 6, 5, OS)
    c.rect(ox + 6, y1 + 25, 4, 3, SL1)
    c.rect(ox + 6, y1 + 25, 4, 1, ST2)
    c.rect(ox + 6, y1 + 11, 4, 14, OS)
    c.rect(ox + 7, y1 + 12, 2, 12, SL2)
    c.rect(ox + 8, y1 + 12, 1, 12, SL1)
    # Lantern glass housing with warm amber core
    c.rect(ox + 4, y1 + 5, 8, 8, OS)
    c.rect(ox + 5, y1 + 6, 6, 6, YEL)
    c.rect(ox + 6, y1 + 7, 4, 4, CR2)
    c.px(ox + 5, y1 + 11, ORG)
    c.px(ox + 10, y1 + 11, ORG)
    # 3/4 pyramidal wrought-iron lantern hood
    c.rect(ox + 3, y1 + 3, 10, 3, OS)
    c.rect(ox + 4, y1 + 2, 8, 2, OS)
    c.rect(ox + 6, y1 + 1, 4, 2, OS)
    c.rect(ox + 4, y1 + 4, 8, 1, SL1)
    c.rect(ox + 5, y1 + 3, 6, 1, ST2)
    c.rect(ox + 7, y1 + 2, 2, 1, ST3)

    # (3..4, 1..2): Stardew 3/4 Top-Down Central Stone Well (32x32 — true receding gable roof + stone rim!)
    ox = 48
    c.ellipse(ox + 16, y1 + 27, 13.0, 4.2, SH)
    # Round 3/4 stone masonry well basin
    c.ellipse(ox + 16, y1 + 19, 11.0, 4.2, OS)
    c.rect(ox + 5, y1 + 19, 22, 9, OS)
    c.rect(ox + 6, y1 + 20, 20, 7, ST1)
    for row in range(2):
        ry = y1 + 21 + row * 3
        for bx in range(6, 24, 5):
            c.rect(ox + bx + (row * 2), ry, 4, 2, ST2)
            c.rect(ox + bx + (row * 2), ry, 4, 1, ST3)
    c.ellipse(ox + 16, y1 + 19, 10.0, 3.3, ST2)
    c.ellipse(ox + 16, y1 + 18, 9.5, 2.5, ST3)
    c.ellipse(ox + 16, y1 + 19, 7.2, 2.0, WA0)
    c.ellipse(ox + 16, y1 + 19, 5.0, 1.3, WA1)
    c.rect(ox + 12, y1 + 19, 4, 1, WA2)
    c.px(ox + 13, y1 + 19, WA3)
    # Warm timber posts, crossbar, crank & hanging wooden bucket
    c.rect(ox + 6, y1 + 10, 3, 11, OW)
    c.rect(ox + 7, y1 + 11, 1, 9, W3)
    c.rect(ox + 23, y1 + 10, 3, 11, OW)
    c.rect(ox + 24, y1 + 11, 1, 9, W3)
    c.rect(ox + 8, y1 + 13, 16, 2, W2)
    c.rect(ox + 26, y1 + 12, 3, 4, OS)
    c.px(ox + 27, y1 + 13, ST2)
    c.rect(ox + 15, y1 + 14, 2, 3, CR0)
    c.rect(ox + 13, y1 + 16, 6, 4, OW)
    c.rect(ox + 14, y1 + 17, 4, 2, W3)
    # True 3/4 Top-Down Receding Pitched Shingle Well Roof (matching the Stardew village houses!)
    for dx in range(-13, 14):
        x = ox + 16 + dx
        adx = abs(dx)
        drop = (adx * 5) // 13
        y_top = y1 + 1 + drop
        y_bot = y1 + 8 + drop
        c.px(x, y_top - 1, OB)
        c.px(x, y_bot + 1, OB)
        for yy in range(y_top, y_bot + 1):
            u = yy - y_top
            col = R3 if (dx < 0 and (adx % 3 == 0 or u == 0)) else (R2 if dx <= 0 else R1)
            if (u + (adx // 3)) % 3 == 2:
                col = R0 if dx > 0 else R1
            c.px(x, yy, col)
    # Central receding ridge beam + front timber bargeboard!
    for yy in range(y1 + 1, y1 + 9):
        c.px(ox + 15, yy, R4)
        c.px(ox + 16, yy, R3)
    for dx in range(-13, 14):
        x = ox + 16 + dx
        by = y1 + 8 + (abs(dx) * 5) // 13
        c.px(x, by, W4 if dx <= 0 else W2)
        c.px(x, by + 1, OW)

    # (5..6, 1..2): 3/4 Top-Down Community Bulletin Board (32x32 — soft warm timber & receding canopy!)
    ox = 80
    c.rect(ox + 4, y1 + 26, 24, 4, SH)
    c.rect(ox + 5, y1 + 21, 4, 8, OW)
    c.rect(ox + 6, y1 + 21, 2, 7, W2)
    c.rect(ox + 6, y1 + 21, 1, 7, W3)
    c.rect(ox + 23, y1 + 21, 4, 8, OW)
    c.rect(ox + 24, y1 + 21, 2, 7, W2)
    c.rect(ox + 24, y1 + 21, 1, 7, W3)
    c.rect(ox + 2, y1 + 7, 28, 16, OW)
    c.rect(ox + 3, y1 + 8, 26, 14, W2)
    c.box(ox + 4, y1 + 9, 24, 12, W1)
    c.rect(ox + 5, y1 + 10, 22, 10, W4)
    c.rect(ox + 5, y1 + 10, 22, 2, EAVE_SH)
    for px0, py0, pw, ph, pin_c in [(6, 11, 6, 7, R2), (14, 12, 5, 6, BLU), (21, 11, 5, 7, G2)]:
        c.rect(ox + px0 + 1, y1 + py0 + 1, pw, ph, (42, 24, 14, 65))
        c.rect(ox + px0, y1 + py0, pw, ph, CR2)
        c.rect(ox + px0 + 1, y1 + py0 + 3, pw - 2, 1, CR0)
        c.rect(ox + px0 + 1, y1 + py0 + 5, pw - 2, 1, CR0)
        c.px(ox + px0 + pw // 2, y1 + py0, pin_c)
    for ry in range(7):
        inset = max(0, 2 - ry // 2)
        x0 = ox + 1 + inset
        rw = 30 - inset * 2
        c.rect(x0 - 1, y1 + 1 + ry, rw + 2, 1, OW)
        c.rect(x0, y1 + 1 + ry, rw, 1, W3 if ry < 3 else W2)
        if ry == 0:
            c.rect(x0, y1 + 1 + ry, rw, 1, W5)
        elif ry in (2, 5):
            c.rect(x0, y1 + 1 + ry, rw, 1, W1)
        elif ry in (1, 4):
            for sx in range(x0 + 2, x0 + rw - 2, 5):
                c.rect(sx, y1 + 1 + ry, 3, 1, W4)
    c.rect(ox + 1, y1 + 7, 30, 2, OW)

    # (7, 1): 3/4 Top-Down Crate & Iron-Hooped Barrel Cluster (16x16 — warm wood outlines!)
    ox = 112
    c.rect(ox + 1, y1 + 12, 14, 3, SH)
    c.rect(ox + 1, y1 + 3, 8, 11, OW)
    c.rect(ox + 2, y1 + 4, 6, 3, W4)
    c.rect(ox + 2, y1 + 4, 6, 1, W5)
    c.rect(ox + 2, y1 + 7, 6, 6, W2)
    c.box(ox + 2, y1 + 7, 6, 6, W1)
    c.px(ox + 4, y1 + 8, W3)
    c.px(ox + 5, y1 + 10, W3)
    c.rect(ox + 8, y1 + 4, 7, 10, OW)
    c.rect(ox + 9, y1 + 5, 5, 2, W4)
    c.rect(ox + 10, y1 + 5, 3, 1, W5)
    c.rect(ox + 9, y1 + 7, 5, 6, W2)
    c.rect(ox + 10, y1 + 7, 2, 6, W3)
    c.rect(ox + 9, y1 + 8, 5, 1, ST0)
    c.rect(ox + 10, y1 + 8, 2, 1, ST2)
    c.rect(ox + 9, y1 + 11, 5, 1, ST0)
    c.rect(ox + 10, y1 + 11, 2, 1, ST2)

    # (8..9, 1..2): Compact 3/4 Oak Tree (32x32, soft botanical outline)
    ox = 128
    c.ellipse(ox + 16, y1 + 27, 13.5, 4.6, (18, 12, 8, 58))
    c.ellipse(ox + 16, y1 + 27, 9.5, 3.2, (18, 12, 8, 72))
    c.rect(ox + 12, y1 + 18, 8, 11, OW)
    c.rect(ox + 10, y1 + 25, 12, 4, OW)
    c.rect(ox + 13, y1 + 19, 6, 9, W1)
    c.rect(ox + 14, y1 + 19, 2, 9, W3)
    c.rect(ox + 11, y1 + 26, 3, 2, W2)
    c.rect(ox + 18, y1 + 26, 3, 2, W1)
    crown_lobes = [(16, 11, 10), (9, 13, 7), (23, 13, 7), (12, 7, 6), (20, 8, 6), (16, 15, 8)]
    for lx, ly, lr in crown_lobes:
        c.circle(ox + lx, y1 + ly, lr + 1, OG)
    for lx, ly, lr in crown_lobes:
        c.circle(ox + lx, y1 + ly, lr, G0)
    for lx, ly, lr in [(10, 12, 6), (22, 13, 6), (16, 13, 7), (13, 9, 6), (20, 9, 5)]:
        c.circle(ox + lx, y1 + ly, lr, G1)
    for lx, ly, lr in [(15, 8, 6), (10, 10, 4), (21, 10, 4), (16, 12, 4), (12, 6, 4), (19, 6, 4)]:
        c.circle(ox + lx, y1 + ly, lr, G2)
    for lx, ly, lr in [(13, 6, 3), (19, 7, 3), (10, 9, 2), (16, 10, 2)]:
        c.circle(ox + lx, y1 + ly, lr, G3)
    for hx, hy in [(11, 4), (12, 4), (14, 5), (18, 5), (19, 6), (9, 8), (15, 9), (21, 9)]:
        c.rect(ox + hx, y1 + hy, 2, 1, G4)

    # (10..11, 1..2): Compact 3/4 Pine Tree (32x32, deep evergreen outline)
    ox = 160
    OP = (18, 42, 34, 255)
    c.ellipse(ox + 16, y1 + 27, 12.0, 4.2, (18, 12, 8, 58))
    c.ellipse(ox + 16, y1 + 27, 8.0, 2.8, (18, 12, 8, 72))
    c.rect(ox + 13, y1 + 22, 6, 7, OW)
    c.rect(ox + 14, y1 + 23, 4, 5, W1)
    c.rect(ox + 15, y1 + 23, 2, 5, W2)
    tiers = [(16, 22, 12, 7), (16, 16, 10, 7), (16, 10, 7, 6), (16, 5, 4, 5)]
    for cx, by, hw, th in tiers:
        for dy in range(th):
            w_row = max(1, hw - (dy * hw) // max(1, th - 1))
            for dx in range(-w_row - 1, w_row + 2):
                curve = 1 if (abs(dx) <= w_row // 2 and dy < 2) else 0
                yy = y1 + by - dy + curve
                if abs(dx) == w_row + 1 or dy == 0:
                    c.px(ox + cx + dx, yy, OP)
                else:
                    col = P0 if dy < 2 else (P1 if dy < th - 2 else P2)
                    if dx < 0 and dy >= th - 3 and abs(dx) < w_row:
                        col = P3 if dy == th - 1 else P2
                    elif dx > w_row // 2 and dy < th - 2:
                        col = P0
                    c.px(ox + cx + dx, yy, col)
    c.px(ox + 16, y1 + 1, P3)

    # (12..13, 1): Stardew 3/4 Top-Down Park Bench (32x16 — warm oak planks + cast-iron armrests!)
    ox = 12 * 16
    c.rect(ox + 2, y1 + 12, 28, 3, SH)
    for lx in (3, 26):
        c.rect(ox + lx, y1 + 3, 3, 12, OS)
        c.rect(ox + lx + 1, y1 + 4, 1, 10, SL2)
    c.rect(ox + 3, y1 + 2, 26, 5, OW)
    c.rect(ox + 4, y1 + 3, 24, 1, W5)
    c.rect(ox + 4, y1 + 4, 24, 2, W3)
    c.rect(ox + 4, y1 + 6, 24, 1, W1)
    c.rect(ox + 2, y1 + 7, 28, 5, OW)
    c.rect(ox + 3, y1 + 8, 26, 2, W4)
    c.rect(ox + 3, y1 + 10, 26, 1, W2)
    for sx in (10, 16, 22):
        c.px(ox + sx, y1 + 8, W2)
        c.px(ox + sx, y1 + 9, W2)


# ---------------------------------------------------------------------------
# Architectural Material & 3/4 Top-Down Stardew Building Helpers (80x96)
# ---------------------------------------------------------------------------

def draw_stone_wall(c: Canvas, x0: int, y0: int, w: int, h: int, seed: int = 0) -> None:
    c.rect(x0, y0, w, h, ST0)
    row_h = 4
    for r in range((h + row_h - 1) // row_h):
        ry = y0 + r * row_h
        bh = min(row_h - 1, y0 + h - ry)
        if bh <= 0:
            break
        xx = x0 + ((r * 3 + seed) % 5) - 2
        idx = 0
        while xx < x0 + w:
            bw = 5 + ((idx * 7 + r * 11 + seed) % 4)
            sx = max(x0, xx)
            ex = min(x0 + w, xx + bw - 1)
            if ex > sx:
                tone = (idx * 5 + r * 3 + seed) % 4
                col = ST2 if tone in (0, 2) else (ST1 if tone == 1 else shade(ST2, 0.92))
                c.rect(sx, ry, ex - sx, bh, col)
                c.rect(sx, ry, ex - sx, 1, ST3 if tone == 0 else ST2)
                if bh >= 3:
                    c.rect(sx, ry + bh - 1, ex - sx, 1, ST1)
            xx += bw
            idx += 1


def draw_brick_wall(c: Canvas, x0: int, y0: int, w: int, h: int) -> None:
    c.rect(x0, y0, w, h, BR0)
    for r in range((h + 3) // 4):
        ry = y0 + r * 4
        bh = min(3, y0 + h - ry)
        if bh <= 0:
            break
        shift = 0 if r % 2 == 0 else 4
        for bx in range(x0 - 4 + shift, x0 + w, 7):
            sx = max(x0, bx)
            ex = min(x0 + w, bx + 6)
            if ex > sx:
                t = (bx * 3 + r * 7) % 5
                base = BR2 if t in (0, 2, 4) else (BR1 if t == 1 else BR3)
                c.rect(sx, ry, ex - sx, bh, base)
                c.rect(sx, ry, ex - sx, 1, BR3 if base != BR1 else BR2)


def draw_plank_wall(c: Canvas, x0: int, y0: int, w: int, h: int, c0, c1, c2, c3, step: int = 4) -> None:
    c.rect(x0, y0, w, h, c1)
    for ry in range(y0, y0 + h, step):
        ph = min(step, y0 + h - ry)
        c.rect(x0, ry, w, 1, c3)
        if ph >= 2:
            c.rect(x0, ry + 1, w, max(1, ph - 2), c2)
        if ph >= step:
            c.rect(x0, ry + step - 1, w, 1, c0)
        joint_x = x0 + 6 + (((ry - y0) * 11) % max(8, w - 12))
        if x0 + 2 < joint_x < x0 + w - 2:
            c.rect(joint_x, ry, 1, ph, c0)


def draw_barrel(c: Canvas, x: int, y: int, h: int = 12) -> None:
    w = 9
    c.rect(x + 1, y + h - 2, w - 2, 3, SH)
    c.rect(x + 1, y, w - 2, h, OUT)
    c.rect(x, y + 2, w, h - 4, OUT)
    c.rect(x + 2, y + 1, w - 4, h - 2, W1)
    c.rect(x + 1, y + 2, w - 2, h - 4, W2)
    c.rect(x + 2, y + 2, 3, h - 4, W3)
    c.rect(x + 3, y + 2, 1, h - 4, W4)
    c.rect(x + 2, y + 1, w - 4, 2, W4)
    c.rect(x + 3, y + 1, w - 6, 1, W5)
    c.rect(x + 1, y + 3, w - 2, 1, ST0)
    c.rect(x + 2, y + 3, 3, 1, ST2)
    c.rect(x + 1, y + h - 4, w - 2, 1, ST0)
    c.rect(x + 2, y + h - 4, 3, 1, ST2)


def draw_window(c: Canvas, x: int, y: int, w: int, h: int, frame_c, trim_c, warm: bool = True, shutters=None, flower_box: bool = False) -> None:
    if shutters is not None:
        s0, s1, s2 = shutters
        for sx in [x - 4, x + w]:
            c.rect(sx, y, 4, h, OUT)
            c.rect(sx + 1, y + 1, 2, h - 2, s1)
            for ly in range(y + 2, y + h - 1, 2):
                c.rect(sx + 1, ly, 2, 1, s0)
            c.px(sx + 1, y + 1, s2)
    c.rect(x, y, w, h, OUT)
    c.rect(x + 1, y + 1, w - 2, h - 2, frame_c)
    c.rect(x + 2, y + 2, w - 4, h - 4, YEL if warm else GL1)
    if warm:
        c.rect(x + 2, y + 2, w - 4, 2, ORG)
        c.rect(x + 3, y + 3, max(1, w - 6), max(1, h - 6), CR2)
        c.rect(x + 2, y + 2, w - 4, 1, shade(ORG, 0.72))
    else:
        c.rect(x + 2, y + 2, w - 4, 2, GL0)
        if w >= 6 and h >= 6:
            c.px(x + 3, y + 3, GL3)
            c.px(x + 4, y + 4, GL2)
    c.rect(x + w // 2, y + 1, 1, h - 2, frame_c)
    c.rect(x + 1, y + h // 2, w - 2, 1, frame_c)
    c.rect(x - 1, y + h - 1, w + 2, 2, OUT)
    c.rect(x, y + h - 1, w, 1, trim_c)
    c.rect(x - 1, y + h + 1, w + 2, 2, EAVE_SH)
    if flower_box:
        by = y + h
        c.rect(x - 1, by, w + 2, 5, OUT)
        c.rect(x, by + 1, w, 3, W2)
        c.rect(x, by + 1, w, 1, W3)
        c.rect(x, by - 1, w, 2, G1)
        c.rect(x + 1, by - 2, w - 2, 2, G2)
        for fi, fc in enumerate([R3, YEL, PNK, CR2]):
            fx = x + 1 + (fi * (w - 2)) // 4
            if fx < x + w - 1:
                c.px(fx, by - 2, fc)
                c.px(fx + 1, by - 1, G3)


def draw_arched_door(c: Canvas, x: int, y: int, w: int, h: int, d0, d1, d2, d3, glass: bool = False, step_col=ST2) -> None:
    c.rect(x - 1, y + h - 1, w + 2, 4, OUT)
    c.rect(x, y + h, w, 2, step_col)
    c.rect(x, y + h, w, 1, ST3 if step_col == ST2 else W4)
    c.rect(x - 1, y + h + 3, w + 2, 2, SH)
    c.rect(x, y, w, h, OUT)
    c.rect(x + 1, y + 1, w - 2, h - 2, d0)
    c.rect(x + 2, y + 2, w - 4, h - 3, d2)
    c.rect(x + 2, y + 2, w - 4, 2, d1)
    for px0 in range(x + 4, x + w - 2, 3):
        c.rect(px0, y + 2, 1, h - 3, d1)
    c.rect(x + 2, y + 4, 1, h - 6, d3)
    if glass and w >= 10:
        gw = w - 6
        c.rect(x + 3, y + 3, gw, 6, OUT)
        c.rect(x + 4, y + 4, gw - 2, 4, YEL)
        c.rect(x + 5, y + 5, max(1, gw - 4), 2, CR2)
    else:
        c.rect(x + 2, y + 5, 3, 1, ST0)
        c.rect(x + 2, y + h - 6, 3, 1, ST0)
    c.rect(x + w - 4, y + h // 2 + 1, 2, 2, YEL)
    c.px(x + w - 4, y + h // 2 + 1, CR2)


def draw_stone_chimney(c: Canvas, x: int, y: int, w: int, h: int, brick: bool = False) -> None:
    c.rect(x + w, y + 5, 3, max(0, h - 6), EAVE_SH)
    c.rect(x, y + 3, w, h - 3, OUT)
    if brick:
        draw_brick_wall(c, x + 1, y + 4, w - 2, h - 5)
    else:
        draw_stone_wall(c, x + 1, y + 4, w - 2, h - 5, seed=x)
    c.rect(x + w - 2, y + 4, 1, h - 5, (24, 16, 14, 90))
    c.rect(x - 1, y, w + 2, 5, OUT)
    c.rect(x, y + 1, w, 3, ST2 if not brick else BR2)
    c.rect(x, y + 1, w, 1, ST3 if not brick else BR3)
    c.rect(x + 2, y + 1, w - 4, 1, OUT)


def draw_stardew_34_gable_roof(
    c: Canvas,
    cx: int,
    rear_peak_y: int,
    depth_y: int,
    half_w: int,
    gable_h: int,
    c0, c1, c2, c3, c4,
    trim0, trim1, trim2,
    fill_gable_fn,
) -> None:
    """True 3/4 elevated top-down front-gable roof showing full receding roof length."""
    front_peak_y = rear_peak_y + depth_y
    slope = gable_h / max(1.0, float(half_w))

    for dx in range(-half_w, half_w + 1):
        x = cx + dx
        adx = abs(dx)
        drop = int(round(adx * slope))
        y_top = rear_peak_y + drop
        y_bot = front_peak_y + drop

        c.px(x, y_top - 1, OUT)
        c.px(x, y_bot + 1, OUT)
        if adx == half_w:
            for yy in range(y_top - 1, y_bot + 3):
                c.px(x + (-1 if dx < 0 else 1), yy, OUT)
                c.px(x, yy, OUT)

        course = adx // 4
        in_course = adx % 4
        for yy in range(y_top, y_bot + 1):
            u = yy - y_top
            tile_u = (u + (course % 2) * 2) % 5
            if in_course == 3:
                col = c0
            elif tile_u == 0:
                col = c0 if in_course >= 2 else c1
            elif in_course == 0:
                col = c3 if tile_u in (2, 3) else c2
            elif in_course == 1:
                col = c4 if (tile_u == 2 and dx < 0 and (course + u // 5) % 2 == 0) else (c3 if dx < 0 else c2)
            else:
                col = c2 if (course + u // 5) % 2 == 0 else c1

            if dx > 1:
                col = shade(col, 0.84)
            elif dx < -1:
                col = shade(col, 1.04)
            if u == 0:
                col = c3 if dx <= 0 else c2
            if adx >= half_w - 1:
                col = c0
            c.px(x, yy, col)

    # Central vertical Ridge Cap receding back to rear peak
    for yy in range(rear_peak_y, front_peak_y + 1):
        c.px(cx - 2, yy, c0)
        c.px(cx - 1, yy, c4 if (yy % 4 != 3) else c2)
        c.px(cx, yy, c3 if (yy % 4 != 3) else c1)
        c.px(cx + 1, yy, c1)
        c.px(cx + 2, yy, c0)
    c.rect(cx - 2, rear_peak_y - 1, 5, 2, OUT)
    c.rect(cx - 1, rear_peak_y, 3, 1, c4)

    # Recessed front triangular gable wall
    eave_y = front_peak_y + gable_h
    tri_top = front_peak_y + 4
    tri_h = max(1, eave_y - tri_top)
    inner_max_hw = max(2, half_w - 4)
    for dy in range(tri_h + 1):
        y = tri_top + dy
        in_hw = int(round((dy / float(tri_h)) * inner_max_hw))
        if in_hw > 0:
            fill_gable_fn(cx - in_hw, cx + in_hw, y)

    # Cast shadow from overhanging front bargeboards
    for dy in range(tri_h + 1):
        y = tri_top + dy
        in_hw = int(round((dy / float(tri_h)) * inner_max_hw))
        for k in range(3):
            if in_hw - k >= 0:
                c.px(cx - in_hw + k, y, EAVE_SH)
                c.px(cx + in_hw - k, y, EAVE_SH)

    # Front timber bargeboards
    for dx in range(-half_w, half_w + 1):
        x = cx + dx
        drop = int(round(abs(dx) * slope))
        by = front_peak_y + drop
        c.rect(x, by - 1, 1, 4, OUT)
        c.px(x, by, trim2 if dx <= 0 else trim1)
        c.px(x, by + 1, trim1 if dx <= 0 else trim0)
    c.rect(cx - 2, front_peak_y - 1, 5, 4, OUT)
    c.rect(cx - 1, front_peak_y, 3, 2, trim2)


def draw_receding_side_roof(c: Canvas, x0: int, w: int, y_back: int, y_front: int, c0, c1, c2, c3) -> None:
    h = y_front - y_back
    for dy in range(h + 1):
        y = y_back + dy
        rw = w - 2 + (dy * 3) // max(1, h)
        c.rect(x0, y, rw + 1, 1, OUT)
        course = dy // 4
        in_c = dy % 4
        for xx in range(x0, x0 + rw):
            sh = (xx + (course % 2) * 3) % 5
            if in_c == 3:
                col = c0
            elif in_c == 0:
                col = c3 if sh in (1, 2, 3) else c2
            elif sh == 0:
                col = c0 if in_c >= 2 else c1
            else:
                col = c2 if course % 2 == 0 else c1
            if xx >= x0 + rw - 2:
                col = c0
            c.px(xx, y, col)
    c.rect(x0, y_front, w + 2, 2, OUT)
    c.rect(x0, y_front, w + 1, 1, c0)
    c.rect(x0, y_back - 1, w - 1, 1, OUT)


def draw_player_stall_64(c: Canvas, ox: int, oy: int) -> None:
    """Wide 3/4 top-down 64x48 Player Market Stall with deep receding striped canopy & soft Stardew outlines."""
    OW = (54, 30, 18, 255)   # Warm umber wood outline
    OB = (82, 26, 24, 255)   # Deep crimson awning outline
    OS = (42, 48, 60, 255)   # Slate chalkboard/lantern outline
    c.rect(ox + 2, oy + 41, 60, 5, (18, 10, 8, 88))
    c.rect(ox + 4, oy + 42, 56, 3, (18, 10, 8, 98))
    # Deep recessed interior shadow under canopy
    c.rect(ox + 7, oy + 19, 50, 9, (36, 20, 16, 158))
    c.rect(ox + 8, oy + 21, 48, 3, W0)
    c.rect(ox + 8, oy + 22, 48, 1, W1)
    # Sturdy timber side posts
    for px0 in [5, 55]:
        c.rect(ox + px0, oy + 17, 4, 26, OW)
        c.rect(ox + px0 + 1, oy + 18, 2, 24, W1)
        c.rect(ox + px0 + 1, oy + 21, 1, 21, W3)
        c.rect(ox + px0 + 1, oy + 18, 2, 3, W0)
    # Hanging warm market lantern on right post
    c.rect(ox + 51, oy + 19, 4, 6, OS)
    c.rect(ox + 52, oy + 20, 2, 4, YEL)
    c.px(ox + 52, oy + 21, CR2)
    # Little price chalkboard on left side
    c.rect(ox + 9, oy + 19, 7, 7, OW)
    c.rect(ox + 10, oy + 20, 5, 5, SL0)
    c.rect(ox + 11, oy + 21, 3, 1, CR2)
    c.rect(ox + 11, oy + 23, 2, 1, YEL)
    # Deep 3/4 Top-Down Overhanging Counter (y=26..43, showing deep 6px tabletop!)
    c.rect(ox + 4, oy + 26, 56, 17, OW)
    c.rect(ox + 5, oy + 27, 54, 6, W4)
    c.rect(ox + 5, oy + 27, 54, 1, W3)
    c.rect(ox + 5, oy + 32, 54, 1, W5)
    for px_t in range(11, 56, 8):
        c.rect(ox + px_t, oy + 28, 1, 4, W3)
    c.rect(ox + 5, oy + 33, 54, 1, OW)
    c.rect(ox + 6, oy + 34, 52, 2, W0)
    c.rect(ox + 6, oy + 36, 52, 5, W2)
    for lx in range(10, 56, 6):
        c.rect(ox + lx, oy + 36, 1, 5, W0)
        c.rect(ox + lx + 1, oy + 36, 1, 5, W3)
    c.rect(ox + 5, oy + 41, 54, 2, W0)
    c.rect(ox + 6, oy + 41, 52, 1, W1)
    for cx0 in [5, 56]:
        c.rect(ox + cx0, oy + 34, 3, 8, W1)
        c.rect(ox + cx0 + 1, oy + 34, 1, 8, W3)
    # Deeper 3/4 Top-Down Receding Striped Canopy (y=1..19, with top timber ridge beam!)
    c.rect(ox + 5, oy + 1, 54, 3, OW)
    c.rect(ox + 6, oy + 2, 52, 1, W4)  # top ridge bar
    for row in range(15):
        ry = oy + 3 + row
        inset = max(0, 4 - row // 3)
        xs = ox + 2 + inset
        xe = ox + 62 - inset
        c.px(xs - 1, ry, OB)
        c.px(xe, ry, OB)
        light = 1.14 if row < 4 else (1.02 if row < 10 else (0.86 if row < 13 else 0.72))
        for xx in range(xs, xe):
            si = (xx - (ox + 3)) // 6
            base_col = R2 if si % 2 == 0 else CR2
            c.px(xx, ry, shade(base_col, light))
    c.rect(ox + 2, oy + 15, 60, 1, (54, 22, 18, 115))
    for si in range(10):
        sx = ox + 2 + si * 6
        col = shade(R2 if si % 2 == 0 else CR2, 0.76)
        c.rect(sx, oy + 18, 6, 2, OB)
        c.rect(sx + 1, oy + 17, 4, 2, col)


def draw_stardew_cottage_cabin(c: Canvas, ox: int, oy: int) -> None:
    """80x96 3/4 Top-Down Residential Dark Cabin (North-West Terrace)."""
    c.ellipse(ox + 40, oy + 90, 34.0, 5.0, SH)
    c.rect(ox + 9, oy + 86, 62, 6, SH)

    c.rect(ox + 11, oy + 46, 58, 39, OUT)
    draw_plank_wall(c, ox + 12, oy + 47, 56, 37, DW0, DW1, DW2, DW3, step=4)
    for px0 in [12, 64]:
        c.rect(ox + px0, oy + 47, 4, 37, DW0)
        c.rect(ox + px0 + 1, oy + 47, 2, 37, DW2)
        c.rect(ox + px0 + 1, oy + 47, 1, 37, DW3)
    draw_stone_wall(c, ox + 12, oy + 78, 56, 6, seed=1)

    draw_window(c, ox + 19, oy + 58, 10, 10, DW0, DW3, warm=True, shutters=(DW0, DW1, DW2), flower_box=True)
    draw_window(c, ox + 51, oy + 58, 10, 10, DW0, DW3, warm=True, shutters=(DW0, DW1, DW2), flower_box=True)
    draw_arched_door(c, ox + 34, oy + 59, 12, 22, W0, W1, W2, W3, glass=True, step_col=W3)

    # Raised Wooden Porch
    c.rect(ox + 10, oy + 80, 60, 10, OUT)
    c.rect(ox + 11, oy + 81, 58, 5, W3)
    c.rect(ox + 11, oy + 81, 58, 1, W4)
    for px0 in range(15, 67, 4):
        c.rect(ox + px0, oy + 81, 1, 5, W2)
    c.rect(ox + 11, oy + 86, 58, 3, W1)
    c.rect(ox + 11, oy + 86, 58, 1, W0)
    c.rect(ox + 31, oy + 83, 18, 9, OUT)
    c.rect(ox + 32, oy + 84, 16, 2, W4)
    c.rect(ox + 32, oy + 86, 16, 1, W1)
    c.rect(ox + 32, oy + 87, 16, 2, W3)
    c.rect(ox + 32, oy + 89, 16, 2, W1)
    for rx0, rw in [(12, 18), (50, 18)]:
        c.rect(ox + rx0, oy + 75, rw, 3, OUT)
        c.rect(ox + rx0 + 1, oy + 76, rw - 2, 1, W3)
        for bx in range(rx0 + 3, rx0 + rw - 2, 4):
            c.rect(ox + bx, oy + 78, 2, 4, W1)
    for post_x in [11, 29, 49, 66]:
        c.rect(ox + post_x, oy + 73, 3, 14, OUT)
        c.rect(ox + post_x + 1, oy + 74, 1, 12, W3)
        c.px(ox + post_x + 1, oy + 74, W4)

    c.rect(ox + 12, oy + 49, 56, 5, EAVE_SH)

    def fill_cabin_gable(x0: int, x1: int, y: int) -> None:
        ry = y - (oy + 30)
        col = DW2 if (ry % 4) in (1, 2) else (DW3 if ry % 4 == 0 else DW1)
        c.rect(x0, y, x1 - x0 + 1, 1, col)

    draw_stardew_34_gable_roof(
        c, ox + 40, oy + 4, 23, 32, 22,
        DK0, DK1, DK2, DK3, DK4,
        DW0, DW2, DW4,
        fill_cabin_gable,
    )
    c.rect(ox + 12, oy + 47, 56, 4, OUT)
    c.rect(ox + 13, oy + 48, 54, 2, DW2)
    c.rect(ox + 13, oy + 48, 54, 1, DW3)
    draw_window(c, ox + 35, oy + 35, 10, 9, DW0, DW3, warm=True)
    draw_stone_chimney(c, ox + 55, oy + 7, 10, 22, brick=False)

    c.rect(ox + 14, oy + 76, 6, 7, OUT)
    c.rect(ox + 15, oy + 77, 4, 5, BR2)
    c.rect(ox + 14, oy + 73, 6, 4, G1)
    c.rect(ox + 15, oy + 72, 4, 3, G2)
    c.px(ox + 16, oy + 72, YEL)


def draw_stardew_cottage_timber(c: Canvas, ox: int, oy: int) -> None:
    """80x96 3/4 Top-Down Residential Half-Timbered Farmhouse + Barrel Annex (North-East Terrace)."""
    c.ellipse(ox + 40, oy + 90, 35.0, 5.0, SH)
    c.rect(ox + 6, oy + 86, 68, 6, SH)

    # Right receding lean-to barrel annex
    c.rect(ox + 51, oy + 62, 24, 26, OUT)
    draw_plank_wall(c, ox + 52, oy + 63, 22, 24, DW0, DW0, DW1, DW2, step=4)
    c.rect(ox + 52, oy + 63, 22, 6, SH_DEEP)
    c.rect(ox + 71, oy + 63, 4, 25, OUT)
    c.rect(ox + 72, oy + 64, 2, 23, W2)
    c.rect(ox + 72, oy + 64, 1, 23, W3)
    draw_barrel(c, ox + 53, oy + 71, 12)
    draw_barrel(c, ox + 62, oy + 71, 12)
    draw_receding_side_roof(c, ox + 50, 24, oy + 39, oy + 64, W0, W1, W2, W3)
    draw_barrel(c, ox + 52, oy + 78, 11)
    draw_barrel(c, ox + 60, oy + 78, 11)
    draw_barrel(c, ox + 68, oy + 78, 11)

    # Main half-timbered fieldstone house
    c.rect(ox + 7, oy + 48, 46, 41, OUT)
    draw_stone_wall(c, ox + 8, oy + 49, 44, 39, seed=4)
    for px0 in [8, 49]:
        c.rect(ox + px0, oy + 49, 3, 39, DW0)
        c.rect(ox + px0 + 1, oy + 49, 1, 39, DW2)
    c.rect(ox + 8, oy + 49, 44, 5, EAVE_SH)

    draw_window(c, ox + 13, oy + 60, 12, 13, DW0, W3, warm=True, flower_box=True)
    c.rect(ox + 28, oy + 63, 6, 9, OUT)
    c.rect(ox + 29, oy + 64, 4, 7, W2)
    c.rect(ox + 30, oy + 65, 2, 5, PL1)
    c.px(ox + 31, oy + 67, G2)
    draw_arched_door(c, ox + 36, oy + 62, 12, 25, R0, R1, R2, R3, glass=False, step_col=ST2)

    for ix, iy in [(7, 56), (9, 60), (7, 65), (8, 70), (7, 75), (9, 79)]:
        c.rect(ox + ix, oy + iy, 3, 3, G0)
        c.rect(ox + ix, oy + iy, 2, 2, G2)
        c.px(ox + ix, oy + iy, G3)

    def fill_timber_gable(x0: int, x1: int, y: int) -> None:
        c.rect(x0, y, x1 - x0 + 1, 1, PL1)
        if y <= oy + 33:
            c.rect(x0, y, x1 - x0 + 1, 1, PL0)
        for tx in (ox + 20, ox + 30, ox + 40):
            if x0 <= tx <= x1:
                c.rect(tx, y, 2, 1, DW1)
        if y in (oy + 38, oy + 39):
            c.rect(x0, y, x1 - x0 + 1, 1, DW1)

    draw_stardew_34_gable_roof(
        c, ox + 30, oy + 4, 22, 26, 22,
        EM0, EM1, EM2, EM3, EM4,
        DW0, W2, W4,
        fill_timber_gable,
    )
    c.rect(ox + 8, oy + 47, 44, 4, OUT)
    c.rect(ox + 9, oy + 48, 42, 2, DW1)
    c.rect(ox + 9, oy + 48, 42, 1, DW3)
    draw_window(c, ox + 25, oy + 34, 11, 10, DW0, W3, warm=False)
    draw_stone_chimney(c, ox + 10, oy + 8, 9, 20, brick=True)


def draw_stardew_greenhouse(c: Canvas, ox: int, oy: int) -> None:
    """80x96 3/4 Top-Down Stardew Crystal Greenhouse (Nonno Piero's Seed Shop)."""
    c.ellipse(ox + 40, oy + 90, 34.0, 5.0, SH)
    c.rect(ox + 8, oy + 86, 64, 6, SH)

    c.rect(ox + 8, oy + 48, 64, 41, OUT)
    draw_brick_wall(c, ox + 9, oy + 72, 62, 12)
    draw_stone_wall(c, ox + 9, oy + 83, 62, 5, seed=2)
    c.rect(ox + 8, oy + 70, 64, 3, OUT)
    c.rect(ox + 9, oy + 71, 62, 1, ST3)

    # Glass conservatory front walls showing greenery inside
    c.rect(ox + 9, oy + 49, 62, 21, GL_IN)
    for gx0 in [11, 17, 23, 51, 57, 63]:
        c.rect(ox + gx0, oy + 60, 5, 10, GL_PL0)
        c.rect(ox + gx0 + 1, oy + 58, 4, 8, GL_PL1)
        c.rect(ox + gx0 + 1, oy + 57, 2, 3, GL_PL2)
    for fx, fy, fc in [(14, 60, YEL), (20, 62, PNK), (54, 59, R3), (61, 61, YEL)]:
        c.px(ox + fx, oy + fy, fc)
    for yy in range(50, 70):
        for xx in range(10, 70):
            d = (xx + yy) % 14
            if d in (0, 1):
                c.px(ox + xx, oy + yy, (205, 246, 255, 115))
            else:
                c.px(ox + xx, oy + yy, (112, 194, 216, 75))

    for vx in [9, 18, 27, 52, 61, 69]:
        c.rect(ox + vx, oy + 49, 2, 22, W1)
        c.rect(ox + vx, oy + 49, 1, 22, W3)
    c.rect(ox + 9, oy + 59, 62, 2, W1)
    c.rect(ox + 9, oy + 59, 62, 1, W3)
    for px0 in [9, 68]:
        c.rect(ox + px0, oy + 71, 3, 17, ST1)
        c.rect(ox + px0 + 1, oy + 71, 1, 17, ST3)

    # 3/4 Top-Down Receding Crystal Glass Roof (depth_y=26px)
    cx = ox + 40
    rear_py = oy + 4
    depth_y = 26
    front_py = rear_py + depth_y
    hw = 31
    gable_h = 20
    slope = gable_h / float(hw)

    for dx in range(-hw, hw + 1):
        x = cx + dx
        adx = abs(dx)
        drop = int(round(adx * slope))
        y_top = rear_py + drop
        y_bot = front_py + drop
        c.px(x, y_top - 1, OUT)
        c.px(x, y_bot + 1, OUT)
        if adx == hw:
            for yy in range(y_top - 1, y_bot + 3):
                c.px(x + (-1 if dx < 0 else 1), yy, OUT)
                c.px(x, yy, OUT)
        for yy in range(y_top, y_bot + 1):
            u = yy - y_top
            if dx < 0:
                base_g = GL2 if adx < 18 else GL1
                if ((u + adx) % 13) in (0, 1, 2) and adx > 2:
                    base_g = GL3
            else:
                base_g = GL1 if adx < 16 else GL0
                if ((u + adx) % 15) in (0, 1) and adx > 2:
                    base_g = GL2
            if 5 <= adx <= 24 and 4 <= u <= depth_y - 4 and (u % 7) in (2, 3, 4) and (adx % 8) in (2, 3, 4):
                base_g = shade(GL_PL1, 0.90) if dx > 0 else (98, 178, 152, 255)
            c.px(x, yy, base_g)

    for p_dx in (-hw, -20, -10, 10, 20, hw):
        x = cx + p_dx
        drop = int(round(abs(p_dx) * slope))
        for yy in range(rear_py + drop, front_py + drop + 1):
            c.px(x, yy, W2 if p_dx > 0 else W3)
            if abs(p_dx) != hw:
                c.px(x + 1, yy, W1)

    for u_rib in (0, 6, 13, 20, depth_y):
        for dx in range(-hw, hw + 1):
            x = cx + dx
            yy = rear_py + u_rib + int(round(abs(dx) * slope))
            if u_rib in (0, depth_y):
                c.rect(x, yy - 1, 1, 3, OUT)
                c.px(x, yy, W4 if dx <= 0 else W2)
            else:
                c.px(x, yy, W3 if dx <= 0 else W2)
                c.px(x, yy + 1, W1)

    for yy in range(rear_py, front_py + 1):
        c.px(cx - 2, yy, W0)
        c.px(cx - 1, yy, W4)
        c.px(cx, yy, W3)
        c.px(cx + 1, yy, W1)
        c.px(cx + 2, yy, W0)
    c.rect(cx - 2, rear_py - 1, 5, 3, OUT)
    c.rect(cx - 1, rear_py, 3, 1, W4)

    eave_y = front_py + gable_h
    for dy in range(17):
        y = front_py + 3 + dy
        in_hw = int(round((dy / 16.0) * (hw - 3)))
        if in_hw > 0:
            c.rect(cx - in_hw, y, in_hw * 2 + 1, 1, GL1 if dy < 8 else GL2)
            for mx in (cx - 12, cx, cx + 12):
                if cx - in_hw < mx < cx + in_hw:
                    c.px(mx, y, W2)
    for dx in range(-hw, hw + 1):
        x = cx + dx
        by = front_py + int(round(abs(dx) * slope))
        c.rect(x, by - 1, 1, 3, OUT)
        c.px(x, by, W4 if dx <= 0 else W3)
    c.rect(cx - 2, front_py - 1, 5, 4, OUT)
    c.rect(cx - 1, front_py, 3, 2, W4)
    c.rect(ox + 8, eave_y - 1, 64, 3, OUT)
    c.rect(ox + 9, eave_y, 62, 1, W3)

    # Semicircular sunburst arch + double glass doors
    c.rect(ox + 28, oy + 62, 24, 27, OUT)
    for dy in range(10):
        t = 1.0 - (dy / 10.0)
        ahw = int(round(12.0 * math.sqrt(max(0.0, 1.0 - t * t))))
        yy = oy + 52 + dy
        c.rect(cx - ahw - 1, yy, ahw * 2 + 2, 1, OUT)
        c.rect(cx - ahw, yy, ahw * 2, 1, W3)
        if ahw > 2:
            c.rect(cx - ahw + 2, yy, (ahw - 2) * 2, 1, GL1 if dy < 5 else GL2)
    c.rect(cx - 1, oy + 54, 2, 9, W2)
    for k in range(6):
        c.px(cx - 2 - k, oy + 61 - k, W2)
        c.px(cx + 1 + k, oy + 61 - k, W2)
    c.rect(ox + 29, oy + 62, 22, 2, W1)
    c.rect(ox + 30, oy + 62, 20, 1, W4)
    c.rect(ox + 29, oy + 64, 22, 23, W2)
    for dx0 in [31, 41]:
        c.rect(ox + dx0, oy + 65, 8, 12, GL1)
        c.rect(ox + dx0 + 1, oy + 66, 6, 10, GL2)
        c.rect(ox + dx0 + 1, oy + 66, 2, 4, GL3)
        c.rect(ox + dx0, oy + 78, 8, 8, W1)
        c.rect(ox + dx0 + 1, oy + 79, 6, 6, W3)
    c.rect(ox + 39, oy + 64, 2, 23, W0)
    c.px(ox + 38, oy + 77, YEL)
    c.px(ox + 41, oy + 77, YEL)
    c.rect(ox + 26, oy + 87, 28, 5, OUT)
    c.rect(ox + 27, oy + 88, 26, 2, ST3)
    c.rect(ox + 27, oy + 90, 26, 1, ST1)

    for px0, flower_c in [(12, R3), (19, YEL), (56, PNK)]:
        c.rect(ox + px0, oy + 82, 6, 7, OUT)
        c.rect(ox + px0 + 1, oy + 83, 4, 5, BR2)
        c.rect(ox + px0, oy + 82, 6, 2, BR3)
        c.circle(ox + px0 + 3, oy + 80, 3, G1)
        c.circle(ox + px0 + 3, oy + 79, 2, G2)
        c.px(ox + px0 + 2, oy + 78, flower_c)
        c.px(ox + px0 + 4, oy + 79, G4)
    c.rect(ox + 63, oy + 79, 8, 10, OUT)
    c.rect(ox + 64, oy + 80, 6, 8, CR1)
    c.rect(ox + 64, oy + 80, 4, 6, CR2)
    c.rect(ox + 65, oy + 81, 4, 1, W2)
    c.rect(ox + 66, oy + 83, 3, 2, G2)


def draw_stardew_smith(c: Canvas, ox: int, oy: int) -> None:
    """80x96 3/4 Top-Down Stone Blacksmith Forge (Mastro Bruno)."""
    c.ellipse(ox + 40, oy + 90, 35.0, 5.0, SH)
    c.rect(ox + 6, oy + 86, 68, 6, SH)

    # Right open forge lean-to bay
    c.rect(ox + 48, oy + 60, 27, 28, OUT)
    draw_stone_wall(c, ox + 49, oy + 61, 25, 26, seed=9)
    c.rect(ox + 49, oy + 61, 25, 26, (18, 16, 22, 118))
    c.rect(ox + 53, oy + 64, 15, 16, OUT)
    draw_brick_wall(c, ox + 54, oy + 65, 13, 14)
    c.rect(ox + 56, oy + 69, 9, 9, OUT)
    c.rect(ox + 57, oy + 70, 7, 7, R1)
    c.rect(ox + 57, oy + 72, 7, 5, R2)
    c.rect(ox + 58, oy + 71, 5, 5, ORG)
    c.rect(ox + 59, oy + 72, 3, 4, YEL)
    c.rect(ox + 60, oy + 73, 2, 2, CR2)
    c.ellipse(ox + 60, oy + 82, 9.0, 3.5, (244, 134, 36, 78))
    c.rect(ox + 71, oy + 60, 4, 28, OUT)
    c.rect(ox + 72, oy + 61, 2, 26, DW2)
    c.rect(ox + 72, oy + 61, 1, 26, DW3)
    draw_receding_side_roof(c, ox + 49, 25, oy + 38, oy + 62, SL0, SL1, SL2, ST2)
    c.rect(ox + 52, oy + 81, 7, 8, OUT)
    c.rect(ox + 53, oy + 82, 5, 6, W2)
    c.rect(ox + 54, oy + 82, 2, 6, W3)
    c.rect(ox + 49, oy + 77, 13, 5, OUT)
    c.rect(ox + 50, oy + 78, 11, 3, ST1)
    c.rect(ox + 51, oy + 78, 9, 1, ST3)
    c.rect(ox + 53, oy + 80, 5, 2, ST0)
    c.rect(ox + 65, oy + 81, 7, 8, OUT)
    c.rect(ox + 66, oy + 82, 5, 6, W2)
    c.rect(ox + 66, oy + 82, 5, 2, WA2)
    c.rect(ox + 66, oy + 85, 5, 1, ST0)

    # Main stone workshop
    c.rect(ox + 7, oy + 49, 43, 40, OUT)
    draw_stone_wall(c, ox + 8, oy + 50, 41, 38, seed=7)
    for qy in range(51, 86, 6):
        c.rect(ox + 8, oy + qy, 4, 4, ST2)
        c.rect(ox + 8, oy + qy, 4, 1, ST3)
        c.rect(ox + 45, oy + qy, 4, 4, ST2)
        c.rect(ox + 45, oy + qy, 4, 1, ST3)
    c.rect(ox + 8, oy + 50, 41, 5, EAVE_SH)

    draw_arched_door(c, ox + 14, oy + 64, 13, 23, DW0, DW1, DW2, DW3, glass=False, step_col=ST2)
    c.rect(ox + 16, oy + 69, 9, 2, ST0)
    c.rect(ox + 17, oy + 69, 7, 1, ST2)
    c.rect(ox + 16, oy + 79, 9, 2, ST0)
    c.rect(ox + 17, oy + 79, 7, 1, ST2)
    draw_window(c, ox + 32, oy + 63, 11, 11, SL0, ST2, warm=True)
    c.rect(ox + 34, oy + 69, 7, 3, ORG)

    def fill_smith_gable(x0: int, x1: int, y: int) -> None:
        ry = y - (oy + 31)
        c.rect(x0, y, x1 - x0 + 1, 1, DW1 if ry % 3 == 0 else DW2)

    draw_stardew_34_gable_roof(
        c, ox + 28, oy + 5, 22, 24, 22,
        SL0, SL1, SL2, ST2, ST3,
        SL0, ST1, ST3,
        fill_smith_gable,
    )
    c.rect(ox + 8, oy + 48, 42, 4, OUT)
    c.rect(ox + 9, oy + 49, 40, 2, SL1)
    c.rect(ox + 9, oy + 49, 40, 1, ST2)
    c.rect(ox + 23, oy + 36, 11, 9, OUT)
    c.rect(ox + 24, oy + 37, 9, 7, SL0)
    c.rect(ox + 25, oy + 39, 7, 2, ST3)
    c.rect(ox + 27, oy + 41, 3, 2, ST2)
    draw_stone_chimney(c, ox + 42, oy + 4, 13, 35, brick=False)


def draw_stardew_emporium(c: Canvas, ox: int, oy: int) -> None:
    """80x96 3/4 Top-Down Wholesale Emporium (Gina)."""
    c.ellipse(ox + 40, oy + 90, 35.0, 5.0, SH)
    c.rect(ox + 6, oy + 86, 68, 6, SH)

    # Right covered produce porch
    c.rect(ox + 54, oy + 62, 21, 26, OUT)
    draw_plank_wall(c, ox + 55, oy + 63, 19, 24, W0, W1, W2, W3, step=4)
    c.rect(ox + 55, oy + 63, 19, 6, EAVE_SH)
    c.rect(ox + 71, oy + 62, 4, 26, OUT)
    c.rect(ox + 72, oy + 63, 2, 24, W2)
    c.rect(ox + 72, oy + 63, 1, 24, W4)
    draw_receding_side_roof(c, ox + 53, 21, oy + 40, oy + 63, R0, R1, R2, R3)
    c.rect(ox + 56, oy + 72, 11, 10, OUT)
    c.rect(ox + 57, oy + 73, 9, 8, W3)
    c.box(ox + 57, oy + 73, 9, 8, W1)
    c.circle(ox + 59, oy + 71, 2, G2)
    c.circle(ox + 63, oy + 71, 2, G3)
    c.px(ox + 59, oy + 70, G4)
    c.rect(ox + 55, oy + 79, 12, 10, OUT)
    c.rect(ox + 56, oy + 80, 10, 8, W4)
    c.box(ox + 56, oy + 80, 10, 8, W1)
    c.rect(ox + 57, oy + 77, 3, 3, R2)
    c.px(ox + 58, oy + 77, R4)
    c.rect(ox + 61, oy + 77, 4, 3, YEL)
    c.px(ox + 62, oy + 77, CR2)
    c.rect(ox + 67, oy + 79, 7, 10, OUT)
    c.rect(ox + 68, oy + 80, 5, 8, W2)
    c.rect(ox + 67, oy + 74, 7, 5, OUT)
    c.rect(ox + 68, oy + 75, 5, 2, YEL)
    c.rect(ox + 70, oy + 77, 1, 2, ST2)

    # Main brick storefront
    c.rect(ox + 7, oy + 47, 48, 42, OUT)
    draw_brick_wall(c, ox + 8, oy + 48, 46, 35)
    draw_stone_wall(c, ox + 8, oy + 82, 46, 6, seed=5)
    for px0 in [8, 51]:
        c.rect(ox + px0, oy + 48, 3, 35, W1)
        c.rect(ox + px0 + 1, oy + 48, 1, 35, W3)

    draw_window(c, ox + 12, oy + 65, 17, 15, W0, W3, warm=True)
    c.rect(ox + 15, oy + 73, 3, 4, R2)
    c.rect(ox + 22, oy + 72, 4, 5, G2)
    c.rect(ox + 12, oy + 81, 17, 4, OUT)
    c.rect(ox + 13, oy + 82, 15, 2, W3)
    draw_arched_door(c, ox + 35, oy + 65, 13, 22, W0, W1, W2, W4, glass=True, step_col=ST2)

    # 3D scalloped striped awning
    for dy in range(9):
        ry = oy + 51 + dy
        inset = max(0, 2 - dy // 3)
        xs = ox + 7 + inset
        xe = ox + 55 - inset
        c.px(xs - 1, ry, OUT)
        c.px(xe, ry, OUT)
        l_mul = 1.12 if dy < 3 else (1.0 if dy < 6 else 0.78)
        for xx in range(xs, xe):
            si = (xx - (ox + 8)) // 6
            base_c = CB2 if si % 2 == 0 else CR2
            c.px(xx, ry, shade(base_c, l_mul))
    c.rect(ox + 7, oy + 50, 48, 1, OUT)
    for si in range(8):
        sx = ox + 7 + si * 6
        col = shade(CB2 if si % 2 == 0 else CR2, 0.76)
        c.rect(sx, oy + 60, 6, 2, OUT)
        c.rect(sx + 1, oy + 59, 4, 2, col)
    c.rect(ox + 9, oy + 62, 44, 4, EAVE_SH)

    def fill_emporium_gable(x0: int, x1: int, y: int) -> None:
        c.rect(x0, y, x1 - x0 + 1, 1, PL1)
        if y <= oy + 33:
            c.rect(x0, y, x1 - x0 + 1, 1, PL0)
        for tx in (ox + 21, ox + 41):
            if x0 <= tx <= x1:
                c.rect(tx, y, 2, 1, W1)

    draw_stardew_34_gable_roof(
        c, ox + 31, oy + 5, 21, 26, 22,
        R0, R1, R2, R3, R4,
        W0, W2, W4,
        fill_emporium_gable,
    )
    c.rect(ox + 8, oy + 47, 46, 4, OUT)
    c.rect(ox + 9, oy + 48, 44, 2, W2)
    c.rect(ox + 9, oy + 48, 44, 1, W3)
    c.rect(ox + 26, oy + 34, 11, 10, OUT)
    c.rect(ox + 27, oy + 35, 9, 8, W2)
    c.rect(ox + 28, oy + 36, 7, 6, CB3)
    c.rect(ox + 29, oy + 37, 5, 4, YEL)
    c.rect(ox + 30, oy + 38, 3, 3, R2)
    c.px(ox + 31, oy + 37, G2)
    draw_stone_chimney(c, ox + 10, oy + 8, 9, 20, brick=True)


def draw_stardew_oak_48x64(c: Canvas, ox: int, oy: int) -> None:
    """Majestic 48x64 Stardew Valley 3/4 Top-Down Oak Tree (soft botanical green & warm bark outlines!)."""
    OW = (54, 30, 18, 255)
    OG = (22, 50, 24, 255)
    c.ellipse(ox + 24, oy + 58, 17.5, 5.2, (16, 12, 8, 56))
    c.ellipse(ox + 24, oy + 58, 11.5, 3.4, (16, 12, 8, 72))

    # Tall textured bark trunk with flared roots (y=36..58)
    c.rect(ox + 19, oy + 36, 10, 22, OW)
    c.rect(ox + 16, oy + 53, 16, 6, OW)
    c.rect(ox + 14, oy + 56, 20, 3, OW)
    c.rect(ox + 20, oy + 37, 8, 20, W1)
    c.rect(ox + 21, oy + 37, 3, 20, W2)
    c.rect(ox + 21, oy + 38, 2, 18, W3)
    c.rect(ox + 26, oy + 37, 2, 20, W0)
    c.rect(ox + 15, oy + 56, 5, 2, W2)
    c.rect(ox + 17, oy + 54, 4, 3, W3)
    c.rect(ox + 27, oy + 55, 5, 3, W1)
    c.rect(ox + 29, oy + 56, 4, 2, W0)
    for by in (41, 46, 51):
        c.px(ox + 23, oy + by, W0)
        c.px(ox + 25, oy + by + 2, W0)
    c.rect(ox + 20, oy + 37, 8, 5, SH_DEEP)

    lobes = [
        (24, 21, 16), (13, 25, 11), (35, 25, 11),
        (16, 14, 10), (32, 14, 10), (24, 11, 10),
        (18, 31, 10), (30, 31, 10), (24, 33, 9),
    ]
    for lx, ly, lr in lobes:
        c.circle(ox + lx, oy + ly, lr + 1, OG)
    for lx, ly, lr in lobes:
        c.circle(ox + lx, oy + ly, lr, G0)

    for lx, ly, lr in [
        (24, 20, 14), (13, 24, 9), (35, 24, 9),
        (16, 13, 9), (32, 13, 9), (24, 10, 9),
        (18, 29, 8), (30, 29, 8), (24, 30, 7),
    ]:
        c.circle(ox + lx, oy + ly, lr, G1)

    for lx, ly, lr in [
        (23, 17, 11), (13, 21, 7), (33, 21, 7),
        (16, 11, 7), (30, 12, 7), (23, 9, 7),
        (18, 26, 6), (29, 26, 5), (23, 26, 6),
    ]:
        c.circle(ox + lx, oy + ly, lr, G2)

    for lx, ly, lr in [
        (22, 13, 6), (15, 10, 5), (29, 11, 5),
        (12, 19, 4), (24, 19, 5), (33, 19, 4),
        (18, 23, 4), (23, 7, 4),
    ]:
        c.circle(ox + lx, oy + ly, lr, G3)

    for hx, hy in [
        (20, 6), (23, 6), (14, 8), (17, 9), (28, 8), (31, 10),
        (11, 16), (15, 16), (21, 15), (26, 16), (32, 17),
        (17, 21), (22, 22), (28, 22),
    ]:
        c.rect(ox + hx, oy + hy, 2, 1, G4)
        c.px(ox + hx, oy + hy + 1, G3)
    for dx0, dy0 in [
        (16, 16), (26, 15), (21, 20), (31, 23), (14, 27), (25, 29), (32, 29), (19, 32),
    ]:
        c.rect(ox + dx0, oy + dy0, 3, 2, G0)
        c.px(ox + dx0 + 1, oy + dy0 - 1, G1)


def draw_stardew_pine_48x64(c: Canvas, ox: int, oy: int) -> None:
    """Majestic 48x64 Stardew Valley 3/4 Top-Down Pine Tree (soft evergreen & warm bark outlines!)."""
    OW = (54, 30, 18, 255)
    OP = (18, 42, 34, 255)
    c.ellipse(ox + 24, oy + 58, 16.0, 4.8, (16, 12, 8, 56))
    c.ellipse(ox + 24, oy + 58, 10.5, 3.2, (16, 12, 8, 72))

    c.rect(ox + 20, oy + 46, 8, 13, OW)
    c.rect(ox + 18, oy + 55, 12, 4, OW)
    c.rect(ox + 21, oy + 47, 6, 11, W1)
    c.rect(ox + 22, oy + 47, 2, 11, W2)
    c.rect(ox + 25, oy + 47, 2, 11, W0)
    c.rect(ox + 19, oy + 56, 3, 2, W2)
    c.rect(ox + 26, oy + 56, 3, 2, W0)

    tiers = [
        (24, 50, 19, 14),
        (24, 39, 16, 13),
        (24, 29, 13, 12),
        (24, 19, 10, 11),
        (24, 11, 6, 9),
    ]
    for cx, by, hw, th in tiers:
        for dy in range(th):
            w_row = max(1, hw - (dy * hw) // max(1, th - 1))
            for dx in range(-w_row - 1, w_row + 2):
                adx = abs(dx)
                bow = int(round((1.0 - (adx / max(1.0, float(w_row)))) * 2.4))
                scallop = 1 if (dy == 0 and (adx % 4) in (0, 1)) else 0
                yy = oy + by - dy + bow + scallop
                if adx == w_row + 1 or dy == 0:
                    c.px(ox + cx + dx, yy, OP)
                else:
                    if dy < 3:
                        col = P0
                    elif dy < th - 4:
                        col = P1 if dx >= -2 else P2
                    else:
                        col = P2 if dx <= 2 else P1
                    if dx < 2 and dy >= th - 4 and (adx + dy) % 3 != 0:
                        col = P3 if (dy >= th - 2 and dx <= 0) else P2
                    if dx > w_row // 2 and dy < th - 3:
                        col = P0
                    c.px(ox + cx + dx, yy, col)
    c.rect(ox + 23, oy + 2, 2, 2, P3)
    c.px(ox + 24, oy + 1, OP)


def draw_stardew_npc(c: Canvas, ox: int, oy: int, npc_id: str) -> None:
    """
    Authentic 24x28 Stardew Valley chibi villager NPC sprite matching our farmer_sheet proportions:
    - Rounded silhouette, material-matched colored outlines, expressive 2px eyes & rosy cheeks
    - Distinct hairstyles, hats, beards, dresses & aprons per character!
    """
    KS = (96, 56, 38, 255)      # Warm skin/face outline
    KB = (54, 32, 20, 255)      # Warm boot leather outline
    EY = (42, 26, 22, 255)      # Expressive eye
    BLUSH = (236, 134, 126, 255)

    def out_col(col: tuple[int, int, int, int]) -> tuple[int, int, int, int]:
        # Warm Stardew material-matched outline (never muddy grey on cream/yellow!)
        return (
            max(28, int(col[0] * 0.50)),
            max(20, int(col[1] * 0.44)),
            max(16, int(col[2] * 0.36)),
            255,
        )

    def hi_col(col: tuple[int, int, int, int]) -> tuple[int, int, int, int]:
        return (min(255, int(col[0] * 1.24 + 14)), min(255, int(col[1] * 1.24 + 12)), min(255, int(col[2] * 1.24 + 10)), 255)

    def sh_col(col: tuple[int, int, int, int]) -> tuple[int, int, int, int]:
        return (max(0, int(col[0] * 0.72)), max(0, int(col[1] * 0.72)), max(0, int(col[2] * 0.72)), 255)

    def boot(bx: int, by: int) -> None:
        c.px(ox + bx + 1, oy + by, KB)
        c.px(ox + bx + 2, oy + by, KB)
        c.px(ox + bx, oy + by + 1, KB)
        c.px(ox + bx + 1, oy + by + 1, W3)
        c.px(ox + bx + 2, oy + by + 1, W2)
        c.px(ox + bx + 3, oy + by + 1, KB)
        c.px(ox + bx + 1, oy + by + 2, KB)
        c.px(ox + bx + 2, oy + by + 2, W1)
        c.px(ox + bx + 3, oy + by + 2, KB)

    # Character definitions
    if npc_id == "piero":
        shirt, apron, pants = CR1, EM2, DW2
        hair, hair_hi, hair_sh = (212, 214, 218, 255), (244, 244, 246, 255), (154, 158, 168, 255)
        hat, dress, beard, broad = EM1, False, True, False
    elif npc_id == "bruno":
        shirt, apron, pants = ST2, W1, DK1
        hair, hair_hi, hair_sh = (68, 42, 28, 255), (104, 66, 42, 255), (42, 24, 16, 255)
        hat, dress, beard, broad = None, False, True, True
    elif npc_id == "gina":
        shirt, apron, pants = (240, 194, 76, 255), R1, DW1
        hair, hair_hi, hair_sh = (138, 66, 36, 255), (186, 102, 54, 255), (88, 38, 20, 255)
        hat, dress, beard, broad = R2, True, False, False
    elif npc_id == "elena":
        shirt, apron, pants = (86, 146, 212, 255), CR2, (68, 120, 184, 255)
        hair, hair_hi, hair_sh = (124, 72, 42, 255), (168, 104, 62, 255), (78, 44, 26, 255)
        hat, dress, beard, broad = None, True, False, False
    else:  # marco
        shirt, apron, pants = CR1, G1, DW2
        hair, hair_hi, hair_sh = (102, 60, 34, 255), (146, 92, 52, 255), (64, 36, 20, 255)
        hat, dress, beard, broad = W3, False, False, False

    ko_sh = out_col(shirt)
    ko_ap = out_col(apron)
    ko_pa = out_col(pants)
    ko_hr = out_col(hair)

    # 1. Soft oval contact shadow
    c.ellipse(ox + 11.5, oy + 25.2, 5.6, 1.7, SH)

    # 2. Legs / Skirt & Rounded Boots
    if dress:
        # Cute little shoes peeking beneath flared dress/skirt
        boot(7, 23)
        boot(12, 23)
        # Flared skirt (y=18..23)
        skirt_col = pants if npc_id == "gina" else shirt
        ks_sk = out_col(skirt_col)
        c.rect(ox + 7, oy + 18, 9, 1, ks_sk)
        c.rect(ox + 6, oy + 19, 11, 4, ks_sk)
        c.rect(ox + 7, oy + 23, 9, 1, ks_sk)
        c.rect(ox + 7, oy + 19, 9, 4, skirt_col)
        c.rect(ox + 8, oy + 19, 3, 3, hi_col(skirt_col))
        c.rect(ox + 14, oy + 19, 2, 4, sh_col(skirt_col))
        # Subtle skirt hem detail
        if npc_id == "elena":
            c.rect(ox + 7, oy + 22, 9, 1, CR2)
        else:
            # Gina's apron hem overlaps skirt front
            c.rect(ox + 9, oy + 19, 5, 3, apron)
            c.rect(ox + 9, oy + 22, 5, 1, CR1)
    else:
        for lx in (8, 12):
            c.rect(ox + lx, oy + 19, 3, 4, ko_pa)
            c.rect(ox + lx + 1, oy + 19, 1, 3, pants)
            c.px(ox + lx + 1, oy + 20, hi_col(pants) if lx == 8 else sh_col(pants))
        boot(7, 23)
        boot(12, 23)

    # 3. Sculpted Torso (Rounded Shoulders + Outfit)
    tw_x = 6 if broad else 7
    tw_w = 11 if broad else 9
    c.rect(ox + tw_x + 1, oy + 13, tw_w - 2, 1, ko_sh)
    c.rect(ox + tw_x, oy + 14, tw_w, 6, ko_sh)
    c.rect(ox + tw_x + 1, oy + 14, tw_w - 2, 5, shirt)
    c.rect(ox + tw_x + 1, oy + 14, 2, 4, hi_col(shirt))
    c.rect(ox + tw_x + tw_w - 3, oy + 14, 2, 4, sh_col(shirt))

    if npc_id == "piero":
        c.rect(ox + 9, oy + 15, 5, 5, apron)
        c.rect(ox + 10, oy + 15, 2, 3, hi_col(apron))
        c.rect(ox + 13, oy + 15, 1, 5, sh_col(apron))
        c.px(ox + 9, oy + 14, apron)
        c.px(ox + 13, oy + 14, sh_col(apron))
        c.px(ox + 11, oy + 17, YEL)
    elif npc_id == "bruno":
        c.rect(ox + 8, oy + 15, 7, 5, apron)
        c.rect(ox + 9, oy + 15, 3, 4, hi_col(apron))
        c.rect(ox + 14, oy + 15, 1, 5, sh_col(apron))
        c.px(ox + 9, oy + 14, apron)
        c.px(ox + 13, oy + 14, sh_col(apron))
        c.px(ox + 9, oy + 15, YEL)
        c.px(ox + 13, oy + 15, YEL)
    elif npc_id == "gina":
        c.rect(ox + 9, oy + 15, 5, 4, apron)
        c.rect(ox + 10, oy + 15, 2, 3, hi_col(apron))
        c.px(ox + 10, oy + 14, CR2)
        c.px(ox + 12, oy + 14, CR2)
        c.px(ox + 11, oy + 17, CR1)
    elif npc_id == "elena":
        c.rect(ox + 9, oy + 14, 5, 1, CR2)
        c.px(ox + 11, oy + 15, CR2)
        c.rect(ox + 8, oy + 18, 7, 1, W3)
        c.px(ox + 11, oy + 18, YEL)
    else:  # marco
        c.rect(ox + 8, oy + 14, 2, 5, apron)
        c.rect(ox + 13, oy + 14, 2, 5, sh_col(apron))
        c.rect(ox + 10, oy + 15, 3, 4, CR1)
        c.rect(ox + 9, oy + 14, 5, 1, R2)
        c.px(ox + 11, oy + 15, R3)

    # 4. Sculpted Arms & Warm Hands (drawn over shoulder seam just like our Stardew farmer!)
    arm_l = 5 if broad else 6
    arm_r = 16 if broad else 15
    # Left arm (sunlit side)
    c.px(ox + arm_l, oy + 15, ko_sh)
    c.px(ox + arm_l - 1, oy + 16, ko_sh)
    c.px(ox + arm_l - 1, oy + 17, ko_sh)
    c.px(ox + arm_l - 1, oy + 18, KS)
    c.px(ox + arm_l, oy + 16, hi_col(shirt))
    c.px(ox + arm_l, oy + 17, shirt if not broad else SKIN2)
    c.px(ox + arm_l, oy + 18, SKIN1)
    c.px(ox + arm_l, oy + 19, KS)
    # Right arm (shaded side)
    c.px(ox + arm_r, oy + 15, ko_sh)
    c.px(ox + arm_r + 1, oy + 16, ko_sh)
    c.px(ox + arm_r + 1, oy + 17, ko_sh)
    c.px(ox + arm_r + 1, oy + 18, KS)
    c.px(ox + arm_r, oy + 16, shirt)
    c.px(ox + arm_r, oy + 17, sh_col(shirt) if not broad else SKIN1)
    c.px(ox + arm_r, oy + 18, SKIN1)
    c.px(ox + arm_r, oy + 19, KS)

    # 5. Long hair behind shoulders for Elena (flowing wavy chestnut hair!)
    if npc_id == "elena":
        c.rect(ox + 6, oy + 8, 2, 7, ko_hr)
        c.rect(ox + 15, oy + 8, 2, 7, ko_hr)
        c.rect(ox + 7, oy + 9, 1, 6, hair)
        c.rect(ox + 15, oy + 9, 1, 5, hair_sh)

    # 6. Rounded Chibi Head, Expressive Eyes & Rosy Cheeks (matching farmer!)
    c.rect(ox + 7, oy + 7, 9, 6, KS)
    c.rect(ox + 8, oy + 13, 7, 1, KS)
    c.rect(ox + 8, oy + 8, 7, 5, SKIN1)
    c.rect(ox + 9, oy + 8, 4, 3, SKIN2)
    c.rect(ox + 14, oy + 10, 1, 3, SKIN0)
    c.px(ox + 13, oy + 12, SKIN0)

    # Eyes (facing gently 3/4 right, same Stardew 2px style as farmer)
    c.px(ox + 10, oy + 10, EY)
    c.px(ox + 10, oy + 11, EY)
    c.px(ox + 13, oy + 10, EY)
    c.px(ox + 13, oy + 11, EY)
    # Rosy cheeks
    c.px(ox + 9, oy + 12, BLUSH)
    c.px(ox + 14, oy + 11, BLUSH)

    # 7. Hair, Beards & Signature Hats!
    if npc_id == "piero":
        # Fluffy silver side hair + warm grandfatherly silver beard & mustache
        c.rect(ox + 7, oy + 8, 2, 4, hair_sh)
        c.px(ox + 8, oy + 9, hair_hi)
        c.rect(ox + 9, oy + 12, 6, 2, hair)
        c.rect(ox + 10, oy + 12, 4, 1, hair_hi)
        c.rect(ox + 10, oy + 14, 4, 1, hair_sh)
        # Emerald gardener cap with curved peak
        kh = out_col(hat)
        c.rect(ox + 8, oy + 4, 7, 1, kh)
        c.rect(ox + 7, oy + 5, 9, 3, kh)
        c.rect(ox + 8, oy + 5, 7, 2, hat)
        c.rect(ox + 9, oy + 5, 4, 1, hi_col(hat))
        c.rect(ox + 13, oy + 6, 4, 1, sh_col(hat))
        c.rect(ox + 7, oy + 7, 10, 1, kh)
        c.rect(ox + 8, oy + 7, 8, 1, EM2)
    elif npc_id == "bruno":
        # Thick tousled dark hair + hearty blacksmith beard!
        c.rect(ox + 8, oy + 4, 7, 1, ko_hr)
        c.rect(ox + 7, oy + 5, 9, 4, ko_hr)
        c.rect(ox + 8, oy + 5, 7, 3, hair)
        c.rect(ox + 9, oy + 5, 4, 2, hair_hi)
        c.rect(ox + 7, oy + 8, 2, 4, hair_sh)
        c.px(ox + 9, oy + 8, hair)
        c.px(ox + 14, oy + 8, hair_sh)
        # Full sturdy beard
        c.rect(ox + 8, oy + 12, 7, 2, hair)
        c.rect(ox + 9, oy + 12, 4, 1, hair_hi)
        c.rect(ox + 9, oy + 14, 5, 1, ko_hr)
    elif npc_id == "gina":
        # Warm auburn hair with cute side bun + crimson shopkeeper beret!
        c.rect(ox + 6, oy + 7, 2, 4, ko_hr)
        c.px(ox + 7, oy + 8, hair_hi)
        c.px(ox + 7, oy + 9, hair)
        c.rect(ox + 8, oy + 8, 2, 2, hair)
        c.px(ox + 14, oy + 8, hair_sh)
        # Cozy crimson beret
        kh = out_col(hat)
        c.rect(ox + 7, oy + 4, 8, 1, kh)
        c.rect(ox + 6, oy + 5, 10, 3, kh)
        c.rect(ox + 7, oy + 5, 8, 2, hat)
        c.rect(ox + 8, oy + 5, 4, 1, R3)
        c.rect(ox + 7, oy + 7, 8, 1, R1)
    elif npc_id == "elena":
        # Lush rounded chestnut hair with bangs & tiny pink blossom clip!
        c.rect(ox + 8, oy + 4, 7, 1, ko_hr)
        c.rect(ox + 7, oy + 5, 9, 4, ko_hr)
        c.rect(ox + 8, oy + 5, 7, 3, hair)
        c.rect(ox + 9, oy + 5, 4, 2, hair_hi)
        c.px(ox + 9, oy + 8, hair_hi)
        c.px(ox + 10, oy + 8, hair)
        c.px(ox + 14, oy + 8, hair_sh)
        # Adorable pink blossom hair clip!
        c.px(ox + 14, oy + 6, PNK)
        c.px(ox + 15, oy + 6, CR2)
        c.px(ox + 14, oy + 7, R2)
    else:  # marco
        # Tousled chestnut hair + jaunty tan flat-cap!
        c.rect(ox + 7, oy + 8, 2, 3, hair_sh)
        c.px(ox + 8, oy + 8, hair_hi)
        c.px(ox + 9, oy + 8, hair)
        kh = out_col(hat)
        c.rect(ox + 8, oy + 4, 7, 1, kh)
        c.rect(ox + 7, oy + 5, 9, 3, kh)
        c.rect(ox + 8, oy + 5, 7, 2, hat)
        c.rect(ox + 9, oy + 5, 4, 1, W4)
        c.rect(ox + 8, oy + 7, 9, 1, kh)
        c.rect(ox + 9, oy + 7, 7, 1, W2)


def encode_normal(nx: float, ny: float, nz: float) -> tuple[int, int, int, int]:
    length = math.sqrt(nx * nx + ny * ny + nz * nz)
    if length < 1e-6:
        nx, ny, nz = 0.0, 0.0, 1.0
    else:
        nx /= length
        ny /= length
        nz /= length
    return (
        max(0, min(255, int(round((nx * 0.5 + 0.5) * 255.0)))),
        max(0, min(255, int(round((ny * 0.5 + 0.5) * 255.0)))),
        max(0, min(255, int(round((nz * 0.5 + 0.5) * 255.0)))),
        255,
    )


def build_normal_map(diffuse: Canvas) -> Canvas:
    n = Canvas(W, H)
    flat = encode_normal(0.0, 0.0, 1.0)

    def has_alpha(x: int, y: int) -> bool:
        return 0 <= x < W and 0 <= y < H and diffuse.data[(y * W + x) * 4 + 3] > 20

    def set_n(x: int, y: int, nx: float, ny: float, nz: float) -> None:
        if has_alpha(x, y):
            n.px(x, y, encode_normal(nx, ny, nz))

    def fill_n_rect(x0: int, y0: int, w: int, h: int, nx: float, ny: float, nz: float) -> None:
        col = encode_normal(nx, ny, nz)
        for yy in range(y0, y0 + h):
            for xx in range(x0, x0 + w):
                if has_alpha(xx, yy):
                    n.px(xx, yy, col)

    def fill_sphere_n(cx: float, cy: float, rx: float, ry: float, strength: float = 0.85, y_bias: float = -0.10) -> None:
        for yy in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for xx in range(int(cx - rx) - 1, int(cx + rx) + 2):
                if not has_alpha(xx, yy):
                    continue
                dx = (xx - cx) / max(0.5, rx)
                dy = (yy - cy) / max(0.5, ry)
                if dx * dx + dy * dy <= 1.0:
                    nx = dx * strength
                    ny = dy * strength + y_bias
                    nz = math.sqrt(max(0.08, 1.0 - min(0.92, nx * nx + ny * ny)))
                    n.px(xx, yy, encode_normal(nx, ny, nz))

    def fill_cylinder_x_n(x0: int, y0: int, w: int, h: int, strength: float = 0.72, ny_val: float = 0.25) -> None:
        cx = x0 + (w - 1) * 0.5
        hw = max(0.5, w * 0.5)
        for yy in range(y0, y0 + h):
            for xx in range(x0, x0 + w):
                if not has_alpha(xx, yy):
                    continue
                dx = max(-1.0, min(1.0, (xx - cx) / hw))
                nx = dx * strength
                nz = math.sqrt(max(0.12, 1.0 - min(0.88, nx * nx + ny_val * ny_val)))
                n.px(xx, yy, encode_normal(nx, ny_val, nz))

    def sculpt_stardew_80x96(ox: int, oy: int, kind: str) -> None:
        cfg = {
            "cabin": (40, 4, 23, 32, 22, 11, 69, 47, 90),
            "timber": (30, 4, 22, 26, 22, 7, 53, 48, 89),
            "greenhouse": (40, 4, 26, 31, 20, 8, 72, 48, 89),
            "smith": (28, 5, 22, 24, 22, 7, 50, 49, 89),
            "emporium": (31, 5, 21, 26, 22, 7, 55, 47, 89),
        }[kind]
        cx, rear_py, depth_y, hw, gh, wx0, wx1, wy0, wy1 = cfg
        front_py = rear_py + depth_y
        slope = gh / float(hw)

        # Front vertical walls
        for y in range(wy0, wy1):
            for x in range(wx0, wx1):
                nx = -0.36 if x < wx0 + 4 else (0.36 if x > wx1 - 5 else 0.0)
                set_n(ox + x, oy + y, nx, 0.48, 0.78)

        # Front triangular gable face
        for dy in range(gh):
            y = front_py + 4 + dy
            in_hw = int(round((dy / max(1.0, float(gh - 3))) * (hw - 4)))
            for x in range(cx - in_hw, cx + in_hw + 1):
                set_n(ox + x, oy + y, 0.0, 0.45, 0.89)

        # Left & Right receding 3/4 roof slopes
        for dx in range(-hw, hw + 1):
            x = cx + dx
            drop = int(round(abs(dx) * slope))
            y_top = rear_py + drop
            y_bot = front_py + drop
            side = -1.0 if dx < 0 else (1.0 if dx > 0 else 0.0)
            course_bump = -0.10 if (abs(dx) % 4 == 0) else (0.12 if (abs(dx) % 4 == 3) else 0.0)
            for y in range(y_top, y_bot + 1):
                set_n(ox + x, oy + y, side * 0.62 + side * course_bump, -0.32, 0.68)

        if kind in ("timber", "smith", "emporium"):
            lx0 = 50 if kind == "timber" else (49 if kind == "smith" else 53)
            ly0 = 39 if kind == "timber" else (38 if kind == "smith" else 40)
            ly1 = 64 if kind == "timber" else (62 if kind == "smith" else 63)
            for y in range(ly0, ly1 + 1):
                for x in range(lx0, 77):
                    set_n(ox + x, oy + y, 0.36, -0.44, 0.78)
            for y in range(ly1 + 1, 89):
                for x in range(lx0, 76):
                    set_n(ox + x, oy + y, 0.16, 0.50, 0.82)

        if kind == "emporium":
            for dy in range(10):
                for x in range(7, 56):
                    set_n(ox + x, oy + 51 + dy, 0.0, -0.58 if dy < 7 else 0.55, 0.78)

        if kind == "cabin":
            for y in range(81, 86):
                for x in range(11, 69):
                    set_n(ox + x, oy + y, 0.0, -0.62, 0.78)

    # Neutral flat base for every opaque pixel
    for y in range(H):
        for x in range(W):
            if has_alpha(x, y):
                n.px(x, y, flat)

    # 1. TERRAIN
    for v in range(4):
        ox = v * 16
        for y in range(16):
            for x in range(16):
                h_val = ((x + v * 11) * 37 + (y + v * 5) * 19) % 23
                if h_val in (0, 1):
                    set_n(ox + x, y, -0.10, -0.22, 0.97)
                elif h_val == 2:
                    set_n(ox + x, y, 0.08, 0.18, 0.98)

    # Soft, subtle normal map for calm sandstone flagstone paving (zero harsh flickering highlights!)
    for v in range(2):
        ox = (4 + v) * 16
        fill_n_rect(ox, 0, 16, 16, 0.0, 0.02, 1.0)
        for yy in range(16):
            if yy in (0, 8):
                fill_n_rect(ox, yy, 16, 1, 0.0, -0.10, 0.99)
            elif yy in (7, 15):
                fill_n_rect(ox, yy, 16, 1, 0.0, 0.10, 0.99)

    ox = 6 * 16
    for row in range(2):
        ry = row * 8
        fill_n_rect(ox, ry + 1, 16, 1, 0.0, -0.58, 0.81)
        fill_n_rect(ox, ry + 6, 16, 1, 0.0, 0.60, 0.80)

    ox = 10 * 16
    for row in range(4):
        ry = row * 4
        fill_n_rect(ox + 1, ry, 14, 1, 0.0, -0.45, 0.89)
        fill_n_rect(ox + 1, ry + 2, 14, 1, 0.0, 0.45, 0.89)

    ox = 11 * 16
    fill_n_rect(ox, 1, 16, 9, 0.0, -0.42, 0.90)
    fill_n_rect(ox, 10, 16, 5, 0.0, 0.60, 0.80)

    ox = 12 * 16
    fill_n_rect(ox, 0, 16, 4, 0.0, -0.68, 0.73)
    fill_n_rect(ox, 4, 16, 12, 0.0, 0.72, 0.69)

    ox = 13 * 16
    for s in range(4):
        sy = s * 4
        fill_n_rect(ox + 1, sy, 14, 3, 0.0, -0.58, 0.81)
        fill_n_rect(ox + 1, sy + 3, 14, 1, 0.0, 0.70, 0.71)

    ox = 14 * 16
    for row in range(4):
        ry = row * 4
        fill_n_rect(ox, ry, 16, 1, 0.0, -0.45, 0.89)
        fill_n_rect(ox, ry + 3, 16, 1, 0.0, 0.45, 0.89)

    # 2. PROPS (y=16..47)
    y1 = 16
    fill_n_rect(0, y1 + 1, 16, 3, 0.0, -0.55, 0.84)
    fill_n_rect(0, y1 + 5, 16, 2, 0.0, -0.40, 0.91)
    fill_n_rect(0, y1 + 7, 16, 6, 0.0, 0.45, 0.89)
    fill_sphere_n(16 + 8, y1 + 6, 4.5, 4.5, 0.78, -0.18)
    fill_cylinder_x_n(16 + 4, y1 + 8, 8, 6, 0.72, 0.35)
    fill_cylinder_x_n(32 + 5, y1 + 11, 6, 18, 0.65, 0.25)
    fill_sphere_n(32 + 8, y1 + 7, 4.5, 4.5, 0.72, -0.14)
    fill_cylinder_x_n(48 + 5, y1 + 18, 22, 11, 0.75, 0.35)
    for yy in range(1, 12):
        ny = -0.68 + (yy / 11.0) * 0.78
        for xx in range(3, 29):
            set_n(48 + xx, y1 + yy, ((xx - 16.0) / 14.0) * 0.34, ny, 0.72)
    fill_n_rect(80 + 2, y1 + 8, 28, 15, 0.0, 0.42, 0.91)
    fill_n_rect(80 + 1, y1 + 1, 30, 7, 0.0, -0.62, 0.78)
    fill_n_rect(112 + 1, y1 + 3, 8, 4, 0.0, -0.64, 0.77)
    fill_n_rect(112 + 1, y1 + 7, 8, 7, -0.15, 0.45, 0.88)
    fill_n_rect(112 + 8, y1 + 4, 7, 3, 0.0, -0.64, 0.77)
    fill_cylinder_x_n(112 + 8, y1 + 7, 7, 7, 0.78, 0.28)
    fill_cylinder_x_n(128 + 11, y1 + 18, 10, 11, 0.75, 0.30)
    fill_sphere_n(128 + 16, y1 + 11, 13.5, 11.5, 0.85, -0.20)
    fill_cylinder_x_n(160 + 13, y1 + 22, 6, 7, 0.72, 0.30)
    for cx, by, hw, th in [(16, 22, 12, 7), (16, 16, 10, 7), (16, 10, 7, 6), (16, 5, 4, 5)]:
        for dy in range(th):
            w_row = max(1, hw - (dy * hw) // max(1, th - 1))
            ny_t = -0.50 + (1.0 - dy / max(1.0, float(th - 1))) * 0.55
            for xx in range(cx - w_row - 1, cx + w_row + 1):
                set_n(160 + xx, y1 + by - dy, ((xx - cx) / max(1.0, float(w_row))) * 0.72, ny_t, 0.64)
    fill_n_rect(192 + 3, y1 + 2, 26, 4, 0.0, 0.35, 0.93)
    fill_n_rect(192 + 2, y1 + 7, 28, 3, 0.0, -0.62, 0.78)
    fill_n_rect(192 + 2, y1 + 10, 28, 2, 0.0, 0.50, 0.86)

    # 3. PLAYER MARKET STALL (64x48 at 128, 48)
    sox, soy = 128, 48
    for px0 in [5, 55]:
        fill_cylinder_x_n(sox + px0, soy + 17, 4, 26, 0.68, 0.30)
    fill_n_rect(sox + 5, soy + 27, 54, 5, 0.0, -0.74, 0.67)
    fill_n_rect(sox + 5, soy + 32, 54, 1, 0.0, -0.10, 0.99)
    fill_n_rect(sox + 5, soy + 33, 54, 1, 0.0, 0.62, 0.78)
    for yy in range(34, 43):
        for xx in range(5, 59):
            nx_p = -0.45 if xx < 8 else (0.45 if xx > 55 else (-0.32 if (xx - 10) % 6 == 0 else (0.32 if (xx - 10) % 6 == 1 else 0.0)))
            set_n(sox + xx, soy + yy, nx_p, 0.58, 0.76)
    for row in range(18):
        ry = soy + 2 + row
        ny_a = (-0.70 + (row / 13.0) * 0.42) if row < 14 else 0.62
        for xx in range(sox + 1, sox + 63):
            stripe_x = ((xx - (sox + 3)) % 6 - 2.5) / 2.5
            edge_curve = ((xx - (sox + 32.0)) / 32.0) * 0.30
            set_n(xx, ry, edge_curve + stripe_x * 0.16, ny_a, 0.70)

    # 4. NPCs (5 sprites, 24x28 at y=176)
    for i in range(5):
        nx0, ny0 = i * 24, 176
        fill_sphere_n(nx0 + 12, ny0 + 8, 6.0, 6.0, 0.76, -0.10)
        fill_cylinder_x_n(nx0 + 5, ny0 + 12, 14, 14, 0.72, 0.22)

    # 5. FIVE 80x96 STARDEW 3/4 TOP-DOWN BUILDINGS at y=208!
    sculpt_stardew_80x96(0, 208, "cabin")
    sculpt_stardew_80x96(80, 208, "timber")
    sculpt_stardew_80x96(160, 208, "greenhouse")
    sculpt_stardew_80x96(240, 208, "smith")
    sculpt_stardew_80x96(320, 208, "emporium")

    # 6. TWO MAJESTIC 48x64 STARDEW TREES at (400, 208) and (448, 208)
    fill_cylinder_x_n(400 + 18, 208 + 36, 12, 22, 0.72, 0.30)
    fill_sphere_n(400 + 24, 208 + 20, 19.0, 16.0, 0.80, -0.22)
    fill_cylinder_x_n(448 + 20, 208 + 46, 8, 13, 0.70, 0.30)
    for cx, by, hw, th in [(24, 50, 19, 14), (24, 39, 16, 13), (24, 29, 13, 12), (24, 19, 10, 11), (24, 11, 6, 9)]:
        for dy in range(th):
            w_row = max(1, hw - (dy * hw) // max(1, th - 1))
            ny_t = -0.48 + (1.0 - dy / max(1.0, float(th - 1))) * 0.52
            for xx in range(cx - w_row - 1, cx + w_row + 1):
                set_n(448 + xx, 208 + by - dy, ((xx - cx) / max(1.0, float(w_row))) * 0.68, ny_t, 0.66)

    return n


def generate_tractor() -> None:
    """
    Hand-crafted 32x24 Stardew Valley 3/4 top-down crimson mini-tractor facing right.
    Features rounded warm-outlined crimson hood with sunlit stripe, brass radiator grille,
    chrome exhaust stack, tilted steering wheel, leather seat, curved rear fender,
    and chunky lugged tractor wheels with golden rims!
    Saves:
      - assets/tiles/tractor.png (32x24)
      - assets/previews/tractor_preview.png (6x zoomed QA)
    """
    t = Canvas(32, 24)
    KR = (92, 22, 20, 255)      # Deep crimson metal outline
    KT = (26, 26, 32, 255)      # Deep tire outline
    KM = (46, 52, 64, 255)      # Brushed steel outline
    KW = (62, 36, 22, 255)      # Leather seat outline
    T0 = (42, 44, 52, 255)      # Tire rubber dark
    T1 = (66, 70, 82, 255)      # Tire tread highlight
    T2 = (94, 98, 112, 255)     # Sunlit top rubber tread
    YM0 = (182, 126, 32, 255)   # Wheel rim shade
    YM1 = (238, 192, 64, 255)   # Wheel rim gold
    YM2 = (254, 232, 134, 255)  # Wheel rim highlight

    # Soft ground contact shadow
    t.ellipse(16.0, 21.8, 13.5, 2.2, SH)

    # Far-side rear wheel peek (true 3/4 depth)
    t.rect(8, 9, 6, 4, KT)
    t.rect(9, 10, 4, 2, T1)

    # Upright chrome exhaust pipe with angled cap
    t.rect(23, 2, 3, 1, KM)
    t.rect(24, 3, 3, 6, KM)
    t.px(24, 2, ST2)
    t.rect(25, 3, 1, 5, ST3)
    t.px(25, 5, ST2)

    # Steering column & 3/4 tilted wheel
    t.rect(14, 5, 3, 4, KM)
    t.px(15, 6, ST2)
    t.rect(12, 4, 5, 2, KM)
    t.rect(13, 4, 3, 1, ST3)
    t.px(13, 5, ST1)
    t.px(15, 5, ST1)

    # Cozy tufted brown leather driver seat
    t.rect(7, 7, 6, 1, KW)
    t.rect(6, 8, 7, 4, KW)
    t.rect(7, 8, 5, 3, W2)
    t.rect(7, 8, 4, 1, W4)
    t.rect(7, 9, 4, 1, W3)
    t.px(11, 10, W1)

    # Rounded crimson tractor hood & engine body
    t.rect(14, 7, 13, 1, KR)
    t.rect(13, 8, 15, 8, KR)
    t.rect(14, 16, 13, 1, KR)
    # Sunlit top hood plane (bright Stardew top bevel!)
    t.rect(14, 8, 13, 2, R3)
    t.rect(15, 8, 10, 1, R4)
    # Mid hood body with warm cream accent stripe
    t.rect(14, 10, 13, 4, R2)
    t.rect(15, 10, 11, 1, CR2)
    # Lower shaded chassis
    t.rect(14, 14, 13, 2, R1)
    t.rect(14, 15, 12, 1, R0)
    # Side engine louver vents (brushed steel)
    t.rect(19, 11, 5, 4, KM)
    t.rect(20, 11, 3, 1, ST2)
    t.rect(20, 13, 3, 1, ST2)
    t.rect(20, 12, 3, 1, ST0)
    # Front radiator brass grille & glowing warm headlight!
    t.rect(27, 9, 2, 4, KR)
    t.px(27, 9, YM2)
    t.px(28, 10, CR2)
    t.px(27, 10, YM1)
    t.px(27, 11, YM0)
    t.rect(26, 12, 2, 3, KM)
    t.px(27, 13, ST2)

    # Curved rear fender / mudguard over big rear tire
    t.rect(5, 10, 10, 1, KR)
    t.rect(4, 11, 12, 6, KR)
    t.rect(5, 11, 10, 2, R3)
    t.rect(6, 11, 7, 1, R4)
    t.rect(5, 13, 10, 3, R2)
    t.rect(5, 15, 10, 1, R1)

    # Big rounded lugged rear tractor wheel (center ~9, 17.5)
    t.rect(6, 12, 6, 11, KT)
    t.rect(5, 13, 8, 9, KT)
    t.rect(4, 14, 10, 7, KT)
    t.rect(6, 13, 6, 9, T0)
    t.rect(5, 14, 8, 7, T0)
    # Sunlit top tire tread & side rubber lugs
    t.rect(6, 13, 6, 2, T1)
    t.rect(7, 13, 4, 1, T2)
    for lx, ly in [(5, 15), (5, 18), (12, 15), (12, 18), (7, 21), (10, 21)]:
        t.px(lx, ly, T1)
    # Golden-yellow rim & brushed steel hubcap
    t.rect(7, 15, 4, 5, YM0)
    t.rect(6, 16, 6, 3, YM0)
    t.rect(7, 15, 4, 4, YM1)
    t.rect(7, 15, 2, 2, YM2)
    t.rect(8, 17, 2, 2, ST2)
    t.px(8, 17, ST3)
    t.px(9, 18, ST0)

    # Front rounded tractor wheel (center ~24.5, 19)
    t.rect(23, 16, 4, 7, KT)
    t.rect(22, 17, 6, 5, KT)
    t.rect(23, 17, 4, 5, T0)
    t.rect(23, 17, 4, 1, T2)
    t.px(22, 19, T1)
    t.px(27, 19, T1)
    t.rect(24, 18, 2, 3, YM1)
    t.px(24, 18, YM2)
    t.px(25, 20, YM0)
    t.px(25, 19, ST2)

    out_tractor = os.path.join(ROOT, "assets", "tiles", "tractor.png")
    t.save_png(out_tractor)

    # 6x zoomed QA preview on warm parchment
    sc = 6
    tp = Canvas(32 * sc, 24 * sc)
    tp.rect(0, 0, 32 * sc, 24 * sc, (242, 224, 186, 255))
    for y in range(24):
        for x in range(32):
            i = (y * 32 + x) * 4
            col = (t.data[i], t.data[i + 1], t.data[i + 2], t.data[i + 3])
            if col[3] > 0:
                tp.rect(x * sc, y * sc, sc, sc, col)
    tp.save_png(os.path.join(ROOT, "assets", "previews", "tractor_preview.png"))
    print(f"Generated {out_tractor} (32x24)")


def main() -> None:
    c = Canvas(W, H)
    draw_terrain(c)
    draw_props(c)
    # Wide 64x48 Player Market Stall stays at (128, 48)
    draw_player_stall_64(c, 128, 48)
    # 5 Villager NPCs stay at y=176..203 (matching our 24x28 Stardew farmer craft!)
    draw_stardew_npc(c, 0, 176, "piero")    # 0: Nonno Piero (Serra / Semi)
    draw_stardew_npc(c, 24, 176, "bruno")   # 1: Mastro Bruno (Fabbro)
    draw_stardew_npc(c, 48, 176, "gina")    # 2: Gina (Emporio)
    draw_stardew_npc(c, 72, 176, "elena")   # 3: Elena (Abitante)
    draw_stardew_npc(c, 96, 176, "marco")   # 4: Marco (Abitante)
    # 5 Brand-new 80x96 Stardew 3/4 Top-Down Buildings at y=208..303!
    draw_stardew_cottage_cabin(c, 0, 208)
    draw_stardew_cottage_timber(c, 80, 208)
    draw_stardew_greenhouse(c, 160, 208)
    draw_stardew_smith(c, 240, 208)
    draw_stardew_emporium(c, 320, 208)
    # 2 Majestic 48x64 Stardew Oak & Pine Trees at (400, 208) & (448, 208)!
    draw_stardew_oak_48x64(c, 400, 208)
    draw_stardew_pine_48x64(c, 448, 208)

    c.save_png(OUT_PATH)
    n = build_normal_map(c)
    n.save_png(OUT_NORMAL_PATH)

    # Save 6x zoomed NPC QA strip on warm parchment for quick visual inspection
    scale = 6
    nw, nh = 5 * 24, 28
    prev = Canvas(nw * scale, nh * scale)
    prev.rect(0, 0, nw * scale, nh * scale, (242, 224, 186, 255))
    for y in range(nh):
        for x in range(nw):
            i = ((176 + y) * W + x) * 4
            col = (c.data[i], c.data[i + 1], c.data[i + 2], c.data[i + 3])
            if col[3] > 0:
                prev.rect(x * scale, y * scale, scale, scale, col)
    prev.save_png(os.path.join(ROOT, "assets", "previews", "village_npcs_preview.png"))
    generate_tractor()
    print(f"Generated {OUT_PATH} and {OUT_NORMAL_PATH} ({W}x{H})")


if __name__ == "__main__":
    main()
