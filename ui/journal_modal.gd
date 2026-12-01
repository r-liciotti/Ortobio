class_name JournalModal
extends Control
## Authentic Stardew Valley / Fields of Mistria parchment Journal modal (3 tabs):
## 1) Abilita (Farmer portrait, XP bar, 6 skills with pixel icons & chunky segmented pip bars, Lv.5 Talents)
## 2) Ordini (Weekly Villager Order Board)
## 3) Almanacco (Weather today/tomorrow + Crop encyclopedia & lifetime collection)
## Note: Village upgrades live in-world with Sindaco Lorenzo in VillageScreen!

const ProgressionManagerScript := preload("res://core/progression_manager.gd")

signal state_updated(toast_msg: String)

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


func _build_almanac_tab() -> void:
	var tw: TimeWeatherManager = GameState.time_weather
	if tw != null:
		var w_card := _make_subcard(8.0, 6.0)
		_content_vbox.add_child(w_card)
		var wv := VBoxContainer.new()
		wv.add_theme_constant_override("separation", 2)
		w_card.add_child(wv)
		wv.add_child(_make_line_lbl("Meteo & Previsioni", StardewUI.INK_HEADER, 12))
		wv.add_child(_make_wrap_lbl("Oggi (%s G.%d): %s (%d°/%d°C)" % [tw.get_season_label(), tw.day_in_season, str(tw.weather_type).capitalize(), int(tw.temp_min), int(tw.temp_max)], StardewUI.INK_PRIMARY, 10))
		var tom: Dictionary = tw.get_tomorrow_weather_snapshot()
		wv.add_child(_make_wrap_lbl("Domani: %s (%d°/%d°C)" % [str(tom.get("weather_type", "sole")).capitalize(), int(tom.get("temp_min", 10)), int(tom.get("temp_max", 20))], StardewUI.INK_BLUE, 10))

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
