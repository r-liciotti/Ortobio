class_name JournalModal
extends Control
## Authentic Stardew Valley parchment tabbed journal modal (v0.3d):
## 1) Abilita (XP, 6 Skills, Lv.5 Talents)
## 2) Ordini (Weekly Villager Order Board)
## 3) Almanacco (Weather today/tomorrow + Crop encyclopedia & collection)
## 4) Borgo (Village Lv.1 -> Lv.2 investment & perks)

const ProgressionManagerScript := preload("res://core/progression_manager.gd")

signal state_updated(toast_msg: String)

var _active_tab: String = "skills"
var _tab_buttons: Dictionary = {}
var _content_vbox: VBoxContainer
var _icon_cache: Dictionary = {}


func _init() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_shell()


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
	card.add_theme_stylebox_override("panel", StardewUI.make_panel(12.0, 12.0, 10.0, 10.0))
	margin.add_child(card)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	card.add_child(outer)

	# Header
	var head := HBoxContainer.new()
	outer.add_child(head)

	var title_lbl := Label.new()
	title_lbl.text = "Diario del Contadino"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 14)
	title_lbl.add_theme_color_override("font_color", StardewUI.INK_HEADER)
	head.add_child(title_lbl)

	var close_btn: Button = StardewUI.make_close_button(26.0)
	close_btn.pressed.connect(func() -> void: visible = false)
	head.add_child(close_btn)

	# Tab Row
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	outer.add_child(tabs)

	for tab_def: Dictionary in [
		{"id": "skills", "label": "Abilita"},
		{"id": "orders", "label": "Ordini"},
		{"id": "almanac", "label": "Almanacco"},
		{"id": "village", "label": "Borgo"},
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
	_active_tab = tab_id
	_refresh()
	visible = true


func _refresh() -> void:
	for tid: Variant in _tab_buttons.keys():
		var btn: Button = _tab_buttons[tid] as Button
		var active: bool = (str(tid) == _active_tab)
		StardewUI.style_button(btn, "gold" if active else "parchment", 10, 4.0, 2.0)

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
		"village":
			_build_village_tab()


func _build_skills_tab() -> void:
	var prog: ProgressionManagerScript = GameState.progression
	var head_card := _make_subcard()
	_content_vbox.add_child(head_card)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 4)
	head_card.add_child(hv)

	var top_row := HBoxContainer.new()
	hv.add_child(top_row)
	var lv_lbl := _make_lbl("Contadino Livello %d" % prog.level, StardewUI.INK_HEADER, 13)
	lv_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(lv_lbl)

	var pts_lbl := _make_lbl("Punti: %d" % prog.skill_points, StardewUI.INK_GREEN if prog.skill_points > 0 else StardewUI.INK_SECONDARY, 12)
	top_row.add_child(pts_lbl)

	var xp_need: int = prog.get_xp_for_next_level()
	var xp_bar := ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(0, 12)
	xp_bar.show_percentage = false
	xp_bar.max_value = xp_need
	xp_bar.value = prog.xp
	xp_bar.add_theme_stylebox_override("background", StardewUI.make_meter_bg())
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.86, 0.66, 0.16)
	fill.set_corner_radius_all(2)
	xp_bar.add_theme_stylebox_override("fill", fill)
	hv.add_child(xp_bar)

	hv.add_child(_make_lbl("XP: %d / %d (guadagni XP lavorando, raccogliendo e completando ordini)" % [prog.xp, xp_need], StardewUI.INK_SECONDARY, 10))

	for sid: String in ProgressionManagerScript.SKILL_ORDER:
		var sdef: Dictionary = ProgressionManagerScript.SKILL_DEFS[sid]
		var lv: int = prog.get_skill_level(sid)
		var card := _make_subcard()
		_content_vbox.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		row.add_child(info)

		var pips: String = ""
		for i: int in range(ProgressionManagerScript.MAX_SKILL_LEVEL):
			pips += "■" if i < lv else "□"
		info.add_child(_make_lbl("%s  %s (%d/5)" % [str(sdef["name"]), pips, lv], StardewUI.INK_PRIMARY, 11))
		info.add_child(_make_lbl(str(sdef["desc"]), StardewUI.INK_SECONDARY, 10))
		var t_col: Color = StardewUI.INK_GREEN if lv >= ProgressionManagerScript.MAX_SKILL_LEVEL else StardewUI.INK_GOLD
		info.add_child(_make_lbl(str(sdef["talent"]), t_col, 9))

		var up_btn := Button.new()
		up_btn.text = "MAX" if lv >= ProgressionManagerScript.MAX_SKILL_LEVEL else "+1"
		up_btn.custom_minimum_size = Vector2(44, 28)
		up_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var can_up: bool = prog.skill_points > 0 and lv < ProgressionManagerScript.MAX_SKILL_LEVEL
		up_btn.disabled = not can_up
		StardewUI.style_button(up_btn, "green" if can_up else "muted", 11, 6.0, 2.0)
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

	var intro := _make_lbl("Bacheca Settimanale · Zero penalita se un ordine scade · Completati: %d" % prog.completed_orders_count, StardewUI.INK_SECONDARY, 10)
	_content_vbox.add_child(intro)

	for ord: Dictionary in prog.orders:
		var cid: String = str(ord.get("crop_id", ""))
		var idef: Dictionary = GameState.items_db.get(cid, {})
		var cname: String = str(idef.get("name", cid))
		var need: int = int(ord.get("qty", 1))
		var owned: int = GameState.inventory.get_total_item_count(cid) if GameState.inventory != null else 0
		var done: bool = bool(ord.get("completed", false))
		var oid: int = int(ord.get("id", -1))

		var card := _make_subcard()
		_content_vbox.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		card.add_child(row)

		var icon := TextureRect.new()
		icon.texture = _load_icon(str(idef.get("icon", "")))
		icon.custom_minimum_size = Vector2(24, 24)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row.add_child(icon)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		row.add_child(info)

		info.add_child(_make_lbl("%s chiede %dx %s" % [str(ord.get("villager", "Abitante")), need, cname], StardewUI.INK_PRIMARY, 11))
		info.add_child(_make_lbl("Premio: +%d € · +%d XP · Restano %dg" % [int(ord["reward_coins"]), int(ord["reward_xp"]), int(ord["days_left"])], StardewUI.INK_GOLD, 10))
		info.add_child(_make_lbl("Nello zaino: %d / %d" % [owned, need], StardewUI.INK_GREEN if owned >= need else StardewUI.INK_SECONDARY, 10))

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(72, 28)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if done:
			btn.text = "Fatto"
			btn.disabled = true
			StardewUI.style_button(btn, "muted", 10, 6.0, 2.0)
		else:
			btn.text = "Consegna"
			btn.disabled = (owned < need)
			StardewUI.style_button(btn, "green" if owned >= need else "muted", 10, 6.0, 2.0)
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
		var w_card := _make_subcard()
		_content_vbox.add_child(w_card)
		var wv := VBoxContainer.new()
		wv.add_theme_constant_override("separation", 2)
		w_card.add_child(wv)
		wv.add_child(_make_lbl("Meteo & Previsioni", StardewUI.INK_HEADER, 12))
		wv.add_child(_make_lbl("Oggi (%s G.%d): %s (%d°/%d°C)" % [tw.get_season_label(), tw.day_in_season, str(tw.weather_type).capitalize(), int(tw.temp_min), int(tw.temp_max)], StardewUI.INK_PRIMARY, 10))
		var tom: Dictionary = tw.get_tomorrow_weather_snapshot()
		wv.add_child(_make_lbl("Domani: %s (%d°/%d°C)" % [str(tom.get("weather_type", "sole")).capitalize(), int(tom.get("temp_min", 10)), int(tom.get("temp_max", 20))], StardewUI.INK_BLUE, 10))

	_content_vbox.add_child(_make_lbl("Schede Colture & Collezione", StardewUI.INK_HEADER, 12))

	for key: Variant in GameState.crops_db.keys():
		var cid: String = str(key)
		var cdef: Dictionary = GameState.crops_db[cid]
		var idef: Dictionary = GameState.items_db.get(cid, GameState.items_db.get("seed_" + cid, {}))
		var card := _make_subcard()
		_content_vbox.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		card.add_child(row)

		var icon := TextureRect.new()
		icon.texture = _load_icon(str(idef.get("icon", "")))
		icon.custom_minimum_size = Vector2(22, 22)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row.add_child(icon)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		row.add_child(info)

		var seasons_arr: Array = cdef.get("ideal_seasons", [])
		var seasons_txt: String = ", ".join(PackedStringArray(seasons_arr))
		var tcfg: Dictionary = cdef.get("temp", {})
		var count: int = GameState.progression.get_almanac_count(cid)
		info.add_child(_make_lbl("%s · %dg · Raccolti: %d" % [str(cdef.get("name", cid)), int(cdef.get("growth_days", 4)), count], StardewUI.INK_PRIMARY, 11))
		info.add_child(_make_lbl("Stagioni: %s · Ottimale: %d°–%d°C (Gelo < %d°C)" % [
			seasons_txt,
			int(tcfg.get("optimal_min", 12)),
			int(tcfg.get("optimal_max", 24)),
			int(tcfg.get("critical_min", 0)),
		], StardewUI.INK_SECONDARY, 9))


