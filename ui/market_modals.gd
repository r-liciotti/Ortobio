class_name MarketModals
extends Control
## Interactive Village shop modals with crisp pixel-art icons and Drag & Drop:
## 1) Player Market Stall (Demand/Supply + Upgradeable Crates + Drag & Drop from Backpack)
## 2) Nonno Piero's Seed Shop (Item icons + Anti-Soft-Lock Free Seeds)
## 3) Mastro Bruno's Blacksmith Repair Bench (Tool icons + durability bars)

const MarketManagerScript := preload("res://core/market_manager.gd")

signal state_updated(toast_msg: String)


class DragSlotButton extends Button:
	var owner_modal: MarketModals = null
	var role: String = "" # "crate" or "inv_crop"
	var crate_index: int = -1
	var inv_container: String = ""
	var inv_index: int = -1
	var item_id: String = ""

	func _get_drag_data(_at_position: Vector2) -> Variant:
		if owner_modal == null or item_id.is_empty():
			return null
		return owner_modal._begin_drag(self)

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		if not (data is Dictionary):
			return false
		var d: Dictionary = data as Dictionary
		var src_role: String = str(d.get("role", ""))
		if role == "crate" and src_role == "inv_crop":
			return true
		if role == "inv_crop" and src_role == "crate":
			return true
		return false

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if owner_modal == null or not (data is Dictionary):
			return
		owner_modal._complete_drop(data as Dictionary, self)


var _overlay: ColorRect
var _title_lbl: Label
var _sub_lbl: Label
var _content_vbox: VBoxContainer
var _icon_cache: Dictionary = {}
var _selected_inv_container: String = ""
var _selected_inv_index: int = -1


func _init() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_shell()


func _build_shell() -> void:
	_overlay = ColorRect.new()
	_overlay.color = Color(0.05, 0.04, 0.03, 0.76)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_overlay.add_child(margin)

	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.17, 0.12, 0.09, 0.98)
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_color = Color(0.76, 0.56, 0.30)
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 8
	sb.corner_radius_bottom_right = 8
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", sb)
	margin.add_child(card)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	card.add_child(outer)

	var head := HBoxContainer.new()
	outer.add_child(head)
	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 14)
	_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.60))
	head.add_child(_title_lbl)

	var close_btn := _make_btn("X", Color(0.46, 0.24, 0.20), 28, 26)
	close_btn.pressed.connect(func() -> void: visible = false)
	head.add_child(close_btn)

	_sub_lbl = Label.new()
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.add_theme_font_size_override("font_size", 11)
	_sub_lbl.add_theme_color_override("font_color", Color(0.84, 0.80, 0.72))
	outer.add_child(_sub_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)

	_content_vbox = VBoxContainer.new()
	_content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(_content_vbox)


func _load_icon(item_id: String) -> Texture2D:
	if item_id.is_empty():
		return null
	var idef: Dictionary = GameState.items_db.get(item_id, {})
	var path: String = str(idef.get("icon", ""))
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


func _make_icon_rect(item_id: String, sz: int = 26) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = _load_icon(item_id)
	tr.custom_minimum_size = Vector2(sz, sz)
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _clear_content() -> void:
	for child: Node in _content_vbox.get_children():
		child.queue_free()


func _make_btn(txt: String, bg: Color, min_w: int = 0, min_h: int = 30) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.custom_minimum_size = Vector2(min_w, min_h)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 11)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_width_bottom = 2
	sb.border_color = bg.lightened(0.28)
	sb.corner_radius_top_left = 5
	sb.corner_radius_top_right = 5
	sb.corner_radius_bottom_left = 5
	sb.corner_radius_bottom_right = 5
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	btn.add_theme_stylebox_override("normal", sb)
	var sb_h: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = bg.lightened(0.14)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)
	return btn


func _make_box(bg: Color = Color(0.12, 0.09, 0.07, 0.94)) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_width_bottom = 1
	sb.border_color = Color(0.42, 0.30, 0.20)
	sb.corner_radius_top_left = 5
	sb.corner_radius_top_right = 5
	sb.corner_radius_bottom_left = 5
	sb.corner_radius_bottom_right = 5
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 5
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	return p


