#!/usr/bin/env python3
"""
Authentic Stardew Valley UI 9-patch kit & 16x16 HUD pixel icons for Ortobio.
True ConcernedApe Stardew aesthetic:
  - Warm sunlit golden parchment (#FAD798 / #F4C882) everywhere — NEVER dark black/brown boxes!
  - Carved cinnamon-oak wood borders (#5B220A rim, #B95E22 body, #E89238/#FFBE62 top-left bevel)
  - Recessed tan-parchment slots (#E3AC6A) with iconic bright crimson-red selection frame (#C92418)
  - Tactile Stardew parchment, emerald-CTA, gold-accent, and iconic red-X 9-patch buttons
  - Crisp 16x16 pixel HUD icons (Gold coin, Energy badge, Sun/Cloud/Rain/Frost weather)

Generates:
  - assets/ui/stardew_panel.png          (24x24, 6px margin: main golden parchment + carved oak frame)
  - assets/ui/stardew_subpanel.png       (24x24, 5px margin: recessed tan parchment card)
  - assets/ui/stardew_slot.png           (24x24, 5px margin: recessed tan inventory/hotbar slot)
  - assets/ui/stardew_slot_selected.png  (24x24, 5px margin: bright red Stardew active slot)
  - assets/ui/stardew_btn.png            (24x24, 5px margin: raised cream parchment button)
  - assets/ui/stardew_btn_hover.png      (24x24, 5px margin: sunlit hover parchment button)
  - assets/ui/stardew_btn_pressed.png    (24x24, 5px margin: pressed tan parchment button)
  - assets/ui/stardew_btn_green.png      (24x24, 5px margin: lush Stardew emerald CTA button)
  - assets/ui/stardew_btn_green_h.png    (24x24, 5px margin: hover emerald CTA button)
  - assets/ui/stardew_btn_gold.png       (24x24, 5px margin: warm golden amber accent button)
  - assets/ui/stardew_btn_gold_h.png     (24x24, 5px margin: hover golden accent button)
  - assets/ui/stardew_btn_red.png        (24x24, 5px margin: iconic Stardew red close/danger button)
  - assets/ui/stardew_btn_red_h.png      (24x24, 5px margin: hover red button)
  - assets/ui/hud_coin.png               (16x16 golden Stardew coin icon)
  - assets/ui/hud_energy.png             (16x16 green Stardew energy badge)
  - assets/ui/hud_weather_sun.png        (16x16 sunny weather badge)
  - assets/ui/hud_weather_cloud.png      (16x16 cloudy weather badge)
  - assets/ui/hud_weather_rain.png       (16x16 rainy weather badge)
  - assets/ui/hud_weather_frost.png      (16x16 frost weather badge)
  - assets/previews/stardew_ui_preview.png (4x zoomed QA showcase)
"""

import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UI_DIR = os.path.join(ROOT, "assets", "ui")
PREVIEW_DIR = os.path.join(ROOT, "assets", "previews")


class Canvas:
    def __init__(self, w: int, h: int) -> None:
        self.w = w
        self.h = h
        self.data = bytearray(w * h * 4)

    def px(self, x: int, y: int, col: tuple[int, int, int, int]) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            i = (y * self.w + x) * 4
            self.data[i : i + 4] = bytes(col)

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


# ==============================================================================
# Authentic Stardew Valley UI Palette
# ==============================================================================
TR = (0, 0, 0, 0)
OUT = (91, 34, 10, 255)        # Classic Stardew warm dark mahogany outline
W_DK = (138, 60, 20, 255)      # Shaded cinnamon-oak wood
W_MD = (186, 94, 34, 255)      # Warm cinnamon wood border
W_LT = (232, 146, 56, 255)     # Sunlit honey-orange bevel
W_HI = (255, 194, 102, 255)    # Bright corner bevel catch-light
W_GR = (116, 48, 16, 255)      # Inner wood groove

PARCH = (250, 215, 152, 255)   # Iconic Stardew warm sunlit parchment fill!
PARCH_SH = (224, 174, 106, 255)# Inner parchment cast shadow
PARCH_HI = (255, 232, 182, 255)# Warm parchment top catch-light

