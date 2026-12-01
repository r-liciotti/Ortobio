#!/usr/bin/env python3
"""
Generates Stardew Valley-style 80x96 3/4 Top-Down Town Hall (Municipio) for Ortobio:
  - assets/tiles/town_hall.png (80x96)
  - Reuses the exact 3/4 top-down gable roof, shading, window, door, stone plinth, and
    grounding primitives from tools/generate_village_assets.py so it matches the village
    cottages 1:1 in perspective and palette!
"""

import os
import sys

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(TOOLS_DIR)
if TOOLS_DIR not in sys.path:
    sys.path.insert(0, TOOLS_DIR)

import generate_village_assets as va  # noqa: E402

OUT_PATH = os.path.join(ROOT, "assets", "tiles", "town_hall.png")


def draw_stardew_town_hall(c: va.Canvas, ox: int = 0, oy: int = 0) -> None:
    """80x96 3/4 Top-Down Civic Town Hall (Municipio) matching village cottage perspective 1:1."""
    # 1. Soft ground shadow (exact same footprint as cottages)
    c.ellipse(ox + 40, oy + 90, 35.0, 5.0, va.SH)
    c.rect(ox + 9, oy + 86, 62, 6, va.SH)

    # 2. Front Civic Limestone & Plaster Wall (y=46..85 — ~40% height, matching 3/4 cottages!)
    c.rect(ox + 10, oy + 46, 60, 40, va.OUT)
    c.rect(ox + 11, oy + 47, 58, 38, va.PL1)
    c.rect(ox + 11, oy + 53, 58, 24, va.PL2)  # Sunlit upper plaster
    # Subtle horizontal ashlar stone courses
    for sy in range(55, 78, 5):
        c.rect(ox + 11, oy + sy, 58, 1, va.PL0)

    # Corner stone quoins (civic architecture accent)
    for qy in range(50, 78, 6):
        for qx in (11, 64):
            c.rect(ox + qx, oy + qy, 5, 4, va.ST2)
            c.rect(ox + qx, oy + qy, 5, 1, va.ST3)
            c.rect(ox + qx, oy + qy + 3, 5, 1, va.ST0)

    # Solid stone foundation plinth (y=78..85)
    va.draw_stone_wall(c, ox + 11, oy + 78, 58, 7, seed=3)

    # 3. Tall Civic Windows with Warm Glow & Flower Boxes
    va.draw_window(c, ox + 17, oy + 57, 10, 11, va.DW0, va.W3, warm=True, shutters=(va.DW0, va.DW1, va.DW2), flower_box=True)
    va.draw_window(c, ox + 53, oy + 57, 10, 11, va.DW0, va.W3, warm=True, shutters=(va.DW0, va.DW1, va.DW2), flower_box=True)

    # 4. Central Stone Portico, Civic Banners & Arched Oak Double Doors
    # Flanking stone pilasters
    for cx0 in (29, 48):
        c.rect(ox + cx0, oy + 53, 3, 29, va.OUT)
        c.rect(ox + cx0 + 1, oy + 54, 1, 27, va.ST3)
    # Civic blue & gold hanging banners beside portico
    for bx in (26, 51):
        c.rect(ox + bx, oy + 56, 3, 11, va.OUT)
        c.rect(ox + bx + 1, oy + 57, 1, 9, va.BLU)
        c.px(ox + bx + 1, oy + 60, va.YEL)
        c.px(ox + bx + 1, oy + 61, va.YEL)

    # Grand arched double oak entrance door
    va.draw_arched_door(c, ox + 32, oy + 57, 16, 25, va.W0, va.W1, va.W2, va.W3, glass=True, step_col=va.ST2)
    # Center door seam & twin brass handles
    c.rect(ox + 39, oy + 60, 2, 20, va.W0)
    c.px(ox + 38, oy + 71, va.YEL)
    c.px(ox + 41, oy + 71, va.YEL)

    # 3/4 Top-Down Raised Stone Portico Landing & 2 Stepped Treads (shows top tread + front riser!)
    c.rect(ox + 26, oy + 80, 28, 11, va.OUT)
    c.rect(ox + 27, oy + 81, 26, 4, va.ST3)  # Top stone landing surface (3/4 depth)
    c.rect(ox + 27, oy + 85, 26, 2, va.ST1)  # Front riser 1
    c.rect(ox + 28, oy + 87, 24, 2, va.ST2)  # Lower step top tread
    c.rect(ox + 28, oy + 89, 24, 2, va.ST0)  # Lower step front riser

    # Civic flower planters flanking the stone steps
    for fx in (15, 59):
        c.rect(ox + fx, oy + 79, 6, 6, va.OUT)
        c.rect(ox + fx + 1, oy + 80, 4, 4, va.BR2)
        c.rect(ox + fx, oy + 76, 6, 4, va.G1)
        c.rect(ox + fx + 1, oy + 75, 4, 3, va.G2)
        c.px(ox + fx + 2, oy + 75, va.YEL)
        c.px(ox + fx + 4, oy + 76, va.R3)

    # 5. Deep Under-Eave Cast Shadow (y=48..54)
    c.rect(ox + 11, oy + 48, 58, 6, va.EAVE_SH)

    # 6. Authentic 3/4 Top-Down Receding Terracotta Roof & Front Civic Clock Gable (y=4..50!)
    # Uses the exact same draw_stardew_34_gable_roof() geometry as the village cottages!
    def fill_civic_gable(x0: int, x1: int, y: int) -> None:
        c.rect(x0, y, x1 - x0 + 1, 1, va.PL2 if y > oy + 30 else va.PL1)
        if y <= oy + 29:
            c.rect(x0, y, x1 - x0 + 1, 1, va.PL0)

    va.draw_stardew_34_gable_roof(
        c, ox + 40, oy + 4, 23, 33, 22,
        va.R0, va.R1, va.R2, va.R3, va.R4,
        va.DW0, va.W2, va.W4,
        fill_civic_gable,
    )

    # Carved cream-stone & timber eave cornice beam (y=47..50)
    c.rect(ox + 10, oy + 47, 60, 4, va.OUT)
    c.rect(ox + 11, oy + 48, 58, 2, va.ST2)
    c.rect(ox + 11, oy + 48, 58, 1, va.ST3)
    # Golden civic crest plaque centered on cornice
    c.rect(ox + 33, oy + 47, 14, 4, va.OUT)
    c.rect(ox + 34, oy + 48, 12, 2, va.YEL)

    # Iconic Round Golden Town Hall Clock mounted inside the front 3/4 gable (center 40, 38)
    cx, cy = ox + 40, oy + 38
    for dy in range(-6, 7):
        for dx in range(-6, 7):
            d2 = dx * dx + dy * dy
            if d2 <= 36:
                if d2 >= 28:
                    col = va.OUT
                elif d2 >= 20:
                    col = va.YEL
                else:
                    col = va.CR2
                c.px(cx + dx, cy + dy, col)
    # Clock hands (10:10)
    c.rect(cx, cy - 3, 1, 4, va.OUT)
    c.rect(cx, cy, 4, 1, va.OUT)
    c.px(cx, cy, va.R2)

    # Small golden roof belfry finial atop the front gable peak
    c.rect(ox + 39, oy + 20, 2, 5, va.OUT)
    c.rect(ox + 39, oy + 21, 2, 2, va.YEL)


def main() -> None:
    c = va.Canvas(80, 96)
    draw_stardew_town_hall(c, 0, 0)
    c.save_png(OUT_PATH)
    print(f"Generated 3/4 top-down Stardew Town Hall at {OUT_PATH} (80x96)")


if __name__ == "__main__":
    main()
