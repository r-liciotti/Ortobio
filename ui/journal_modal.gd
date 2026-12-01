class_name JournalModal
extends Control
## Authentic Stardew Valley / Fields of Mistria parchment Journal modal (3 tabs):
## 1) Abilita (Farmer portrait, XP bar, 6 skills with pixel icons & chunky segmented pip bars, Lv.5 Talents)
## 2) Ordini (Weekly Villager Order Board)
## 3) Almanacco (Weather today/tomorrow + Crop encyclopedia & lifetime collection)
## Note: Village upgrades live in-world with Sindaco Lorenzo in VillageScreen!

const ProgressionManagerScript := preload("res://core/progression_manager.gd")

signal state_updated(toast_msg: String)


class WeatherSkyWidget extends Control:
	var _t: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 92)
		clip_contents = true
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var tw: TimeWeatherManager = GameState.time_weather
		if tw == null:
			return
		var w: float = size.x
		var h: float = size.y
		if w <= 4.0 or h <= 4.0:
			return

		var hour: float = clampf(tw.minutes_of_day / 60.0, 6.0, 24.0)
		var day_t: float = clampf((hour - 6.0) / 18.0, 0.0, 1.0)
		var wt: String = str(tw.weather_type)

		# 1. Dynamic sky bands matching time of day + weather mood
		var top_col := Color(0.28, 0.58, 0.90)
		var bot_col := Color(0.64, 0.84, 0.98)
		if hour < 8.5:
			var k: float = clampf((hour - 6.0) / 2.5, 0.0, 1.0)
			top_col = Color(0.32, 0.36, 0.64).lerp(Color(0.28, 0.58, 0.90), k)
			bot_col = Color(0.96, 0.64, 0.44).lerp(Color(0.64, 0.84, 0.98), k)
		elif hour > 17.5 and hour < 20.5:
			var k: float = clampf((hour - 17.5) / 3.0, 0.0, 1.0)
			top_col = Color(0.28, 0.58, 0.90).lerp(Color(0.12, 0.14, 0.30), k)
			bot_col = Color(0.98, 0.58, 0.32).lerp(Color(0.24, 0.22, 0.42), k)
		elif hour >= 20.5:
			top_col = Color(0.08, 0.10, 0.24)
			bot_col = Color(0.18, 0.20, 0.38)

		if wt == "pioggia":
			top_col = top_col.lerp(Color(0.26, 0.32, 0.40), 0.55)
			bot_col = bot_col.lerp(Color(0.42, 0.48, 0.56), 0.55)
		elif wt == "nuvoloso":
			top_col = top_col.lerp(Color(0.46, 0.52, 0.60), 0.35)
			bot_col = bot_col.lerp(Color(0.70, 0.74, 0.80), 0.35)
		elif wt == "gelata" or wt == "neve":
			top_col = top_col.lerp(Color(0.36, 0.54, 0.72), 0.40)
			bot_col = bot_col.lerp(Color(0.78, 0.90, 0.98), 0.45)

		var sky_h: float = h - 18.0
		var bands: int = 8
		for b: int in range(bands):
			var frac: float = float(b) / float(bands - 1)
			var y0: float = floor(sky_h * float(b) / float(bands))
			var y1: float = ceil(sky_h * float(b + 1) / float(bands))
			draw_rect(Rect2(0.0, y0, w, y1 - y0), top_col.lerp(bot_col, frac), true)

		# 2. Twinkling stars at dusk/night
		if hour >= 19.2:
			var star_a: float = clampf((hour - 19.2) / 1.8, 0.0, 1.0)
			for si: int in range(14):
				var sx: float = fmod(float(si * 53 + 19), w - 12.0) + 6.0
				var sy: float = fmod(float(si * 29 + 7), sky_h * 0.55) + 4.0
				var twk: float = 0.55 + 0.45 * sin(_t * 2.8 + float(si) * 1.7)
				draw_rect(Rect2(sx, sy, 2.0, 2.0), Color(1.0, 0.98, 0.84, star_a * twk), true)

		# 3. Dotted Sun/Moon path arc from 06:00 (left) to 24:00 (right)
		var arc_pad: float = 20.0
		var arc_w: float = maxf(10.0, w - arc_pad * 2.0)
		var base_y: float = sky_h - 10.0
		var peak_h: float = sky_h - 24.0
		for di: int in range(1, 16):
			var dt: float = float(di) / 16.0
			var ax: float = arc_pad + dt * arc_w
			var ay: float = base_y - sin(dt * PI) * peak_h
			draw_rect(Rect2(ax - 1.0, ay - 1.0, 2.0, 2.0), Color(1.0, 0.96, 0.82, 0.30), true)

		# 4. Sun or Crescent Moon moving along the arc
		var body_x: float = arc_pad + day_t * arc_w
		var body_y: float = base_y - sin(day_t * PI) * peak_h
		if hour < 20.0:
			var sun_alpha: float = 0.55 if wt == "pioggia" else (0.78 if wt == "nuvoloso" else 1.0)
			draw_circle(Vector2(body_x, body_y), 11.0, Color(1.0, 0.90, 0.42, 0.24 * sun_alpha))
			draw_circle(Vector2(body_x, body_y), 6.5, Color(1.0, 0.92, 0.34, sun_alpha))
			draw_circle(Vector2(body_x - 1.5, body_y - 1.5), 2.5, Color(1.0, 0.99, 0.80, sun_alpha))
		else:
			draw_circle(Vector2(body_x, body_y), 9.0, Color(0.84, 0.92, 1.0, 0.22))
			draw_circle(Vector2(body_x, body_y), 5.5, Color(0.94, 0.96, 0.84, 1.0))
			draw_circle(Vector2(body_x + 2.2, body_y - 1.2), 4.5, top_col.lerp(bot_col, 0.35))

		# 5. Animated drifting clouds
		var cloud_count: int = 2 if wt == "sole" else (5 if wt == "nuvoloso" or wt == "pioggia" else 3)
		var cloud_col := Color(0.98, 0.98, 1.0, 0.86)
		if wt == "pioggia":
			cloud_col = Color(0.48, 0.54, 0.62, 0.92)
		elif wt == "nuvoloso":
			cloud_col = Color(0.82, 0.86, 0.90, 0.90)
		elif hour >= 19.5:
			cloud_col = cloud_col.darkened(0.45)

		for ci: int in range(cloud_count):
			var speed: float = 8.0 + float(ci % 3) * 4.5
			var cx: float = fmod(float(ci * 68) + _t * speed, w + 44.0) - 22.0
			var cy: float = 13.0 + float(ci % 3) * 11.0
			draw_rect(Rect2(cx - 12.0, cy, 24.0, 6.0), cloud_col, true)
			draw_rect(Rect2(cx - 8.0, cy - 4.0, 14.0, 5.0), cloud_col, true)

		# 6. Live Weather Events (Rain streaks / Snow & Frost crystals)
		if wt == "pioggia":
			for ri: int in range(22):
				var rx: float = fmod(float(ri * 29 + 11) - _t * 36.0 + w * 4.0, w)
				var ry: float = fmod(float(ri * 17) + _t * 92.0, sky_h)
				draw_line(Vector2(rx, ry), Vector2(rx - 2.5, ry + 6.0), Color(0.74, 0.88, 1.0, 0.78), 1.2)
		elif wt == "neve" or wt == "gelata":
			for fi: int in range(18):
				var fx: float = fmod(float(fi * 37) + sin(_t * 1.8 + float(fi)) * 8.0 + w * 2.0, w)
				var fy: float = fmod(float(fi * 19) + _t * 22.0, sky_h)
				draw_rect(Rect2(fx, fy, 2.0, 2.0), Color(0.92, 0.98, 1.0, 0.88), true)

		# 7. Cozy Valley Horizon Hills + Timeline Strip
		var hill_col := Color(0.24, 0.46, 0.24) if hour < 19.5 else Color(0.10, 0.18, 0.16)
		if wt == "gelata" or wt == "neve":
			hill_col = hill_col.lerp(Color(0.84, 0.92, 0.98), 0.45)
		draw_rect(Rect2(0.0, sky_h - 6.0, w, 6.0), hill_col, true)
		draw_rect(Rect2(14.0, sky_h - 10.0, 52.0, 4.0), hill_col.lightened(0.08), true)
		draw_rect(Rect2(w - 78.0, sky_h - 9.0, 64.0, 3.0), hill_col.lightened(0.06), true)

		# Bottom time bar (06:00 - 12:00 - 18:00 - 24:00)
		draw_rect(Rect2(0.0, sky_h, w, 18.0), Color(0.24, 0.15, 0.09, 0.94), true)
		var bar_x: float = arc_pad + day_t * arc_w
		draw_rect(Rect2(arc_pad, sky_h + 3.0, arc_w, 3.0), Color(0.46, 0.34, 0.22), true)
		draw_rect(Rect2(arc_pad, sky_h + 3.0, day_t * arc_w, 3.0), Color(0.96, 0.78, 0.24), true)
		draw_rect(Rect2(bar_x - 2.0, sky_h + 1.5, 4.0, 6.0), Color(1.0, 0.96, 0.80), true)

		var font: Font = ThemeDB.fallback_font
		if font != null:
			for mk: Array in [[0.0, "06:00"], [0.333, "12:00"], [0.666, "18:00"], [1.0, "24:00"]]:
				var mt: float = float(mk[0])
				var ml: String = str(mk[1])
				var mx: float = arc_pad + mt * arc_w - 11.0
				draw_string(font, Vector2(mx, h - 2.0), ml, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.95, 0.88, 0.72))

		# Outer crisp border
		draw_rect(Rect2(0.0, 0.0, w, h), Color(0.28, 0.16, 0.08), false, 2.0)

