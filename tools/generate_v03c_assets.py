#!/usr/bin/env python3
"""
Stardew Valley-style pixel art generator for Ortobio v0.3c:
  - 1x1 Field Structures (structures_atlas.png: 48x20 = 3 cols x 16x20)
      0: telo_tnt (semi-translucent warm agricultural fleece dome with wooden pegs)
      1: campana_vetro (translucent sky-blue glass cloche with specular glint & brass ring)
      2: irrigatore_base (copper & iron 3x3 Stardew sprinkler on stone collar)
  - 6 crisp 16x16 Stardew UI icons:
      icon_concime_n.png, icon_concime_p.png, icon_concime_k.png,
      icon_telo_tnt.png, icon_campana_vetro.png, icon_irrigatore_base.png
  - 5x zoomed QA preview: assets/previews/v03c_structures_preview.png
"""

import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TILES_DIR = os.path.join(ROOT, "assets", "tiles")
UI_DIR = os.path.join(ROOT, "assets", "ui")
PREVIEW_DIR = os.path.join(ROOT, "assets", "previews")

CH = {
    ".": (0, 0, 0, 0),
    "h": (24, 16, 12, 84),       # Soft ground shadow
    # Outlines
    "K": (58, 36, 22, 255),      # Warm wood/burlap outline
    "G": (26, 60, 26, 255),      # Deep forest outline
    "B": (34, 72, 108, 255),     # Deep glass/blue outline
    "S": (44, 52, 66, 255),      # Steel/iron outline
    "R": (96, 24, 34, 255),      # Berry/potash outline
    "O": (118, 66, 18, 255),     # Warm amber/copper outline
    # Translucent TNT fleece (lets crop peek through!)
    "f": (246, 242, 230, 178),   # Bright fleece mid
    "F": (255, 252, 244, 212),   # Sunlit fleece ridge
    "e": (214, 206, 188, 172),   # Shaded fleece fold
    "E": (176, 166, 146, 215),   # Fleece hem / outline
    # Opaque fleece (for UI icon)
    "w": (236, 228, 210, 255),
    "W": (254, 250, 240, 255),
    "v": (196, 186, 166, 255),
    # Translucent Glass Cloche (Stardew greenhouse glass!)
    "g": (132, 206, 236, 125),   # Clear blue glass tint
    "q": (188, 234, 250, 165),   # Bright glass sheen
    "Q": (244, 252, 255, 232),   # Crisp white specular glint
    "d": (74, 142, 178, 185),    # Shaded glass rim
    # Opaque glass (for UI icon)
    "c": (118, 194, 226, 255),
    "C": (184, 232, 248, 255),
    "X": (248, 252, 255, 255),
    "b": (62, 128, 172, 255),
    # Wood / Burlap / Brass / Copper
    "u": (96, 58, 32, 255),
    "U": (152, 100, 56, 255),
    "x": (204, 148, 92, 255),
    "z": (236, 192, 134, 255),
    "y": (196, 132, 34, 255),
    "Y": (244, 198, 66, 255),
    "Z": (255, 236, 138, 255),
    # Steel / Iron
    "s": (94, 106, 122, 255),
    "t": (152, 166, 184, 255),
    "T": (214, 224, 236, 255),
    # Leaf Greens (Concime N)
    "0": (44, 92, 38, 255),
    "1": (78, 142, 52, 255),
    "2": (128, 192, 74, 255),
    "3": (188, 228, 114, 255),
    # Amber / Root Gold (Concime P)
    "a": (176, 98, 28, 255),
    "A": (232, 152, 48, 255),
    "j": (252, 208, 104, 255),
    # Berry / Potash Crimson (Concime K)
    "r": (146, 36, 62, 255),
    "p": (206, 64, 96, 255),
    "P": (246, 132, 156, 255),
    # Iridium / Royal Amethyst (Irrigatore Pro Lv.3)
    "M": (62, 30, 88, 255),
    "m": (118, 64, 168, 255),
    "l": (176, 114, 224, 255),
    "L": (228, 192, 252, 255),
}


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