func _begin_drag(src_btn: DragSlotButton) -> Variant:
	var preview_root := Control.new()
	preview_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tr := TextureRect.new()
	tr.texture = _load_icon(src_btn.item_id)
	tr.custom_minimum_size = Vector2(32, 32)
	tr.size = Vector2(32, 32)
	tr.position = Vector2(-16, -16)
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_root.add_child(tr)
	src_btn.set_drag_preview(preview_root)
	return {
		"role": src_btn.role,
		"crate_index": src_btn.crate_index,
		"inv_container": src_btn.inv_container,
		"inv_index": src_btn.inv_index,
		"item_id": src_btn.item_id,
	}


func _complete_drop(data: Dictionary, dst_btn: DragSlotButton) -> void:
	var mkt: MarketManagerScript = GameState.market
	var inv: InventoryManager = GameState.inventory
	if mkt == null or inv == null:
		return
	var src_role: String = str(data.get("role", ""))
	if src_role == "inv_crop" and dst_btn.role == "crate":
		var res: Dictionary = mkt.stock_crate_from_slot(
			dst_btn.crate_index,
			inv,
			str(data.get("inv_container", "")),
			int(data.get("inv_index", -1))
		)
		if bool(res.get("ok", false)):
			_selected_inv_container = ""
			_selected_inv_index = -1
			SaveManager.save_game(GameState)
			_rebuild_stall()
			state_updated.emit("Caricati %d pezzi in Cassetta #%d!" % [int(res["moved"]), dst_btn.crate_index + 1])
		else:
			state_updated.emit("Cassetta piena o contiene gia un altro prodotto.")
	elif src_role == "crate" and dst_btn.role == "inv_crop":
		var c_idx: int = int(data.get("crate_index", -1))
		var res: Dictionary = mkt.withdraw_crate(c_idx, inv)
		if bool(res.get("ok", false)):
			SaveManager.save_game(GameState)
			_rebuild_stall()
			state_updated.emit("Ritirati %d pezzi nello Zaino." % int(res["returned"]))
		else:
			state_updated.emit("Zaino pieno!")


func open_stall() -> void:
	_selected_inv_container = ""
	_selected_inv_index = -1
	_rebuild_stall()
	visible = true


func open_seed_shop() -> void:
	_rebuild_seed_shop()
	visible = true


func open_smith() -> void:
	_rebuild_smith()
	visible = true


