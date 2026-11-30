#!/usr/bin/env python3
"""
Authentic Stardew Valley-style 24x28 farmer sprite sheet generator for Ortobio.
Soft rounded chibi 3/4 proportions, curved woven straw hat, expressive hair & eyes,
material-matched colored outlines (never heavy black bricks!), swinging arms, and
crisp tool animations harmonized with Blocco 1 UI icons.

Outputs:
  - assets/tiles/farmer_sheet.png            (4 cols x 8 rows of 24x28 = 96x224)
  - assets/previews/farmer_sheet_preview.png (5x zoomed QA preview on parchment)

Rows:
  0: Idle & Walk (0=idle, 1=walk L, 2=idle, 3=walk R)
  1: Spade / Vanga (0=windup, 1=dig down, 2=lift clod, 3=recover)
  2: Rake / Rastrello (0=reach, 1=pull back, 2=push forward, 3=recover)
  3: Water / Annaffiatoio (0=hold can, 1=tilt & pour A, 2=tilt & pour B, 3=lower)
  4: Seed / Semina (0=pouch, 1=toss seeds, 2=scatter, 3=recover)
  5: Harvest / Raccolta (0=reach down, 1=pull up, 2=hold high, 3=recover)
  6: Compost / Letame-Compost (0=scoop, 1=toss crumbs, 2=scatter onto soil, 3=recover)
  7: Probe / Sonda NPK (0=aim probe, 1=insert into soil, 2=read indicator, 3=recover)
"""

import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TILES_DIR = os.path.join(ROOT, "assets", "tiles")
PREVIEW_DIR = os.path.join(ROOT, "assets", "previews")