const SKILL_ICONS: Dictionary = {
	"agilita": "res://assets/ui/hud_energy.png",
	"destrezza": "res://assets/ui/icon_spade.png",
	"resistenza": "res://assets/ui/icon_ravanello.png",
	"agronomia": "res://assets/ui/icon_compost.png",
	"selezione_semi": "res://assets/ui/icon_pomodoro.png",
	"commercio": "res://assets/ui/hud_coin.png",
}

var _active_tab: String = "skills"
var _tab_buttons: Dictionary = {}
var _content_vbox: VBoxContainer
var _icon_cache: Dictionary = {}
var _portrait_tex: AtlasTexture = null


func _init() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_farmer_portrait()
	_build_shell()


func _load_farmer_portrait() -> void:
	var sheet: Texture2D = _load_icon("res://assets/tiles/farmer_sheet.png")
	if sheet != null:
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(0, 0, 24, 24)
		_portrait_tex = atlas


func _build_shell() -> void:
	var overlay := ColorRect.new()
	overlay.color = Color(0.05, 0.04, 0.03, 0.76)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	overlay.add_child(margin)

	var card := PanelContainer.new()
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override("panel", StardewUI.make_panel(10.0, 10.0, 8.0, 10.0))
	margin.add_child(card)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	card.add_child(outer)

	# Header
	var head := HBoxContainer.new()
	outer.add_child(head)

	var title_lbl := _make_line_lbl("Diario del Contadino", StardewUI.INK_HEADER, 14)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_lbl)

	var close_btn: Button = StardewUI.make_close_button(26.0)
	close_btn.pressed.connect(func() -> void: visible = false)
	head.add_child(close_btn)

	# 3 Clean Tabs (Abilita, Ordini, Almanacco)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 5)
	outer.add_child(tabs)

	for tab_def: Dictionary in [
		{"id": "skills", "label": "Abilita"},
		{"id": "orders", "label": "Ordini"},
		{"id": "almanac", "label": "Almanacco"},
	]:
		var tid: String = str(tab_def["id"])
		var btn := Button.new()
		btn.text = str(tab_def["label"])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 28)
		btn.pressed.connect(func() -> void:
			_active_tab = tid
			_refresh()
		)
		tabs.add_child(btn)
		_tab_buttons[tid] = btn

	outer.add_child(StardewUI.make_divider())

	# Scrollable content area
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)

	_content_vbox = VBoxContainer.new()
	_content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(_content_vbox)