func _rebuild_stall() -> void:
	_clear_content()
	var mkt: MarketManagerScript = GameState.market
	var inv: InventoryManager = GameState.inventory
	if mkt == null or inv == null:
		return

	_title_lbl.text = "La Tua Bancarella · Banco Lv.%d" % mkt.stall_level
	_sub_lbl.text = "Trascina i raccolti dallo Zaino dentro le Cassette (o tocca 2 slot) · %d €" % GameState.coins

	# 1. Daily Demand & Supply strip with item icons
	var dem_box := _make_box()
	_content_vbox.add_child(dem_box)
	var dem_vb := VBoxContainer.new()
	dem_vb.add_theme_constant_override("separation", 3)
	dem_box.add_child(dem_vb)
	var dh := Label.new()
	dh.text = "Domanda del Villaggio Oggi:"
	dh.add_theme_font_size_override("font_size", 11)
	dh.add_theme_color_override("font_color", Color(1.0, 0.88, 0.56))
	dem_vb.add_child(dh)

	var dem_grid := GridContainer.new()
	dem_grid.columns = 2
	dem_grid.add_theme_constant_override("h_separation", 8)
	dem_grid.add_theme_constant_override("v_separation", 3)
	dem_vb.add_child(dem_grid)

	for cid: String in MarketManagerScript.TRACKED_CROPS:
		var row_d := HBoxContainer.new()
		row_d.add_theme_constant_override("separation", 4)
		row_d.add_child(_make_icon_rect(cid, 18))
		var idef: Dictionary = GameState.items_db.get(cid, {})
		var cname: String = str(idef.get("name", cid))
		var tier: String = mkt.get_demand_tier(cid)
		var price: int = mkt.get_sell_price(cid, GameState.items_db)
		var lbl := Label.new()
		lbl.text = "%s %d€ (%s)" % [cname, price, tier.to_upper()]
		lbl.add_theme_font_size_override("font_size", 10)
		match tier:
			"hot": lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.28))
			"high": lbl.add_theme_color_override("font_color", Color(0.56, 0.96, 0.56))
			"low": lbl.add_theme_color_override("font_color", Color(0.94, 0.54, 0.48))
			_: lbl.add_theme_color_override("font_color", Color(0.88, 0.86, 0.80))
		row_d.add_child(lbl)
		dem_grid.add_child(row_d)

	# 2. Upgrade Row (Banco & Cassette)
	var up_row := HBoxContainer.new()
	up_row.add_theme_constant_override("separation", 6)
	_content_vbox.add_child(up_row)

	var stall_cost: int = mkt.get_next_stall_upgrade_cost()
	var up_stall_btn := _make_btn(
		"Banco +Cassette (%d€)" % stall_cost if stall_cost > 0 else "Banco Lv.MAX",
		Color(0.52, 0.36, 0.18) if stall_cost > 0 else Color(0.28, 0.24, 0.20)
	)
	up_stall_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	up_stall_btn.disabled = (stall_cost < 0)
	up_stall_btn.pressed.connect(func() -> void:
		var res: Dictionary = mkt.upgrade_stall(GameState.coins)
		if bool(res.get("ok", false)):
			var c: int = int(res["cost"])
			GameState.coins -= c
			GameState.record_coins_delta(-c)
			SaveManager.save_game(GameState)
			_rebuild_stall()
			state_updated.emit("Banco potenziato a Lv.%d (%d cassette)!" % [mkt.stall_level, mkt.get_max_crates()])
		else:
			state_updated.emit("Servono %d € per potenziare il Banco." % stall_cost)
	)
	up_row.add_child(up_stall_btn)

	var crate_cost: int = mkt.get_next_crate_upgrade_cost()
	var up_crate_btn := _make_btn(
		"Cassette +Cap (%d€)" % crate_cost if crate_cost > 0 else "Cassette Lv.MAX",
		Color(0.28, 0.48, 0.56) if crate_cost > 0 else Color(0.28, 0.24, 0.20)
	)
	up_crate_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	up_crate_btn.disabled = (crate_cost < 0)
	up_crate_btn.pressed.connect(func() -> void:
		var res: Dictionary = mkt.upgrade_crates(GameState.coins)
		if bool(res.get("ok", false)):
			var c: int = int(res["cost"])
			GameState.coins -= c
			GameState.record_coins_delta(-c)
			SaveManager.save_game(GameState)
			_rebuild_stall()
			state_updated.emit("Cassette potenziate a Lv.%d (cap. %d pz)!" % [mkt.crate_level, mkt.get_crate_capacity()])
		else:
			state_updated.emit("Servono %d € per potenziare le Cassette." % crate_cost)
	)
	up_row.add_child(up_crate_btn)

	# 3. Visual Drag & Drop Crates Grid (3 columns)
	var cr_title := Label.new()
	cr_title.text = "Le Tue Cassette (%d · max %d pz) — rilascia qui i raccolti:" % [mkt.get_max_crates(), mkt.get_crate_capacity()]
	cr_title.add_theme_font_size_override("font_size", 11)
	cr_title.add_theme_color_override("font_color", Color(0.96, 0.88, 0.68))
	_content_vbox.add_child(cr_title)

	var crates_grid := GridContainer.new()
	crates_grid.columns = 3
	crates_grid.add_theme_constant_override("h_separation", 6)
	crates_grid.add_theme_constant_override("v_separation", 6)
	_content_vbox.add_child(crates_grid)

	for i: int in range(mkt.crates.size()):
		var crate: Dictionary = mkt.crates[i]
		var cid: String = str(crate.get("item_id", ""))
		var cbtn := DragSlotButton.new()
		cbtn.owner_modal = self
		cbtn.role = "crate"
		cbtn.crate_index = i
		cbtn.item_id = cid
		cbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cbtn.custom_minimum_size = Vector2(0, 68)
		cbtn.focus_mode = Control.FOCUS_NONE

		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(0.30, 0.21, 0.14) if not crate.is_empty() else Color(0.16, 0.12, 0.09)
		csb.border_width_top = 2
		csb.border_width_bottom = 2
		csb.border_width_left = 2
		csb.border_width_right = 2
		csb.border_color = Color(0.76, 0.58, 0.30) if not crate.is_empty() else Color(0.42, 0.31, 0.22)
		csb.corner_radius_top_left = 6
		csb.corner_radius_top_right = 6
		csb.corner_radius_bottom_left = 6
		csb.corner_radius_bottom_right = 6
		cbtn.add_theme_stylebox_override("normal", csb)
		cbtn.add_theme_stylebox_override("hover", csb)
		cbtn.add_theme_stylebox_override("pressed", csb)

		var cv := VBoxContainer.new()
		cv.set_anchors_preset(Control.PRESET_FULL_RECT)
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_theme_constant_override("separation", 1)
		cbtn.add_child(cv)

		if crate.is_empty():
			var el := Label.new()
			el.text = "Cassetta #%d\n(Vuota)" % (i + 1)
			el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			el.mouse_filter = Control.MOUSE_FILTER_IGNORE
			el.add_theme_font_size_override("font_size", 10)
			el.add_theme_color_override("font_color", Color(0.66, 0.60, 0.52))
			cv.add_child(el)
		else:
			var icon_r := _make_icon_rect(cid, 28)
			icon_r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			cv.add_child(icon_r)
			var qty: int = int(crate.get("qty", 0))
			var uprice: int = mkt.get_sell_price(cid, GameState.items_db)
			var dl: int = int(crate.get("days_left", 5))
			var ql := Label.new()
			ql.text = "%d/%d · %d€ · %dg" % [qty, mkt.get_crate_capacity(), uprice, dl]
			ql.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ql.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ql.add_theme_font_size_override("font_size", 9)
			ql.add_theme_color_override("font_color", Color(0.98, 0.94, 0.80))
			cv.add_child(ql)

		cbtn.pressed.connect(func() -> void:
			if not _selected_inv_container.is_empty() and _selected_inv_index >= 0:
				var res: Dictionary = mkt.stock_crate_from_slot(i, inv, _selected_inv_container, _selected_inv_index)
				if bool(res.get("ok", false)):
					_selected_inv_container = ""
					_selected_inv_index = -1
					SaveManager.save_game(GameState)
					_rebuild_stall()
					state_updated.emit("Caricati %d pezzi in Cassetta #%d!" % [int(res["moved"]), i + 1])
				else:
					state_updated.emit("Cassetta piena o incompatibile.")
			elif not crate.is_empty():
				var wres: Dictionary = mkt.withdraw_crate(i, inv)
				if bool(wres.get("ok", false)):
					SaveManager.save_game(GameState)
					_rebuild_stall()
					state_updated.emit("Ritirati %d pezzi nello Zaino." % int(wres["returned"]))
				else:
					state_updated.emit("Zaino pieno!")
			else:
				state_updated.emit("Trascina un raccolto dallo Zaino qui sopra (o toccalo prima).")
		)
		crates_grid.add_child(cbtn)

	# 4. Visual Full Backpack Grid (Minecraft/Stardew chest style: crops bright & draggable, other items dimmed)
	var crop_slots: Array[Dictionary] = _find_inventory_crop_slots(inv)
	var bp_title := Label.new()
	if crop_slots.is_empty():
		bp_title.text = "Zaino (nessun raccolto pronto — raccogli ortaggi dal Campo!):"
		bp_title.add_theme_color_override("font_color", Color(1.0, 0.80, 0.46))
	else:
		bp_title.text = "Zaino — trascina un raccolto evidenziato su una Cassetta:"
		bp_title.add_theme_color_override("font_color", Color(0.86, 0.94, 0.76))
	bp_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bp_title.add_theme_font_size_override("font_size", 11)
	_content_vbox.add_child(bp_title)

	var bp_grid := GridContainer.new()
	bp_grid.columns = 6
	bp_grid.add_theme_constant_override("h_separation", 4)
	bp_grid.add_theme_constant_override("v_separation", 4)
	_content_vbox.add_child(bp_grid)

	# Show Hotbar + occupied/first 18 Backpack slots so the player sees their whole inventory at a glance
	var all_slots: Array[Dictionary] = []
	for i: int in range(InventoryManager.BACKPACK_SIZE):
		all_slots.append({"container": "backpack", "index": i})
	for i: int in range(InventoryManager.HOTBAR_SIZE):
		all_slots.append({"container": "hotbar", "index": i})

	for entry: Dictionary in all_slots:
		var cname_c: String = str(entry["container"])
		var s_idx: int = int(entry["index"])
		var slot: Dictionary = inv.get_slot(cname_c, s_idx)
		var cid: String = str(slot.get("item_id", ""))
		var idef: Dictionary = GameState.items_db.get(cid, {})
		var is_crop: bool = (not slot.is_empty() and str(idef.get("category", "")) == "crop")

		var sbtn := DragSlotButton.new()
		sbtn.owner_modal = self
		sbtn.role = "inv_crop"
		sbtn.inv_container = cname_c
		sbtn.inv_index = s_idx
		sbtn.item_id = cid if is_crop else ""
		sbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sbtn.custom_minimum_size = Vector2(0, 44)
		sbtn.focus_mode = Control.FOCUS_NONE

		var is_sel: bool = (is_crop and _selected_inv_container == cname_c and _selected_inv_index == s_idx)
		var ssb := StyleBoxFlat.new()
		if is_sel:
			ssb.bg_color = Color(0.22, 0.38, 0.42)
			ssb.border_color = Color(0.40, 0.94, 0.98)
			ssb.border_width_top = 2
			ssb.border_width_bottom = 2
			ssb.border_width_left = 2
			ssb.border_width_right = 2
		elif is_crop:
			ssb.bg_color = Color(0.26, 0.30, 0.18)
			ssb.border_color = Color(0.62, 0.86, 0.44)
			ssb.border_width_top = 1
			ssb.border_width_bottom = 1
			ssb.border_width_left = 1
			ssb.border_width_right = 1
		else:
			ssb.bg_color = Color(0.14, 0.10, 0.08)
			ssb.border_color = Color(0.28, 0.21, 0.16)
			ssb.border_width_top = 1
			ssb.border_width_bottom = 1
			ssb.border_width_left = 1
			ssb.border_width_right = 1
		ssb.corner_radius_top_left = 4
		ssb.corner_radius_top_right = 4
		ssb.corner_radius_bottom_left = 4
		ssb.corner_radius_bottom_right = 4
		sbtn.add_theme_stylebox_override("normal", ssb)
		sbtn.add_theme_stylebox_override("hover", ssb)
		sbtn.add_theme_stylebox_override("pressed", ssb)

		if not slot.is_empty():
			var sv := VBoxContainer.new()
			sv.set_anchors_preset(Control.PRESET_FULL_RECT)
			sv.alignment = BoxContainer.ALIGNMENT_CENTER
			sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sv.add_theme_constant_override("separation", 0)
			sbtn.add_child(sv)

			var ic := _make_icon_rect(cid, 22)
			ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			ic.modulate = Color.WHITE if is_crop else Color(1.0, 1.0, 1.0, 0.42)
			sv.add_child(ic)

			var qty: int = int(slot.get("qty", 0))
			var cat: String = str(idef.get("category", ""))
			if qty > 0 and cat != "tool":
				var sl := Label.new()
				if is_crop:
					var dl: int = int(slot.get("days_left", 6))
					sl.text = "x%d · %dg" % [qty, dl]
				elif cat == "seed":
					sl.text = "SEME x%d" % qty
				else:
					sl.text = "x%d" % qty
				sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sl.add_theme_font_size_override("font_size", 8)
				sl.add_theme_color_override("font_color", Color(0.96, 0.94, 0.84) if is_crop else Color(0.74, 0.68, 0.56, 0.72))
				sv.add_child(sl)

		sbtn.pressed.connect(func() -> void:
			if not is_crop:
				if not slot.is_empty():
					var cat_now: String = str(idef.get("category", ""))
					var nm: String = str(idef.get("name", cid))
					if cat_now == "seed":
						state_updated.emit("%s e un SEME: va piantato nel Campo e raccolto prima di venderlo!" % nm)
					elif cat_now == "material":
						state_updated.emit("%s sono scarti da compost, non ortaggi freschi vendibili." % nm)
					else:
						state_updated.emit("%s non e un raccolto vendibile nelle Cassette." % nm)
				return
			if _selected_inv_container == cname_c and _selected_inv_index == s_idx:
				_selected_inv_container = ""
				_selected_inv_index = -1
			else:
				_selected_inv_container = cname_c
				_selected_inv_index = s_idx
			_rebuild_stall()
		)
		bp_grid.add_child(sbtn)


