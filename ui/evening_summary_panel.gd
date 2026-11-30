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
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override("panel", StardewUI.make_panel(14.0, 14.0, 12.0, 14.0))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	card.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.text = "Riepilogo Giornaliero"
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 16)
	_title_lbl.add_theme_color_override("font_color", StardewUI.INK_HEADER)
	vbox.add_child(_title_lbl)

	_next_day_lbl = Label.new()
	_next_day_lbl.text = "Nuovo giorno"
	_next_day_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next_day_lbl.add_theme_font_size_override("font_size", 12)
	_next_day_lbl.add_theme_color_override("font_color", StardewUI.INK_BLUE)
	vbox.add_child(_next_day_lbl)

	vbox.add_child(StardewUI.make_divider())

	_weather_lbl = _make_section(vbox, "Meteo del Nuovo Giorno", StardewUI.INK_BLUE)
	_harvest_lbl = _make_section(vbox, "Raccolti della Giornata", StardewUI.INK_GREEN)
	_coins_lbl = _make_section(vbox, "Bilancio Monete", StardewUI.INK_GOLD)
	_field_lbl = _make_section(vbox, "Campo & Zaino", StardewUI.INK_HEADER)

	_save_lbl = Label.new()
	_save_lbl.text = "Salvataggio automatico completato"
	_save_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_save_lbl.add_theme_font_size_override("font_size", 11)
	_save_lbl.add_theme_color_override("font_color", StardewUI.INK_GREEN)
	vbox.add_child(_save_lbl)

	var ok_btn := Button.new()
	ok_btn.text = "Inizia Nuovo Giorno"
	ok_btn.custom_minimum_size = Vector2(0, 38)
	StardewUI.style_button(ok_btn, "green", 13, 12.0, 6.0)
	ok_btn.pressed.connect(func() -> void:
		visible = false
		confirmed.emit()
	)
	vbox.add_child(ok_btn)


func _make_section(parent: VBoxContainer, heading: String, title_col: Color) -> Label:
	var box := PanelContainer.new()
	box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.add_theme_stylebox_override("panel", StardewUI.make_subpanel(10.0, 10.0, 6.0, 7.0))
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
	body.add_theme_color_override("font_color", StardewUI.INK_PRIMARY)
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
