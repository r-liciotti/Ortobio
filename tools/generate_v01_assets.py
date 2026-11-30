#!/usr/bin/env python3
"""
Stardew Valley-inspired pixel-art & SFX asset generator for Ortobio (Field, Soil, Crops, UI Icons).
Harmonized with the warm sunlit palette and crisp pixel craft of village_atlas.png.

Generates:
  - assets/tiles/field_atlas.png         (128x48: 4 organic grass variants, 4 inner-corner patches, status icons, tools)
  - assets/tiles/field_atlas_n.png       (128x48: flat velvety normal map for seamless meadow grass)
  - assets/tiles/soil_autotile.png       (256x176: 16-mask x 11-row organic 3/4 Stardew soil beds)
  - assets/tiles/soil_autotile_n.png     (256x176: sculpted 2.5D normal map matching clods & furrows)
  - assets/tiles/crops_atlas.png         (96x100: 5 crops x 6 stages of 16x20 lush 3/4 volumetric crops)
  - assets/tiles/cloud_shadows.png       (192x32: 3 soft cumulus shadow silhouettes)
  - assets/ui/icon_*.png                 (16x16 crisp Stardew inventory icons for tools & harvested crops)
  - assets/previews/v01_visual_qa.png    (5x zoomed QA scene: all 5 crops, soil states & meadow grass)
  - assets/previews/v01_atlas_preview.png (5x zoomed QA sheet: all crops, status icons & UI icons)
"""

import math
import os
import random
import struct
import wave
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TILES_DIR = os.path.join(ROOT, "assets", "tiles")
UI_DIR = os.path.join(ROOT, "assets", "ui")
AUDIO_DIR = os.path.join(ROOT, "assets", "audio")
PREVIEW_DIR = os.path.join(ROOT, "assets", "previews")

# ==============================================================================
# Unified Stardew Valley / Warm Mediterranean Palette
# ==============================================================================
P = {
    ".": (0, 0, 0, 0),
    "sh": (24, 16, 12, 86),       # Soft warm ground drop shadow
    # Material-matched colored outlines (Stardew signature!)
    "k": (28, 60, 26, 255),       # Deep forest outline (foliage)
    "K": (58, 36, 22, 255),       # Warm umber outline (wood / burlap / stakes)
    "R": (102, 22, 24, 255),      # Deep crimson outline (tomatoes / radishes)
    "P": (106, 36, 68, 255),      # Deep plum outline (clover blossoms)
    "S": (44, 52, 66, 255),       # Deep steel outline (metal tools)
    "B": (30, 62, 102, 255),      # Deep cobalt outline (watering can / drops)
    # Dry Soil (warm golden-terracotta Stardew earth)
    "sd0": (102, 64, 36, 255),
    "sd1": (136, 88, 50, 255),
    "sd2": (166, 114, 68, 255),
    "sd3": (194, 142, 88, 255),
    "sd4": (218, 170, 112, 255),
    # Wet Soil (velvety dark cocoa)
    "sw0": (54, 32, 20, 255),
    "sw1": (74, 46, 30, 255),
    "sw2": (98, 62, 42, 255),
    "sw3": (122, 82, 56, 255),
    "sw4": (142, 98, 68, 255),
    # Meadow Grass & Foliage (warm sunlit Stardew Spring greens)
    "g0": (44, 86, 38, 255),
    "g1": (68, 120, 48, 255),
    "g2": (102, 156, 60, 255),
    "g3": (128, 180, 74, 255),
    "g4": (166, 208, 94, 255),
    "g5": (210, 234, 134, 255),
    # Savoy Cabbage / Pea Pod Celadon Greens
    "c0": (62, 114, 58, 255),
    "c1": (102, 158, 84, 255),
    "c2": (152, 198, 118, 255),
    "c3": (208, 234, 168, 255),
    # Ripe Reds (tomato / radish)
    "r0": (146, 30, 32, 255),
    "r1": (204, 48, 42, 255),
    "r2": (238, 84, 62, 255),
    "r3": (254, 154, 122, 255),
    # Warm Oak Wood / Stakes / Handles / Burlap
    "b0": (82, 48, 28, 255),
    "b1": (120, 74, 42, 255),
    "b2": (162, 108, 62, 255),
    "b3": (204, 148, 92, 255),
    "b4": (234, 190, 132, 255),
    # Dry Straw / Withered
    "st0": (114, 80, 44, 255),
    "st1": (164, 124, 68, 255),
    "st2": (206, 170, 104, 255),
    # Warm Cream / White Highlights
    "wh": (252, 246, 230, 255),
    "cr": (232, 220, 194, 255),
    # Sun Gold / Brass / Blossoms
    "y0": (196, 136, 34, 255),
    "y1": (244, 198, 66, 255),
    "y2": (255, 236, 138, 255),
    # Water & Sky Blues
    "bl0": (44, 98, 156, 255),
    "bl1": (78, 152, 212, 255),
    "bl2": (142, 206, 242, 255),
    "bl3": (212, 242, 255, 255),
    # Puddle overlays
    "pd0": (48, 86, 118, 175),
    "pd1": (146, 204, 234, 215),
    # Forged Steel / Silver
    "s0": (96, 108, 124, 255),
    "s1": (154, 168, 184, 255),
    "s2": (214, 224, 236, 255),
    "s3": (244, 248, 252, 255),
    # Clover Pink Blossoms
    "pk0": (176, 68, 112, 255),
    "pk1": (228, 118, 162, 255),
    "pk2": (252, 186, 212, 255),
    # Wildflower accents
    "fl_y": (246, 214, 102, 255),
    "fl_w": (246, 240, 220, 255),
}

# Fixed-width 1-char-per-pixel palette map (100% aligned grids, zero shearing!)
CH = {
    ".": P["."],
    "k": P["k"],  "K": P["K"],  "R": P["R"],  "P": P["P"],  "S": P["S"],  "B": P["B"],
    "0": P["g0"], "1": P["g1"], "2": P["g2"], "3": P["g3"], "4": P["g4"], "5": P["g5"],
    "a": P["c0"], "b": P["c1"], "c": P["c2"], "d": P["c3"],
    "r": P["r0"], "e": P["r1"], "f": P["r2"], "h": P["r3"],
    "u": P["b0"], "v": P["b1"], "w": P["b2"], "x": P["b3"], "z": P["b4"],
    "m": P["st0"], "n": P["st1"], "o": P["st2"],
    "y": P["y0"], "Y": P["y1"], "Z": P["y2"],
    "l": P["bl0"], "L": P["bl1"], "i": P["bl2"], "I": P["bl3"],
    "s": P["s0"], "t": P["s1"], "T": P["s2"], "X": P["s3"],
    "W": P["wh"], "C": P["cr"],
    "p": P["pk0"], "q": P["pk1"], "Q": P["pk2"],
    "D": P["sw0"], "E": P["sw1"], "F": P["sw2"], "G": P["sw3"], "H": P["sd3"],
}


