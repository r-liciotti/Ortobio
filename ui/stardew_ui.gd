class_name StardewUI
extends RefCounted
## Authentic Stardew Valley UI theme factory for Ortobio.
## Every panel uses warm sunlit golden parchment framed in carved cinnamon-oak wood,
## dark rich brown ink text, recessed tan-parchment slots with crimson selection rims,
## and tactile 9-patch parchment/emerald/gold/red buttons.

# Authentic Stardew Ink Palette (for dark text on golden parchment)
const INK_PRIMARY := Color(0.243, 0.114, 0.047)    # #3E1D0C rich espresso ink
const INK_SECONDARY := Color(0.420, 0.231, 0.118)  # #6B3B1E warm cocoa subtext
const INK_HEADER := Color(0.549, 0.137, 0.094)     # #8C2318 warm crimson-umber heading
const INK_GREEN := Color(0.137, 0.361, 0.118)      # #235C1E botanical dark green
const INK_BLUE := Color(0.110, 0.294, 0.471)       # #1C4B78 slate-sky blue
const INK_GOLD := Color(0.541, 0.306, 0.031)       # #8A4E08 burnished gold ink
const INK_RED := Color(0.651, 0.114, 0.094)        # #A61D18 alert crimson ink
const INK_CREAM := Color(1.0, 0.976, 0.902)        # #FFF9E6 crisp light text on green/red buttons
const INK_OUTLINE := Color(0.22, 0.10, 0.04, 0.92) # Soft dark outline for text on colored buttons

const PANEL_PATH := "res://assets/ui/stardew_panel.png"
const SUBPANEL_PATH := "res://assets/ui/stardew_subpanel.png"
const SLOT_PATH := "res://assets/ui/stardew_slot.png"
const SLOT_SELECTED_PATH := "res://assets/ui/stardew_slot_selected.png"

const BTN_PATH := "res://assets/ui/stardew_btn.png"
const BTN_H_PATH := "res://assets/ui/stardew_btn_hover.png"
const BTN_P_PATH := "res://assets/ui/stardew_btn_pressed.png"
const BTN_GREEN_PATH := "res://assets/ui/stardew_btn_green.png"
const BTN_GREEN_H_PATH := "res://assets/ui/stardew_btn_green_h.png"
const BTN_GOLD_PATH := "res://assets/ui/stardew_btn_gold.png"
const BTN_GOLD_H_PATH := "res://assets/ui/stardew_btn_gold_h.png"
const BTN_RED_PATH := "res://assets/ui/stardew_btn_red.png"
const BTN_RED_H_PATH := "res://assets/ui/stardew_btn_red_h.png"

static var _tex_cache: Dictionary = {}


static func load_pixel_tex(res_path: String) -> Texture2D:
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		var res: Resource = load(res_path)
		if res is Texture2D:
			tex = res as Texture2D
	if tex == null:
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		var img := Image.new()
		if img.load(abs_path) == OK and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	if tex != null:
		_tex_cache[res_path] = tex
	return tex


static func load_hud_icon(icon_name: String) -> Texture2D:
	return load_pixel_tex("res://assets/ui/hud_%s.png" % icon_name)


static func _make_9patch(res_path: String, margin: float, pad_l: float, pad_r: float, pad_t: float, pad_b: float) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load_pixel_tex(res_path)
	sb.texture_margin_left = margin
	sb.texture_margin_right = margin
	sb.texture_margin_top = margin
	sb.texture_margin_bottom = margin
	sb.content_margin_left = pad_l
	sb.content_margin_right = pad_r
	sb.content_margin_top = pad_t
	sb.content_margin_bottom = pad_b
	return sb


static func make_panel(pad_l: float = 12.0, pad_r: float = 12.0, pad_t: float = 10.0, pad_b: float = 10.0) -> StyleBox:
	return _make_9patch(PANEL_PATH, 6.0, pad_l, pad_r, pad_t, pad_b)


static func make_subpanel(pad_l: float = 8.0, pad_r: float = 8.0, pad_t: float = 6.0, pad_b: float = 6.0) -> StyleBox:
	return _make_9patch(SUBPANEL_PATH, 4.0, pad_l, pad_r, pad_t, pad_b)