func _build_village_tab() -> void:
	var lv: int = GameState.village_level
	var card := _make_subcard()
	_content_vbox.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)

	v.add_child(_make_lbl("Borgo di Ortobio · Livello %d" % lv, StardewUI.INK_HEADER, 13))
	if lv < 2:
		v.add_child(_make_lbl("Stato attuale: Piccolo Borgo (Lv. 1)\nInvesti nel villaggio per attirare piu clienti e potenziare i servizi!", StardewUI.INK_PRIMARY, 11))
		v.add_child(_make_lbl("Sblocchi del Livello 2 (Borgo Fiorito):\n• +15% guadagno sulle vendite alla Bancarella\n• -15% costo riparazioni dal Fabbro Bruno\n• +15% ricompense sulla Bacheca Ordini", StardewUI.INK_GREEN, 10))
		var cost: int = ProgressionManagerScript.VILLAGE_LV2_COST
		var up_btn := Button.new()
		up_btn.text = "Potenzia Borgo a Lv. 2 (%d €)" % cost
		up_btn.custom_minimum_size = Vector2(0, 32)
		var can_pay: bool = GameState.coins >= cost
		up_btn.disabled = not can_pay
		StardewUI.style_button(up_btn, "gold" if can_pay else "muted", 11, 8.0, 4.0)
		up_btn.pressed.connect(func() -> void:
			var res: Dictionary = GameState.upgrade_village()
			if bool(res.get("ok", false)):
				_refresh()
				state_updated.emit("Borgo potenziato al Livello 2! Nuovi bonus attivi!")
		)
		v.add_child(up_btn)
	else:
		v.add_child(_make_lbl("Stato attuale: Borgo Fiorito (Lv. 2 — Attivo!)", StardewUI.INK_GREEN, 12))
		v.add_child(_make_lbl("Bonus permanenti attivi:\n• +15% guadagno vendite alla Bancarella\n• -15% costo riparazioni dal Fabbro Bruno\n• +15% ricompense Bacheca Ordini\n\n(Prossimo traguardo: Borgo Lv. 3 con Locanda nella Fase 3!)", StardewUI.INK_PRIMARY, 10))


func _make_subcard() -> PanelContainer:
	var p := PanelContainer.new()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.add_theme_stylebox_override("panel", StardewUI.make_subpanel(8.0, 8.0, 6.0, 6.0))
	return p


func _make_lbl(txt: String, col: Color, size_px: int) -> Label:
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
