#!/usr/bin/env python3
"""
Authentic Stardew Valley / Eastward 3/4 top-down pixel-art interior atlas for Ortobio House.
Key craft principles (matching Stardew Valley's Emily & Haley's house reference):
  - Soft material-matched colored outlines (deep mahogany, deep brick, deep forest — NEVER harsh black boxes!)
  - Silky low-contrast honey-oak floorboards (wide top-down perspective, calm so furniture pops)
  - True 3/4 top-down depth on every object: wide visible top planes, curved arched bed/fireplace,
    graceful spindle chairs with cushions, richly set dining table, tall bookshelf/pantry,
    arching botanical fern/palm fronds, and diffused warm window & hearth sunlight pools.

Generates:
  - assets/tiles/house_atlas.png (256x160 = 16x10 grid of 16x16 cells)
  - assets/previews/house_room_preview.png (4x zoomed QA mockup of the full 10x11 room)
"""

import math
import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_PATH = os.path.join(ROOT, "assets", "tiles", "house_atlas.png")
PREVIEW_PATH = os.path.join(ROOT, "assets", "previews", "house_room_preview.png")

W, H = 256, 160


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

    def ellipse(self, cx: float, cy: float, rx: float, ry: float, col: tuple[int, int, int, int]) -> None:
        if rx <= 0 or ry <= 0:
            return
        for yy in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for xx in range(int(cx - rx) - 1, int(cx + rx) + 2):
                nx = (xx - cx) / rx
                ny = (yy - cy) / ry
                if nx * nx + ny * ny <= 1.0:
                    self.px(xx, yy, col)

    def blit_from(self, src: "Canvas", sx: int, sy: int, sw: int, sh: int, dx: int, dy: int) -> None:
        for yy in range(sh):
            for xx in range(sw):
                si = ((sy + yy) * src.w + (sx + xx)) * 4
                col = (src.data[si], src.data[si + 1], src.data[si + 2], src.data[si + 3])
                if col[3] > 0:
                    self.px(dx + xx, dy + yy, col)

    def scale_nearest(self, factor: int) -> "Canvas":
        out = Canvas(self.w * factor, self.h * factor)
        for y in range(self.h):
            for x in range(self.w):
                si = (y * self.w + x) * 4
                col = (src_r := self.data[si], self.data[si + 1], self.data[si + 2], self.data[si + 3])
                if col[3] > 0:
                    out.rect(x * factor, y * factor, factor, factor, col)
        return out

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


# ---------------------------------------------------------------------------
# Authentic Stardew Valley Warm Interior Palette (material-matched outlines!)
# ---------------------------------------------------------------------------
OW = (68, 34, 20, 255)      # Warm mahogany wood outline (NOT black!)
OB = (74, 28, 24, 255)      # Deep brick/crimson outline
OG = (26, 58, 28, 255)      # Deep botanical forest outline
OS = (54, 48, 44, 255)      # Soft iron/stone outline
SH = (46, 22, 12, 78)       # Warm transparent wood-floor contact shadow
SH_DEEP = (34, 16, 10, 112)

# Silky low-contrast Stardew Honey-Oak Floorboards (gentle 14-20 step shifts — zero barcode!)
F0 = (164, 112, 62, 255)    # Soft warm plank seam
F1 = (182, 128, 74, 255)    # Slightly shaded oak
F2 = (194, 140, 84, 255)    # Base warm honey-oak
F3 = (205, 152, 94, 255)    # Sunlit oak plank
F4 = (216, 165, 106, 255)   # Subtle plank catch-light

# Warm Mahogany & Carved Oak Furniture (6 smooth tones like Stardew beds/tables!)
M0 = (82, 36, 24, 255)      # Deep mahogany shadow
M1 = (114, 52, 32, 255)     # Rich mahogany
M2 = (146, 72, 42, 255)     # Mid warm chestnut
M3 = (176, 98, 56, 255)     # Warm oak highlight
M4 = (204, 132, 78, 255)    # Sunlit wood top plane
M5 = (226, 164, 106, 255)   # Top bevel specular

# Warm Cream Cottage Wallpaper (soft striped botanical tone)
WP0 = (212, 192, 156, 255)
WP1 = (232, 216, 182, 255)
WP2 = (244, 232, 204, 255)
WP_S = (188, 166, 130, 255)

# Stardew Crimson Bedspread & Ornate Rug
R0 = (96, 22, 28, 255)
R1 = (138, 32, 36, 255)
R2 = (178, 44, 44, 255)
R3 = (212, 68, 58, 255)
R4 = (234, 104, 84, 255)
RG0 = (188, 136, 56, 255)
RG1 = (228, 182, 88, 255)
RG2 = (248, 222, 140, 255)

# Stardew Warm Brick Fireplace (rich terracotta-crimson masonry)
MORT = (94, 46, 36, 255)
BR0 = (112, 46, 36, 255)
BR1 = (146, 62, 46, 255)
BR2 = (178, 82, 58, 255)
BR3 = (204, 108, 76, 255)
BR4 = (224, 138, 102, 255)

# Fire & Warm Lamp Glow
FI0 = (204, 56, 22, 255)
FI1 = (242, 122, 32, 255)
FI2 = (254, 202, 68, 255)
FI3 = (255, 246, 198, 255)

# Lush Stardew Botanical Foliage (5 harmonious leaf shades)
G0 = (36, 78, 34, 255)
G1 = (58, 114, 46, 255)
G2 = (92, 152, 58, 255)
G3 = (136, 190, 82, 255)
G4 = (182, 222, 120, 255)

