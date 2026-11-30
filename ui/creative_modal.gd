class_name CreativeModal
extends Control
## Temporary Creative Mode modal for testing all items, seeds, fertilizers, structures, and day/season helpers.
## Designed to be self-contained so it can be removed cleanly before release.

signal state_updated(toast_msg: String)
signal sleep_requested
signal reset_requested

const CATEGORY_ORDER: Array[Dictionary] = [
	{"id": "seed", "label": "Semi"},
	{"id": "amendment", "label": "Concimi & Ammendanti"},
	{"id": "structure", "label": "Strutture Clima & Irrigazione"},
	{"id": "crop", "label": "Raccolti"},
	{"id": "tool", "label": "Attrezzi"},
	{"id": "material", "label": "Materiali"},
]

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
	title_lbl.text = "Modalita Creativa (Test)"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 14)
	title_lbl.add_theme_color_override("font_color", StardewUI.INK_HEADER)
	head.add_child(title_lbl)

	var close_btn: Button = StardewUI.make_close_button(26.0)
	close_btn.pressed.connect(func() -> void: visible = false)
	head.add_child(close_btn)

	# Quick Test Actions strip
	var tools_box := PanelContainer.new()
	tools_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tools_box.add_theme_stylebox_override("panel", StardewUI.make_subpanel(8.0, 8.0, 6.0, 6.0))
	outer.add_child(tools_box)

	var tools_grid := GridContainer.new()
	tools_grid.columns = 3
	tools_grid.add_theme_constant_override("h_separation", 4)
	tools_grid.add_theme_constant_override("v_separation", 4)
	tools_box.add_child(tools_grid)

	tools_grid.add_child(_make_btn("+500 €", "gold", func() -> void:
		GameState.coins += 500
		var field: GridSimulation = GameState.get_active_field()
		if field != null:
			GameState.sync_state_to_field(field)
		state_updated.emit("+500 € aggiunti!")
	))
	tools_grid.add_child(_make_btn("Energia Max", "green", func() -> void:
		GameState.energy = GameState.max_energy
		var field: GridSimulation = GameState.get_active_field()
		if field != null:
			GameState.sync_state_to_field(field)
		state_updated.emit("Energia ricaricata al massimo!")
	))
	tools_grid.add_child(_make_btn("+100 XP", "green", func() -> void:
		var xp_r: Dictionary = GameState.add_xp(100)
		var msg: String = "+100 XP!"
		if bool(xp_r.get("leveled_up", false)):
			msg += " Livello %d (+%d Punti Abilita)!" % [int(xp_r["level"]), int(xp_r["points_gained"])]
		state_updated.emit(msg)
	))
	tools_grid.add_child(_make_btn("Ora +", "parchment", func() -> void:
		if GameState.time_weather != null:
			var lbl: String = GameState.time_weather.cycle_time_of_day_for_test()
			state_updated.emit("Fascia oraria: %s" % lbl)
	))
	tools_grid.add_child(_make_btn("Stagione >", "parchment", func() -> void:
		if GameState.time_weather != null:
			GameState.time_weather.cycle_season_for_test()
			state_updated.emit("Stagione: %s (%d°/%d°C)" % [
				GameState.time_weather.get_season_label(),
				int(GameState.time_weather.temp_min),
				int(GameState.time_weather.temp_max),
			])
	))
	tools_grid.add_child(_make_btn("Dormi +1g", "gold", func() -> void:
		visible = false
		sleep_requested.emit()
	))
	tools_grid.add_child(_make_btn("Reset", "red", func() -> void:
		visible = false
		reset_requested.emit()
	))

	outer.add_child(StardewUI.make_divider())

	# Scrollable catalog of all items
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)

	_content_vbox = VBoxContainer.new()
	_content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_vbox.add_theme_constant_override("separation", 5)
	scroll.add_child(_content_vbox)


func open_modal() -> void:
	_rebuild_catalog()
	visible = true


func _rebuild_catalog() -> void:
	for child: Node in _content_vbox.get_children():
		child.queue_free()

	if GameState.items_db.is_empty() or GameState.inventory == null:
		return

	for cat_info: Dictionary in CATEGORY_ORDER:
		var cat_id: String = str(cat_info["id"])
		var cat_label: String = str(cat_info["label"])
		var ids: Array[String] = []
		for key: Variant in GameState.items_db.keys():
			var item_id: String = str(key)
			var def: Dictionary = GameState.items_db[item_id]
			if str(def.get("category", "")) == cat_id:
				ids.append(item_id)
		if ids.is_empty():
			continue

		var header := Label.new()
		header.text = cat_label
		header.add_theme_font_size_override("font_size", 12)
		header.add_theme_color_override("font_color", StardewUI.INK_HEADER)
		_content_vbox.add_child(header)

		for item_id: String in ids:
			_content_vbox.add_child(_make_item_row(item_id, GameState.items_db[item_id]))


func _make_item_row(item_id: String, def: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", StardewUI.make_subpanel(7.0, 7.0, 5.0, 5.0))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	panel.add_child(row)

	var icon := TextureRect.new()
	icon.texture = _load_icon(str(def.get("icon", "")))
	icon.custom_minimum_size = Vector2(22, 22)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(icon)

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.add_theme_constant_override("separation", 0)
	row.add_child(info_vbox)

	var name_lbl := Label.new()
	name_lbl.text = str(def.get("name", item_id))
	name_lbl.add_theme_font_size_override("font_size", 11)
	name_lbl.add_theme_color_override("font_color", StardewUI.INK_PRIMARY)
	info_vbox.add_child(name_lbl)

	var owned: int = GameState.inventory.get_total_item_count(item_id)
	var count_lbl := Label.new()
	count_lbl.text = "Nello zaino: %d" % owned
	count_lbl.add_theme_font_size_override("font_size", 10)
	count_lbl.add_theme_color_override("font_color", StardewUI.INK_SECONDARY)
	info_vbox.add_child(count_lbl)

	var stackable: bool = bool(def.get("stackable", true))
	var add1: Button = _make_btn("+1", "parchment" if stackable else "green", func() -> void:
		_grant_item(item_id, str(def.get("name", item_id)), 1)
	)
	add1.size_flags_horizontal = Control.SIZE_SHRINK_END
	add1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add1.custom_minimum_size = Vector2(36, 26)
	row.add_child(add1)

	if stackable:
		var add5: Button = _make_btn("+5", "green", func() -> void:
			_grant_item(item_id, str(def.get("name", item_id)), 5)
		)
		add5.size_flags_horizontal = Control.SIZE_SHRINK_END
		add5.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add5.custom_minimum_size = Vector2(36, 26)
		row.add_child(add5)

	return panel


func _grant_item(item_id: String, item_name: String, qty: int) -> void:
	var added: int = GameState.inventory.add_item(item_id, qty)
	_rebuild_catalog()
	if added > 0:
		state_updated.emit("+%d %s" % [added, item_name])
	else:
		state_updated.emit("Zaino pieno! Libera uno slot.")


func _make_btn(txt: String, variant: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 26)
	StardewUI.style_button(btn, variant, 10, 6.0, 2.0)
	btn.pressed.connect(cb)
	return btn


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