SUB_BG = (232, 182, 118, 255)  # Recessed tan parchment sub-card
SUB_SH = (196, 138, 76, 255)   # Recessed inner shadow
SUB_HI = (248, 210, 148, 255)  # Recessed bottom-right lip
SUB_RIM = (146, 74, 30, 255)   # Warm cinnamon thin border

SLOT_BG = (228, 174, 108, 255) # Stardew inventory slot tan well
SLOT_SH = (182, 122, 64, 255)  # Top/left inner bevel shadow
SLOT_HI = (248, 208, 146, 255) # Bottom/right warm lip
SLOT_OUT = (128, 60, 22, 255)

SEL_OUT = (112, 16, 12, 255)   # Iconic Stardew hotbar crimson selection rim!
SEL_RED = (212, 42, 26, 255)
SEL_HI = (255, 104, 62, 255)
SEL_BG = (255, 230, 174, 255)

BRASS = (255, 216, 92, 255)


def make_main_panel() -> Canvas:
    """24x24 Iconic Stardew Valley golden parchment window with carved cinnamon-oak frame."""
    c = Canvas(24, 24)
    # Rounded outer silhouette (notched 2px corners like Stardew!)
    c.rect(2, 0, 20, 24, OUT)
    c.rect(0, 2, 24, 20, OUT)
    c.rect(1, 1, 22, 22, OUT)
    # Carved cinnamon-oak border band (px 1..4)
    c.rect(2, 1, 20, 22, W_MD)
    c.rect(1, 2, 22, 20, W_MD)
    # Top & left sunlit honey-orange bevel
    c.rect(2, 1, 20, 1, W_HI)
    c.rect(1, 2, 1, 20, W_HI)
    c.rect(2, 2, 19, 1, W_LT)
    c.rect(2, 2, 1, 19, W_LT)
    # Bottom & right shaded oak bevel
    c.rect(2, 22, 20, 1, W_DK)
    c.rect(22, 2, 1, 20, W_DK)
    c.rect(3, 21, 19, 1, W_DK)
    c.rect(21, 3, 1, 19, W_DK)
    # Corner ornamental pegs (warm gold/amber rivets)
    for rx, ry in [(2, 2), (21, 2), (2, 21), (21, 21)]:
        c.px(rx, ry, BRASS)
    c.px(3, 2, W_HI)
    c.px(2, 3, W_HI)
    # Crisp inner mahogany groove (px 4)
    c.box(4, 4, 16, 16, W_GR)
    # Golden sunlit parchment interior (px 5..18)
    c.rect(5, 5, 14, 14, PARCH)
    # Soft Stardew inner top/left cast shadow + bottom/right warm sheen
    c.rect(5, 5, 14, 1, PARCH_SH)
    c.rect(5, 5, 1, 14, PARCH_SH)
    c.rect(6, 18, 13, 1, PARCH_HI)
    c.rect(18, 6, 1, 13, PARCH_HI)
    return c


def make_subpanel() -> Canvas:
    """24x24 Recessed warm tan-parchment card (for shop rows, ledger sections, coin trough)."""
    c = Canvas(24, 24)
    c.rect(1, 0, 22, 24, SUB_RIM)
    c.rect(0, 1, 24, 22, SUB_RIM)
    c.rect(1, 1, 22, 22, SUB_BG)
    # Subtle top/left inner shadow + bottom/right warm catch-light
    c.rect(1, 1, 22, 1, SUB_SH)
    c.rect(1, 1, 1, 22, SUB_SH)
    c.rect(2, 2, 20, 1, (214, 162, 100, 255))
    c.rect(2, 22, 21, 1, SUB_HI)
    c.rect(22, 2, 1, 21, SUB_HI)
    return c