# Soft Warm Linen, Ceramics & Chair Cushions (Teal-Blue & Sage like Stardew kitchen!)
CR0 = (186, 168, 142, 255)
CR1 = (218, 204, 180, 255)
CR2 = (240, 232, 212, 255)
CR3 = (252, 248, 236, 255)
TL0 = (44, 92, 122, 255)
TL1 = (70, 128, 160, 255)
TL2 = (112, 168, 196, 255)
SG0 = (78, 116, 74, 255)
SG1 = (114, 152, 98, 255)
SG2 = (152, 186, 130, 255)
SKY0 = (158, 212, 242, 255)
SKY1 = (216, 240, 252, 255)
SKY2 = (252, 248, 228, 255)
IRON0 = (72, 74, 84, 255)
IRON1 = (116, 122, 136, 255)


def draw_floor_tiles(c: Canvas) -> None:
    # (0..3, 0): Silky Stardew Honey-Oak Floorboards (gentle 8px horizontal planks, ultra-calm!)
    plank_tones = [(F2, F3), (F3, F2), (F2, F1), (F1, F2)]
    butt_x = [(4, 12), (10, 2), (7, 14), (1, 9)]
    for v in range(4):
        ox = v * 16
        for p in range(2):
            py0 = p * 8
            base = plank_tones[v][p]
            hi = F4 if base == F3 else (F3 if base == F2 else F2)
            lo = F1 if base != F1 else F0
            c.rect(ox, py0, 16, 8, base)
            c.rect(ox, py0, 16, 1, F0)         # soft warm horizontal seam
            c.rect(ox, py0 + 1, 16, 1, hi)     # delicate upper sheen
            c.rect(ox, py0 + 7, 16, 1, lo)     # subtle underside bevel
            jx = butt_x[v][p]
            c.rect(ox + jx, py0 + 1, 1, 6, F0) # soft staggered plank joint
            # Ultra-subtle silky wood sheen (zero repeating dark dashes!)
            if (v + p) % 2 == 0:
                gx = (jx + 5) % 12
                c.rect(ox + gx, py0 + 4, 2, 1, hi)

    # (4, 0): Stardew Ornate Crimson Woven Rug Center (rich subtle damask, zero harsh lines!)
    ox = 4 * 16
    c.rect(ox, 0, 16, 16, R1)
    for y in range(16):
        for x in range(16):
            if (x + y) % 4 == 0:
                c.px(ox + x, y, R0)
            elif (x - y) % 6 == 0:
                c.px(ox + x, y, R2)
    # Subtle golden-rose woven floral diamond
    for d in range(4):
        c.px(ox + 7 - d, 4 + d, R3)
        c.px(ox + 8 + d, 4 + d, R3)
        c.px(ox + 7 - d, 11 - d, R3)
        c.px(ox + 8 + d, 11 - d, R3)
    c.rect(ox + 7, 7, 2, 2, RG0)

    # (5, 0): Stardew Crimson Rug Outer Weave
    ox = 5 * 16
    c.rect(ox, 0, 16, 16, R1)
    for y in range(16):
        for x in range(16):
            if (x + y) % 4 == 0:
                c.px(ox + x, y, R0)
            elif (x + y) % 4 == 2:
                c.px(ox + x, y, R2)

    # (6, 0): Warm Terracotta Brick Hearth Pad (soft colored mortar, seamless!)
    ox = 6 * 16
    c.rect(ox, 0, 16, 16, MORT)
    c.rect(ox, 0, 16, 1, OB)
    c.rect(ox, 15, 16, 1, OB)
    for row in range(3):
        ry = 1 + row * 5
        shift = 0 if row % 2 == 0 else 4
        for bi in range(-1, 4):
            bx = bi * 8 + shift
            for xx in range(max(0, bx), min(16, bx + 7)):
                c.px(ox + xx, ry, BR3 if (row + bi) % 2 == 0 else BR2)
                c.px(ox + xx, ry + 1, BR2)
                c.px(ox + xx, ry + 2, BR1)
                c.px(ox + xx, ry + 3, BR0)

    # (7, 0): Cozy Braided Cottage Doormat (rounded Stardew corners!)
    ox = 7 * 16
    c.rect(ox + 1, 2, 14, 12, OW)
    c.rect(ox + 2, 1, 12, 14, OW)
    c.rect(ox + 2, 2, 12, 12, M3)
    c.box(ox + 3, 3, 10, 10, M4)
    c.rect(ox + 4, 4, 8, 8, M2)
    for y in range(5, 11, 2):
        c.rect(ox + 5, y, 6, 1, M3)
    c.rect(ox + 7, 7, 2, 2, RG1)

    # (8, 0): Soft Diffused Stardew Sunlight Pool on Floor (feathered oval glow, NO hard grid!)
    ox = 8 * 16
    for y in range(16):
        for x in range(16):
            dx = (x - 7.5) / 8.5
            dy = (y - 6.0) / 10.5
            dist = math.sqrt(dx * dx + dy * dy)
            if dist < 1.0:
                a = int(round((1.0 - dist * dist) * 68))
                if a > 4:
                    c.px(ox + x, y, (255, 244, 190, a))