def parse_grid(rows: list[str], w: int = 16, h: int = 16) -> list[tuple[int, int, int, int]]:
    assert len(rows) == h, f"Expected {h} rows, got {len(rows)}"
    px = [(0, 0, 0, 0)] * (w * h)
    for y, row in enumerate(rows):
        assert len(row) == w, f"Row {y} expected width {w}, got {len(row)}: {row!r}"
        for x, ch in enumerate(row):
            px[y * w + x] = CH[ch]
    return px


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


def stamp(dst, dw, ox, oy, src, sw, sh):
    for y in range(sh):
        for x in range(sw):
            idx = (oy + y) * dw + (ox + x)
            dst[idx] = blend_over(dst[idx], src[y * sw + x])


# ==============================================================================
# 1. Field Structures (16x20 volumetric 3/4 overlays for structures_atlas.png)
# ==============================================================================
def make_structure_tnt():
    # Semi-translucent warm agricultural fleece dome pinned with tiny wooden pegs!
    return parse_grid([
        "................",
        "................",
        "................",
        "................",
        ".....EEEEEE.....",
        "...EEFFfffeEE...",
        "..EFFffffffeeE..",
        ".EFffFffffeffeE.",
        ".EFffffFfffeefE.",
        ".EfffffFfffeeeE.",
        ".EfffffefffeefE.",
        ".EeffffeeffeeeE.",
        ".EeeeeeeeeeeeeE.",
        ".KEEEEEEEEEEEEK.",
        ".KUKeeeeeeeeKUK.",
        "..K.hhhhhhhh.K..",
        "................",
        "................",
        "................",
        "................",
    ], 16, 20)


def make_structure_cloche():
    # Iconic Stardew glass bell cloche: sky-blue translucent dome, specular glint & brass ring!
    return parse_grid([
        "................",
        "......BBBB......",
        ".....BQqqdB.....",
        "......BddB......",
        "....BBqggdBB....",
        "...BqQgggggdB...",
        "..BqQgggggggdB..",
        "..BqggggggggdB..",
        ".BqggggggggggdB.",
        ".BqggggggggggdB.",
        ".BgggggggggggdB.",
        ".BgggggggggggdB.",
        ".BgggggggggggdB.",
        ".BdgggggggggddB.",
        ".OYYYYYYYYYYYYO.",
        ".OyyYYYYYYYYyyO.",
        "..OOyyyyyyyyOO..",
        "...hhhhhhhhhh...",
        "................",
        "................",
    ], 16, 20)


def make_structure_sprinkler_base():
    # Lv.1 Cross Sprinkler (4 cardinal + center): compact iron/stone cross nozzle
    return parse_grid([
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "......SSSS......",
        "....SSTTTsSS....",
        "...STTsTTstTS...",
        "....SS.tt.SS....",
        "......SttS......",
        ".....SsttsS.....",
        "....SsstttsS....",
        "....SsstttsS....",
        ".....SssssS.....",
        "......SSSS......",
        ".....hhhhhh.....",
        "................",
        "................",
        "................",
    ], 16, 20)


def make_structure_sprinkler_quality():
    # Lv.2 Quality Sprinkler (3x3): copper & iron 4-way Stardew sprinkler
    return parse_grid([
        "................",
        "................",
        "................",
        "................",
        "................",
        "......OOOO......",
        ".....OZYYyO.....",
        "..SSSOYyyYOSSS..",
        ".STTTsOyyOsTTTS.",
        "..SSS.SttS.SSS..",
        "......STtS......",
        ".....SSTtsS.....",
        "....SstTTtsS....",
        "...SstTTTTtsS...",
        "...SssttttssS...",
        "....SssssssS....",
        ".....SSSSSS.....",
        "....hhhhhhhh....",
        "................",
        "................",
    ], 16, 20)


def make_structure_sprinkler_pro():
    # Lv.3 Pro Sprinkler (5x5): gold & amethyst iridium-style turret sprinkler
    return parse_grid([
        "................",
        "................",
        "................",
        "................",
        "......OOOO......",
        ".....OZYYyO.....",
        "..MMMOYllYOMMM..",
        ".MLllMOyyOMllLM.",
        "..MMMOSyySOMMM..",
        ".....OMllMO.....",
        "....OMlLLlmO....",
        "...OMllLLllmO...",
        "..OYYmllllmYYO..",
        "..OyyMmmmmMyyO..",
        "...OOmmmmmmOO...",
        "....OMMMMMMO....",
        "....hhhhhhhh....",
        "................",
        "................",
        "................",
    ], 16, 20)