def make_slot(selected: bool) -> Canvas:
    """24x24 Stardew recessed tan inventory slot or bright crimson-red selected hotbar slot."""
    c = Canvas(24, 24)
    if not selected:
        c.rect(1, 0, 22, 24, SLOT_OUT)
        c.rect(0, 1, 24, 22, SLOT_OUT)
        c.rect(1, 1, 22, 22, W_LT)
        c.rect(2, 2, 20, 20, SLOT_OUT)
        c.rect(3, 3, 18, 18, SLOT_BG)
        # Deep inner top/left slot shadow + warm bottom/right lip
        c.rect(3, 3, 18, 1, SLOT_SH)
        c.rect(3, 3, 1, 18, SLOT_SH)
        c.rect(4, 20, 17, 1, SLOT_HI)
        c.rect(20, 4, 1, 17, SLOT_HI)
    else:
        # Iconic Stardew bold crimson-red active selection frame!
        c.rect(1, 0, 22, 24, SEL_OUT)
        c.rect(0, 1, 24, 22, SEL_OUT)
        c.rect(1, 1, 22, 22, SEL_RED)
        c.rect(1, 1, 22, 1, SEL_HI)
        c.rect(1, 1, 1, 22, SEL_HI)
        c.box(3, 3, 18, 18, SEL_OUT)
        c.rect(4, 4, 16, 16, SEL_BG)
        c.rect(4, 4, 16, 1, PARCH_HI)
        c.rect(4, 4, 1, 16, PARCH_HI)
    return c


def make_button(rim, dark, mid, light, hi, pressed=False) -> Canvas:
    """24x24 Crisp Stardew beveled tactile button."""
    c = Canvas(24, 24)
    c.rect(2, 0, 20, 24, rim)
    c.rect(0, 2, 24, 20, rim)
    c.rect(1, 1, 22, 22, rim)
    c.rect(2, 1, 20, 22, mid)
    c.rect(1, 2, 22, 20, mid)
    if not pressed:
        # Raised sunlit top/left bevel, rich shaded bottom/right lip
        c.rect(2, 1, 20, 1, hi)
        c.rect(1, 2, 1, 20, hi)
        c.rect(2, 2, 19, 1, light)
        c.rect(2, 2, 1, 19, light)
        c.rect(2, 22, 20, 1, dark)
        c.rect(22, 2, 1, 20, dark)
        c.rect(3, 21, 19, 1, dark)
        c.rect(21, 3, 1, 19, dark)
        c.px(2, 2, hi)
    else:
        # Pressed recessed bevel
        c.rect(2, 1, 20, 2, dark)
        c.rect(1, 2, 2, 20, dark)
        c.rect(3, 22, 19, 1, light)
        c.rect(22, 3, 1, 19, light)
    return c


# ==============================================================================
# Crisp 16x16 Stardew Pixel HUD Icons (strict 1-char grids!)
# ==============================================================================
ICON_PAL = {
    ".": TR,
    "K": (72, 36, 14, 255),
    "y": (184, 118, 18, 255),
    "Y": (244, 194, 48, 255),
    "Z": (255, 238, 134, 255),
    "W": (255, 250, 234, 255),
    "g": (28, 76, 26, 255),
    "G": (68, 152, 48, 255),
    "L": (132, 212, 74, 255),
    "M": (202, 242, 136, 255),
    "b": (34, 78, 132, 255),
    "B": (76, 152, 218, 255),
    "c": (152, 214, 248, 255),
    "C": (220, 244, 255, 255),
    "s": (118, 128, 142, 255),
    "S": (182, 192, 206, 255),
    "r": (176, 44, 34, 255),
    "o": (242, 128, 36, 255),
}


def make_icon_grid(rows: list[str]) -> Canvas:
    assert len(rows) == 16
    c = Canvas(16, 16)
    for y, row in enumerate(rows):
        assert len(row) == 16, f"Row {y} len={len(row)}"
        for x, ch in enumerate(row):
            c.px(x, y, ICON_PAL[ch])
    return c