func open_tab(tab_id: String = "skills") -> void:
	_active_tab = tab_id if _tab_buttons.has(tab_id) else "skills"
	_refresh()
	visible = true


func _refresh() -> void:
	for tid: Variant in _tab_buttons.keys():
		var btn: Button = _tab_buttons[tid] as Button
		var active: bool = (str(tid) == _active_tab)
		StardewUI.style_button(btn, "gold" if active else "parchment", 11, 6.0, 3.0)

	for child: Node in _content_vbox.get_children():
		child.queue_free()

	if GameState.progression == null:
		return

	match _active_tab:
		"skills":
			_build_skills_tab()
		"orders":
			_build_orders_tab()
		"almanac":
			_build_almanac_tab()


func _build_skills_tab() -> void:
	var prog: ProgressionManagerScript = GameState.progression

	# Compact Stardew-style Farmer Portrait + Level + XP Card
	var head_card := _make_subcard(8.0, 7.0)
	_content_vbox.add_child(head_card)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	head_card.add_child(hbox)

	# Portrait frame
	var p_frame := PanelContainer.new()
	p_frame.custom_minimum_size = Vector2(44, 44)
	p_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p_frame.add_theme_stylebox_override("panel", StardewUI.make_slot_box(false, true))
	hbox.add_child(p_frame)

	if _portrait_tex != null:
		var p_rect := TextureRect.new()
		p_rect.texture = _portrait_tex
		p_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		p_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p_frame.add_child(p_rect)

	var stat_col := VBoxContainer.new()
	stat_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stat_col.add_theme_constant_override("separation", 4)
	hbox.add_child(stat_col)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 6)
	stat_col.add_child(top_row)

	var lv_lbl := _make_line_lbl("Contadino Lv. %d" % prog.level, StardewUI.INK_HEADER, 13)
	lv_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(lv_lbl)

	# Skill Points Pill (never wraps!)
	var pts_pill := PanelContainer.new()
	pts_pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	var pts_sb := StyleBoxFlat.new()
	pts_sb.bg_color = Color(0.28, 0.56, 0.24) if prog.skill_points > 0 else Color(0.76, 0.60, 0.38)
	pts_sb.border_color = Color(0.24, 0.14, 0.08)
	pts_sb.set_border_width_all(1)
	pts_sb.set_corner_radius_all(3)
	pts_sb.content_margin_left = 6
	pts_sb.content_margin_right = 6
	pts_sb.content_margin_top = 1
	pts_sb.content_margin_bottom = 1
	pts_pill.add_theme_stylebox_override("panel", pts_sb)
	top_row.add_child(pts_pill)

	var pts_col: Color = Color(0.98, 0.96, 0.88) if prog.skill_points > 0 else StardewUI.INK_PRIMARY
	pts_pill.add_child(_make_line_lbl("Punti: %d" % prog.skill_points, pts_col, 10))

	# XP Bar + concise numeric label
	var xp_row := HBoxContainer.new()
	xp_row.add_theme_constant_override("separation", 6)
	stat_col.add_child(xp_row)

	var xp_need: int = prog.get_xp_for_next_level()
	var xp_bar := ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(0, 12)
	xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	xp_bar.show_percentage = false
	xp_bar.max_value = xp_need
	xp_bar.value = prog.xp
	xp_bar.add_theme_stylebox_override("background", StardewUI.make_meter_bg())
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.90, 0.68, 0.18)
	fill.set_corner_radius_all(2)
	xp_bar.add_theme_stylebox_override("fill", fill)
	xp_row.add_child(xp_bar)

	xp_row.add_child(_make_line_lbl("%d/%d XP" % [prog.xp, xp_need], StardewUI.INK_SECONDARY, 10))

	# 6 Stardew-style Skill Rows with Pixel Icons + Chunky 5-pip Meter Bars
	for sid: String in ProgressionManagerScript.SKILL_ORDER:
		var sdef: Dictionary = ProgressionManagerScript.SKILL_DEFS[sid]
		var lv: int = prog.get_skill_level(sid)
		var card := _make_subcard(7.0, 6.0)
		_content_vbox.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 7)
		card.add_child(row)

		# Pixel Skill Icon inside carved slot
		var ic_box := PanelContainer.new()
		ic_box.custom_minimum_size = Vector2(30, 30)
		ic_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic_box.add_theme_stylebox_override("panel", StardewUI.make_slot_box(lv >= 5, true))
		row.add_child(ic_box)

		var ic := TextureRect.new()
		ic.texture = _load_icon(str(SKILL_ICONS.get(sid, "")))
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic_box.add_child(ic)

		# Name + Chunky 5-segment Stardew bar + Description
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		row.add_child(info)

		var name_row := HBoxContainer.new()
		name_row.add_theme_constant_override("separation", 6)
		info.add_child(name_row)

		var nm := _make_line_lbl(str(sdef["name"]), StardewUI.INK_HEADER, 11)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_row.add_child(nm)

		# 5 chunky pip segments (Stardew skill bars!)
		var pip_row := HBoxContainer.new()
		pip_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip_row.add_theme_constant_override("separation", 2)
		name_row.add_child(pip_row)
		for i: int in range(ProgressionManagerScript.MAX_SKILL_LEVEL):
			var pip := Panel.new()
			var is_talent_pip: bool = (i == ProgressionManagerScript.MAX_SKILL_LEVEL - 1)
			pip.custom_minimum_size = Vector2(14 if is_talent_pip else 10, 9)
			var psb := StyleBoxFlat.new()
			if i < lv:
				psb.bg_color = Color(0.96, 0.76, 0.18) if is_talent_pip else Color(0.36, 0.74, 0.26)
			else:
				psb.bg_color = Color(0.62, 0.46, 0.28, 0.65)
			psb.border_color = Color(0.28, 0.16, 0.08)
			psb.set_border_width_all(1)
			psb.set_corner_radius_all(2)
			pip.add_theme_stylebox_override("panel", psb)
			pip_row.add_child(pip)

		info.add_child(_make_wrap_lbl(str(sdef["desc"]), StardewUI.INK_PRIMARY, 9))
		var t_prefix: String = "★ " if lv >= 5 else "☆ "
		var t_col: Color = StardewUI.INK_GREEN if lv >= 5 else StardewUI.INK_SECONDARY
		info.add_child(_make_wrap_lbl(t_prefix + str(sdef["talent"]), t_col, 9))

		# Compact +1 Button
		var up_btn := Button.new()
		up_btn.text = "★" if lv >= ProgressionManagerScript.MAX_SKILL_LEVEL else "+1"
		up_btn.custom_minimum_size = Vector2(36, 28)
		up_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var can_up: bool = prog.skill_points > 0 and lv < ProgressionManagerScript.MAX_SKILL_LEVEL
		up_btn.disabled = not can_up
		StardewUI.style_button(up_btn, "gold" if lv >= 5 else ("green" if can_up else "muted"), 11, 4.0, 2.0)
		up_btn.pressed.connect(func() -> void:
			var res: Dictionary = GameState.spend_skill_point(sid)
			if bool(res.get("ok", false)):
				var msg: String = "%s salita a Lv.%d!" % [str(sdef["name"]), int(res["new_level"])]
				if bool(res.get("talent_unlocked", false)):
					msg += " Talento Lv.5 sbloccato!"
				_refresh()
				state_updated.emit(msg)
		)
		row.add_child(up_btn)