# ==============================================================================
# 2. Crisp 16x16 Stardew UI Icons (3 NPK Fertilizers + 3 Structures)
# ==============================================================================
def make_npk_icon(variant: str):
    if variant == "n":
        # Leaf-green Nitrogen pouch with vibrant emerald leaf emblem!
        return parse_grid([
            "................",
            ".....GGGGGG.....",
            "....G322211G....",
            ".....GGyyGG.....",
            "....G322211G....",
            "...G32211100G...",
            "...G22G33G00G...",
            "..G22G3221G00G..",
            "..G21G2110G00G..",
            "..G111G10G000G..",
            "..G1111GG0000G..",
            "...G11000000G...",
            "...G00000000G...",
            "....GGGGGGGG....",
            "................",
            "................",
        ])
    if variant == "p":
        # Warm golden-amber Phosphorus pouch with sunlit root emblem!
        return parse_grid([
            "................",
            ".....OOOOOO.....",
            "....OjAAAAaO....",
            ".....OOyyOO.....",
            "....OjAAAAaO....",
            "...OjAAaaaaOO...",
            "...OAAOjjOaaO...",
            "..OAAOjAAaOaaO..",
            "..OAaOAAAAOaaO..",
            "..OaaOOaaOOaaO..",
            "..OaaaOaaOaaaO..",
            "...OaaaaaaaaO...",
            "...OaaaaaaaaO...",
            "....OOOOOOOO....",
            "................",
            "................",
        ])
    # Berry-crimson Potassium pouch with bright fruit-potash emblem!
    return parse_grid([
        "................",
        ".....RRRRRR.....",
        "....RPpppprR....",
        ".....RRyyRR.....",
        "....RPpppprR....",
        "...RPppprrrR....",
        "...RppRWWpRrR...",
        "..RppRWPPprRrR..",
        "..RprRPPpprRrR..",
        "..RrrRppprrRrR..",
        "..RrrrRrrrRrrR..",
        "...RrrrrrrrrR...",
        "...RrrrrrrrrR...",
        "....RRRRRRRR....",
        "................",
        "................",
    ])


def make_icon_tnt():
    return parse_grid([
        "................",
        "................",
        ".....KKKKKK.....",
        "...KKWWwwwvKK...",
        "..KWWwwwwwwvvK..",
        ".KWwwWwwwwvwwvK.",
        ".KWwwwwWwwwvvvK.",
        ".KwwwwwWwwwvvvK.",
        ".KwwwwwvwwwvvvK.",
        ".KvwwwwvvwwvvvK.",
        ".KvvvvvvvvvvvvK.",
        ".KUKKKKKKKKKKUK.",
        ".KUK........KUK.",
        "..K..........K..",
        "................",
        "................",
    ])


def make_icon_cloche_light():
    # Lv.3 Campana Luce: glass cloche with golden brass frame + warm glowing grow-light bulb inside!
    return parse_grid([
        "......OOOO......",
        ".....OZYYyO.....",
        "......OyyO......",
        "....BBCZZbBB....",
        "...BCXZZZZcbB...",
        "..BCXZZYYZZcbB..",
        "..BCcZYYYYZcbB..",
        ".BCccZZYYZZccbB.",
        ".BCcccZZZZcccbB.",
        ".BccccccccccccB.",
        ".BccccccccccccB.",
        ".BbccccccccbbbB.",
        ".OYYYYYYYYYYYYO.",
        ".OyyYYYYYYYYyyO.",
        "..OOyyyyyyyyOO..",
        "................",
    ])