C = {
    ".": (0, 0, 0, 0),
    "sh": (26, 18, 14, 88),      # Soft warm ground shadow
    # Material-matched Stardew colored outlines
    "kh": (84, 52, 20, 255),     # Warm golden-brown straw hat outline
    "ks": (96, 56, 38, 255),     # Warm skin / hair outline
    "kt": (94, 28, 26, 255),     # Deep terracotta shirt outline
    "ko": (26, 44, 78, 255),     # Deep indigo denim outline
    "kb": (54, 32, 20, 255),     # Warm dark leather / wood outline
    "km": (44, 52, 66, 255),     # Deep forged steel outline
    "kc": (30, 62, 102, 255),    # Deep cobalt watering-can outline
    "k": (48, 30, 22, 255),      # General warm espresso outline
    # Woven Straw Hat & Crimson Band
    "h0": (170, 118, 36, 255),   # Shaded straw brim
    "h1": (214, 160, 58, 255),   # Warm straw mid
    "h2": (244, 202, 92, 255),   # Sunlit straw crown
    "h3": (254, 232, 152, 255),  # Bright straw crest
    "rb0": (146, 34, 32, 255),   # Hat band shadow
    "rb1": (198, 52, 44, 255),   # Hat band crimson
    # Chestnut Hair
    "hr0": (74, 42, 26, 255),
    "hr1": (114, 68, 40, 255),
    "hr2": (152, 96, 56, 255),
    # Skin & Expressive Face
    "s0": (204, 146, 108, 255),  # Under-brim / jaw shadow
    "s1": (238, 188, 148, 255),  # Warm peach skin mid
    "s2": (252, 216, 184, 255),  # Sunlit cheek / nose highlight
    "bl": (236, 134, 126, 255),  # Soft rosy cheek blush
    "ey": (42, 26, 22, 255),     # Warm expressive eye
    "ew": (250, 244, 234, 255),  # Subtle eye catchlight / white
    # Terracotta Flannel Shirt
    "t0": (148, 42, 36, 255),
    "t1": (198, 64, 50, 255),
    "t2": (232, 104, 78, 255),
    # Stardew Denim Overalls
    "o0": (38, 66, 112, 255),
    "o1": (62, 104, 164, 255),
    "o2": (98, 144, 204, 255),
    "o3": (136, 178, 226, 255),  # Denim highlight fold
    "bt": (246, 204, 80, 255),   # Brass overall button
    # Leather Boots
    "b0": (72, 42, 24, 255),
    "b1": (112, 68, 38, 255),
    "b2": (152, 98, 56, 255),
    # Tools (harmonized with Blocco 1!)
    "w0": (96, 58, 32, 255),
    "w1": (154, 102, 58, 255),
    "w2": (202, 146, 88, 255),
    "m0": (96, 108, 124, 255),
    "m1": (158, 172, 188, 255),
    "m2": (222, 232, 242, 255),
    "c0": (44, 98, 156, 255),
    "c1": (78, 152, 212, 255),
    "c2": (148, 210, 244, 255),
    "c3": (224, 246, 255, 255),
    "sd": (246, 214, 102, 255),
    "sd0": (194, 144, 52, 255),
    "lf0": (44, 96, 38, 255),
    "lf1": (106, 176, 66, 255),
    "lf2": (176, 218, 106, 255),
    "cm0": (54, 32, 20, 255),
    "cm1": (88, 54, 34, 255),
    "cm2": (134, 88, 52, 255),
    "pg": (114, 208, 78, 255),
    "py": (248, 212, 74, 255),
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


def new_frame():
    return [(0, 0, 0, 0)] * (24 * 28)


def put(px, x, y, tok):
    if 0 <= x < 24 and 0 <= y < 28:
        px[y * 24 + x] = blend_over(px[y * 24 + x], C[tok])


def fill_rect(px, x0, y0, w, h, tok):
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            put(px, x, y, tok)


def draw_line_px(px, x0, y0, x1, y1, tok):
    steps = max(abs(x1 - x0), abs(y1 - y0), 1)
    for i in range(steps + 1):
        x = int(round(x0 + (x1 - x0) * i / steps))
        y = int(round(y0 + (y1 - y0) * i / steps))
        put(px, x, y, tok)


def draw_shadow(px, cx=11.0, cy=25.4, rx=5.8, ry=1.8):
    for y in range(28):
        for x in range(24):
            dx = (x - cx) / rx
            dy = (y - cy) / ry
            if dx * dx + dy * dy <= 1.0:
                put(px, x, y, "sh")


def draw_boot(px, x, y, highlight="b2", mid="b1", dark="b0"):
    """Rounded Stardew leather boot (4x3 with tucked corners, never a hard square)."""
    put(px, x + 1, y, "kb")
    put(px, x + 2, y, "kb")
    put(px, x, y + 1, "kb")
    put(px, x + 1, y + 1, highlight)
    put(px, x + 2, y + 1, mid)
    put(px, x + 3, y + 1, "kb")
    put(px, x + 1, y + 2, "kb")
    put(px, x + 2, y + 2, dark)
    put(px, x + 3, y + 2, "kb")


def draw_farmer_base(px, body_dy=0, lean_x=0, leg_mode="idle", arm_pose="idle", happy=False):
    """
    Soft, rounded Stardew Valley chibi farmer (24x28, facing gently 3/4 RIGHT).
    - Domed straw hat with curved brim & woven band
    - Rounded chibi head with chestnut bangs, expressive eyes & rosy cheeks
    - Tapered shoulders & denim overalls with curved bib, highlights & brass buttons
    - Material-matched outlines (deep indigo on denim, warm brown on skin/hat, umber on boots)
    """
    draw_shadow(px, 11.2 + lean_x * 0.4, 25.3, 5.6, 1.7)
    ox = lean_x
    oy = body_dy

    # --- 1. BACK ARM (behind torso when walking/swinging) ---
    if arm_pose == "walk_l":
        # Back arm swings forward-left slightly
        put(px, 6 + ox, 15 + oy, "kt")
        put(px, 5 + ox, 16 + oy, "kt")
        put(px, 6 + ox, 16 + oy, "t2")
        put(px, 5 + ox, 17 + oy, "ks")
        put(px, 6 + ox, 17 + oy, "s1")
        put(px, 6 + ox, 18 + oy, "ks")
    elif arm_pose == "walk_r":
        # Back arm swings tucked back
        put(px, 6 + ox, 15 + oy, "kt")
        put(px, 6 + ox, 16 + oy, "t0")
        put(px, 7 + ox, 17 + oy, "s0")
    elif arm_pose == "idle":
        put(px, 6 + ox, 15 + oy, "kt")
        put(px, 6 + ox, 16 + oy, "t2")
        put(px, 6 + ox, 17 + oy, "t1")
        put(px, 6 + ox, 18 + oy, "s1")
        put(px, 5 + ox, 16 + oy, "kt")
        put(px, 5 + ox, 17 + oy, "kt")
        put(px, 5 + ox, 18 + oy, "ks")
        put(px, 6 + ox, 19 + oy, "ks")
    elif arm_pose == "celebrate":
        # Left arm lifted happily!
        put(px, 6 + ox, 14 + oy, "kt")
        put(px, 5 + ox, 13 + oy, "kt")
        put(px, 6 + ox, 13 + oy, "t2")
        put(px, 5 + ox, 12 + oy, "ks")
        put(px, 6 + ox, 12 + oy, "s2")
        put(px, 6 + ox, 11 + oy, "ks")

    # --- 2. LEGS & ROUNDED LEATHER BOOTS ---
    if leg_mode == "idle":
        # Left leg (back)
        fill_rect(px, 8 + ox, 19 + oy, 3, 4, "ko")
        fill_rect(px, 9 + ox, 19 + oy, 1, 3, "o1")
        put(px, 9 + ox, 20 + oy, "o2")
        draw_boot(px, 7 + ox, 23 + oy, "b2", "b1", "b0")
        # Right leg (front)
        fill_rect(px, 12 + ox, 19 + oy, 3, 4, "ko")
        fill_rect(px, 13 + ox, 19 + oy, 1, 3, "o1")
        put(px, 13 + ox, 20 + oy, "o0")
        draw_boot(px, 12 + ox, 23 + oy, "b2", "b1", "b0")
    elif leg_mode == "walk_l":
        # Back leg stepped back-left, front leg stepped forward-right
        fill_rect(px, 7 + ox, 19 + oy, 3, 3, "ko")
        put(px, 8 + ox, 20 + oy, "o0")
        draw_boot(px, 5 + ox, 22 + oy, "b1", "b0", "b0")
        fill_rect(px, 13 + ox, 19 + oy, 3, 4, "ko")
        put(px, 14 + ox, 20 + oy, "o2")
        put(px, 14 + ox, 21 + oy, "o1")
        draw_boot(px, 13 + ox, 23 + oy, "b2", "b1", "b0")
    elif leg_mode == "walk_r":
        # Left leg grounded forward, right leg lifted mid-stride
        fill_rect(px, 8 + ox, 19 + oy, 3, 4, "ko")
        put(px, 9 + ox, 20 + oy, "o2")
        put(px, 9 + ox, 21 + oy, "o1")
        draw_boot(px, 8 + ox, 23 + oy, "b2", "b1", "b0")
        fill_rect(px, 12 + ox, 19 + oy, 3, 3, "ko")
        put(px, 13 + ox, 20 + oy, "o0")
        draw_boot(px, 13 + ox, 21 + oy, "b1", "b0", "b0")
    elif leg_mode == "stance":
        # Grounded Stardew work stance
        fill_rect(px, 7 + ox, 19 + oy, 3, 4, "ko")
        put(px, 8 + ox, 20 + oy, "o0")
        put(px, 8 + ox, 21 + oy, "o1")
        draw_boot(px, 6 + ox, 23 + oy, "b1", "b0", "b0")
        fill_rect(px, 13 + ox, 19 + oy, 3, 4, "ko")
        put(px, 14 + ox, 20 + oy, "o2")
        put(px, 14 + ox, 21 + oy, "o1")
        draw_boot(px, 13 + ox, 23 + oy, "b2", "b1", "b0")

    # --- 3. SCULPTED TORSO (ROUNDED SHOULDERS + DENIM OVERALLS) ---
    # Soft outer rim (rounded corners!)
    fill_rect(px, 8 + ox, 13 + oy, 7, 1, "kt")
    fill_rect(px, 7 + ox, 14 + oy, 9, 3, "kt")
    fill_rect(px, 7 + ox, 17 + oy, 9, 3, "ko")
    put(px, 8 + ox, 20 + oy, "ko")
    put(px, 14 + ox, 20 + oy, "ko")
    # Flannel shirt fill
    fill_rect(px, 8 + ox, 14 + oy, 7, 3, "t1")
    fill_rect(px, 8 + ox, 14 + oy, 2, 2, "t2")
    put(px, 14 + ox, 14 + oy, "t0")
    put(px, 14 + ox, 15 + oy, "t0")
    # Overall denim bib, straps, waist & fold highlights
    fill_rect(px, 8 + ox, 17 + oy, 7, 3, "o1")
    fill_rect(px, 9 + ox, 15 + oy, 5, 3, "o2")
    fill_rect(px, 10 + ox, 16 + oy, 2, 2, "o3")
    fill_rect(px, 13 + ox, 16 + oy, 2, 4, "o0")
    # Overall straps + gleaming brass buttons
    put(px, 9 + ox, 14 + oy, "o2")
    put(px, 13 + ox, 14 + oy, "o0")
    put(px, 9 + ox, 15 + oy, "bt")
    put(px, 13 + ox, 15 + oy, "bt")
    # Subtle shirt collar at neck
    put(px, 10 + ox, 14 + oy, "t2")
    put(px, 11 + ox, 14 + oy, "s0")
    put(px, 12 + ox, 14 + oy, "t1")

    # --- 4. ROUNDED CHIBI HEAD, CHESTNUT HAIR & EXPRESSIVE STARDEW FACE ---
    # Rounded head silhouette (no square bottom chin corners!)
    fill_rect(px, 7 + ox, 8 + oy, 9, 5, "ks")
    fill_rect(px, 8 + ox, 13 + oy, 7, 1, "ks")
    # Warm sunlit skin fill
    fill_rect(px, 8 + ox, 8 + oy, 7, 5, "s1")
    fill_rect(px, 9 + ox, 9 + oy, 4, 3, "s2")
    # Soft under-hat brim shadow across top of forehead
    fill_rect(px, 8 + ox, 8 + oy, 7, 1, "s0")
    # Soft jaw shadow on right
    put(px, 14 + ox, 11 + oy, "s0")
    put(px, 14 + ox, 12 + oy, "s0")
    put(px, 13 + ox, 12 + oy, "s0")
    # Flowing chestnut hair framing the back & temples
    fill_rect(px, 7 + ox, 8 + oy, 2, 5, "hr0")
    put(px, 8 + ox, 8 + oy, "hr1")
    put(px, 8 + ox, 9 + oy, "hr2")
    put(px, 8 + ox, 10 + oy, "hr1")
    put(px, 7 + ox, 12 + oy, "ks")
    # Little bangs peeking under straw hat
    put(px, 9 + ox, 8 + oy, "hr1")
    put(px, 10 + ox, 8 + oy, "hr2")
    put(px, 14 + ox, 8 + oy, "hr0")
    # Expressive Stardew 2px eyes (or happy arched ^ ^ when celebrating harvest!)
    if happy:
        put(px, 10 + ox, 10 + oy, "ey")
        put(px, 11 + ox, 10 + oy, "ey")
        put(px, 13 + ox, 10 + oy, "ey")
        put(px, 14 + ox, 10 + oy, "ey")
    else:
        put(px, 10 + ox, 10 + oy, "ey")
        put(px, 10 + ox, 11 + oy, "ey")
        put(px, 13 + ox, 10 + oy, "ey")
        put(px, 13 + ox, 11 + oy, "ey")
    # Rosy cheeks
    put(px, 9 + ox, 12 + oy, "bl")
    put(px, 14 + ox, 11 + oy, "bl")

    # --- 5. CURVED WOVEN STARDEW STRAW HAT WITH CRIMSON RIBBON ---
    # Domed crown (rounded top corners!)
    fill_rect(px, 8 + ox, 2 + oy, 7, 1, "kh")
    fill_rect(px, 7 + ox, 3 + oy, 9, 3, "kh")
    fill_rect(px, 8 + ox, 3 + oy, 7, 2, "h2")
    fill_rect(px, 8 + ox, 3 + oy, 4, 1, "h3")
    put(px, 14 + ox, 3 + oy, "h1")
    put(px, 14 + ox, 4 + oy, "h0")
    # Subtle woven straw texture on crown
    put(px, 10 + ox, 4 + oy, "h1")
    put(px, 12 + ox, 4 + oy, "h1")
    # Crimson ribbon band
    fill_rect(px, 8 + ox, 5 + oy, 5, 1, "rb1")
    fill_rect(px, 13 + ox, 5 + oy, 2, 1, "rb0")
    # Gently curved drooping straw brim (arched at sides, never a stiff straight plank!)
    fill_rect(px, 5 + ox, 6 + oy, 13, 1, "kh")
    fill_rect(px, 4 + ox, 7 + oy, 15, 1, "kh")
    fill_rect(px, 5 + ox, 8 + oy, 13, 1, "kh")
    # Inner sunlit brim curve
    fill_rect(px, 6 + ox, 6 + oy, 11, 1, "h2")
    fill_rect(px, 7 + ox, 6 + oy, 5, 1, "h3")
    fill_rect(px, 5 + ox, 7 + oy, 13, 1, "h1")
    fill_rect(px, 6 + ox, 7 + oy, 6, 1, "h2")
    fill_rect(px, 14 + ox, 7 + oy, 4, 1, "h0")
    # Soft drooping brim tips at edges
    put(px, 4 + ox, 8 + oy, "kh")
    put(px, 18 + ox, 8 + oy, "kh")

    # --- 6. FRONT ARM (POSABLE) ---
    if arm_pose == "idle":
        put(px, 15 + ox, 15 + oy, "kt")
        put(px, 16 + ox, 15 + oy, "kt")
        put(px, 15 + ox, 16 + oy, "t1")
        put(px, 16 + ox, 16 + oy, "kt")
        put(px, 15 + ox, 17 + oy, "t0")
        put(px, 16 + ox, 17 + oy, "kt")
        put(px, 15 + ox, 18 + oy, "s1")
        put(px, 16 + ox, 18 + oy, "ks")
        put(px, 15 + ox, 19 + oy, "ks")
    elif arm_pose == "walk_l":
        # Front arm swings back-right slightly
        put(px, 15 + ox, 15 + oy, "t1")
        put(px, 16 + ox, 15 + oy, "kt")
        put(px, 15 + ox, 16 + oy, "t0")
        put(px, 16 + ox, 16 + oy, "kt")
        put(px, 15 + ox, 17 + oy, "s0")
        put(px, 16 + ox, 17 + oy, "ks")
    elif arm_pose == "walk_r":
        # Front arm swings forward-right
        put(px, 15 + ox, 15 + oy, "t2")
        put(px, 16 + ox, 15 + oy, "t1")
        put(px, 17 + ox, 15 + oy, "kt")
        put(px, 16 + ox, 16 + oy, "s2")
        put(px, 17 + ox, 16 + oy, "ks")
        put(px, 16 + ox, 17 + oy, "ks")
    elif arm_pose == "raise":
        put(px, 15 + ox, 14 + oy, "kt")
        put(px, 15 + ox, 13 + oy, "t2")
        put(px, 16 + ox, 13 + oy, "kt")
        put(px, 15 + ox, 12 + oy, "t1")
        put(px, 16 + ox, 12 + oy, "kt")
        put(px, 15 + ox, 11 + oy, "s2")
        put(px, 16 + ox, 11 + oy, "ks")
        put(px, 15 + ox, 10 + oy, "ks")
    elif arm_pose == "forward":
        put(px, 15 + ox, 14 + oy, "kt")
        put(px, 16 + ox, 14 + oy, "kt")
        put(px, 17 + ox, 14 + oy, "ks")
        put(px, 15 + ox, 15 + oy, "t2")
        put(px, 16 + ox, 15 + oy, "t1")
        put(px, 17 + ox, 15 + oy, "s2")
        put(px, 18 + ox, 15 + oy, "ks")
        put(px, 15 + ox, 16 + oy, "kt")
        put(px, 16 + ox, 16 + oy, "kt")
        put(px, 17 + ox, 16 + oy, "ks")
    elif arm_pose == "down":
        put(px, 15 + ox, 15 + oy, "t2")
        put(px, 16 + ox, 15 + oy, "kt")
        put(px, 15 + ox, 16 + oy, "t1")
        put(px, 16 + ox, 16 + oy, "t0")
        put(px, 17 + ox, 16 + oy, "kt")
        put(px, 16 + ox, 17 + oy, "s2")
        put(px, 17 + ox, 17 + oy, "ks")
        put(px, 16 + ox, 18 + oy, "ks")
    elif arm_pose == "celebrate":
        put(px, 15 + ox, 14 + oy, "kt")
        put(px, 15 + ox, 13 + oy, "t1")
        put(px, 16 + ox, 13 + oy, "kt")
        put(px, 15 + ox, 12 + oy, "s2")
        put(px, 16 + ox, 12 + oy, "ks")
        put(px, 15 + ox, 11 + oy, "ks")


def make_frame(row, col):
    px = new_frame()

    # Row 0: Idle & Walk (natural arm swing + gentle Stardew bounce!)
    if row == 0:
        if col == 0 or col == 2:
            draw_farmer_base(px, body_dy=0, leg_mode="idle", arm_pose="idle")
        elif col == 1:
            draw_farmer_base(px, body_dy=-1, leg_mode="walk_l", arm_pose="walk_l")
        else:
            draw_farmer_base(px, body_dy=-1, leg_mode="walk_r", arm_pose="walk_r")
        return px

    # Row 1: Spade / Vanga
    if row == 1:
        if col == 0:
            draw_farmer_base(px, body_dy=-1, lean_x=-1, leg_mode="stance", arm_pose="raise")
            draw_line_px(px, 14, 11, 19, 4, "w1")
            put(px, 16, 8, "w2")
            fill_rect(px, 18, 1, 4, 4, "km")
            put(px, 19, 2, "m2")
            put(px, 20, 2, "m1")
            put(px, 19, 3, "m1")
            put(px, 20, 3, "m0")
        elif col == 1:
            draw_farmer_base(px, body_dy=1, lean_x=1, leg_mode="stance", arm_pose="down")
            draw_line_px(px, 16, 16, 20, 22, "w1")
            put(px, 18, 19, "w2")
            fill_rect(px, 19, 21, 4, 5, "km")
            fill_rect(px, 20, 22, 2, 3, "m1")
            put(px, 20, 22, "m2")
            put(px, 21, 24, "m0")
        elif col == 2:
            draw_farmer_base(px, body_dy=0, lean_x=1, leg_mode="stance", arm_pose="forward")
            draw_line_px(px, 17, 15, 21, 19, "w1")
            fill_rect(px, 20, 17, 4, 4, "km")
            put(px, 21, 18, "m2")
            put(px, 22, 18, "m1")
            put(px, 21, 19, "m1")
            put(px, 22, 19, "m0")
            # Flying warm earth clod!
            put(px, 22, 15, "cm2")
            put(px, 23, 16, "cm1")
        else:
            draw_farmer_base(px, body_dy=0, lean_x=0, leg_mode="idle", arm_pose="idle")
        return px

    # Row 2: Rake / Rastrello
    if row == 2:
        if col == 0:
            draw_farmer_base(px, body_dy=0, lean_x=1, leg_mode="stance", arm_pose="forward")
            draw_line_px(px, 17, 15, 21, 20, "w1")
            fill_rect(px, 19, 20, 5, 2, "km")
            put(px, 20, 20, "m2")
            put(px, 22, 20, "m1")
            put(px, 19, 22, "km")
            put(px, 21, 22, "km")
            put(px, 23, 22, "km")
        elif col == 1:
            draw_farmer_base(px, body_dy=1, lean_x=0, leg_mode="stance", arm_pose="down")
            draw_line_px(px, 16, 17, 19, 21, "w1")
            fill_rect(px, 17, 21, 5, 2, "km")
            put(px, 18, 21, "m2")
            put(px, 20, 21, "m1")
            put(px, 17, 23, "km")
            put(px, 19, 23, "km")
            put(px, 21, 23, "km")
        elif col == 2:
            draw_farmer_base(px, body_dy=0, lean_x=1, leg_mode="stance", arm_pose="forward")
            draw_line_px(px, 17, 15, 21, 21, "w2")
            fill_rect(px, 19, 21, 5, 2, "km")
            put(px, 20, 21, "m2")
            put(px, 22, 21, "m1")
            put(px, 20, 23, "km")
            put(px, 22, 23, "km")
        else:
            draw_farmer_base(px, body_dy=0, lean_x=0, leg_mode="idle", arm_pose="idle")
        return px

    # Row 3: Water / Annaffiatoio (iconic Stardew sky-blue watering can + sparkling stream!)
    if row == 3:
        if col == 0:
            draw_farmer_base(px, body_dy=0, lean_x=0, leg_mode="stance", arm_pose="forward")
            fill_rect(px, 17, 13, 4, 1, "kc")
            fill_rect(px, 16, 14, 6, 5, "kc")
            fill_rect(px, 17, 15, 4, 3, "c1")
            put(px, 17, 15, "c2")
            put(px, 18, 15, "c3")
            put(px, 20, 17, "c0")
            put(px, 22, 15, "c1")
            put(px, 22, 14, "kc")
        elif col == 1 or col == 2:
            draw_farmer_base(px, body_dy=1, lean_x=1, leg_mode="stance", arm_pose="forward")
            fill_rect(px, 16, 15, 6, 5, "kc")
            fill_rect(px, 17, 16, 4, 3, "c1")
            put(px, 17, 16, "c3")
            put(px, 18, 16, "c2")
            put(px, 20, 18, "c0")
            put(px, 22, 17, "c1")
            put(px, 22, 18, "c0")
            dy = 0 if col == 1 else 2
            put(px, 22, 20 + dy, "c3")
            put(px, 23, 21 + dy, "c2")
            put(px, 21, 22 + dy, "c2")
            put(px, 23, 23 + dy, "c1")
        else:
            draw_farmer_base(px, body_dy=0, lean_x=0, leg_mode="idle", arm_pose="idle")
        return px

    # Row 4: Seed / Semina
    if row == 4:
        if col == 0:
            draw_farmer_base(px, body_dy=0, lean_x=0, leg_mode="stance", arm_pose="down")
            put(px, 17, 17, "sd")
            put(px, 18, 18, "sd0")
        elif col == 1:
            draw_farmer_base(px, body_dy=-1, lean_x=1, leg_mode="stance", arm_pose="forward")
            put(px, 19, 14, "sd")
            put(px, 21, 13, "sd")
            put(px, 22, 15, "sd0")
            put(px, 20, 16, "sd")
        elif col == 2:
            draw_farmer_base(px, body_dy=0, lean_x=1, leg_mode="stance", arm_pose="forward")
            put(px, 20, 18, "sd")
            put(px, 22, 19, "sd")
            put(px, 21, 21, "sd0")
            put(px, 23, 22, "sd")
        else:
            draw_farmer_base(px, body_dy=0, lean_x=0, leg_mode="idle", arm_pose="idle")
        return px

    # Row 5: Harvest / Raccolta (joyful Stardew celebration with happy eyes!)
    if row == 5:
        if col == 0:
            draw_farmer_base(px, body_dy=2, lean_x=1, leg_mode="stance", arm_pose="down")
        elif col == 1:
            draw_farmer_base(px, body_dy=0, lean_x=0, leg_mode="stance", arm_pose="forward")
            put(px, 18, 13, "lf2")
            put(px, 19, 14, "lf1")
            put(px, 18, 14, "lf0")
        elif col == 2:
            draw_farmer_base(px, body_dy=-1, lean_x=0, leg_mode="idle", arm_pose="celebrate", happy=True)
        else:
            draw_farmer_base(px, body_dy=0, lean_x=0, leg_mode="idle", arm_pose="idle")
        return px

    # Row 6: Compost
    if row == 6:
        if col == 0:
            draw_farmer_base(px, body_dy=0, lean_x=0, leg_mode="stance", arm_pose="down")
            fill_rect(px, 16, 16, 4, 3, "kb")
            put(px, 17, 17, "w2")
            put(px, 18, 17, "cm1")
            put(px, 18, 16, "cm2")
        elif col == 1:
            draw_farmer_base(px, body_dy=-1, lean_x=1, leg_mode="stance", arm_pose="forward")
            put(px, 18, 15, "w1")
            put(px, 19, 14, "cm1")
            put(px, 21, 14, "cm2")
            put(px, 22, 16, "cm0")
            put(px, 20, 16, "cm1")
            put(px, 22, 14, "lf1")
        elif col == 2:
            draw_farmer_base(px, body_dy=1, lean_x=1, leg_mode="stance", arm_pose="forward")
            put(px, 19, 18, "cm1")
            put(px, 21, 19, "cm0")
            put(px, 22, 20, "cm2")
            put(px, 20, 21, "cm1")
            put(px, 22, 22, "cm0")
            put(px, 19, 23, "cm2")
            put(px, 21, 23, "cm1")
            put(px, 23, 22, "lf1")
        else:
            draw_farmer_base(px, body_dy=0, lean_x=0, leg_mode="idle", arm_pose="idle")
        return px

    # Row 7: Probe / Sonda NPK
    if row == 7:
        if col == 0:
            draw_farmer_base(px, body_dy=0, lean_x=0, leg_mode="stance", arm_pose="forward")
            fill_rect(px, 18, 11, 3, 2, "km")
            put(px, 19, 11, "py")
            draw_line_px(px, 19, 13, 19, 20, "m1")
            put(px, 19, 14, "m2")
            put(px, 19, 21, "pg")
            put(px, 19, 22, "py")
        elif col == 1:
            draw_farmer_base(px, body_dy=1, lean_x=1, leg_mode="stance", arm_pose="down")
            fill_rect(px, 19, 15, 3, 2, "km")
            put(px, 20, 15, "py")
            draw_line_px(px, 20, 17, 20, 24, "m1")
            put(px, 20, 18, "m2")
            put(px, 20, 16, "pg")
            put(px, 19, 24, "cm1")
            put(px, 21, 24, "cm1")
        elif col == 2:
            draw_farmer_base(px, body_dy=0, lean_x=1, leg_mode="stance", arm_pose="forward")
            fill_rect(px, 19, 14, 3, 2, "km")
            put(px, 20, 14, "py")
            put(px, 20, 15, "pg")
            put(px, 21, 13, "py")
            draw_line_px(px, 20, 16, 20, 24, "m1")
            put(px, 20, 18, "m2")
            put(px, 19, 24, "cm1")
            put(px, 21, 24, "cm0")
        else:
            draw_farmer_base(px, body_dy=0, lean_x=0, leg_mode="idle", arm_pose="idle")
        return px

    return px


def generate():
    cols, rows = 4, 8
    fw, fh = 24, 28
    sw, sh = cols * fw, rows * fh
    sheet = [(0, 0, 0, 0)] * (sw * sh)

    for r in range(rows):
        for c in range(cols):
            frame = make_frame(r, c)
            for y in range(fh):
                for x in range(fw):
                    sheet[(r * fh + y) * sw + (c * fw + x)] = frame[y * fw + x]

    write_png(os.path.join(TILES_DIR, "farmer_sheet.png"), sw, sh, sheet)

    # 5x zoomed QA preview on warm Stardew parchment
    scale = 5
    pw, ph = sw * scale, sh * scale
    prev = [(242, 224, 186, 255)] * (pw * ph)
    for y in range(sh):
        for x in range(sw):
            col = sheet[y * sw + x]
            for sy in range(scale):
                for sx in range(scale):
                    idx = (y * scale + sy) * pw + (x * scale + sx)
                    prev[idx] = blend_over(prev[idx], col)
    write_png(os.path.join(PREVIEW_DIR, "farmer_sheet_preview.png"), pw, ph, prev)
    print("Generated Stardew-style 24x28 farmer_sheet.png (4x8)!")


if __name__ == "__main__":
    generate()