def draw_wall_tiles(c: Canvas) -> None:
    y0 = 16
    # (0, 1): Warm Soft Striped Cottage Wallpaper (subtle Stardew damask)
    c.rect(0, y0, 16, 16, WP1)
    c.rect(0, y0, 16, 2, WP_S)  # soft ceiling cove shadow
    for x in range(0, 16, 4):
        c.rect(x, y0 + 2, 1, 14, WP0)
        c.rect(x + 2, y0 + 2, 1, 14, WP2)
    for cx, cy in [(4, 7), (12, 7), (8, 12)]:
        c.px(cx, y0 + cy, WP_S)
        c.px(cx - 1, y0 + cy, WP0)
        c.px(cx + 1, y0 + cy, WP0)

    # (1, 1): Warm Mahogany/Cedar Vertical Wainscoting (matches Stardew's cozy wooden wall trim!)
    ox = 16
    c.rect(ox, y0, 16, 16, M1)
    c.rect(ox, y0, 16, 1, OW)
    c.rect(ox, y0 + 1, 16, 1, M4)  # top rail sheen
    c.rect(ox, y0 + 2, 16, 1, M2)
    c.rect(ox, y0 + 3, 16, 1, M0)
    for x in range(0, 16, 4):
        c.rect(ox + x, y0 + 4, 1, 9, M0)
        c.rect(ox + x + 1, y0 + 4, 1, 9, M3)
        c.rect(ox + x + 2, y0 + 4, 1, 9, M2)
        c.rect(ox + x + 3, y0 + 4, 1, 9, M1)
    c.rect(ox, y0 + 13, 16, 2, M0)
    c.rect(ox, y0 + 15, 16, 1, OW)

    # (8, 1): Framed Pastoral Landscape Painting (soft mahogany gilt frame + shadow)
    ox = 8 * 16
    c.rect(ox + 2, y0 + 13, 12, 2, SH)
    c.rect(ox + 1, y0 + 2, 14, 11, OW)
    c.rect(ox + 2, y0 + 3, 12, 9, M3)
    c.box(ox + 2, y0 + 3, 12, 9, RG0)
    c.rect(ox + 3, y0 + 4, 10, 7, SKY0)
    c.rect(ox + 3, y0 + 4, 10, 3, SKY1)
    c.rect(ox + 4, y0 + 5, 3, 1, CR3)
    c.rect(ox + 3, y0 + 8, 10, 3, G1)
    c.rect(ox + 4, y0 + 7, 5, 2, G2)
    c.rect(ox + 9, y0 + 6, 3, 3, G0)
    c.px(ox + 10, y0 + 7, G3)

    # (9, 1): Stepped Stardew Brick Chimney Stack extending above north wall
    ox = 9 * 16
    c.rect(ox + 1, y0 + 1, 14, 15, OB)
    c.rect(ox + 2, y0 + 2, 12, 14, MORT)
    c.rect(ox, y0, 16, 4, OB)
    c.rect(ox + 1, y0 + 1, 14, 2, BR3)
    c.rect(ox + 2, y0 + 1, 12, 1, BR4)
    for row in range(3):
        ry = y0 + 4 + row * 4
        sh = 0 if row % 2 == 0 else 3
        for bi in range(-1, 3):
            bx = ox + 2 + bi * 6 + sh
            for xx in range(max(ox + 2, bx), min(ox + 14, bx + 5)):
                c.px(xx, ry, BR3 if (row + bi) % 2 == 0 else BR2)
                c.px(xx, ry + 1, BR1)
                c.px(xx, ry + 2, BR0)