def make_icon_sprinkler(tier: int = 1):
    if tier == 1:
        return parse_grid([
            "................",
            "................",
            "......SSSS......",
            "....SSTTTsSS....",
            "...STTsTTstTS...",
            "....SS.tt.SS....",
            "......SttS......",
            ".....SsttsS.....",
            "....SsstttsS....",
            "....SsstttsS....",
            ".....SssssS.....",
            "......SSSS......",
            "................",
            "................",
            "................",
            "................",
        ])
    if tier == 2:
        return parse_grid([
            "................",
            "......OOOO......",
            ".....OZYYyO.....",
            "..SSSOYyyYOSSS..",
            ".STTTsOyyOsTTTS.",
            "..SSS.SttS.SSS..",
            "......STtS......",
            ".....SSTtsS.....",
            "....SstTTtsS....",
            "...SstTTTTtsS...",
            "...SssttttssS...",
            "....SssssssS....",
            ".....SSSSSS.....",
            "................",
            "................",
            "................",
        ])
    return parse_grid([
        "................",
        "......OOOO......",
        ".....OZYYyO.....",
        "..MMMOYllYOMMM..",
        ".MLllMOyyOMllLM.",
        "..MMMOSyySOMMM..",
        ".....OMllMO.....",
        "....OMlLLlmO....",
        "...OMllLLllmO...",
        "..OYYmllllmYYO..",
        "..OyyMmmmmMyyO..",
        "...OOmmmmmmOO...",
        "....OMMMMMMO....",
        "................",
        "................",
        "................",
    ])


def main() -> None:
    # 1. structures_atlas.png (80x20 = 5 cols of 16x20)
    aw, ah = 80, 20
    atlas = [(0, 0, 0, 0)] * (aw * ah)
    structs = [
        make_structure_tnt(),
        make_structure_cloche(),
        make_structure_sprinkler_base(),
        make_structure_sprinkler_quality(),
        make_structure_sprinkler_pro(),
    ]
    for idx, sp in enumerate(structs):
        stamp(atlas, aw, idx * 16, 0, sp, 16, 20)
    write_png(os.path.join(TILES_DIR, "structures_atlas.png"), aw, ah, atlas)

    # 2. 9 UI icons (16x16)
    icons = [
        ("icon_concime_n.png", make_npk_icon("n")),
        ("icon_concime_p.png", make_npk_icon("p")),
        ("icon_concime_k.png", make_npk_icon("k")),
        ("icon_telo_tnt.png", make_icon_tnt()),
        ("icon_campana_vetro.png", parse_grid([
            "......BBBB......",
            ".....BXCCbB.....",
            "......BbbB......",
            "....BBCccbBB....",
            "...BCXcccccbB...",
            "..BCXcccccccbB..",
            "..BCccccccccbB..",
            ".BCccccccccccbB.",
            ".BCccccccccccbB.",
            ".BcccccccccccbB.",
            ".BcccccccccccbB.",
            ".BbccccccccbbbB.",
            ".KxxxxxxxxxxxxK.",
            ".KUUxxxxxxxxUUK.",
            "..KKUUUUUUUUKK..",
            "................",
        ])),
        ("icon_campana_luce.png", make_icon_cloche_light()),
        ("icon_irrigatore_base.png", make_icon_sprinkler(1)),
        ("icon_irrigatore_qualita.png", make_icon_sprinkler(2)),
        ("icon_irrigatore_pro.png", make_icon_sprinkler(3)),
    ]
    for fname, px in icons:
        write_png(os.path.join(UI_DIR, fname), 16, 16, px)

    # 3. 5x zoomed QA preview on warm parchment + soil swatch
    sc = 4
    gw, gh = len(icons) * 18 + 4, 44
    grid = [(242, 224, 186, 255)] * (gw * gh)
    for idx, sp in enumerate(structs):
        ox = 4 + idx * 24
        for yy in range(16):
            for xx in range(16):
                grid[(4 + yy) * gw + (ox + xx)] = (118, 78, 50, 255)
        stamp(grid, gw, ox, 2, sp, 16, 20)
    for idx, (_, px) in enumerate(icons):
        stamp(grid, gw, 2 + idx * 18, 25, px, 16, 16)

    pw, ph = gw * sc, gh * sc
    prev = [(0, 0, 0, 0)] * (pw * ph)
    for y in range(gh):
        for x in range(gw):
            col = grid[y * gw + x]
            for sy in range(sc):
                off = (y * sc + sy) * pw + x * sc
                for sx in range(sc):
                    prev[off + sx] = col
    write_png(os.path.join(PREVIEW_DIR, "v03c_structures_preview.png"), pw, ph, prev)
    print("Generated v0.3c Stardew structures_atlas.png (5 cols) and 10 UI icons!")


if __name__ == "__main__":
    main()
