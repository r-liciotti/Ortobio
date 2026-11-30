class_name TopBar
extends PanelContainer
## Authentic Stardew Valley-style golden parchment HUD header:
## Season/Day, pixel Weather icon + temp, Clock plaque, recessed Gold Coin trough,
## dynamic green->yellow->red Energy meter with E badge, and tactile parchment nav buttons.

signal map_pressed
signal field_pressed
signal house_pressed
signal journal_pressed
signal creative_pressed

var _season_label: Label
var _weather_icon: TextureRect
var _weather_label: Label
var _clock_label: Label
var _coins_label: Label
var _field_label: Label
var _energy_bar: ProgressBar
var _energy_fill_sb: StyleBoxFlat
var _energy_label: Label
var _map_btn: Button
var _field_btn: Button
var _house_btn: Button
var _journal_btn: Button
var _creative_btn: Button


func _init() -> void:
	_build_ui()


func _build_ui() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	add_theme_stylebox_override("panel", StardewUI.make_panel(8.0, 8.0, 6.0, 7.0))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	add_child(vbox)

	# Row 1: Season/Day · Weather Icon + Temp · Clock · Recessed Gold Coin Trough
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 4)
	vbox.add_child(row1)

	_season_label = _make_ink_label("Prim. G.1", StardewUI.INK_HEADER, 12)
	row1.add_child(_season_label)

	var weather_box := HBoxContainer.new()
	weather_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	weather_box.add_theme_constant_override("separation", 2)
	row1.add_child(weather_box)

	_weather_icon = TextureRect.new()
	_weather_icon.texture = StardewUI.load_hud_icon("weather_sun")
	_weather_icon.custom_minimum_size = Vector2(15, 15)
	_weather_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_weather_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_weather_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	weather_box.add_child(_weather_icon)

	_weather_label = _make_ink_label("18° (10/20)", StardewUI.INK_PRIMARY, 10)
	_weather_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weather_label.clip_text = true
	weather_box.add_child(_weather_label)

	var clock_well := PanelContainer.new()
	clock_well.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clock_well.add_theme_stylebox_override("panel", StardewUI.make_subpanel(5.0, 5.0, 2.0, 2.0))
	row1.add_child(clock_well)

	_clock_label = _make_ink_label("06:00", StardewUI.INK_PRIMARY, 10)
	clock_well.add_child(_clock_label)

	# Iconic Stardew recessed Gold Coin box
	var coin_well := PanelContainer.new()
	coin_well.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	coin_well.add_theme_stylebox_override("panel", StardewUI.make_subpanel(4.0, 6.0, 2.0, 2.0))
	row1.add_child(coin_well)

	var coin_row := HBoxContainer.new()
	coin_row.add_theme_constant_override("separation", 2)
	coin_well.add_child(coin_row)

	var coin_ic := TextureRect.new()
	coin_ic.texture = StardewUI.load_hud_icon("coin")
	coin_ic.custom_minimum_size = Vector2(14, 14)
	coin_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	coin_row.add_child(coin_ic)

	_coins_label = _make_ink_label("150", StardewUI.INK_GOLD, 12)
	coin_row.add_child(_coins_label)

	# Classic Stardew carved wood groove divider
	vbox.add_child(StardewUI.make_divider())

	# Row 2: Location · Stardew Energy Bar (E badge + dynamic meter) · Action buttons
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 3)
	vbox.add_child(row2)

	_field_label = _make_ink_label("Campo #1", StardewUI.INK_SECONDARY, 10)
	row2.add_child(_field_label)

	var energy_box := HBoxContainer.new()
	energy_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	energy_box.add_theme_constant_override("separation", 3)
	row2.add_child(energy_box)

	var e_icon := TextureRect.new()
	e_icon.texture = StardewUI.load_hud_icon("energy")
	e_icon.custom_minimum_size = Vector2(14, 14)
	e_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	e_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	e_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	energy_box.add_child(e_icon)

	_energy_bar = ProgressBar.new()
	_energy_bar.custom_minimum_size = Vector2(24, 12)
	_energy_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_energy_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_energy_bar.show_percentage = false
	_energy_bar.max_value = 100
	_energy_bar.value = 100
	_energy_bar.add_theme_stylebox_override("background", StardewUI.make_meter_bg())

	_energy_fill_sb = StyleBoxFlat.new()
	_energy_fill_sb.bg_color = Color(0.32, 0.74, 0.24)
	_energy_fill_sb.set_corner_radius_all(2)
	_energy_bar.add_theme_stylebox_override("fill", _energy_fill_sb)
	energy_box.add_child(_energy_bar)

	_energy_label = _make_ink_label("100/100", StardewUI.INK_GREEN, 9)
	_energy_label.custom_minimum_size = Vector2(36, 0)
	_energy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	energy_box.add_child(_energy_label)

	_map_btn = _make_compact_button("Mappa", "gold")
	_map_btn.tooltip_text = "Apri la Mappa Generale (Casa, Campo, Villaggio)"
	_map_btn.pressed.connect(func() -> void: map_pressed.emit())
	row2.add_child(_map_btn)

	_field_btn = _make_compact_button("Campo", "green")
	_field_btn.tooltip_text = "Torna al Campo #1"
	_field_btn.pressed.connect(func() -> void: field_pressed.emit())
	_field_btn.visible = false
	row2.add_child(_field_btn)

	_house_btn = _make_compact_button("Casa", "parchment")
	_house_btn.tooltip_text = "Entra in Casa (Letto & Barometro)"
	_house_btn.pressed.connect(func() -> void: house_pressed.emit())
	_house_btn.visible = false
	row2.add_child(_house_btn)

	_journal_btn = _make_compact_button("Diario", "parchment")
	_journal_btn.tooltip_text = "Apri Diario: Abilita, Bacheca Ordini, Almanacco e Borgo"
	_journal_btn.pressed.connect(func() -> void: journal_pressed.emit())
	row2.add_child(_journal_btn)

	_creative_btn = _make_compact_button("Test", "gold")
	_creative_btn.tooltip_text = "Menu provvisorio Modalita Creativa: ottieni oggetti, semi e strumenti"
	_creative_btn.pressed.connect(func() -> void: creative_pressed.emit())
	row2.add_child(_creative_btn)