def draw_wall_fixtures(c: Canvas) -> None:
    # (0..1, 2..3): Stardew Glowing Cottage Window with Soft Sage Curtains & Warm Sky View (32x32)
    ox, oy = 0, 32
    # Warm curtain rod
    c.rect(ox + 1, oy + 1, 30, 3, OW)
    c.rect(ox + 2, oy + 2, 28, 1, M4)
    c.px(ox + 2, oy + 2, RG1)
    c.px(ox + 29, oy + 2, RG1)
    # Softly shaded oak window frame (NO black inner boxes!)
    c.rect(ox + 3, oy + 3, 26, 24, OW)
    c.rect(ox + 4, oy + 4, 24, 22, M3)
    c.rect(ox + 5, oy + 5, 22, 20, M1)
    # Luminous Stardew sunlit panes (bright diffused warm sky + soft green hills!)
    for px0, py0 in [(6, 6), (17, 6), (6, 15), (17, 15)]:
        c.rect(ox + px0, oy + py0, 9, 8, SKY1)
        if py0 == 6:
            c.rect(ox + px0 + 1, oy + py0 + 1, 7, 6, CR3)
            c.rect(ox + px0 + 2, oy + py0 + 2, 5, 4, SKY2)
        else:
            c.rect(ox + px0 + 1, oy + py0 + 1, 7, 4, SKY2)
            c.rect(ox + px0, oy + py0 + 5, 9, 3, G2)
            c.rect(ox + px0 + 2, oy + py0 + 4, 5, 2, G3)
    # Gentle warm crossbars
    c.rect(ox + 15, oy + 5, 2, 20, M3)
    c.rect(ox + 15, oy + 5, 1, 20, M4)
    c.rect(ox + 5, oy + 14, 22, 2, M3)
    c.rect(ox + 5, oy + 14, 22, 1, M4)
    # Soft tied-back sage curtains with colored dark-sage outlines (not black!)
    for side in (-1, 1):
        for dy in range(21):
            yy = oy + 4 + dy
            cw = 5 if dy < 9 else (4 if dy < 12 else (3 if dy < 15 else 4))
            cx0 = (ox + 3) if side == -1 else (ox + 29 - cw)
            c.rect(cx0 - 1, yy, cw + 2, 1, OG)
            c.rect(cx0, yy, cw, 1, SG1)
            c.px(cx0 if side == -1 else cx0 + cw - 1, yy, SG0)
            c.px(cx0 + (1 if side == -1 else 0), yy, SG2)
            if dy == 13:
                c.rect(cx0, yy, cw, 1, RG1)
    # 3/4 projecting sunlit oak sill + cast shadow
    c.rect(ox + 2, oy + 25, 28, 4, OW)
    c.rect(ox + 3, oy + 26, 26, 1, M5)
    c.rect(ox + 3, oy + 27, 26, 1, M2)
    c.rect(ox + 3, oy + 29, 26, 2, SH)

    # (2, 2..3): Sleek Vintage Brass & Mahogany Round Wall Barometer (16x32)
    ox, oy = 32, 32
    c.rect(ox + 6, oy + 5, 4, 2, OW)
    c.rect(ox + 7, oy + 5, 2, 2, RG1)
    c.rect(ox + 5, oy + 7, 6, 18, OW)
    c.rect(ox + 6, oy + 8, 4, 16, M1)
    c.rect(ox + 7, oy + 8, 2, 16, M3)
    # Circular brass bezel
    for dy in range(-5, 6):
        for dx in range(-5, 6):
            d2 = dx * dx + dy * dy
            if d2 <= 26:
                c.px(ox + 8 + dx, oy + 17 + dy, OW)
    for dy in range(-4, 5):
        for dx in range(-4, 5):
            d2 = dx * dx + dy * dy
            if d2 <= 17:
                c.px(ox + 8 + dx, oy + 17 + dy, RG1 if dy < 1 else RG0)
            if d2 <= 10:
                c.px(ox + 8 + dx, oy + 17 + dy, CR2 if dy > -2 else CR3)
    c.px(ox + 8, oy + 15, TL0)
    c.px(ox + 8, oy + 16, TL0)
    c.px(ox + 8, oy + 17, OW)
    c.px(ox + 9, oy + 16, R2)
    c.rect(ox + 6, oy + 24, 4, 2, RG0)
    c.rect(ox + 7, oy + 24, 2, 1, RG2)

    # (3..4, 2..3): Authentic Stardew Arched Terracotta-Brick Fireplace (32x32 — like hallway hearth!)
    ox, oy = 48, 32
    # Stepped tapering brick shoulders at top (y=1..7)
    c.rect(ox + 5, oy + 1, 22, 6, OB)
    c.rect(ox + 6, oy + 2, 20, 5, MORT)
    for xx in range(6, 26, 5):
        c.rect(ox + xx, oy + 2, 4, 2, BR2)
        c.rect(ox + xx, oy + 2, 4, 1, BR3)
    # Main wide brick hearth body (y=7..31)
    c.rect(ox + 1, oy + 6, 30, 26, OB)
    c.rect(ox + 2, oy + 7, 28, 24, MORT)
    for row in range(6):
        ry = oy + 7 + row * 4
        shift = 0 if row % 2 == 0 else 3
        for bi in range(-1, 5):
            bx = ox + 2 + bi * 6 + shift
            for xx in range(max(ox + 2, bx), min(ox + 30, bx + 5)):
                c.px(xx, ry, BR3 if (row + bi) % 2 == 0 else BR2)
                c.px(xx, ry + 1, BR2 if (row + bi) % 3 == 0 else BR1)
                c.px(xx, ry + 2, BR0)
    # Projecting 3/4 mahogany mantelpiece with subtle highlight & cast shadow
    c.rect(ox, oy + 8, 32, 5, OW)
    c.rect(ox + 1, oy + 9, 30, 2, M4)
    c.rect(ox + 1, oy + 9, 30, 1, M5)
    c.rect(ox + 1, oy + 11, 30, 1, M1)
    c.rect(ox + 2, oy + 13, 28, 2, SH_DEEP)
    # Cozy brass candle & tiny green pot on mantle top (soft colored outlines!)
    c.rect(ox + 4, oy + 5, 3, 4, OW)
    c.rect(ox + 5, oy + 6, 1, 3, CR3)
    c.px(ox + 5, oy + 4, FI2)
    c.rect(ox + 24, oy + 6, 4, 3, OB)
    c.rect(ox + 25, oy + 7, 2, 2, BR3)
    c.rect(ox + 24, oy + 4, 4, 2, G2)
    c.px(ox + 25, oy + 4, G4)
    # Deep curved brick arch opening
    c.rect(ox + 7, oy + 17, 18, 14, OB)
    c.rect(ox + 9, oy + 15, 14, 3, OB)
    c.rect(ox + 11, oy + 14, 10, 2, OB)
    c.rect(ox + 8, oy + 18, 16, 12, (32, 14, 12, 255))
    c.rect(ox + 10, oy + 16, 12, 3, (44, 18, 14, 255))
    # Glowing ember bed + crossed firewood logs
    c.rect(ox + 9, oy + 27, 14, 3, FI0)
    c.rect(ox + 11, oy + 27, 10, 2, FI1)
    c.rect(ox + 10, oy + 25, 12, 3, M1)
    c.rect(ox + 11, oy + 25, 10, 1, M3)

    # (5..7, 2): 3 vivid animated fireplace flame frames (16x16 each)
    flame_frames = [
        [(5, 11, 6, 4, FI0), (6, 8, 4, 6, FI1), (7, 5, 2, 7, FI2), (7, 9, 2, 3, FI3), (3, 12, 3, 3, FI0), (11, 11, 3, 4, FI1), (4, 6, 1, 1, FI2)],
        [(4, 11, 8, 4, FI0), (5, 7, 6, 7, FI1), (7, 4, 3, 7, FI2), (7, 8, 2, 3, FI3), (10, 9, 3, 5, FI0), (3, 10, 2, 4, FI1), (11, 5, 1, 1, FI2)],
        [(5, 10, 6, 5, FI0), (6, 7, 5, 6, FI1), (8, 5, 2, 6, FI2), (8, 8, 2, 3, FI3), (3, 11, 3, 4, FI1), (11, 12, 2, 3, FI0), (6, 4, 1, 1, FI3)],
    ]
    for fi, shapes in enumerate(flame_frames):
        fx = (5 + fi) * 16
        fy = 32
        for sx, sy, sw, sh, col in shapes:
            c.rect(fx + sx, fy + sy, sw, sh, col)

    # (8, 2): 3/4 Top-Down Mahogany Wall Shelf with Books & Trailing Ivy (16x16)
    ox, oy = 8 * 16, 32
    c.rect(ox + 1, oy + 14, 14, 2, SH)
    c.rect(ox + 1, oy + 10, 14, 4, OW)
    c.rect(ox + 2, oy + 11, 12, 1, M4)
    c.rect(ox + 2, oy + 12, 12, 1, M2)
    c.rect(ox + 2, oy + 13, 2, 2, OW)
    c.rect(ox + 12, oy + 13, 2, 2, OW)
    # Colorful tiny books + trailing plant (soft colored outlines!)
    c.rect(ox + 2, oy + 5, 3, 6, OB)
    c.rect(ox + 3, oy + 6, 1, 4, R2)
    c.rect(ox + 4, oy + 6, 3, 5, OW)
    c.rect(ox + 5, oy + 7, 1, 3, TL1)
    c.rect(ox + 9, oy + 6, 4, 5, OB)
    c.rect(ox + 10, oy + 7, 2, 3, BR3)
    c.rect(ox + 8, oy + 3, 6, 4, OG)
    c.rect(ox + 9, oy + 3, 4, 3, G2)
    c.px(ox + 10, oy + 3, G4)
    c.rect(ox + 12, oy + 6, 2, 5, G1)
    c.px(ox + 13, oy + 8, G3)