func _build_orders_tab() -> void:
	var prog: ProgressionManagerScript = GameState.progression
	prog.ensure_weekly_orders(GameState.time_weather.get_total_day_number(), GameState.items_db, GameState.village_level)

	var intro := _make_wrap_lbl("Bacheca Settimanale · Zero penalita se scadono · Completati: %d" % prog.completed_orders_count, StardewUI.INK_SECONDARY, 10)
	_content_vbox.add_child(intro)

	for ord: Dictionary in prog.orders:
		var cid: String = str(ord.get("crop_id", ""))
		var idef: Dictionary = GameState.items_db.get(cid, {})
		var cname: String = str(idef.get("name", cid))
		var need: int = int(ord.get("qty", 1))
		var owned: int = GameState.inventory.get_total_item_count(cid) if GameState.inventory != null else 0
		var done: bool = bool(ord.get("completed", false))
		var oid: int = int(ord.get("id", -1))

		var card := _make_subcard(7.0, 6.0)
		_content_vbox.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 7)
		card.add_child(row)

		var ic_box := PanelContainer.new()
		ic_box.custom_minimum_size = Vector2(30, 30)
		ic_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic_box.add_theme_stylebox_override("panel", StardewUI.make_slot_box(false, true))
		row.add_child(ic_box)

		var icon := TextureRect.new()
		icon.texture = _load_icon(str(idef.get("icon", "")))
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic_box.add_child(icon)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		row.add_child(info)

		info.add_child(_make_wrap_lbl("%s chiede %dx %s" % [str(ord.get("villager", "Abitante")), need, cname], StardewUI.INK_HEADER, 11))
		info.add_child(_make_wrap_lbl("+%d € · +%d XP · %dg rimasti" % [int(ord["reward_coins"]), int(ord["reward_xp"]), int(ord["days_left"])], StardewUI.INK_GOLD, 10))
		info.add_child(_make_line_lbl("Zaino: %d / %d" % [owned, need], StardewUI.INK_GREEN if owned >= need else StardewUI.INK_SECONDARY, 10))

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(68, 28)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if done:
			btn.text = "Fatto"
			btn.disabled = true
			StardewUI.style_button(btn, "muted", 10, 5.0, 2.0)
		else:
			btn.text = "Consegna"
			btn.disabled = (owned < need)
			StardewUI.style_button(btn, "green" if owned >= need else "muted", 10, 5.0, 2.0)
			btn.pressed.connect(func() -> void:
				var res: Dictionary = GameState.complete_order(oid)
				if bool(res.get("ok", false)):
					var msg: String = "Ordine completato! +%d € e +%d XP" % [int(res["reward_coins"]), int(res["reward_xp"])]
					if bool(res.get("leveled_up", false)):
						msg += " · Livello %d!" % int(res["new_level"])
					_refresh()
					state_updated.emit(msg)
			)
		row.add_child(btn)