def main() -> None:
    panel = make_main_panel()
    sub = make_subpanel()
    slot = make_slot(False)
    slot_sel = make_slot(True)

    # Tactile Stardew parchment buttons
    btn_n = make_button(OUT, (206, 146, 82, 255), (250, 218, 156, 255), (255, 232, 182, 255), (255, 244, 212, 255))
    btn_h = make_button(OUT, (216, 158, 92, 255), (255, 232, 180, 255), (255, 244, 210, 255), (255, 250, 232, 255))
    btn_p = make_button(OUT, (186, 126, 66, 255), (226, 174, 108, 255), (244, 204, 140, 255), (250, 218, 156, 255), pressed=True)

    # Lush Stardew emerald CTA button
    g_rim = (28, 66, 24, 255)
    btn_gn = make_button(g_rim, (48, 114, 38, 255), (78, 156, 54, 255), (118, 194, 78, 255), (168, 224, 116, 255))
    btn_gh = make_button(g_rim, (58, 130, 44, 255), (96, 178, 66, 255), (142, 214, 96, 255), (192, 238, 142, 255))

    # Warm honey-gold accent button
    y_rim = (108, 56, 14, 255)
    btn_yn = make_button(y_rim, (184, 112, 26, 255), (236, 168, 52, 255), (252, 206, 94, 255), (255, 234, 148, 255))
    btn_yh = make_button(y_rim, (198, 128, 36, 255), (248, 188, 72, 255), (255, 222, 122, 255), (255, 244, 180, 255))

    # Iconic Stardew red close/danger button
    r_rim = (96, 18, 14, 255)
    btn_rn = make_button(r_rim, (152, 34, 26, 255), (206, 54, 40, 255), (236, 94, 72, 255), (252, 146, 118, 255))
    btn_rh = make_button(r_rim, (172, 42, 32, 255), (226, 72, 54, 255), (248, 118, 92, 255), (255, 172, 144, 255))

    # Save 9-patch textures (also keep legacy names updated so zero callers ever break!)
    panel.save_png(os.path.join(UI_DIR, "stardew_panel.png"))
    panel.save_png(os.path.join(UI_DIR, "stardew_panel_parchment.png"))
    panel.save_png(os.path.join(UI_DIR, "stardew_panel_wood.png"))
    sub.save_png(os.path.join(UI_DIR, "stardew_subpanel.png"))
    slot.save_png(os.path.join(UI_DIR, "stardew_slot.png"))
    slot_sel.save_png(os.path.join(UI_DIR, "stardew_slot_selected.png"))
    btn_n.save_png(os.path.join(UI_DIR, "stardew_btn.png"))
    btn_h.save_png(os.path.join(UI_DIR, "stardew_btn_hover.png"))
    btn_p.save_png(os.path.join(UI_DIR, "stardew_btn_pressed.png"))
    btn_gn.save_png(os.path.join(UI_DIR, "stardew_btn_green.png"))
    btn_gh.save_png(os.path.join(UI_DIR, "stardew_btn_green_h.png"))
    btn_yn.save_png(os.path.join(UI_DIR, "stardew_btn_gold.png"))
    btn_yh.save_png(os.path.join(UI_DIR, "stardew_btn_gold_h.png"))
    btn_rn.save_png(os.path.join(UI_DIR, "stardew_btn_red.png"))
    btn_rh.save_png(os.path.join(UI_DIR, "stardew_btn_red_h.png"))

    # Crisp 16x16 Stardew HUD Icons
    hud_coin = make_icon_grid([
        "................",
        ".....KKKKKK.....",
        "...KKZZYYYYKK...",
        "..KZWZYYYYYyYK..",
        "..KZZYYKKYYyYK..",
        ".KZZYYKyyKYYyYK.",
        ".KZYyYKyyYYYYyK.",
        ".KZYyYKyyKYYyyK.",
        ".KZYyYKyyKKYyyK.",
        ".KZYyyKyyKYYyyK.",
        ".KZYyyyKKYYyyyK.",
        "..KYYyYYYYyyyK..",
        "..KYYYYyyyyyyK..",
        "...KKyyyyyyKK...",
        ".....KKKKKK.....",
        "................",
    ])
    hud_energy = make_icon_grid([
        "................",
        ".....gggggg.....",
        "...ggMMLLLLgg...",
        "..gMWMLLLLGGg...",
        "..gMMLLLLGGGGg..",
        ".gMLLGGGGGGGGg..",
        ".gMLGWWWWGGGGg..",
        ".gMLGWGGGGGGGg..",
        ".gMLGWWWGGGGGg..",
        ".gMLGWGGGGGGGg..",
        ".gMLGWWWWGGGGg..",
        "..gLGGGGGGGGGg..",
        "..gGGGGGGGGGGg..",
        "...ggGGGGGGgg...",
        ".....gggggg.....",
        "................",
    ])
    hud_sun = make_icon_grid([
        ".......Y........",
        "..Y....Z....Y...",
        "...Y..KKK..Y....",
        "....KKZZYKK.....",
        "...KZWZZYYYk....".replace("k", "K"),
        "..KZZZYYYYyYK...",
        "YZKZZYYYYYyyKZY.",
        "..KZYYYYYYyyK...",
        "..KYYYYYYyyyK...",
        "...KYYYYyyyK....",
        "....KKyyyKK.....",
        "...Y..KKK..Y....",
        "..Y....Y....Y...",
        ".......Y........",
        "................",
        "................",
    ])
    hud_cloud = make_icon_grid([
        "................",
        "................",
        "......ssss......",
        "....ssWWWSss....",
        "...sWWWWWSSSs...",
        "..sWWWWWSSSSs...",
        ".sWWWWWSSSSSSs..",
        ".sWWWWSSSSSSSs..",
        ".sSSSSSSSSSSSs..",
        "..sssssssssss...",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
    ])
    hud_rain = make_icon_grid([
        "................",
        "......ssss......",
        "....ssWWWSss....",
        "...sWWWWWSSSs...",
        "..sWWWWWSSSSs...",
        ".sWWWWSSSSSSSs..",
        ".sSSSSSSSSSSSs..",
        "..sssssssssss...",
        "................",
        "...b....b....b..",
        "..bCb..bCb..bCb.",
        "..bBb..bBb..bBb.",
        "...b....b....b..",
        ".....b....b.....",
        "....bCb..bCb....",
        ".....b....b.....",
    ])
    hud_frost = make_icon_grid([
        ".......C........",
        "....c..C..c.....",
        ".....BCCB.......",
        "..c....C....c...",
        "...B..CC...B....",
        ".CcBWCCBcC......",
        "...B..CC...B....",
        "..c....C....c...",
        ".....BCCB.......",
        "....c..C..c.....",
        ".......C........",
        "................",
        "................",
        "................",
        "................",
        "................",
    ])

    hud_coin.save_png(os.path.join(UI_DIR, "hud_coin.png"))
    hud_energy.save_png(os.path.join(UI_DIR, "hud_energy.png"))
    hud_sun.save_png(os.path.join(UI_DIR, "hud_weather_sun.png"))
    hud_cloud.save_png(os.path.join(UI_DIR, "hud_weather_cloud.png"))
    hud_rain.save_png(os.path.join(UI_DIR, "hud_weather_rain.png"))
    hud_frost.save_png(os.path.join(UI_DIR, "hud_weather_frost.png"))

    # 4x zoomed QA preview of entire Stardew UI kit!
    sc = 4
    tiles_r1 = [panel, sub, slot, slot_sel, btn_n, btn_h, btn_p]
    tiles_r2 = [btn_gn, btn_yn, btn_rn, hud_coin, hud_energy, hud_sun, hud_rain]
    pw = (len(tiles_r1) * 28 + 4) * sc
    ph = 60 * sc
    prev = Canvas(pw, ph)
    prev.rect(0, 0, pw, ph, (56, 102, 44, 255))  # Meadow green backdrop!
    for r_i, row_items in enumerate([tiles_r1, tiles_r2]):
        for idx, item in enumerate(row_items):
            ox = (4 + idx * 28 + (24 - item.w) // 2) * sc
            oy = (4 + r_i * 28 + (24 - item.h) // 2) * sc
            for y in range(item.h):
                for x in range(item.w):
                    i = (y * item.w + x) * 4
                    col = (item.data[i], item.data[i + 1], item.data[i + 2], item.data[i + 3])
                    if col[3] > 0:
                        prev.rect(ox + x * sc, oy + y * sc, sc, sc, col)
    prev.save_png(os.path.join(PREVIEW_DIR, "stardew_ui_preview.png"))
    print("Generated authentic Stardew Valley UI 9-patch kit & HUD icons!")


if __name__ == "__main__":
    main()