def draw_furniture(c: Canvas) -> None:
    y0 = 64  # Row 4

    # (0..1, 4..6): Stardew Valley Curved Mahogany Farmhouse Bed BASE (32x48 — like top-right bed in reference!)
    ox, oy = 0, y0
    c.ellipse(ox + 16, oy + 44, 15.0, 3.5, SH)
    # Curved arched mahogany headboard (graceful swooping silhouette, warm OW outline!)
    for dx in range(-12, 13):
        arch = int(round(3.0 * (1.0 - (dx / 12.0) ** 2)))
        top_y = oy + 4 - arch
        c.rect(ox + 16 + dx, top_y, 1, 14 + arch, OW)
        c.rect(ox + 16 + dx, top_y + 1, 1, 12 + arch, M1)
        c.px(ox + 16 + dx, top_y + 1, M4)
        c.px(ox + 16 + dx, top_y + 2, M3)
        if abs(dx) < 9:
            c.rect(ox + 16 + dx, oy + 7, 1, 6, M2)
            if abs(dx) < 5:
                c.rect(ox + 16 + dx, oy + 8, 1, 4, M3)
    # Turned mahogany headboard posts with warm brass/wood finials
    for px0 in (1, 26):
        c.rect(ox + px0, oy + 2, 5, 16, OW)
        c.rect(ox + px0 + 1, oy + 3, 3, 2, M5)
        c.rect(ox + px0 + 1, oy + 5, 3, 12, M2)
        c.rect(ox + px0 + 1, oy + 5, 1, 12, M4)
    # Softly shaded mattress framed by mahogany side rails
    c.rect(ox + 2, oy + 16, 28, 28, OW)
    c.rect(ox + 3, oy + 17, 26, 24, M1)
    c.rect(ox + 4, oy + 17, 24, 22, CR1)
    c.rect(ox + 5, oy + 18, 22, 20, CR2)
    # Two plump, softly shaded rounded pillows (NO harsh black boxes!)
    for plx in (5, 16):
        c.rect(ox + plx, oy + 15, 11, 8, M2)  # soft warm outline!
        c.rect(ox + plx + 1, oy + 15, 9, 8, CR0)
        c.rect(ox + plx + 1, oy + 16, 9, 6, CR2)
        c.rect(ox + plx + 2, oy + 16, 7, 3, CR3)
        c.rect(ox + plx + 2, oy + 21, 7, 1, CR0)
        # Subtle warm golden floral stripe on pillowcase (like reference!)
        c.px(ox + plx + 5, oy + 18, RG1)
    c.rect(ox + 2, oy + 37, 28, 8, OW)
    c.rect(ox + 3, oy + 38, 26, 6, M1)

    # (2..3, 4..6): Stardew Plush Draped Crimson Bedspread + Curved Mahogany Footboard (32x48)
    ox, oy = 32, y0
    # Soft curved cream sheet cuff (soft warm edge, zero black box!)
    c.rect(ox + 4, oy + 22, 24, 4, CR0)
    c.rect(ox + 4, oy + 23, 24, 2, CR3)
    c.rect(ox + 5, oy + 22, 22, 1, CR2)
    # Plush crimson blanket draping smoothly over the mattress (like top-right bed in reference!)
    c.rect(ox + 3, oy + 25, 26, 13, OB)
    c.rect(ox + 4, oy + 26, 24, 11, R2)
    # Warm sunlit dome across top center of blanket, deeper crimson along tucked sides
    c.rect(ox + 6, oy + 26, 20, 8, R3)
    c.rect(ox + 9, oy + 26, 14, 5, R4)
    c.rect(ox + 4, oy + 26, 2, 11, R1)
    c.rect(ox + 26, oy + 26, 2, 11, R1)
    c.rect(ox + 4, oy + 35, 24, 2, R1)
    # Delicate golden embroidered trim stripe near bottom of quilt
    c.rect(ox + 5, oy + 33, 22, 2, RG0)
    for gx0 in range(6, 26, 3):
        c.px(ox + gx0, oy + 33, RG2)
    # Curved arched mahogany footboard (matching headboard — signature Stardew bed!)
    for dx in range(-12, 13):
        arch = int(round(2.6 * (1.0 - (dx / 12.0) ** 2)))
        top_y = oy + 37 - arch
        c.rect(ox + 16 + dx, top_y, 1, 8 + arch, OW)
        c.rect(ox + 16 + dx, top_y + 1, 1, 6 + arch, M1)
        c.px(ox + 16 + dx, top_y + 1, M4)
        c.px(ox + 16 + dx, top_y + 2, M3)
        if abs(dx) < 8:
            c.rect(ox + 16 + dx, oy + 39, 1, 3, M2)
    for px0 in (1, 27):
        c.rect(ox + px0, oy + 34, 4, 12, OW)
        c.rect(ox + px0 + 1, oy + 35, 2, 2, M5)
        c.rect(ox + px0 + 1, oy + 37, 2, 8, M2)
        c.rect(ox + px0 + 1, oy + 37, 1, 8, M4)

    # (4..5, 4..5): Stardew 3/4 Dining Table with Delicate Dinnerware (32x32 — like kitchen table in reference!)
    ox, oy = 64, y0
    c.ellipse(ox + 16, oy + 27, 14.5, 4.0, SH)
    # Slender tapered legs (4 legs showing true 3/4 depth!)
    for rlx in [6, 23]:
        c.rect(ox + rlx, oy + 20, 3, 7, OW)
        c.rect(ox + rlx + 1, oy + 20, 1, 6, M0)
    for lx in [3, 25]:
        c.rect(ox + lx, oy + 19, 4, 11, OW)
        c.rect(ox + lx + 1, oy + 19, 2, 10, M2)
        c.rect(ox + lx + 1, oy + 20, 1, 9, M3)
    # Deep 3/4 warm oak tabletop (y=4..18) + recessed apron
    c.rect(ox + 1, oy + 4, 30, 17, OW)
    c.rect(ox + 2, oy + 5, 28, 12, M3)
    c.rect(ox + 2, oy + 5, 28, 2, M4)
    c.rect(ox + 3, oy + 5, 26, 1, M5)
    for py_l in (9, 13):
        c.rect(ox + 2, oy + py_l, 28, 1, M2)
    c.rect(ox + 2, oy + 17, 28, 3, M1)
    c.rect(ox + 2, oy + 17, 28, 1, M4)  # bright front table lip
    # Delicate Stardew table setting (NO black boxes! Soft ceramic plates, central bowl & bread!)
    # Left & right placemats + ceramic plates
    for plx in (4, 21):
        c.rect(ox + plx, oy + 8, 7, 7, TL1)
        c.rect(ox + plx + 1, oy + 9, 5, 5, CR2)
        c.rect(ox + plx + 2, oy + 10, 3, 3, CR3)
        c.px(ox + plx + 3, oy + 11, CR1)
    # Central cream ceramic bowl & golden bread loaf (just like Emily/Haley's kitchen table!)
    c.rect(ox + 13, oy + 7, 6, 5, CR0)
    c.rect(ox + 14, oy + 7, 4, 4, CR3)
    c.rect(ox + 14, oy + 8, 4, 2, CR2)
    c.rect(ox + 13, oy + 13, 5, 3, M4)
    c.rect(ox + 14, oy + 13, 3, 2, RG2)

    # (6, 4..5): Graceful Stardew 3/4 Cottage Chair facing Right with Teal Cushion (16x24 — like reference!)
    ox, oy = 96, y0
    c.ellipse(ox + 8, oy + 20, 6.0, 2.5, SH)
    # Slim rear leg
    c.rect(ox + 10, oy + 14, 3, 6, OW)
    c.rect(ox + 11, oy + 14, 1, 5, M0)
    # Slender arched backrest with open wood spindles (light & graceful!)
    c.rect(ox + 2, oy + 2, 4, 19, OW)
    c.rect(ox + 3, oy + 3, 2, 17, M2)
    c.rect(ox + 3, oy + 3, 2, 3, M4)
    c.px(ox + 3, oy + 3, M5)
    # Plush 3/4 teal-blue seat cushion + warm oak frame
    c.rect(ox + 5, oy + 11, 9, 6, OW)
    c.rect(ox + 6, oy + 12, 7, 3, TL1)
    c.rect(ox + 7, oy + 12, 5, 1, TL2)
    c.rect(ox + 6, oy + 15, 7, 1, M2)
    # Slim front leg
    c.rect(ox + 10, oy + 16, 3, 6, OW)
    c.rect(ox + 11, oy + 16, 1, 5, M3)

    # (7, 4..5): Graceful Stardew 3/4 Cottage Chair facing Left with Teal Cushion (16x24)
    ox, oy = 112, y0
    c.ellipse(ox + 8, oy + 20, 6.0, 2.5, SH)
    c.rect(ox + 3, oy + 14, 3, 6, OW)
    c.rect(ox + 4, oy + 14, 1, 5, M0)
    c.rect(ox + 10, oy + 2, 4, 19, OW)
    c.rect(ox + 11, oy + 3, 2, 17, M2)
    c.rect(ox + 11, oy + 3, 2, 3, M4)
    c.px(ox + 11, oy + 3, M5)
    c.rect(ox + 2, oy + 11, 9, 6, OW)
    c.rect(ox + 3, oy + 12, 7, 3, TL1)
    c.rect(ox + 4, oy + 12, 5, 1, TL2)
    c.rect(ox + 3, oy + 15, 7, 1, M2)
    c.rect(ox + 3, oy + 16, 3, 6, OW)
    c.rect(ox + 4, oy + 16, 1, 5, M3)

    # (8, 4..5): Stardew Bedside Nightstand + Soft Pleated Table Lamp (16x32 — like reference!)
    ox, oy = 128, y0
    c.ellipse(ox + 8, oy + 28, 6.5, 2.5, SH)
    c.rect(ox + 1, oy + 14, 14, 15, OW)
    c.rect(ox + 2, oy + 15, 12, 5, M4)  # bright wide 3/4 top surface!
    c.rect(ox + 2, oy + 15, 12, 1, M5)
    c.rect(ox + 2, oy + 20, 12, 1, M0)  # subtle overhang shadow
    c.rect(ox + 2, oy + 21, 12, 7, M2)
    c.box(ox + 3, oy + 22, 10, 5, M0)
    c.rect(ox + 4, oy + 23, 8, 3, M3)
    c.rect(ox + 7, oy + 24, 2, 1, RG2)  # brass knob
    # Graceful flared Stardew pleated lamp (warm glowing cream-peach shade!)
    c.rect(ox + 6, oy + 12, 4, 4, OW)
    c.rect(ox + 7, oy + 12, 2, 3, M3)
    c.rect(ox + 5, oy + 4, 6, 2, M2)
    c.rect(ox + 4, oy + 6, 8, 3, M2)
    c.rect(ox + 3, oy + 9, 10, 4, M2)
    c.rect(ox + 6, oy + 5, 4, 2, CR3)
    c.rect(ox + 5, oy + 7, 6, 2, FI3)
    c.rect(ox + 4, oy + 9, 8, 3, FI2)
    c.rect(ox + 5, oy + 9, 6, 2, FI3)
    # Pleat shadows
    c.px(ox + 6, oy + 10, FI1)
    c.px(ox + 9, oy + 10, FI1)

    # (9, 4..5): Lush Stardew Potted Palm (16x32 — true sweeping diagonal palm fronds, strictly inside 16x32!)
    ox, oy = 144, y0
    c.ellipse(ox + 8, oy + 28, 6.0, 2.5, SH)
    # Round warm terracotta pot showing 3/4 oval soil top
    c.rect(ox + 4, oy + 21, 8, 8, OB)
    c.rect(ox + 3, oy + 18, 10, 4, OB)
    c.rect(ox + 4, oy + 19, 8, 1, M0)
    c.rect(ox + 4, oy + 20, 8, 2, BR3)
    c.rect(ox + 5, oy + 22, 6, 6, BR2)
    c.rect(ox + 5, oy + 22, 2, 6, BR3)
    c.rect(ox + 9, oy + 22, 2, 6, BR1)
    # Slender woody palm stem rising from soil (y=11..19)
    c.rect(ox + 6, oy + 12, 4, 7, OW)
    c.rect(ox + 7, oy + 12, 2, 7, M2)
    c.rect(ox + 7, oy + 13, 1, 6, M4)
    # Sweeping arching diagonal palm fronds drawn via pixel-exact curves (clamped inside 1..14!)
    frond_pts = [
        # Center upright spear frond
        [(7, 11), (7, 9), (7, 7), (8, 5), (8, 3), (8, 2)],
        # Upper-left graceful arching frond
        [(7, 10), (6, 8), (5, 6), (4, 5), (3, 5), (2, 6)],
        # Upper-right graceful arching frond
        [(8, 10), (9, 8), (10, 6), (11, 5), (12, 5), (13, 6)],
        # Wide left drooping frond
        [(7, 12), (5, 11), (4, 11), (3, 12), (2, 13), (1, 14)],
        # Wide right drooping frond
        [(8, 12), (10, 11), (11, 11), (12, 12), (13, 13), (14, 14)],
        # Lower front-left & front-right frond tips
        [(6, 13), (5, 14), (4, 16), (3, 17)],
        [(9, 13), (10, 14), (11, 16), (12, 17)],
    ]
    # 1) Soft deep forest outline pass (strictly clipped to local x in 0..15)
    for curve in frond_pts:
        for fx, fy in curve:
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    lx = fx + dx
                    ly = fy + dy
                    if 0 <= lx < 16 and 0 <= ly < 32:
                        c.px(ox + lx, oy + ly, OG)
    # 2) Rich mid-green frond blades
    for ci, curve in enumerate(frond_pts):
        for pi, (fx, fy) in enumerate(curve):
            col = G1 if pi == len(curve) - 1 else (G3 if (pi in (1, 2) and ci < 3) else G2)
            c.px(ox + fx, oy + fy, col)
            if fy > 2 and pi < len(curve) - 1:
                c.px(ox + fx, oy + fy - 1, G3 if ci < 3 else G2)
    # 3) Sunlit leaf crown highlights
    for hx, hy in [(8, 4), (5, 6), (10, 6), (4, 11), (11, 11), (7, 9)]:
        c.px(ox + hx, oy + hy, G4)

    # (10, 4..5): Stardew Tall Cozy Bookshelf / Cottage Pantry (16x32 — colorful books & jars like reference!)
    ox, oy = 160, y0
    c.rect(ox + 1, oy + 27, 14, 4, SH)
    # Full-height warm mahogany bookcase (y=2..28) with 3/4 top cap & 3 colorful shelves!
    c.rect(ox + 1, oy + 2, 14, 27, OW)
    c.rect(ox + 2, oy + 3, 12, 3, M4)   # 3/4 top cap surface!
    c.rect(ox + 2, oy + 3, 12, 1, M5)
    c.rect(ox + 2, oy + 6, 12, 22, M2)
    # 3 recessed shelves filled with tiny colorful Stardew book spines & ceramic jar!
    shelf_rows = [
        (7, [R2, R3, TL1, RG1, G2, TL0, R1, M4, G1, TL2]),
        (14, [TL1, RG1, R2, R1, M4, G2, TL2, RG0, R3, TL0]),
        (21, [G2, G1, R2, TL1, RG1, M3, R3, TL0, G2, R1]),
    ]
    for sy, colors in shelf_rows:
        c.rect(ox + 3, oy + sy, 10, 5, M0)     # dark shelf interior shadow
        for bi, bc in enumerate(colors):
            bh = 4 if (bi + sy) % 3 != 0 else 3
            c.rect(ox + 3 + bi, oy + sy + (5 - bh), 1, bh, bc)
        c.rect(ox + 2, oy + sy + 5, 12, 2, M3) # shelf plank front edge
        c.rect(ox + 2, oy + sy + 5, 12, 1, M4)

    # (11, 4): Chunky 3/4 Oak Harvest Barrel + Small Woven Basket (16x16)
    ox, oy = 176, y0
    c.ellipse(ox + 8, oy + 13, 7.0, 2.5, SH)
    c.rect(ox + 1, oy + 2, 8, 12, OW)
    c.rect(ox + 0, oy + 4, 10, 8, OW)
    c.rect(ox + 2, oy + 3, 6, 3, M4)
    c.rect(ox + 3, oy + 3, 4, 1, M5)
    c.rect(ox + 1, oy + 6, 8, 6, M2)
    c.rect(ox + 2, oy + 6, 3, 6, M3)
    c.rect(ox + 1, oy + 7, 8, 1, IRON0)
    c.rect(ox + 2, oy + 7, 3, 1, IRON1)
    c.rect(ox + 1, oy + 11, 8, 1, IRON0)
    c.rect(ox + 2, oy + 11, 3, 1, IRON1)
    # Cozy woven harvest basket beside barrel
    c.rect(ox + 9, oy + 6, 7, 8, OW)
    c.rect(ox + 10, oy + 7, 5, 6, M3)
    c.rect(ox + 10, oy + 7, 5, 2, RG1)
    c.px(ox + 11, oy + 7, R2)
    c.px(ox + 13, oy + 7, G2)
    c.rect(ox + 10, oy + 10, 5, 1, M1)
    c.rect(ox + 10, oy + 12, 5, 1, M1)