func _weather_icon_name(wt: String) -> String:
	if wt == "pioggia":
		return "weather_rain"
	if wt == "nuvoloso":
		return "weather_cloud"
	if wt == "gelata" or wt == "neve":
		return "weather_frost"
	return "weather_sun"


func _build_almanac_tab() -> void:
	var tw: TimeWeatherManager = GameState.time_weather
	if tw != null:
		var w_card := _make_subcard(7.0, 6.0)
		_content_vbox.add_child(w_card)
		var wv := VBoxContainer.new()
		wv.add_theme_constant_override("separation", 5)
		w_card.add_child(wv)

		var hdr_row := HBoxContainer.new()
		wv.add_child(hdr_row)
		var title_m := _make_line_lbl("Meteo · %s G.%d" % [tw.get_season_label(), tw.day_in_season], StardewUI.INK_HEADER, 12)
		title_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr_row.add_child(title_m)
		hdr_row.add_child(_make_line_lbl(tw.get_formatted_time(), StardewUI.INK_PRIMARY, 11))

		# Live Animated Sky & Weather Diorama!
		var sky := WeatherSkyWidget.new()
		wv.add_child(sky)

		# Today & Tomorrow visual icon badges
		var row_wt := HBoxContainer.new()
		row_wt.add_theme_constant_override("separation", 6)
		wv.add_child(row_wt)

		var tom: Dictionary = tw.get_tomorrow_weather_snapshot()
		for info: Dictionary in [
			{
				"prefix": "Oggi",
				"wt": str(tw.weather_type),
				"tmin": int(tw.temp_min),
				"tmax": int(tw.temp_max),
				"col": StardewUI.INK_PRIMARY,
			},
			{
				"prefix": "Domani",
				"wt": str(tom.get("weather_type", "sole")),
				"tmin": int(tom.get("temp_min", 10)),
				"tmax": int(tom.get("temp_max", 20)),
				"col": StardewUI.INK_BLUE,
			},
		]:
			var pill := HBoxContainer.new()
			pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pill.add_theme_constant_override("separation", 4)
			row_wt.add_child(pill)

			var ic := TextureRect.new()
			ic.texture = StardewUI.load_hud_icon(_weather_icon_name(str(info["wt"])))
			ic.custom_minimum_size = Vector2(16, 16)
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			pill.add_child(ic)

			pill.add_child(_make_line_lbl("%s: %s %d°/%d°" % [
				str(info["prefix"]),
				str(info["wt"]).capitalize(),
				int(info["tmin"]),
				int(info["tmax"]),
			], info["col"] as Color, 9))

	_content_vbox.add_child(_make_line_lbl("Schede Colture & Collezione", StardewUI.INK_HEADER, 12))

	for key: Variant in GameState.crops_db.keys():
		var cid: String = str(key)
		var cdef: Dictionary = GameState.crops_db[cid]
		var idef: Dictionary = GameState.items_db.get(cid, GameState.items_db.get("seed_" + cid, {}))
		var card := _make_subcard(7.0, 5.0)
		_content_vbox.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 7)
		card.add_child(row)

		var ic_box := PanelContainer.new()
		ic_box.custom_minimum_size = Vector2(28, 28)
		ic_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic_box.add_theme_stylebox_override("panel", StardewUI.make_slot_box(false, true))
		row.add_child(ic_box)

		var icon := TextureRect.new()
		icon.texture = _load_icon(str(idef.get("icon", "")))
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic_box.add_child(icon)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		row.add_child(info)

		var seasons_arr: Array = cdef.get("ideal_seasons", [])
		var seasons_txt: String = ", ".join(PackedStringArray(seasons_arr))
		var tcfg: Dictionary = cdef.get("temp", {})
		var count: int = GameState.progression.get_almanac_count(cid)
		info.add_child(_make_wrap_lbl("%s · %dg · Raccolti: %d" % [str(cdef.get("name", cid)), int(cdef.get("growth_days", 4)), count], StardewUI.INK_HEADER, 11))
		info.add_child(_make_wrap_lbl("Stagioni: %s · Ottimale %d°–%d°C (Gelo <%d°C)" % [
			seasons_txt,
			int(tcfg.get("optimal_min", 12)),
			int(tcfg.get("optimal_max", 24)),
			int(tcfg.get("critical_min", 0)),
		], StardewUI.INK_SECONDARY, 9))


func _make_subcard(pad_x: float = 8.0, pad_y: float = 6.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.add_theme_stylebox_override("panel", StardewUI.make_subpanel(pad_x, pad_x, pad_y, pad_y))
	return p


func _make_line_lbl(txt: String, col: Color, size_px: int) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	return l


func _make_wrap_lbl(txt: String, col: Color, size_px: int) -> Label:
	var l := Label.new()
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	return l


func _load_icon(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _icon_cache.has(path):
		var cached: Variant = _icon_cache[path]
		if cached is Texture2D:
			return cached as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var loaded: Resource = load(path)
		if loaded is Texture2D:
			tex = loaded as Texture2D
	if tex == null:
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	if tex != null:
		_icon_cache[path] = tex
	return tex