# Legacy aliases mapped straight to authentic Stardew golden parchment!
static func make_wood_panel(pad_l: float = 10.0, pad_r: float = 10.0, pad_t: float = 8.0, pad_b: float = 8.0) -> StyleBox:
	return make_panel(pad_l, pad_r, pad_t, pad_b)


static func make_parchment_panel(pad_l: float = 12.0, pad_r: float = 12.0, pad_t: float = 10.0, pad_b: float = 10.0) -> StyleBox:
	return make_panel(pad_l, pad_r, pad_t, pad_b)


static func make_slot_box(selected: bool, occupied: bool = true) -> StyleBox:
	var sb: StyleBoxTexture = _make_9patch(SLOT_SELECTED_PATH if selected else SLOT_PATH, 5.0, 2.0, 2.0, 2.0, 2.0)
	if not selected and not occupied:
		sb.modulate_color = Color(0.95, 0.92, 0.88, 0.90)
	return sb


static func style_button(btn: Button, variant: String = "parchment", font_size: int = 12, pad_x: float = 8.0, pad_y: float = 4.0) -> void:
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", font_size)

	var n_path: String = BTN_PATH
	var h_path: String = BTN_H_PATH
	var p_path: String = BTN_P_PATH
	var font_col: Color = INK_PRIMARY
	var use_outline: bool = false

	if variant == "green":
		n_path = BTN_GREEN_PATH
		h_path = BTN_GREEN_H_PATH
		p_path = BTN_GREEN_PATH
		font_col = INK_CREAM
		use_outline = true
	elif variant == "gold":
		n_path = BTN_GOLD_PATH
		h_path = BTN_GOLD_H_PATH
		p_path = BTN_P_PATH
		font_col = INK_PRIMARY
		use_outline = false
	elif variant == "red":
		n_path = BTN_RED_PATH
		h_path = BTN_RED_H_PATH
		p_path = BTN_RED_PATH
		font_col = INK_CREAM
		use_outline = true
	elif variant == "muted":
		n_path = BTN_P_PATH
		h_path = BTN_PATH
		p_path = BTN_P_PATH
		font_col = INK_SECONDARY
		use_outline = false

	var sb_n: StyleBoxTexture = _make_9patch(n_path, 5.0, pad_x, pad_x, pad_y, pad_y)
	var sb_h: StyleBoxTexture = _make_9patch(h_path, 5.0, pad_x, pad_x, pad_y, pad_y)
	var sb_p: StyleBoxTexture = _make_9patch(p_path, 5.0, pad_x, pad_x, pad_y, pad_y)
	var sb_d: StyleBoxTexture = _make_9patch(BTN_P_PATH, 5.0, pad_x, pad_x, pad_y, pad_y)
	sb_d.modulate_color = Color(0.84, 0.78, 0.72, 0.75)

	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_p)
	btn.add_theme_stylebox_override("disabled", sb_d)
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", font_col)
	btn.add_theme_color_override("font_pressed_color", font_col)
	btn.add_theme_color_override("font_disabled_color", Color(0.46, 0.34, 0.24, 0.75))
	if use_outline:
		btn.add_theme_constant_override("outline_size", 2)
		btn.add_theme_color_override("font_outline_color", INK_OUTLINE)
	else:
		btn.add_theme_constant_override("outline_size", 0)


static func make_close_button(size_px: float = 26.0) -> Button:
	var btn := Button.new()
	btn.text = "X"
	btn.custom_minimum_size = Vector2(size_px, size_px)
	style_button(btn, "red", 11, 4.0, 2.0)
	return btn


static func make_divider() -> ColorRect:
	var line := ColorRect.new()
	line.color = Color(0.68, 0.40, 0.18, 0.65)
	line.custom_minimum_size = Vector2(0, 2)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return line


static func make_meter_bg() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.32, 0.18, 0.09, 1.0)
	sb.border_color = Color(0.55, 0.28, 0.12, 1.0)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	return sb