func set_screen_mode(mode: String) -> void:
	_map_btn.visible = (mode == "house")
	_field_btn.visible = (mode == "map" or mode == "house")
	_house_btn.visible = (mode == "map")


func _make_ink_label(txt: String, col: Color, size_px: int = 12) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_color_override("font_color", col)
	return lbl


func _make_compact_button(txt: String, variant: String = "parchment") -> Button:
	var btn := Button.new()
	btn.text = txt
	StardewUI.style_button(btn, variant, 10, 5.0, 2.0)
	return btn


func update_state(tw: TimeWeatherManager, sim: GridSimulation, coins_val: int = -1, energy_val: int = -1, max_energy_val: int = -1, location_override: String = "") -> void:
	if tw != null:
		_season_label.text = "%s G.%d" % [tw.get_season_short(), tw.day_in_season]
		var t_cur: int = int(tw.get_current_temperature())
		var t_min: int = int(tw.temp_min)
		var t_max: int = int(tw.temp_max)
		_weather_label.text = "%d° (%d°/%d°)" % [t_cur, t_min, t_max]
		_clock_label.text = tw.get_formatted_time()
		var wt: String = str(tw.weather_type)
		if wt == "pioggia":
			_weather_icon.texture = StardewUI.load_hud_icon("weather_rain")
		elif wt == "nuvoloso":
			_weather_icon.texture = StardewUI.load_hud_icon("weather_cloud")
		elif wt == "gelata":
			_weather_icon.texture = StardewUI.load_hud_icon("weather_frost")
		else:
			_weather_icon.texture = StardewUI.load_hud_icon("weather_sun")

	var resolved_coins: int = coins_val if coins_val >= 0 else (sim.coins if sim != null else 0)
	var resolved_energy: int = energy_val if energy_val >= 0 else (sim.energy if sim != null else 0)
	var resolved_max_energy: int = max_energy_val if max_energy_val > 0 else (sim.max_energy if sim != null else 100)

	if _journal_btn != null:
		_journal_btn.text = "Diario*" if GameState.skill_points > 0 else "Diario"

	_coins_label.text = "%d" % resolved_coins
	if not location_override.is_empty():
		_field_label.text = location_override
	elif sim != null:
		_field_label.text = "Campo %dx%d" % [sim.width, sim.height]
	_energy_bar.max_value = resolved_max_energy
	_energy_bar.value = resolved_energy
	_energy_label.text = "%d/%d" % [resolved_energy, resolved_max_energy]

	# Authentic Stardew Energy Bar color ramp (emerald -> golden -> crimson)
	var pct: float = float(resolved_energy) / maxf(1.0, float(resolved_max_energy))
	if pct < 0.25:
		_energy_fill_sb.bg_color = Color(0.84, 0.22, 0.18)
		_energy_label.add_theme_color_override("font_color", StardewUI.INK_RED)
	elif pct < 0.55:
		_energy_fill_sb.bg_color = Color(0.90, 0.72, 0.16)
		_energy_label.add_theme_color_override("font_color", StardewUI.INK_GOLD)
	else:
		_energy_fill_sb.bg_color = Color(0.32, 0.74, 0.24)
		_energy_label.add_theme_color_override("font_color", StardewUI.INK_GREEN)
