---
trigger: always_on
description: Mandatory Stardew Valley 3/4 top-down pixel-art perspective rule for all Ortobio buildings, structures, and props.
---

# Ortobio Pixel Art — Mandatory 3/4 Top-Down Perspective Rule

Whenever creating or modifying **any building, structure, prop, furniture, or world object** in Ortobio, you MUST strictly use **Stardew Valley 3/4 top-down perspective** (never flat front-elevation / side-on facades):

1. **Roof & Top-Surface Dominance (3/4 Camera Angle):**
   - For `80×96` village/farm buildings, the **receding roof** must occupy roughly **50–55% of the sprite height** (`y ≈ 4..50`) so the top slope receding away from the camera is clearly visible, while the **front wall** occupies `y ≈ 46..85` (~35–40%).
   - For counters, stalls, fences, wells, cloches, and furniture, always show the **top horizontal plane** (e.g., tabletop depth, roof canopy receding back, stone rim thickness) in addition to the front face.
2. **Reuse Shared 3/4 Generators & Palette:**
   - For village/farm buildings, reuse the exact 3/4 primitives and palette from `tools/generate_village_assets.py` (`Canvas`, `draw_stardew_34_gable_roof`, `draw_stone_wall`, `draw_plank_wall`, `draw_window`, `draw_arched_door`, `EAVE_SH`, `SH`, `OUT`).
3. **Depth & Grounding Cues:**
   - Always include a soft **ground contact shadow** (`SH`) under the base, a **deep under-eave cast shadow** (`EAVE_SH`) where the roof overhangs the front wall, and stepped **entrance stairs / plinth** showing top tread + front riser.
4. **Crisp Pixel Art Rendering:**
   - Always use `TEXTURE_FILTER_NEAREST`, no blurry anti-aliasing, and warm dark-brown outlines (`OUT`), matching the existing village houses.