func _rebuild_seed_shop() -> void:
	_clear_content()
	var mkt: MarketManagerScript = GameState.market
	var inv: InventoryManager = GameState.inventory
	if mkt == null or inv == null:
		return

	_title_lbl.text = "Bancarella Semi di Nonno Piero"
	_sub_lbl.text = "Monete: %d € · Scegli i semi giusti per la stagione!" % GameState.coins

	# Anti-Soft-Lock Rescue Banner
	if mkt.is_soft_locked(GameState.coins, inv, GameState.get_active_field()):
		var rescue_box := _make_box(Color(0.16, 0.30, 0.16, 0.96))
		_content_vbox.add_child(rescue_box)
		var r_row := HBoxContainer.new()
		r_row.add_theme_constant_override("separation", 6)
		rescue_box.add_child(r_row)
		r_row.add_child(_make_icon_rect("seed_ravanello", 26))
		var r_lbl := Label.new()
		r_lbl.text = "Senza semi e monete! Prendi un sacchetto gratis:"
		r_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r_lbl.add_theme_font_size_override("font_size", 11)
		r_lbl.add_theme_color_override("font_color", Color(0.84, 1.0, 0.78))
		r_row.add_child(r_lbl)
		var r_btn := _make_btn("+3 Gratis", Color(0.28, 0.62, 0.30), 74, 32)
		r_btn.pressed.connect(func() -> void:
			inv.add_item("seed_ravanello", 3)
			SaveManager.save_game(GameState)
			_rebuild_seed_shop()
			state_updated.emit("Nonno Piero ti ha regalato 3 Semi di Ravanello!")
		)
		r_row.add_child(r_btn)

	for entry: Dictionary in mkt.get_seed_shop_catalog(GameState.crops_db):
		var item_id: String = str(entry["item_id"])
		var price: int = int(entry["price"])
		var owned: int = inv.get_total_item_count(item_id)
		var box := _make_box()
		_content_vbox.add_child(box)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		box.add_child(row)

		row.add_child(_make_icon_rect(item_id, 28))

		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_theme_constant_override("separation", 1)
		row.add_child(info_vb)

		var lbl := Label.new()
		lbl.text = "%s · %d €" % [str(entry["name"]), price]
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.82))
		info_vb.add_child(lbl)

		var sub := Label.new()
		sub.text = "In zaino: %d" % owned
		sub.add_theme_font_size_override("font_size", 10)
		sub.add_theme_color_override("font_color", Color(0.76, 0.74, 0.66))
		info_vb.add_child(sub)

		var b1 := _make_btn("x1", Color(0.28, 0.54, 0.30), 38, 30)
		b1.pressed.connect(func() -> void: _buy_shop_item(item_id, str(entry["name"]), price, 1))
		row.add_child(b1)

		var b5 := _make_btn("x5", Color(0.24, 0.46, 0.56), 40, 30)
		b5.pressed.connect(func() -> void: _buy_shop_item(item_id, str(entry["name"]), price, 5))
		row.add_child(b5)