def render_preview(atlas: Canvas) -> None:
    """Render a 4x zoomed visual QA preview of the full 10x11 room."""
    room_w, room_h = 10, 11
    pad = 8
    pw = room_w * 16 + pad * 2
    ph = room_h * 16 + pad * 2 + 10
    p = Canvas(pw, ph)
    p.rect(0, 0, pw, ph, (19, 14, 11, 255))
    ox, oy = pad, pad
    rw, rh = room_w * 16, room_h * 16
    p.rect(ox - 6, oy - 6, rw + 12, rh + 12, OW)
    p.rect(ox - 5, oy - 5, rw + 10, rh + 10, M2)
    p.rect(ox - 4, oy - 4, rw + 8, rh + 8, M3)
    p.rect(ox - 1, oy - 1, rw + 2, rh + 2, OW)
    p.rect(ox + 64 - 5, oy + rh, 32 + 10, 12, OW)
    p.rect(ox + 64 - 4, oy + rh, 32 + 8, 11, M3)
    p.rect(ox + 64, oy + rh - 1, 32, 9, F2)

    for gx in range(room_w):
        p.blit_from(atlas, 0, 16, 16, 16, ox + gx * 16, oy)
        p.blit_from(atlas, 16, 16, 16, 16, ox + gx * 16, oy + 16)
    for gy in range(2, room_h):
        for gx in range(room_w):
            v = (gx * 5 + gy * 3) % 4
            p.blit_from(atlas, v * 16, 0, 16, 16, ox + gx * 16, oy + gy * 16)
    # Soft Stardew perimeter wall shadows
    p.rect(ox, oy + 32, rw, 4, (54, 24, 12, 68))
    p.rect(ox, oy + 32, 3, rh - 32, (54, 24, 12, 50))
    p.rect(ox + rw - 3, oy + 32, 3, rh - 32, (54, 24, 12, 50))
    # Hearth, Rug, Bedside Runner, Doormat
    p.blit_from(atlas, 6 * 16, 0, 16, 16, ox + 16, oy + 32)
    p.blit_from(atlas, 6 * 16, 0, 16, 16, ox + 32, oy + 32)
    for ry in range(5, 8):
        for rx in range(1, 5):
            is_center = (rx in (2, 3)) and ry == 6
            p.blit_from(atlas, (4 if is_center else 5) * 16, 0, 16, 16, ox + rx * 16, oy + ry * 16)
    p.box(ox + 16, oy + 80, 64, 48, R0)
    p.box(ox + 17, oy + 81, 62, 46, R0)
    p.box(ox + 19, oy + 83, 58, 42, RG0)
    for fy in range(82, 127, 4):
        p.rect(ox + 14, oy + fy, 2, 2, RG1)
        p.rect(ox + 80, oy + fy, 2, 2, RG1)
    # Soft bedside runner
    p.rect(ox + 95, oy + 52, 18, 25, SG1)
    p.box(ox + 95, oy + 52, 18, 25, SG0)
    p.box(ox + 97, oy + 54, 14, 21, CR2)
    for bfy in range(56, 74, 4):
        p.rect(ox + 98, oy + bfy, 12, 1, R2)
    p.blit_from(atlas, 7 * 16, 0, 16, 16, ox + 72, oy + 160)
    # Wall fixtures + chimney top
    p.blit_from(atlas, 9 * 16, 16, 16, 16, ox + 24, oy - 8)
    p.blit_from(atlas, 3 * 16, 32, 32, 32, ox + 16, oy)
    p.blit_from(atlas, 5 * 16, 32, 16, 16, ox + 24, oy + 16)
    p.blit_from(atlas, 8 * 16, 16, 16, 16, ox + 48, oy)
    p.blit_from(atlas, 0, 32, 32, 32, ox + 64, oy)
    p.blit_from(atlas, 8 * 16, 0, 16, 16, ox + 64, oy + 32)
    p.blit_from(atlas, 8 * 16, 0, 16, 16, ox + 80, oy + 32)
    p.blit_from(atlas, 2 * 16, 32, 16, 32, ox + 112, oy)
    p.blit_from(atlas, 8 * 16, 32, 16, 16, ox + 128, oy)
    # Furniture
    p.blit_from(atlas, 0, 64, 32, 48, ox + 112, oy + 32)
    p.blit_from(atlas, 32, 64, 32, 48, ox + 112, oy + 32)
    p.blit_from(atlas, 8 * 16, 64, 16, 32, ox + 96, oy + 18)
    p.blit_from(atlas, 6 * 16, 64, 16, 24, ox + 16, oy + 80)
    p.blit_from(atlas, 7 * 16, 64, 16, 24, ox + 64, oy + 80)
    p.blit_from(atlas, 4 * 16, 64, 32, 32, ox + 32, oy + 80)
    p.blit_from(atlas, 10 * 16, 64, 16, 32, ox, oy + 112)
    p.blit_from(atlas, 11 * 16, 64, 16, 16, ox, oy + 142)
    p.blit_from(atlas, 9 * 16, 64, 16, 32, ox + 144, oy + 128)
    p.scale_nearest(4).save_png(PREVIEW_PATH)


def main() -> None:
    c = Canvas(W, H)
    draw_floor_tiles(c)
    draw_wall_tiles(c)
    draw_wall_fixtures(c)
    draw_furniture(c)
    c.save_png(OUT_PATH)
    render_preview(c)
    print(f"Generated {OUT_PATH} ({W}x{H}) and {PREVIEW_PATH}")


if __name__ == "__main__":
    main()