def write_png(path, width, height, pixels):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    raw_rows = []
    for y in range(height):
        row = bytearray([0])
        base = y * width
        for x in range(width):
            r, g, b, a = pixels[base + x]
            row.extend((r, g, b, a))
        raw_rows.append(bytes(row))
    raw = b"".join(raw_rows)

    def chunk(tag, data):
        return (
            struct.pack(">I", len(data))
            + tag
            + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(raw, level=9)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def new_canvas(w, h, color=(0, 0, 0, 0)):
    return [color] * (w * h)


def blend_over(dst, src):
    sr, sg, sb, sa = src
    if sa == 0:
        return dst
    if sa == 255:
        return src
    dr, dg, db, da = dst
    a = sa / 255.0
    inv = 1.0 - a
    return (
        int(sr * a + dr * inv),
        int(sg * a + dg * inv),
        int(sb * a + db * inv),
        min(255, int(sa + da * inv)),
    )


def stamp(atlas, atlas_w, ox, oy, tile_px, tw, th, alpha_blend=False):
    for y in range(th):
        for x in range(tw):
            c = tile_px[y * tw + x]
            idx = (oy + y) * atlas_w + (ox + x)
            if alpha_blend:
                atlas[idx] = blend_over(atlas[idx], c)
            else:
                atlas[idx] = c


def parse_grid(rows, w=16, h=16):
    """Strictly validates exact WxH 1-char-per-pixel sprite grids."""
    if len(rows) != h:
        raise ValueError(f"Expected {h} rows, got {len(rows)}")
    px = new_canvas(w, h)
    for y, row in enumerate(rows):
        if len(row) != w:
            raise ValueError(f"Row {y} expected width {w}, got {len(row)}: {row!r}")
        for x, ch in enumerate(row):
            px[y * w + x] = CH[ch]
    return px


# ==============================================================================
# 1. Lush Sunlit Stardew Meadow Grass (4 calm, organic variants)
# ==============================================================================
def make_organic_grass(variant=0):
    px = new_canvas(16, 16, P["g2"])

    dapple_sets = [
        [(2, 2), (3, 2), (2, 3), (11, 10), (12, 10), (11, 11)],
        [(7, 3), (8, 3), (8, 4), (1, 12), (2, 12)],
        [(10, 2), (11, 2), (4, 9), (5, 9), (5, 10)],
        [(3, 4), (4, 4), (12, 12), (13, 12), (12, 13)],
    ]
    for x, y in dapple_sets[variant % 4]:
        px[y * 16 + x] = P["g3"]

    tuft_sets = [
        [(5, 6), (12, 13)],
        [(3, 9), (11, 4)],
        [(8, 12), (2, 4)],
        [(9, 6), (4, 13)],
    ]
    for tx, ty in tuft_sets[variant % 4]:
        px[ty * 16 + tx] = P["g1"]
        if tx + 1 < 16:
            px[ty * 16 + tx + 1] = P["g1"]
        if ty - 1 >= 0:
            px[(ty - 1) * 16 + tx] = P["g3"]
        if ty - 1 >= 0 and tx + 2 < 16:
            px[(ty - 1) * 16 + tx + 2] = P["g1"]

    if variant == 1:
        # Subtle muted buttercup bud (blends naturally into sunlit grass without polka-dotting)
        px[12 * 16 + 10] = P["g1"]
        px[12 * 16 + 11] = P["g1"]
        px[11 * 16 + 10] = P["g3"]
        px[11 * 16 + 11] = (176, 198, 92, 255)
    elif variant == 2:
        # Tiny shaded clover trio
        px[6 * 16 + 12] = P["g1"]
        px[5 * 16 + 11] = P["g3"]
        px[5 * 16 + 13] = P["g3"]
    elif variant == 3:
        # Soft sunlit leaf tip (replaces stark white dot so grass stays calm & velvety)
        px[10 * 16 + 6] = P["g1"]
        px[10 * 16 + 7] = P["g1"]
        px[9 * 16 + 6] = P["g4"]
        px[9 * 16 + 7] = P["g3"]

    return px


# ==============================================================================
# 2. Organic Stardew Autotiled Soil Beds (Dry / Wet / Waterlogged + 2.5D Normals)
# ==============================================================================
_VANGATO_FIELD_CACHE = None
_RASTRELLATO_FIELD_CACHE = None


def _get_vangato_rough_furrows_32():
    global _VANGATO_FIELD_CACHE
    if _VANGATO_FIELD_CACHE is not None:
        return _VANGATO_FIELD_CACHE

    w, h = 32, 32
    height = [[0.0] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            wobble = (
                0.85 * math.sin(2.0 * math.pi * (x * 1.0 + y * 0.25) / 32.0)
                + 0.45 * math.cos(2.0 * math.pi * (x * 2.0 - y * 0.5) / 32.0)
            )
            ridge = 0.5 + 0.5 * math.sin(((y + wobble) / (32.0 / 6.0)) * 2.0 * math.pi)
            clod = (
                0.55
                + 0.28 * math.sin(2.0 * math.pi * (x * 3.0 + y * 2.0) / 32.0)
                + 0.22 * math.cos(2.0 * math.pi * (x * 5.0 - y * 3.0) / 32.0)
                + 0.14 * math.sin(2.0 * math.pi * (x * 7.0 + y * 5.0) / 32.0)
            )
            height[y][x] = ridge * 0.55 + clod * 0.55

    tokens = [["2"] * w for _ in range(h)]
    normals = [[(0.0, 0.0)] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            h_c = height[y][x]
            h_l = height[y][(x - 1) % w]
            h_r = height[y][(x + 1) % w]
            h_u = height[(y - 1) % h][x]
            h_d = height[(y + 1) % h][x]

            nx = max(-0.40, min(0.40, (h_l - h_r) * 0.48))
            ny = max(-0.48, min(0.48, (h_u - h_d) * 0.52))
            normals[y][x] = (nx, ny)

            slope_light = (h_c - h_u) * 0.45 + (h_c - h_l) * 0.25
            val = h_c + slope_light
            if val < 0.40:
                tokens[y][x] = "1"
            elif val > 0.86:
                tokens[y][x] = "4" if ((x * 5 + y * 7) % 4 == 0) else "3"
            elif val > 0.68:
                tokens[y][x] = "3"
            else:
                tokens[y][x] = "2"

    _VANGATO_FIELD_CACHE = (tokens, normals)
    return _VANGATO_FIELD_CACHE


def _get_rastrellato_furrows_16():
    global _RASTRELLATO_FIELD_CACHE
    if _RASTRELLATO_FIELD_CACHE is not None:
        return _RASTRELLATO_FIELD_CACHE

    w, h = 16, 16
    height = [[0.0] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            wobble = 0.28 * math.sin(2.0 * math.pi * (x + (y // 5) * 5) / 16.0)
            phase = ((y + wobble) / (16.0 / 3.0)) * 2.0 * math.pi
            ridge = 0.5 + 0.5 * math.sin(phase - 0.6)
            grain = (
                0.5
                + 0.25 * math.sin(2.0 * math.pi * (x * 3.0 + y * 2.0) / 16.0)
                + 0.25 * math.cos(2.0 * math.pi * (x * 5.0 - y * 3.0) / 16.0)
            )
            height[y][x] = ridge * 0.72 + grain * 0.28

    tokens = [["2"] * w for _ in range(h)]
    normals = [[(0.0, 0.0)] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            h_c = height[y][x]
            h_l = height[y][(x - 1) % w]
            h_r = height[y][(x + 1) % w]
            h_u = height[(y - 1) % h][x]
            h_d = height[(y + 1) % h][x]

            nx = max(-0.24, min(0.24, (h_l - h_r) * 0.30))
            ny = max(-0.46, min(0.46, (h_u - h_d) * 0.55))
            normals[y][x] = (nx, ny)

            if h_c < 0.34:
                tokens[y][x] = "1"
            elif h_c > 0.78:
                tokens[y][x] = "4" if ((x * 7 + y * 3) % 6 == 0) else "3"
            elif h_c > 0.62:
                tokens[y][x] = "3"
            else:
                tokens[y][x] = "2"

    _RASTRELLATO_FIELD_CACHE = (tokens, normals)
    return _RASTRELLATO_FIELD_CACHE


def _soil_is_inside(x, y, n, e, s, w):
    top_y = 0 if n else 1
    bot_y = 15 if s else 14
    left_x = 0 if w else 1
    right_x = 15 if e else 14
    if x < left_x or x > right_x or y < top_y or y > bot_y:
        return False
    if not n and not w:
        dx, dy = (left_x + 3) - x, (top_y + 3) - y
        if dx > 0 and dy > 0 and (dx * dx + dy * dy) > 10:
            return False
    if not n and not e:
        dx, dy = x - (right_x - 3), (top_y + 3) - y
        if dx > 0 and dy > 0 and (dx * dx + dy * dy) > 10:
            return False
    if not s and not w:
        dx, dy = (left_x + 3) - x, y - (bot_y - 3)
        if dx > 0 and dy > 0 and (dx * dx + dy * dy) > 10:
            return False
    if not s and not e:
        dx, dy = x - (right_x - 3), y - (bot_y - 3)
        if dx > 0 and dy > 0 and (dx * dx + dy * dy) > 10:
            return False
    return True


def make_soil_autotile_cell(mask, style="rastrellato", wet=False, waterlogged=False, variant=0):
    n = bool(mask & 1)
    e = bool(mask & 2)
    s = bool(mask & 4)
    w = bool(mask & 8)

    if wet or waterlogged:
        c_lip, c_dark, c_mid, c_light, c_crumb = P["sw0"], P["sw1"], P["sw2"], P["sw3"], P["sw4"]
    else:
        c_lip, c_dark, c_mid, c_light, c_crumb = P["sd0"], P["sd1"], P["sd2"], P["sd3"], P["sd4"]

    px = new_canvas(16, 16, (0, 0, 0, 0))
    top_y = 0 if n else 1
    bot_y = 15 if s else 14

    v_ox = (variant & 1) * 16
    v_oy = ((variant >> 1) & 1) * 16
    if style == "vangato":
        v_tokens, _ = _get_vangato_rough_furrows_32()
    else:
        r_tokens, _ = _get_rastrellato_furrows_16()
    cmap = {"1": c_dark, "2": c_mid, "3": c_light, "4": c_crumb}

    for y in range(16):
        for x in range(16):
            if not _soil_is_inside(x, y, n, e, s, w):
                continue
            tok = v_tokens[(v_oy + y) % 32][(v_ox + x) % 32] if style == "vangato" else r_tokens[y][x]
            px[y * 16 + x] = cmap[tok]

    for y in range(16):
        for x in range(16):
            if not _soil_is_inside(x, y, n, e, s, w):
                continue
            above_open = (y == 0 and not n) or (y > 0 and not _soil_is_inside(x, y - 1, n, e, s, w))
            above2_open = (y <= 1 and not n) or (y > 1 and not _soil_is_inside(x, y - 2, n, e, s, w))
            below_open = (y == 15 and not s) or (y < 15 and not _soil_is_inside(x, y + 1, n, e, s, w))
            below2_open = (y >= 14 and not s) or (y < 14 and not _soil_is_inside(x, y + 2, n, e, s, w))
            left_open = (x == 0 and not w) or (x > 0 and not _soil_is_inside(x - 1, y, n, e, s, w))
            right_open = (x == 15 and not e) or (x < 15 and not _soil_is_inside(x + 1, y, n, e, s, w))

            if above_open:
                if (x + mask * 3 + variant) % 5 == 0:
                    px[y * 16 + x] = P["g1"]
                elif (x + mask * 3 + variant) % 9 == 2:
                    px[y * 16 + x] = P["g0"]
                else:
                    px[y * 16 + x] = c_lip
            elif above2_open:
                px[y * 16 + x] = c_dark
            elif below_open:
                px[y * 16 + x] = c_lip
            elif below2_open:
                px[y * 16 + x] = c_light
            elif left_open:
                px[y * 16 + x] = c_dark if (y % 3 != 0) else c_lip
            elif right_open:
                px[y * 16 + x] = c_dark if (y % 2 == 0) else c_lip

    if not s:
        for x in range(16):
            if bot_y + 1 < 16 and _soil_is_inside(x, bot_y, n, e, s, w):
                px[(bot_y + 1) * 16 + x] = (38, 72, 30, 88)

    if waterlogged:
        puddles = [
            (4, 6), (5, 6), (6, 6), (7, 6), (5, 7), (6, 7),
            (10, 10), (11, 10), (12, 10), (10, 11), (11, 11),
        ]
        for px_x, px_y in puddles:
            if _soil_is_inside(px_x, px_y, n, e, s, w) and top_y + 2 < px_y < bot_y - 1:
                px[px_y * 16 + px_x] = blend_over(px[px_y * 16 + px_x], P["pd0"])
        for px_x, px_y in [(5, 6), (6, 6), (10, 10)]:
            if _soil_is_inside(px_x, px_y, n, e, s, w) and top_y + 2 < px_y < bot_y - 1:
                px[px_y * 16 + px_x] = blend_over(px[px_y * 16 + px_x], P["pd1"])

    return px


def _enc_n(nx, ny, nz):
    l = math.sqrt(nx * nx + ny * ny + nz * nz)
    if l < 1e-6:
        return (128, 128, 255, 255)
    nx /= l
    ny /= l
    nz /= l
    return (
        max(0, min(255, int(round((nx * 0.5 + 0.5) * 255.0)))),
        max(0, min(255, int(round((ny * 0.5 + 0.5) * 255.0)))),
        max(0, min(255, int(round((nz * 0.5 + 0.5) * 255.0)))),
        255,
    )


def make_soil_normal_cell(mask, style="rastrellato", variant=0):
    n = bool(mask & 1)
    e = bool(mask & 2)
    s = bool(mask & 4)
    w = bool(mask & 8)

    v_ox = (variant & 1) * 16
    v_oy = ((variant >> 1) & 1) * 16
    if style == "vangato":
        _, v_normals = _get_vangato_rough_furrows_32()
    else:
        _, r_normals = _get_rastrellato_furrows_16()

    px = new_canvas(16, 16, (128, 128, 255, 255))
    for y in range(16):
        for x in range(16):
            if not _soil_is_inside(x, y, n, e, s, w):
                continue
            above_open = (y == 0 and not n) or (y > 0 and not _soil_is_inside(x, y - 1, n, e, s, w))
            below_open = (y == 15 and not s) or (y < 15 and not _soil_is_inside(x, y + 1, n, e, s, w))
            left_open = (x == 0 and not w) or (x > 0 and not _soil_is_inside(x - 1, y, n, e, s, w))
            right_open = (x == 15 and not e) or (x < 15 and not _soil_is_inside(x + 1, y, n, e, s, w))

            if above_open:
                nx, ny = 0.0, 0.54
            elif below_open:
                nx, ny = 0.0, -0.44
            elif left_open:
                nx, ny = 0.42, 0.0
            elif right_open:
                nx, ny = -0.42, 0.0
            elif style == "vangato":
                nx, ny = v_normals[(v_oy + y) % 32][(v_ox + x) % 32]
            else:
                nx, ny = r_normals[y][x]
            nz = math.sqrt(max(0.25, 1.0 - min(0.75, nx * nx + ny * ny)))
            px[y * 16 + x] = _enc_n(nx, ny, nz)
    return px


def make_inner_corner_patch(corner):
    px = new_canvas(16, 16, (0, 0, 0, 0))
    if corner == 0:  # NW
        pts = [(0, 0, "g2"), (1, 0, "g2"), (0, 1, "g2"), (2, 0, "g1"), (1, 1, "g1"), (0, 2, "g1"), (2, 1, "sd0"), (1, 2, "sd0")]
    elif corner == 1:  # NE
        pts = [(15, 0, "g2"), (14, 0, "g2"), (15, 1, "g2"), (13, 0, "g1"), (14, 1, "g1"), (15, 2, "g1"), (13, 1, "sd0"), (14, 2, "sd0")]
    elif corner == 2:  # SW
        pts = [(0, 15, "g2"), (1, 15, "g2"), (0, 14, "g2"), (2, 15, "g1"), (1, 14, "g1"), (0, 13, "g1"), (2, 14, "sd0"), (1, 13, "sd0")]
    else:  # SE
        pts = [(15, 15, "g2"), (14, 15, "g2"), (15, 14, "g2"), (13, 15, "g1"), (14, 14, "g1"), (15, 13, "g1"), (13, 14, "sd0"), (14, 13, "sd0")]
    for x, y, tok in pts:
        px[y * 16 + x] = P[tok]
    return px


# ==============================================================================
# 3. Lush Stardew 3/4 Crops (16x20, 100% Exact Fixed-Width Pixel Grids!)
# ==============================================================================
def draw_oval_shadow(px, w, h, cx, cy, rx, ry):
    for y in range(h):
        for x in range(w):
            dx = (x - cx) / max(0.5, rx)
            dy = (y - cy) / max(0.5, ry)
            if dx * dx + dy * dy <= 1.0:
                px[y * w + x] = blend_over(px[y * w + x], P["sh"])


def make_crop_3d(crop_id, stage):
    w, h = 16, 20
    px = new_canvas(w, h, (0, 0, 0, 0))

    if stage == 0:
        if crop_id in ("pomodoro", "piselli"):
            seeds = [
                (4, 11, "b4"), (5, 12, "K"),
                (10, 10, "b4"), (11, 11, "K"),
                (7, 14, "b4"), (8, 15, "K"),
                (11, 14, "b3"), (12, 15, "K"),
            ]
        else:
            seeds = [
                (5, 11, "st2"), (6, 12, "K"),
                (10, 12, "st2"), (11, 13, "K"),
                (6, 15, "st2"), (7, 16, "K"),
            ]
        for x, y, c in seeds:
            px[y * w + x] = P[c]
        return px

    if stage == 1:
        draw_oval_shadow(px, w, h, 7.5, 16.5, 3.4, 1.4)
        sprite = parse_grid([
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "....kk....kk....",
            "...k54k..k43k...",
            "...k321kk121k...",
            "....kk1100kk....",
            "......k10k......",
            "......k00k......",
            ".......kk.......",
            "................",
            "................",
            "................",
        ], w, h)
        stamp(px, w, 0, 0, sprite, w, h, alpha_blend=True)
        return px

    if stage == 5:
        draw_oval_shadow(px, w, h, 7.5, 16.5, 4.8, 1.6)
        sprite = parse_grid([
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "....KK....KK....",
            "...KonK..KnmK...",
            "..KnmK.KnK.KmK..",
            "...KK..KvK..KK..",
            ".......KuK......",
            "......KuvK......",
            ".......KK.......",
            "................",
            "................",
            "................",
            "................",
        ], w, h)
        stamp(px, w, 0, 0, sprite, w, h, alpha_blend=True)
        return px

    if crop_id == "ravanello":
        if stage == 2:
            draw_oval_shadow(px, w, h, 7.5, 16.4, 4.2, 1.5)
            sprite = parse_grid([
                "................",
                "................",
                "................",
                "................",
                "................",
                "................",
                "................",
                "....kk....kk....",
                "...k54k..k43k...",
                "...k323kk321k...",
                "....k211110k....",
                ".....k1000k.....",
                "......k00k......",
                "......k00k......",
                ".......kk.......",
                "................",
                "................",
                "................",
                "................",
                "................",
            ], w, h)
        elif stage == 3:
            draw_oval_shadow(px, w, h, 7.5, 16.5, 4.8, 1.6)
            sprite = parse_grid([
                "................",
                "................",
                "................",
                "................",
                "................",
                "...kk..kk..kk...",
                "..k54kk43kk32k..",
                "..k3232121210k..",
                "...k21100110k...",
                "....kk0000kk....",
                ".....RRRRRR.....",
                "....RhffferR....",
                "....RfefeerR....",
                ".....ReerrR.....",
                "......RRRR......",
                "................",
                "................",
                "................",
                "................",
                "................",
            ], w, h)
        else:
            # Mature Stardew plump ruby radish with 3 lush symmetric fronds & crisp white tip!
            draw_oval_shadow(px, w, h, 7.5, 16.8, 5.4, 1.8)
            sprite = parse_grid([
                "................",
                "................",
                "......kkkk......",
                "..kk.k5443k.kk..",
                ".k54kk4322kk43k.",
                ".k323221122221k.",
                "..k2111001110k..",
                "...kk001000kk...",
                ".....RRRRRR.....",
                "....RhffferR....",
                "...RhWfffeerR...",
                "...RffffeerrR...",
                "...RfeeeeerrR...",
                "....ReeerrrR....",
                ".....RWWCrR.....",
                "......RWWCR.....",
                ".......RRR......",
                "................",
                "................",
                "................",
            ], w, h)
        stamp(px, w, 0, 0, sprite, w, h, alpha_blend=True)

    elif crop_id == "pomodoro":
        if stage == 2:
            draw_oval_shadow(px, w, h, 7.5, 16.6, 4.4, 1.6)
            sprite = parse_grid([
                "................",
                "................",
                "................",
                ".......KK.......",
                "......KxzK......",
                ".....k43vK......",
                "....k53232k.....",
                "....k32121k.....",
                ".....k10v0k.....",
                "....k420v2k.....",
                ".....k10u0k.....",
                "......k0uk......",
                ".......KvK......",
                ".......KuK......",
                ".......KuK......",
                ".......KK.......",
                "................",
                "................",
                "................",
                "................",
            ], w, h)
        elif stage == 3:
            # Tall flowering Stardew tomato vine on stake with bright yellow blossoms
            draw_oval_shadow(px, w, h, 7.5, 16.8, 5.4, 1.8)
            sprite = parse_grid([
                ".......KK.......",
                "......KxzK......",
                ".....k43v2k.....",
                "....k542321k....",
                "...k4ZY1210k....",
                "...k32101ZYk....",
                "...k2120010k....",
                "...k43Z1210k....",
                "...k21Y010k.....",
                "....k10v00k.....",
                ".....k0v0k......",
                "......KvuK......",
                ".......KvK......",
                ".......KuK......",
                ".......KuK......",
                ".......KK.......",
                "................",
                "................",
                "................",
                "................",
            ], w, h)
        else:
            # Mature lush Stardew tomato bush bursting with glossy plump red tomatoes!
            draw_oval_shadow(px, w, h, 7.5, 16.8, 5.8, 1.9)
            sprite = parse_grid([
                ".......KK.......",
                "......KxzK......",
                "....kk54v3k.....",
                "...k5432321k....",
                "..k4hf121hfk....",
                "..k2fer01fek....",
                "..k2er021erk....",
                "..k310hf010k....",
                "..khf0fer20k....",
                "..kfe0er01k.....",
                "...kr01v00k.....",
                "....k00vuK......",
                "......KvuK......",
                ".......KuK......",
                ".......KuK......",
                ".......KK.......",
                "................",
                "................",
                "................",
                "................",
            ], w, h)
        stamp(px, w, 0, 0, sprite, w, h, alpha_blend=True)

    elif crop_id == "cavolo_verza":
        if stage == 2:
            # Perfectly symmetric young crinkled cabbage rosette
            draw_oval_shadow(px, w, h, 7.5, 15.8, 4.8, 1.6)
            sprite = parse_grid([
                "................",
                "................",
                "................",
                "................",
                "................",
                "................",
                "................",
                "................",
                ".....kkkkkk.....",
                "....kcddcbk.....",
                "...k2cccbak1k...",
                "...k1bbbaaa0k...",
                "....k10aa00k....",
                ".....k0000k.....",
                "......kkkk......",
                "................",
                "................",
                "................",
                "................",
                "................",
            ], w, h)
        elif stage == 3:
            # Expanding lush cupped savoy leaves
            draw_oval_shadow(px, w, h, 7.5, 15.8, 5.6, 1.8)
            sprite = parse_grid([
                "................",
                "................",
                "................",
                "................",
                "................",
                "................",
                ".....kkkkkk.....",
                "...kkcddcbkk....",
                "..k3cdWdcbb2k...",
                "..k2bcbbbaa1k...",
                "..k12bbbaa10k...",
                "...k11aaa00k....",
                "....k00100k.....",
                ".....kk00kk.....",
                ".......kk.......",
                "................",
                "................",
                "................",
                "................",
                "................",
            ], w, h)
        else:
            # Gorgeous symmetric mature Stardew Savoy cabbage with layered leaf folds!
            draw_oval_shadow(px, w, h, 7.5, 16.0, 6.4, 2.0)
            sprite = parse_grid([
                "................",
                "................",
                "................",
                "................",
                ".....kkkkkk.....",
                "...kkb3ddcbkk...",
                "..k32cdWddcb2k..",
                ".k31kcdcdcbk21k.",
                ".k20bccbbcb101k.",
                ".k12kbbcba1k00k.",
                ".k010kabb0k000k.",
                "..k0100aa0010k..",
                "...k00100100k...",
                "....kk0000kk....",
                "......kkkk......",
                "................",
                "................",
                "................",
                "................",
                "................",
            ], w, h)
        stamp(px, w, 0, 0, sprite, w, h, alpha_blend=True)

    elif crop_id == "piselli":
        if stage == 2:
            draw_oval_shadow(px, w, h, 7.5, 16.5, 4.6, 1.6)
            sprite = parse_grid([
                "................",
                "................",
                "................",
                "....KK....KK....",
                "...KzwK..KwzK...",
                "....KvK..KvK....",
                "....kvwwwwvk....",
                "...k54v43v2k....",
                "...k323v21k.....",
                "....k1v21uk.....",
                "...k43v32uk.....",
                "....k21u10k.....",
                ".....Ku00uK.....",
                ".....KuKKuK.....",
                ".....KuKKuK.....",
                "......K..K......",
                "................",
                "................",
                "................",
                "................",
            ], w, h)
        elif stage == 3:
            # Climbing pea trellis dotted with crisp white/cream blossoms
            draw_oval_shadow(px, w, h, 7.5, 16.7, 5.2, 1.8)
            sprite = parse_grid([
                "....KK....KK....",
                "...KzwK..KwzK...",
                "....Kv432vK.....",
                "...k432132k.....",
                "..k3WW1vW32k....",
                "..k2WY02YW1k....",
                "...k131v10k.....",
                "..k42032WW1k....",
                "..k21WY1Y0k.....",
                "...k020v10k.....",
                "...k32v210k.....",
                "....k1u10uk.....",
                ".....Ku00uK.....",
                ".....KuKKuK.....",
                ".....KuKKuK.....",
                "......K..K......",
                "................",
                "................",
                "................",
                "................",
            ], w, h)
        else:
            # Mature Stardew pea trellis draped with plump bright-green glossy pods!
            draw_oval_shadow(px, w, h, 7.5, 16.8, 5.6, 1.9)
            sprite = parse_grid([
                "....KK....KK....",
                "...KzwK..KwzK...",
                "...k4v432v4k....",
                "..k4321W231k....",
                "..k3212Y420k....",
                ".k2d5401d541k...",
                ".k14c2104c20k...",
                "..k120d54210k...",
                ".k3d5404c2d5k...",
                ".k24c210v4c2k...",
                "..k120v2110k....",
                "...k10u10uk.....",
                ".....Ku00uK.....",
                ".....KuKKuK.....",
                ".....KuKKuK.....",
                "......K..K......",
                "................",
                "................",
                "................",
                "................",
            ], w, h)
        stamp(px, w, 0, 0, sprite, w, h, alpha_blend=True)

    elif crop_id == "trifoglio":
        if stage == 2:
            draw_oval_shadow(px, w, h, 7.5, 15.8, 4.8, 1.6)
            sprite = parse_grid([
                "................",
                "................",
                "................",
                "................",
                "................",
                "................",
                "................",
                "................",
                ".....kk..kk.....",
                "....k43kk43k....",
                "...k4d24d21k....",
                "...k2102100k....",
                "....k12310k.....",
                ".....k010k......",
                "......kkk.......",
                "................",
                "................",
                "................",
                "................",
                "................",
            ], w, h)
        elif stage == 3:
            draw_oval_shadow(px, w, h, 7.5, 16.0, 5.8, 1.8)
            sprite = parse_grid([
                "................",
                "................",
                "................",
                "................",
                "................",
                "................",
                ".....kk..kk.....",
                "....k43kk43k....",
                "..kk3d23d23kk...",
                ".k43102103210k..",
                ".k2d234d21020k..",
                ".k10121012010k..",
                "..k021021000k...",
                "...k0100100k....",
                "....kkkkkkk.....",
                "................",
                "................",
                "................",
                "................",
                "................",
            ], w, h)
        else:
            # Mature blooming red-clover cushion with plump pink & cream pom-pom blossoms!
            draw_oval_shadow(px, w, h, 7.5, 16.2, 6.4, 2.0)
            sprite = parse_grid([
                "................",
                "................",
                "................",
                "................",
                ".....PP.........",
                "....PQWP..PP....",
                "..kkPqpPPPWQP...",
                ".k432134PPqpP...",
                ".k4d24d23210k...",
                ".k21PQWP4d00k...",
                ".k32PqpP1020k...",
                ".k1d104d1200k...",
                "..k02121010k....",
                "...k010010k.....",
                "....kkkkkk......",
                "................",
                "................",
                "................",
                "................",
                "................",
            ], w, h)
        stamp(px, w, 0, 0, sprite, w, h, alpha_blend=True)

    return px


# ==============================================================================
# 4. Crisp Stardew Valley Inventory Icons (16x16 Tools & Harvested Crops!)
# ==============================================================================
def make_tool_icon(tool_id):
    if tool_id == "spade":
        # Sturdy garden spade: warm oak T-handle + curved forged steel blade with crisp bevel
        return parse_grid([
            "..........KKK...",
            ".........KzxvK..",
            "..........KwxK..",
            "..........KwvK..",
            ".........KxvK...",
            "........KxvK....",
            ".......KwvK.....",
            "......STtS......",
            "....SSXTtsS.....",
            "...SXTTtsS......",
            "..SXTttsS.......",
            ".STTtssS........",
            ".SttssS.........",
            ".SsssS..........",
            "..SSS...........",
            "................",
        ])
    if tool_id == "rake":
        # Crisp wooden-handled garden rake with forged steel bar & 4 clean tines
        return parse_grid([
            "............KK..",
            "...........KzwK.",
            "..........KxvK..",
            ".........KxvK...",
            "........KwvK....",
            ".......KwvK.....",
            ".....SSTtS......",
            "...SSXTtsS......",
            "..SXTtssTS......",
            ".STtStStSsS.....",
            ".SsSSsSsSsS.....",
            "..S..S..S.S.....",
            "................",
            "................",
            "................",
            "................",
        ])
    if tool_id == "water":
        # Iconic Stardew rounded sky-blue watering can with curved top handle & rose spout!
        return parse_grid([
            "................",
            "......BBBBB.....",
            ".....BiIiLB.....",
            "..BB.BLBBBlB....",
            ".BIiB.....BLB...",
            ".BiLBBBBBBBlB...",
            "..BBLIiiLBBlB...",
            "....BLIiLllBB...",
            ".....BLiLllB....",
            ".....BLLLllB....",
            ".....BLLlllB....",
            ".....BlllllB....",
            "......BBBBB.....",
            "................",
            "................",
            "................",
        ])
    if tool_id == "compost":
        # Cozy burlap fertilizer sack tied with golden twine, overflowing with dark fertile humus
        return parse_grid([
            "................",
            "......KKKK......",
            ".....KGFEDK.....",
            "....KFHEDDK.....",
            "....KzxwvuK.....",
            ".....KKyyKK.....",
            "....KzxwwvK.....",
            "...Kzx43wvuK....",
            "...Kxw32vvuK....",
            "...Kxw21vuuK....",
            "..KKwvuuuuuK....",
            ".KGFKvuKKKK.....",
            "KFHEDKK.........",
            ".KKKK...........",
            "................",
            "................",
        ])
    if tool_id == "probe":
        # Brass & brushed-steel NPK soil probe with glowing emerald/gold tip
        return parse_grid([
            "................",
            "..........SSS...",
            ".........SZYyS..",
            ".........SYXtS..",
            "..........STsS..",
            ".........SXtS...",
            "........SXtS....",
            ".......STtS.....",
            "......STsS......",
            ".....STsS.......",
            "....k54k........",
            "...kZ43k........",
            "..kY3k..........",
            "...kk...........",
            "................",
            "................",
        ])
    # "inspect": Brass-rimmed magnifying glass with sky-blue glass sheen & warm oak handle
    return parse_grid([
        "................",
        "....KKKK........",
        "...KZYyyK.......",
        "..KZIWiLyK......",
        "..KYIiiLyK......",
        "..KYiLLLyK......",
        "...KyLLlyK......",
        "....KKyyKK......",
        ".......KKxvK....",
        ".........KxvK...",
        "..........KwvK..",
        "...........KwuK.",
        "............KuK.",
        ".............KK.",
        "................",
        "................",
    ])


def make_crop_ui_icon(crop_id):
    """Dedicated 16x16 Stardew Valley harvested-crop item icons (centered, plump, glossy!)."""
    if crop_id == "pomodoro":
        # Plump glossy ripe tomato with crisp green star calyx
        return parse_grid([
            "................",
            ".......kk.......",
            ".....kk42kk.....",
            "....k54323k.....",
            "...RRk211kRR....",
            "..Rhff20ferR....",
            ".RhWfffeerrR....",
            ".RhffffeerrR....",
            ".RfffffeerrR....",
            ".RffeeeeerrR....",
            ".ReeeeeerrrR....",
            "..ReeerrrrrR....",
            "...RrrrrrrR.....",
            "....RRRRRR......",
            "................",
            "................",
        ])
    if crop_id == "ravanello":
        # Crisp ruby-red radish with white root tip & 3 fresh green leaves
        return parse_grid([
            "......kk........",
            "...kk54kkk......",
            "..k5432432k.....",
            "...k321210k.....",
            "....kk10kk......",
            ".....RRRRR......",
            "....RhfferR.....",
            "...RhWfferrR....",
            "...RfffeerrR....",
            "...RfeeeerrR....",
            "....ReeerrR.....",
            ".....RWWCrR.....",
            "......RWWCR.....",
            ".......RWR......",
            "........R.......",
            "................",
        ])
    if crop_id == "cavolo_verza":
        # Plump crinkled Savoy cabbage head with broad layered outer leaves
        return parse_grid([
            "................",
            ".....kkkkkk.....",
            "...kkb3ddcbkk...",
            "..k32cdWddcb2k..",
            ".k31kcdcdcbk21k.",
            ".k20bccbbcb101k.",
            ".k12kbbcba1k00k.",
            ".k110kabb0k000k.",
            ".k0100abaa0100k.",
            "..k0100aa0010k..",
            "...k00100100k...",
            "....kk0000kk....",
            "......kkkk......",
            "................",
            "................",
            "................",
        ])
    if crop_id == "piselli":
        # Two curved bright-green pea pods showing plump sweet peas
        return parse_grid([
            "................",
            "..........kk....",
            ".........k42k...",
            "........k321k...",
            ".......kd531k...",
            "......kd5420k...",
            ".....k4c210k....",
            "....kd5310k.....",
            "...kd5420kkk....",
            "..k4c210k43k....",
            "..k3100kd52k....",
            "...k10kk4c1k....",
            "....kk..k20k....",
            ".........kk.....",
            "................",
            "................",
        ])
    # "trifoglio": Lush 3-leaf clover with bright pink pom-pom blossom
    return parse_grid([
        "................",
        "......PPP.......",
        ".....PQWQP......",
        ".....PqQqpP.....",
        "......PqpP......",
        "...kk.k32k.kk...",
        "..k54k4d2kk43k..",
        "..k3d221022d1k..",
        "..k2111011100k..",
        "...kk010000kk...",
        ".....k0100k.....",
        "......kk1kk.....",
        "........k0k.....",
        ".........kk.....",
        "................",
        "................",
    ])


# ==============================================================================
# 5. Crisp Field Status Icons & Selection Corners
# ==============================================================================
def make_status_icon(icon_id):
    if icon_id == "drop":
        return parse_grid([
            "................",
            ".......BB.......",
            "......BIiB......",
            ".....BIiLB......",
            "....BIWiLlB.....",
            "....BiiLLlB.....",
            "....BLLLllB.....",
            ".....BLlllB.....",
            "......BllB......",
            ".......BB.......",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
        ])
    if icon_id == "frost":
        return parse_grid([
            ".......I........",
            "....i..I..i.....",
            ".....LIIL.......",
            "..i....I....i...",
            "...L..II...L....",
            ".IiLWIILiI......",
            "...L..II...L....",
            "..i....I....i...",
            ".....LIIL.......",
            "....i..I..i.....",
            ".......I........",
            "................",
            "................",
            "................",
            "................",
            "................",
        ])
    if icon_id == "heat":
        return parse_grid([
            ".......Z........",
            "...Y...Y...Y....",
            ".....RRZRR......",
            "....RZfefRR.....",
            ".ZYRfhfffeRYZ...",
            "....RfeefYR.....",
            ".....RRYyR......",
            "...Y...Y...Y....",
            ".......Z........",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
        ])
    if icon_id == "sparkle":
        return parse_grid([
            "................",
            "............Y...",
            "...........YWY..",
            "..........YWZWY.",
            "...........YWY..",
            "............Y...",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
        ])
    # Warm Stardew golden selection bracket corners with subtle rim for readability
    px = new_canvas(16, 16)
    gold = P["y2"]
    rim = P["y0"]
    for x, y in [
        (1, 0), (2, 0), (3, 0), (0, 1), (0, 2), (0, 3),
        (14, 0), (13, 0), (12, 0), (15, 1), (15, 2), (15, 3),
        (1, 15), (2, 15), (3, 15), (0, 14), (0, 13), (0, 12),
        (14, 15), (13, 15), (12, 15), (15, 14), (15, 13), (15, 12),
    ]:
        px[y * 16 + x] = gold
    for x, y in [
        (1, 1), (2, 1), (1, 2),
        (14, 1), (13, 1), (14, 2),
        (1, 14), (2, 14), (1, 13),
        (14, 14), (13, 14), (14, 13),
    ]:
        px[y * 16 + x] = rim
    return px


def make_fertilized_overlay():
    px = new_canvas(16, 16)
    speckles = [
        (3, 3, "sw0"), (4, 3, "sd0"),
        (11, 4, "sd0"), (12, 4, "sw0"),
        (8, 6, "sw0"), (9, 6, "sd0"),
        (2, 8, "sd0"),
        (4, 10, "sw0"), (5, 11, "sd0"),
        (12, 10, "sw0"), (13, 10, "sd0"),
        (9, 12, "sw0"),
        (10, 3, "sd4"),
        (5, 5, "sd4"),
        (3, 8, "sd4"),
        (7, 9, "sd4"),
        (10, 12, "sd4"),
        (3, 6, "g1"),
        (11, 8, "g3"),
    ]
    for x, y, tok in speckles:
        px[y * 16 + x] = P[tok]
    return px


def make_cloud_shadow_variant(variant):
    w, h = 64, 32
    if variant == 0:
        blobs = [
            (32.0, 20.0, 24.0, 6.5),
            (20.0, 17.5, 11.5, 7.0),
            (31.0, 13.0, 13.0, 9.0),
            (44.0, 17.0, 10.5, 6.8),
            (13.0, 20.5, 7.5, 4.5),
            (51.0, 20.5, 7.0, 4.2),
        ]
    elif variant == 1:
        blobs = [
            (32.0, 21.0, 20.0, 5.8),
            (23.0, 14.5, 11.0, 8.2),
            (38.0, 15.5, 12.0, 8.5),
            (49.0, 20.0, 8.0, 4.8),
            (15.0, 20.0, 7.5, 4.5),
        ]
    else:
        blobs = [
            (32.0, 19.5, 25.0, 5.2),
            (18.0, 16.5, 9.5, 5.8),
            (30.0, 14.5, 11.5, 6.5),
            (43.0, 16.5, 10.0, 5.5),
            (53.0, 19.5, 6.5, 3.8),
        ]

    mask = [[0] * w for _ in range(h)]
    for y in range(0, h, 2):
        for x in range(0, w, 2):
            cx_p, cy_p = x + 0.5, y + 0.5
            inside = False
            for (bx, by, rx, ry) in blobs:
                dx, dy = (cx_p - bx) / rx, (cy_p - by) / ry
                if dx * dx + dy * dy <= 1.0:
                    inside = True
                    break
            if inside and cy_p > 24.5:
                inside = False
            if inside:
                for dy2 in range(2):
                    for dx2 in range(2):
                        if y + dy2 < h and x + dx2 < w:
                            mask[y + dy2][x + dx2] = 1

    px = new_canvas(w, h, (0, 0, 0, 0))
    for y in range(h):
        for x in range(w):
            if mask[y][x] == 1:
                is_edge = (
                    x == 0 or x == w - 1 or y == 0 or y == h - 1
                    or mask[y - 1][x] == 0 or mask[y + 1][x] == 0
                    or mask[y][x - 1] == 0 or mask[y][x + 1] == 0
                )
                px[y * w + x] = (18, 28, 46, 145 if is_edge else 255)
    return px


def scale_nearest(src, sw, sh, factor):
    pw, ph = sw * factor, sh * factor
    out = new_canvas(pw, ph)
    for y in range(sh):
        for x in range(sw):
            col = src[y * sw + x]
            for sy in range(factor):
                row_off = (y * factor + sy) * pw + x * factor
                for sx in range(factor):
                    out[row_off + sx] = col
    return out, pw, ph


def generate_all():
    # 1. field_atlas.png (128x48) + field_atlas_n.png
    aw, ah = 8 * 16, 3 * 16
    atlas = new_canvas(aw, ah)
    for v in range(4):
        stamp(atlas, aw, v * 16, 0, make_organic_grass(v), 16, 16)
    for c_idx in range(4):
        stamp(atlas, aw, (4 + c_idx) * 16, 0, make_inner_corner_patch(c_idx), 16, 16)
    for i, icon in enumerate(["drop", "frost", "heat", "sparkle", "highlight"]):
        stamp(atlas, aw, i * 16, 16, make_status_icon(icon), 16, 16)
    stamp(atlas, aw, 5 * 16, 16, make_fertilized_overlay(), 16, 16)
    for i, tool in enumerate(["spade", "rake", "water", "inspect"]):
        stamp(atlas, aw, i * 16, 32, make_tool_icon(tool), 16, 16)
    write_png(os.path.join(TILES_DIR, "field_atlas.png"), aw, ah, atlas)
    write_png(os.path.join(TILES_DIR, "field_atlas_n.png"), aw, ah, new_canvas(aw, ah, (128, 128, 255, 255)))

    # 2. soil_autotile.png + soil_autotile_n.png (256x176)
    rows_cfg = [
        ("vangato", False, False, 0),
        ("vangato", True, False, 0),
        ("rastrellato", False, False, 0),
        ("rastrellato", True, False, 0),
        ("rastrellato", True, True, 0),
        ("vangato", False, False, 1),
        ("vangato", False, False, 2),
        ("vangato", False, False, 3),
        ("vangato", True, False, 1),
        ("vangato", True, False, 2),
        ("vangato", True, False, 3),
    ]
    sw, sh = 16 * 16, len(rows_cfg) * 16
    soil_atlas = new_canvas(sw, sh)
    soil_atlas_n = new_canvas(sw, sh, (128, 128, 255, 255))
    for r_idx, (st_name, is_wet, is_wl, var_idx) in enumerate(rows_cfg):
        for mask in range(16):
            stamp(soil_atlas, sw, mask * 16, r_idx * 16, make_soil_autotile_cell(mask, st_name, is_wet, is_wl, var_idx), 16, 16)
            stamp(soil_atlas_n, sw, mask * 16, r_idx * 16, make_soil_normal_cell(mask, st_name, var_idx), 16, 16)
    write_png(os.path.join(TILES_DIR, "soil_autotile.png"), sw, sh, soil_atlas)
    write_png(os.path.join(TILES_DIR, "soil_autotile_n.png"), sw, sh, soil_atlas_n)

    # 3. crops_atlas.png (96x100 = 6 cols x 5 rows of 16x20)
    cw, ch = 6 * 16, 5 * 20
    crops_atlas = new_canvas(cw, ch)
    crop_ids = ["ravanello", "pomodoro", "cavolo_verza", "piselli", "trifoglio"]
    for r_idx, cid in enumerate(crop_ids):
        for st in range(6):
            stamp(crops_atlas, cw, st * 16, r_idx * 20, make_crop_3d(cid, st), 16, 20)
    write_png(os.path.join(TILES_DIR, "crops_atlas.png"), cw, ch, crops_atlas)

    # 4. cloud_shadows.png (192x32)
    clw, clh = 3 * 64, 32
    clouds_atlas = new_canvas(clw, clh)
    for v_idx in range(3):
        stamp(clouds_atlas, clw, v_idx * 64, 0, make_cloud_shadow_variant(v_idx), 64, 32)
    write_png(os.path.join(TILES_DIR, "cloud_shadows.png"), clw, clh, clouds_atlas)

    # 5. Dedicated Stardew 16x16 UI icons (tools + harvested crops)
    tool_ids = ["spade", "rake", "water", "inspect", "compost", "probe"]
    for tid in tool_ids:
        write_png(os.path.join(UI_DIR, f"icon_{tid}.png"), 16, 16, make_tool_icon(tid))
    for cid in crop_ids:
        write_png(os.path.join(UI_DIR, f"icon_{cid}.png"), 16, 16, make_crop_ui_icon(cid))

    # 6. Zoomed 5x Visual QA Mockup (all 5 crops, dry/wet/vangato/rastrellato/waterlogged/fertilized beds)
    mw, mh = 12 * 16, 9 * 16
    mock = new_canvas(mw, mh)
    for gy in range(9):
        for gx in range(12):
            v = (gx * 7 + gy * 13) % 4
            stamp(mock, mw, gx * 16, gy * 16, make_organic_grass(v), 16, 16)

    bed_cells = set()
    for y in range(1, 4):
        for x in range(1, 6):
            bed_cells.add((x, y))
    for x in range(6, 9):
        bed_cells.add((x, 3))
    bed_cells.add((10, 2))
    for y in range(5, 8):
        for x in range(1, 11):
            bed_cells.add((x, y))

    for (gx, gy) in bed_cells:
        mask = 0
        if (gx, gy - 1) in bed_cells: mask |= 1
        if (gx + 1, gy) in bed_cells: mask |= 2
        if (gx, gy + 1) in bed_cells: mask |= 4
        if (gx - 1, gy) in bed_cells: mask |= 8
        wet = gy <= 3
        st_name = "vangato" if (gx >= 8 and gy >= 5) else "rastrellato"
        wl = (gx == 1 and gy == 1)
        v_idx = (gx & 1) | ((gy & 1) << 1)
        tile = make_soil_autotile_cell(mask, st_name, wet=wet, waterlogged=wl, variant=v_idx)
        stamp(mock, mw, gx * 16, gy * 16, tile, 16, 16, alpha_blend=True)
        if gx == 7 and gy == 6:
            stamp(mock, mw, gx * 16, gy * 16, make_fertilized_overlay(), 16, 16, alpha_blend=True)
        if (mask & 1) and (mask & 8) and (gx - 1, gy - 1) not in bed_cells:
            stamp(mock, mw, gx * 16, gy * 16, make_inner_corner_patch(0), 16, 16, alpha_blend=True)
        if (mask & 1) and (mask & 2) and (gx + 1, gy - 1) not in bed_cells:
            stamp(mock, mw, gx * 16, gy * 16, make_inner_corner_patch(1), 16, 16, alpha_blend=True)
        if (mask & 4) and (mask & 8) and (gx - 1, gy + 1) not in bed_cells:
            stamp(mock, mw, gx * 16, gy * 16, make_inner_corner_patch(2), 16, 16, alpha_blend=True)
        if (mask & 4) and (mask & 2) and (gx + 1, gy + 1) not in bed_cells:
            stamp(mock, mw, gx * 16, gy * 16, make_inner_corner_patch(3), 16, 16, alpha_blend=True)

    demo_crops = [
        (1, 2, "pomodoro", 4), (2, 2, "pomodoro", 4), (3, 2, "pomodoro", 3), (4, 2, "pomodoro", 2),
        (1, 3, "piselli", 4), (2, 3, "piselli", 4), (3, 3, "piselli", 3), (4, 3, "piselli", 2),
        (5, 3, "ravanello", 4), (6, 3, "ravanello", 3), (7, 3, "ravanello", 2), (8, 3, "ravanello", 1),
        (1, 5, "cavolo_verza", 4), (2, 5, "cavolo_verza", 4), (3, 5, "cavolo_verza", 3), (4, 5, "cavolo_verza", 2),
        (1, 6, "trifoglio", 4), (2, 6, "trifoglio", 4), (3, 6, "trifoglio", 3), (4, 6, "trifoglio", 2),
        (5, 6, "pomodoro", 5), (6, 6, "ravanello", 0),
    ]
    for (gx, gy, cid, st) in sorted(demo_crops, key=lambda item: item[1]):
        stamp(mock, mw, gx * 16, gy * 16 - 4, make_crop_3d(cid, st), 16, 20, alpha_blend=True)

    prev, pw, ph = scale_nearest(mock, mw, mh, 5)
    write_png(os.path.join(PREVIEW_DIR, "v01_visual_qa.png"), pw, ph, prev)

    # 7. Zoomed 5x Icon & Crop Sheet Preview (on warm Stardew parchment background!)
    parch = (242, 224, 186, 255)
    sw_p, sh_p = 7 * 18, 7 * 20
    sheet = new_canvas(sw_p, sh_p, parch)
    for r_idx, cid in enumerate(crop_ids):
        for st in range(6):
            stamp(sheet, sw_p, 1 + st * 18, r_idx * 20, make_crop_3d(cid, st), 16, 20, alpha_blend=True)
        stamp(sheet, sw_p, 1 + 6 * 18, r_idx * 20 + 2, make_crop_ui_icon(cid), 16, 16, alpha_blend=True)
    for i, ic in enumerate(["drop", "frost", "heat", "sparkle", "highlight"]):
        stamp(sheet, sw_p, 1 + i * 18, 5 * 20 + 2, make_status_icon(ic), 16, 16, alpha_blend=True)
    stamp(sheet, sw_p, 1 + 5 * 18, 5 * 20 + 2, make_fertilized_overlay(), 16, 16, alpha_blend=True)
    for i, tid in enumerate(tool_ids):
        stamp(sheet, sw_p, 1 + i * 18, 6 * 20 + 2, make_tool_icon(tid), 16, 16, alpha_blend=True)

    sprev, spw, sph = scale_nearest(sheet, sw_p, sh_p, 5)
    write_png(os.path.join(PREVIEW_DIR, "v01_atlas_preview.png"), spw, sph, sprev)


def write_wav_samples(path, samples, sample_rate=22050):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        data = bytearray()
        for s in samples:
            val = max(-32767, min(32767, int(s * 32767)))
            data.extend(struct.pack("<h", val))
        wf.writeframes(bytes(data))


def generate_audio():
    sr = 22050
    rng = random.Random(7)
    if os.path.exists(os.path.join(AUDIO_DIR, "sfx_spade.wav")):
        return
    spade = [
        (math.sin(2 * math.pi * (140 - 60 * (i / sr)) * (i / sr)) * 0.5 + (rng.random() * 2 - 1) * 0.35)
        * math.exp(-(i / sr) * 28.0) * 0.55
        for i in range(int(sr * 0.14))
    ]
    write_wav_samples(os.path.join(AUDIO_DIR, "sfx_spade.wav"), spade, sr)


if __name__ == "__main__":
    generate_all()
    generate_audio()
    print("Generated Stardew-style Field, Soil, Crops, and UI Icon assets!")
