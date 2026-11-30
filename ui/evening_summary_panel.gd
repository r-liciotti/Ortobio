class_name EveningSummaryPanel
extends ColorRect
## Modal daily summary overlay shown after sleeping (Bed in House or quick sleep).

signal confirmed

var _title_lbl: Label
var _next_day_lbl: Label
var _weather_lbl: Label
var _harvest_lbl: Label
var _coins_lbl: Label
var _field_lbl: Label
var _save_lbl: Label


func _init() -> void:
	visible = false
	color = Color(0.05, 0.04, 0.03, 0.78)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_left = 14
	center.offset_right = -14
	center.offset_top = 24
	center.offset_bottom = -24
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(320, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.18, 0.13, 0.10, 0.98)
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_color = Color(0.76, 0.58, 0.34, 1.0)
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 14
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	card.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.text = "Riepilogo Giornaliero"
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 16)
	_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.62))
	vbox.add_child(_title_lbl)

	_next_day_lbl = Label.new()
	_next_day_lbl.text = "Nuovo giorno"
	_next_day_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next_day_lbl.add_theme_font_size_override("font_size", 12)
	_next_day_lbl.add_theme_color_override("font_color", Color(0.78, 0.90, 1.0))
	vbox.add_child(_next_day_lbl)

	_weather_lbl = _make_section(vbox, "Meteo del Nuovo Giorno", Color(1.0, 0.88, 0.56))
	_harvest_lbl = _make_section(vbox, "Raccolti della Giornata", Color(0.68, 0.95, 0.62))
	_coins_lbl = _make_section(vbox, "Bilancio Monete", Color(1.0, 0.86, 0.42))
	_field_lbl = _make_section(vbox, "Campo & Zaino", Color(0.84, 0.88, 0.96))

	_save_lbl = Label.new()
	_save_lbl.text = "Salvataggio automatico completato"
	_save_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_save_lbl.add_theme_font_size_override("font_size", 11)
	_save_lbl.add_theme_color_override("font_color", Color(0.56, 0.90, 0.58))
	vbox.add_child(_save_lbl)

	var ok_btn := Button.new()
	ok_btn.text = "Inizia Nuovo Giorno"
	ok_btn.custom_minimum_size = Vector2(0, 38)
	ok_btn.focus_mode = Control.FOCUS_NONE
	ok_btn.add_theme_font_size_override("font_size", 13)
	var btn_sb := StyleBoxFlat.new()
	btn_sb.bg_color = Color(0.28, 0.56, 0.30)
	btn_sb.border_width_bottom = 2
	btn_sb.border_color = Color(0.46, 0.80, 0.44)
	btn_sb.corner_radius_top_left = 6
	btn_sb.corner_radius_top_right = 6
	btn_sb.corner_radius_bottom_left = 6
	btn_sb.corner_radius_bottom_right = 6
	ok_btn.add_theme_stylebox_override("normal", btn_sb)
	var btn_hover: StyleBoxFlat = btn_sb.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color(0.34, 0.66, 0.36)
	ok_btn.add_theme_stylebox_override("hover", btn_hover)
	ok_btn.add_theme_stylebox_override("pressed", btn_hover)
	ok_btn.pressed.connect(func() -> void:
		visible = false
		confirmed.emit()
	)
	vbox.add_child(ok_btn)


func _make_section(parent: VBoxContainer, heading: String, title_col: Color) -> Label:
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.09, 0.07, 0.92)
	sb.border_width_left = 3
	sb.border_color = title_col * Color(0.8, 0.8, 0.8, 0.8)
	sb.corner_radius_top_left = 5
	sb.corner_radius_top_right = 5
	sb.corner_radius_bottom_left = 5
	sb.corner_radius_bottom_right = 5
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 5
	sb.content_margin_bottom = 6
	box.add_theme_stylebox_override("panel", sb)
	parent.add_child(box)

	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 2)
	box.add_child(inner)

	var h := Label.new()
	h.text = heading
	h.add_theme_font_size_override("font_size", 11)
	h.add_theme_color_override("font_color", title_col)
	inner.add_child(h)

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 12)
	body.add_theme_color_override("font_color", Color(0.94, 0.91, 0.85))
	inner.add_child(body)
	return body