func _buy_shop_item(item_id: String, display_name: String, unit_price: int, qty: int) -> void:
	var total: int = unit_price * qty
	if GameState.coins < total:
		state_updated.emit("Monete insufficienti! Servono %d €." % total)
		return
	var added: int = GameState.inventory.add_item(item_id, qty)
	if added <= 0:
		state_updated.emit("Zaino pieno! Libera uno slot.")
		return
	var actual_cost: int = unit_price * added
	GameState.coins -= actual_cost
	GameState.record_coins_delta(-actual_cost)
	GameState.sync_state_to_field(GameState.get_active_field())
	SaveManager.save_game(GameState)
	_rebuild_seed_shop()
	state_updated.emit("Acquistati %dx %s (-%d €)!" % [added, display_name, actual_cost])


func _rebuild_smith() -> void:
	_clear_content()
	var inv: InventoryManager = GameState.inventory
	if inv == null:
		return
	_title_lbl.text = "Banco Riparazioni di Mastro Bruno"
	_sub_lbl.text = "Monete: %d € · Ripara gli attrezzi usurati (Upgrade Ferro a Villaggio Lv. 2)" % GameState.coins

	var found_any: bool = false
	for cname: String in ["hotbar", "backpack"]:
		var sz: int = InventoryManager.HOTBAR_SIZE if cname == "hotbar" else InventoryManager.BACKPACK_SIZE
		for i: int in range(sz):
			var slot: Dictionary = inv.get_slot(cname, i)
			if slot.is_empty() or not slot.has("durability"):
				continue
			found_any = true
			var item_id: String = str(slot.get("item_id", ""))
			var idef: Dictionary = GameState.items_db.get(item_id, {})
			var cur_d: int = int(slot.get("durability", 60))
			var max_d: int = maxi(1, int(slot.get("max_durability", 60)))
			var r_cost: int = int(idef.get("repair_cost", 15))

			var box := _make_box()
			_content_vbox.add_child(box)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			box.add_child(row)

			row.add_child(_make_icon_rect(item_id, 28))

			var info_vb := VBoxContainer.new()
			info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info_vb.add_theme_constant_override("separation", 2)
			row.add_child(info_vb)

			var lbl := Label.new()
			var status: String = "ROTTO!" if cur_d <= 0 else ("%d/%d" % [cur_d, max_d])
			lbl.text = "%s · %s" % [str(idef.get("name", item_id)), status]
			lbl.add_theme_font_size_override("font_size", 12)
			lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.40) if cur_d <= 0 else Color(0.95, 0.92, 0.84))
			info_vb.add_child(lbl)

			var dbar := ProgressBar.new()
			dbar.custom_minimum_size = Vector2(0, 6)
			dbar.show_percentage = false
			dbar.max_value = float(max_d)
			dbar.value = float(cur_d)
			var dbg := StyleBoxFlat.new()
			dbg.bg_color = Color(0.08, 0.06, 0.05)
			dbar.add_theme_stylebox_override("background", dbg)
			var dfill := StyleBoxFlat.new()
			var pct: float = float(cur_d) / float(max_d)
			dfill.bg_color = Color(0.94, 0.26, 0.24) if pct < 0.2 else (Color(0.96, 0.80, 0.22) if pct < 0.5 else Color(0.28, 0.86, 0.36))
			dbar.add_theme_stylebox_override("fill", dfill)
			info_vb.add_child(dbar)

			var rbtn := _make_btn(
				"Ripara (%d€)" % r_cost if cur_d < max_d else "Integro",
				Color(0.24, 0.52, 0.62) if cur_d < max_d else Color(0.28, 0.24, 0.20),
				86, 30
			)
			rbtn.disabled = (cur_d >= max_d)
			rbtn.pressed.connect(func() -> void:
				if GameState.coins < r_cost:
					state_updated.emit("Servono %d € per riparare." % r_cost)
					return
				var rep: Dictionary = inv.repair_tool_in_slot(cname, i)
				if bool(rep.get("ok", false)):
					GameState.coins -= r_cost
					GameState.record_coins_delta(-r_cost)
					GameState.sync_state_to_field(GameState.get_active_field())
					SaveManager.save_game(GameState)
					_rebuild_smith()
					state_updated.emit("%s riparato (-%d €)!" % [str(idef.get("name", item_id)), r_cost])
			)
			row.add_child(rbtn)

	if not found_any:
		var empty_lbl := Label.new()
		empty_lbl.text = "Nessun attrezzo trovato nell'inventario."
		_content_vbox.add_child(empty_lbl)


func _find_inventory_crop_slots(inv: InventoryManager) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cname: String in ["backpack", "hotbar"]:
		var sz: int = InventoryManager.HOTBAR_SIZE if cname == "hotbar" else InventoryManager.BACKPACK_SIZE
		for i: int in range(sz):
			var s: Dictionary = inv.get_slot(cname, i)
			if s.is_empty():
				continue
			var cid: String = str(s.get("item_id", ""))
			var idef: Dictionary = inv.items_db.get(cid, {})
			if str(idef.get("category", "")) == "crop":
				out.append({"container": cname, "index": i, "item_id": cid})
	return out