func show_summary(summary: Dictionary, items_db: Dictionary = {}) -> void:
	var prev: Dictionary = summary.get("previous_date", {})
	var weather: Dictionary = summary.get("weather", {})
	var prev_season: String = str(prev.get("season_label", "Primavera"))
	var prev_day: int = int(prev.get("day", 1))
	_title_lbl.text = "Fine %s · Giorno %d" % [prev_season, prev_day]

	var new_season: String = str(weather.get("season_label", "Primavera"))
	var new_day: int = int(weather.get("day", 2))
	var new_year: int = int(weather.get("year", 1))
	_next_day_lbl.text = "Buongiorno! Anno %d · %s Giorno %d" % [new_year, new_season, new_day]

	var w_label: String = _weather_label(str(weather.get("weather_type", "sole")))
	var t_min: int = int(round(float(weather.get("temp_min", 10.0))))
	var t_max: int = int(round(float(weather.get("temp_max", 20.0))))
	var w_line: String = "%s (%d°C / %d°C)" % [w_label, t_min, t_max]
	if str(weather.get("weather_type", "")) == "pioggia":
		w_line += " — Piove: campo annaffiato!"
	elif str(weather.get("weather_type", "")) == "gelata":
		w_line += " — Attenzione al gelo!"
	_weather_lbl.text = w_line

	var harvested: Dictionary = summary.get("harvested", {})
	if harvested.is_empty():
		_harvest_lbl.text = "Nessun raccolto portato nello Zaino oggi."
	else:
		var parts: Array[String] = []
		for cid: Variant in harvested.keys():
			var cid_str: String = str(cid)
			var qty: int = int(harvested[cid])
			var item_def: Dictionary = items_db.get(cid_str, {})
			var cname: String = str(item_def.get("name", cid_str.capitalize()))
			parts.append("%dx %s" % [qty, cname])
		_harvest_lbl.text = ", ".join(parts)

	var sold: int = int(summary.get("sold_coins", 0))
	var stall_e: int = int(summary.get("stall_earned", 0))
	var stall_s: int = int(summary.get("stall_sold", 0))
	var spent: int = int(summary.get("spent_coins", 0))
	var total_coins: int = int(summary.get("coins_total", 0))
	var coin_txt: String = "Entrate: +%d €  ·  Spese: -%d €  ·  Saldo: %d €" % [sold, spent, total_coins]
	if stall_s > 0:
		coin_txt += "\nBancarella: %d pz venduti ai clienti (+%d €)!" % [stall_s, stall_e]
	_coins_lbl.text = coin_txt

	var grown: int = int(summary.get("crops_grown", 0))
	var ready: int = int(summary.get("crops_ready", 0))
	var stressed: int = int(summary.get("crops_stressed", 0))
	var withered: int = int(summary.get("crops_withered", 0))
	var expired: int = int(summary.get("expired_count", 0))
	var field_lines: Array[String] = []
	field_lines.append("Piante cresciute: %d  ·  Pronte al raccolto: %d" % [grown, ready])
	if stressed > 0 or withered > 0:
		field_lines.append("Stress termico: %d  ·  Appassite: %d" % [stressed, withered])
	if expired > 0:
		field_lines.append("Zaino: %d prodotti scaduti -> Scarti Vegetali" % expired)
	else:
		field_lines.append("Zaino: tutti i raccolti ancora freschi!")
	_field_lbl.text = "\n".join(field_lines)

	var saved: bool = bool(summary.get("saved", false))
	_save_lbl.text = "Partita salvata automaticamente." if saved else "Energia ricaricata al 100%!"
	visible = true


func _weather_label(w_type: String) -> String:
	match w_type:
		"pioggia": return "Pioggia"
		"neve": return "Neve"
		"gelata": return "Gelata"
		"ondata_calore": return "Ondata di Calore"
		"nuvoloso": return "Nuvoloso"
		_: return "Soleggiato"
