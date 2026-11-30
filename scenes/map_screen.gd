class_name MapScreen
extends Control
## Illustrated 16-bit pixel-art World Map with smooth pan, pinch-to-zoom, mouse wheel zoom,
## interactive valley landmarks, and SceneManager smart pause.

const BackpackPanelScript := preload("res://ui/backpack_panel.gd")
const WORLD_MAP_PATH := "res://assets/tiles/world_map.png"


class WorldMapView extends Control:
	signal landmark_selected(landmark_id: String)
	signal landmark_activated(landmark_id: String)

	const MIN_ZOOM := 1.0
	const MAX_ZOOM := 4.8
	const INITIAL_ZOOM := 1.55
	const TAP_THRESHOLD_PX := 10.0

	var map_texture: Texture2D = null
	var season_tint: Color = Color.WHITE
	var landmarks: Array[Dictionary] = []
	var selected_id: String = "field_1"

	var zoom: float = INITIAL_ZOOM
	var pan_offset: Vector2 = Vector2.ZERO # top-left of map in local view coordinates
	var _initialized_view: bool = false
	var _pulse_time: float = 0.0

	# Single-pointer pan / tap state
	var _dragging: bool = false
	var _drag_start: Vector2 = Vector2.ZERO
	var _drag_last: Vector2 = Vector2.ZERO
	var _drag_dist: float = 0.0

	# Multi-touch pinch state
	var _touches: Dictionary = {}
	var _pinching: bool = false
	var _pinch_start_dist: float = 0.0
	var _pinch_start_zoom: float = 1.0
	var _pinch_world_anchor: Vector2 = Vector2.ZERO

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_load_map_texture()
		resized.connect(_on_resized)

	func _load_map_texture() -> void:
		if ResourceLoader.exists(WORLD_MAP_PATH):
			var res: Resource = load(WORLD_MAP_PATH)
			if res is Texture2D:
				map_texture = res as Texture2D
		if map_texture == null:
			var img: Image = Image.load_from_file(ProjectSettings.globalize_path(WORLD_MAP_PATH))
			if img != null and not img.is_empty():
				map_texture = ImageTexture.create_from_image(img)

	func _get_base_map_size() -> Vector2:
		if map_texture == null or size.x <= 1.0 or size.y <= 1.0:
			return Vector2(640.0, 360.0)
		var tex_s: Vector2 = map_texture.get_size()
		# Fit width at zoom=1.0 so the player can zoom all the way out to view the entire valley
		var scale_w: float = size.x / maxf(1.0, tex_s.x)
		return tex_s * scale_w

	func _get_scaled_map_size() -> Vector2:
		return _get_base_map_size() * zoom

	func _clamp_pan() -> void:
		var ms: Vector2 = _get_scaled_map_size()
		if ms.x <= size.x:
			pan_offset.x = (size.x - ms.x) * 0.5
		else:
			pan_offset.x = clampf(pan_offset.x, size.x - ms.x, 0.0)
		if ms.y <= size.y:
			pan_offset.y = (size.y - ms.y) * 0.5
		else:
			pan_offset.y = clampf(pan_offset.y, size.y - ms.y, 0.0)

	func _on_resized() -> void:
		if size.x <= 1.0 or size.y <= 1.0:
			return
		if not _initialized_view:
			_initialized_view = true
			zoom = INITIAL_ZOOM
			center_on_normalized(Vector2(0.50, 0.50))
		else:
			_clamp_pan()
			queue_redraw()

	func center_on_normalized(norm_pos: Vector2) -> void:
		var ms: Vector2 = _get_scaled_map_size()
		pan_offset = size * 0.5 - Vector2(norm_pos.x * ms.x, norm_pos.y * ms.y)
		_clamp_pan()
		queue_redraw()

	func zoom_at(factor: float, pivot_screen: Vector2) -> void:
		var old_ms: Vector2 = _get_scaled_map_size()
		var norm_pivot := Vector2(
			(pivot_screen.x - pan_offset.x) / maxf(1.0, old_ms.x),
			(pivot_screen.y - pan_offset.y) / maxf(1.0, old_ms.y)
		)
		zoom = clampf(zoom * factor, MIN_ZOOM, MAX_ZOOM)
		var new_ms: Vector2 = _get_scaled_map_size()
		pan_offset = pivot_screen - Vector2(norm_pivot.x * new_ms.x, norm_pivot.y * new_ms.y)
		_clamp_pan()
		queue_redraw()

	func reset_view() -> void:
		zoom = INITIAL_ZOOM
		center_on_normalized(Vector2(0.50, 0.50))

	func _process(delta: float) -> void:
		_pulse_time += delta
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMagnifyGesture:
			var mg := event as InputEventMagnifyGesture
			zoom_at(mg.factor, mg.position)
			accept_event()
			return

		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
				zoom_at(1.16, mb.position)
				accept_event()
				return
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
				zoom_at(1.0 / 1.16, mb.position)
				accept_event()
				return
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_dragging = true
					_drag_start = mb.position
					_drag_last = mb.position
					_drag_dist = 0.0
				else:
					if _dragging and _drag_dist < TAP_THRESHOLD_PX:
						_handle_tap(mb.position)
					_dragging = false
				accept_event()
				return

		elif event is InputEventMouseMotion and _dragging and not _pinching:
			var mm := event as InputEventMouseMotion
			var delta: Vector2 = mm.position - _drag_last
			_drag_last = mm.position
			_drag_dist += delta.length()
			pan_offset += delta
			_clamp_pan()
			queue_redraw()
			accept_event()
			return

		elif event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			if st.pressed:
				_touches[st.index] = st.position
				if _touches.size() == 1:
					_pinching = false
					_dragging = true
					_drag_start = st.position
					_drag_last = st.position
					_drag_dist = 0.0
				elif _touches.size() == 2:
					_dragging = false
					_pinching = true
					var pts: Array = _touches.values()
					var p0: Vector2 = pts[0] as Vector2
					var p1: Vector2 = pts[1] as Vector2
					_pinch_start_dist = maxf(10.0, p0.distance_to(p1))
					_pinch_start_zoom = zoom
					var mid: Vector2 = (p0 + p1) * 0.5
					var ms: Vector2 = _get_scaled_map_size()
					_pinch_world_anchor = Vector2(
						(mid.x - pan_offset.x) / maxf(1.0, ms.x),
						(mid.y - pan_offset.y) / maxf(1.0, ms.y)
					)
			else:
				var was_tap: bool = (_touches.size() == 1 and not _pinching and _drag_dist < TAP_THRESHOLD_PX)
				_touches.erase(st.index)
				if was_tap:
					_handle_tap(st.position)
				if _touches.size() < 2:
					_pinching = false
				if _touches.size() == 1:
					var remaining_pos: Vector2 = _touches.values()[0] as Vector2
					_dragging = true
					_drag_last = remaining_pos
					_drag_dist = TAP_THRESHOLD_PX + 1.0
				else:
					_dragging = false
			accept_event()
			return

		elif event is InputEventScreenDrag:
			var sd := event as InputEventScreenDrag
			_touches[sd.index] = sd.position
			if _pinching and _touches.size() >= 2:
				var pts: Array = _touches.values()
				var p0: Vector2 = pts[0] as Vector2
				var p1: Vector2 = pts[1] as Vector2
				var cur_dist: float = maxf(10.0, p0.distance_to(p1))
				var mid: Vector2 = (p0 + p1) * 0.5
				zoom = clampf(_pinch_start_zoom * (cur_dist / _pinch_start_dist), MIN_ZOOM, MAX_ZOOM)
				var new_ms: Vector2 = _get_scaled_map_size()
				pan_offset = mid - Vector2(_pinch_world_anchor.x * new_ms.x, _pinch_world_anchor.y * new_ms.y)
				_clamp_pan()
				queue_redraw()
			elif _dragging and _touches.size() == 1:
				var delta: Vector2 = sd.position - _drag_last
				_drag_last = sd.position
				_drag_dist += delta.length()
				pan_offset += delta
				_clamp_pan()
				queue_redraw()
			accept_event()
			return

	func _landmark_screen_pos(lm: Dictionary) -> Vector2:
		var ms: Vector2 = _get_scaled_map_size()
		var np: Vector2 = lm.get("pos", Vector2(0.5, 0.5)) as Vector2
		return pan_offset + Vector2(np.x * ms.x, np.y * ms.y)

	func _handle_tap(pos: Vector2) -> void:
		var best_id: String = ""
		var best_dist: float = 34.0
		for lm: Dictionary in landmarks:
			var sp: Vector2 = _landmark_screen_pos(lm)
			var d: float = pos.distance_to(sp)
			if d < best_dist:
				best_dist = d
				best_id = str(lm.get("id", ""))
		if best_id.is_empty():
			return
		if best_id == selected_id:
			landmark_activated.emit(best_id)
		else:
			selected_id = best_id
			landmark_selected.emit(best_id)
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.14, 0.10, 0.08))
		var ms: Vector2 = _get_scaled_map_size()
		if map_texture != null:
			var map_tint: Color = Color.WHITE.lerp(season_tint, 0.45)
			draw_texture_rect(map_texture, Rect2(pan_offset, ms), false, map_tint)

		# Draw interactive pins & crisp name tags directly over the pixel-art map
		var font: Font = ThemeDB.fallback_font
		var pulse: float = 0.5 + 0.5 * sin(_pulse_time * 4.2)

		for lm: Dictionary in landmarks:
			var lm_id: String = str(lm.get("id", ""))
			var sp: Vector2 = _landmark_screen_pos(lm)
			if sp.x < -40.0 or sp.x > size.x + 40.0 or sp.y < -40.0 or sp.y > size.y + 40.0:
				continue
			var unlocked: bool = bool(lm.get("unlocked", false))
			var is_sel: bool = (lm_id == selected_id)
			var badge_count: int = int(lm.get("ready_badge", 0))
			var pin_col: Color = lm.get("color", Color(0.95, 0.80, 0.30)) as Color
			if not unlocked:
				pin_col = Color(0.58, 0.54, 0.48)

			# Pulsing selection ring
			if is_sel:
				var ring_r: float = 15.0 + pulse * 4.0
				draw_arc(sp, ring_r, 0.0, TAU, 24, Color(1.0, 0.94, 0.45, 0.95), 2.5)
				draw_arc(sp, ring_r + 2.5, 0.0, TAU, 24, Color(0.16, 0.10, 0.06, 0.7), 1.5)

			# Pixel-art marker pin
			var r: float = 9.0 if is_sel else 7.5
			draw_circle(sp + Vector2(0, 2), r + 1.5, Color(0.0, 0.0, 0.0, 0.45))
			draw_circle(sp, r + 1.5, Color(0.18, 0.11, 0.07))
			draw_circle(sp, r, pin_col)
			draw_circle(sp + Vector2(-2, -2), r * 0.35, Color(1.0, 1.0, 1.0, 0.55))

			# Ready-to-harvest notification dot on Campo #1
			if badge_count > 0:
				var b_pos: Vector2 = sp + Vector2(10, -10)
				draw_circle(b_pos, 7.5, Color(0.18, 0.10, 0.06))
				draw_circle(b_pos, 6.2, Color(0.96, 0.78, 0.18))
				if font != null:
					var b_txt: String = str(mini(badge_count, 99))
					draw_string(font, b_pos + Vector2(-4, 3), b_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 9, Color(0.16, 0.09, 0.04))

			# Compact wooden nameplate pill below pin
			var title: String = str(lm.get("short_name", ""))
			if font != null and not title.is_empty():
				var fsize: int = 11 if is_sel else 10
				var t_size: Vector2 = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
				var pill_w: float = t_size.x + 12.0
				var pill_h: float = 17.0
				var pill_rect := Rect2(sp.x - pill_w * 0.5, sp.y + r + 4.0, pill_w, pill_h)
				var bg_c: Color = Color(0.22, 0.14, 0.09, 0.94) if is_sel else Color(0.14, 0.10, 0.08, 0.84)
				var bd_c: Color = Color(0.98, 0.84, 0.42) if is_sel else Color(0.56, 0.41, 0.26)
				draw_rect(pill_rect, bg_c)
				draw_rect(pill_rect, bd_c, false, 1.5)
				var txt_c: Color = Color(1.0, 0.96, 0.82) if unlocked else Color(0.78, 0.74, 0.68)
				draw_string(font, Vector2(pill_rect.position.x + 6.0, pill_rect.position.y + 12.5), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, txt_c)

		# Warm Stardew-style wooden frame border around the map viewport
		draw_rect(Rect2(1.5, 1.5, size.x - 3.0, size.y - 3.0), Color(0.68, 0.44, 0.18), false, 4.0)
		draw_rect(Rect2(4.5, 4.5, size.x - 9.0, size.y - 9.0), Color(0.32, 0.19, 0.09), false, 2.0)


var _top_bar: TopBar
var _map_view: WorldMapView
var _backpack_panel: BackpackPanelScript
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: float = 0.0

var _sel_title_lbl: Label
var _sel_desc_lbl: Label
var _sel_go_btn: Button
var _landmarks_by_id: Dictionary = {}


func _ready() -> void:
	SceneManager.current_screen = "map"
	SceneManager.reset_modal_pauses()
	_build_layout()
	_refresh_state()


func _build_layout() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vbox.add_theme_constant_override("separation", 0)
	add_child(root_vbox)

	_top_bar = TopBar.new()
	_top_bar.set_screen_mode("map")
	_top_bar.field_pressed.connect(func() -> void: SceneManager.go_to("field", true))
	_top_bar.house_pressed.connect(func() -> void: SceneManager.go_to("house"))
	root_vbox.add_child(_top_bar)

	var map_area := Control.new()
	map_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_area.clip_contents = true
	root_vbox.add_child(map_area)

	_map_view = WorldMapView.new()
	_map_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_view.landmark_selected.connect(_on_landmark_selected)
	_map_view.landmark_activated.connect(_on_landmark_activated)
	map_area.add_child(_map_view)

	# Compact top-left pause & hint pill
	var hint_pill := PanelContainer.new()
	hint_pill.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hint_pill.offset_left = 10
	hint_pill.offset_top = 10
	hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hp_sb := StyleBoxFlat.new()
	hp_sb.bg_color = Color(0.16, 0.11, 0.08, 0.88)
	hp_sb.border_width_bottom = 2
	hp_sb.border_color = Color(0.70, 0.52, 0.28)
	hp_sb.corner_radius_top_left = 5
	hp_sb.corner_radius_top_right = 5
	hp_sb.corner_radius_bottom_left = 5
	hp_sb.corner_radius_bottom_right = 5
	hp_sb.content_margin_left = 8
	hp_sb.content_margin_right = 8
	hp_sb.content_margin_top = 4
	hp_sb.content_margin_bottom = 4
	hint_pill.add_theme_stylebox_override("panel", hp_sb)
	map_area.add_child(hint_pill)

	var hint_lbl := Label.new()
	hint_lbl.text = "Valle di Ortobio · Trascina & Zoom"
	hint_lbl.add_theme_font_size_override("font_size", 11)
	hint_lbl.add_theme_color_override("font_color", Color(0.98, 0.92, 0.74))
	hint_pill.add_child(hint_lbl)

	# Compact Zoom Controls (+ / - / Centra) on top-right for thumb use
	var zoom_box := VBoxContainer.new()
	zoom_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	zoom_box.offset_left = -44
	zoom_box.offset_right = -10
	zoom_box.offset_top = 10
	zoom_box.add_theme_constant_override("separation", 4)
	map_area.add_child(zoom_box)

	var zin_btn := _make_zoom_btn("+")
	zin_btn.pressed.connect(func() -> void: _map_view.zoom_at(1.25, _map_view.size * 0.5))
	zoom_box.add_child(zin_btn)

	var zout_btn := _make_zoom_btn("-")
	zout_btn.pressed.connect(func() -> void: _map_view.zoom_at(0.80, _map_view.size * 0.5))
	zoom_box.add_child(zout_btn)

	var zreset_btn := _make_zoom_btn("C")
	zreset_btn.tooltip_text = "Ricentra mappa sulla tenuta"
	zreset_btn.pressed.connect(func() -> void: _map_view.reset_view())
	zoom_box.add_child(zreset_btn)

	# Backpack modal
	_backpack_panel = BackpackPanelScript.new()
	_backpack_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backpack_panel.offset_left = 8
	_backpack_panel.offset_right = -8
	_backpack_panel.offset_top = 8
	_backpack_panel.offset_bottom = -8
	_backpack_panel.closed.connect(func() -> void: _backpack_panel.visible = false)
	_backpack_panel.eat_requested.connect(_on_backpack_eat_requested)
	_backpack_panel.repair_requested.connect(_on_backpack_repair_requested)
	_backpack_panel.sell_crops_requested.connect(_on_backpack_sell_crops_requested)
	_backpack_panel.refill_seeds_requested.connect(_on_backpack_refill_seeds_requested)
	_backpack_panel.save_requested.connect(_on_backpack_save_requested)
	_backpack_panel.reset_requested.connect(_on_backpack_reset_requested)
	map_area.add_child(_backpack_panel)

	# Toast banner
	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_toast_panel.offset_left = 14
	_toast_panel.offset_right = -14
	_toast_panel.offset_top = -54
	_toast_panel.offset_bottom = -10
	var t_sb := StyleBoxFlat.new()
	t_sb.bg_color = Color(0.14, 0.10, 0.08, 0.94)
	t_sb.border_width_top = 1
	t_sb.border_color = Color(0.86, 0.72, 0.42, 0.9)
	t_sb.corner_radius_top_left = 6
	t_sb.corner_radius_top_right = 6
	t_sb.corner_radius_bottom_left = 6
	t_sb.corner_radius_bottom_right = 6
	t_sb.content_margin_left = 10
	t_sb.content_margin_right = 10
	t_sb.content_margin_top = 6
	t_sb.content_margin_bottom = 6
	_toast_panel.add_theme_stylebox_override("panel", t_sb)
	map_area.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.add_theme_font_size_override("font_size", 12)
	_toast_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.82))
	_toast_panel.add_child(_toast_label)

	# Bottom Stardew-style selected landmark bar + Backpack button
	var bottom_bar := PanelContainer.new()
	var bb_sb := StyleBoxFlat.new()
	bb_sb.bg_color = Color(0.20, 0.14, 0.11, 0.98)
	bb_sb.border_width_top = 2
	bb_sb.border_color = Color(0.64, 0.46, 0.26, 1.0)
	bb_sb.content_margin_left = 10
	bb_sb.content_margin_right = 10
	bb_sb.content_margin_top = 8
	bb_sb.content_margin_bottom = 10
	bottom_bar.add_theme_stylebox_override("panel", bb_sb)
	root_vbox.add_child(bottom_bar)

	var bb_hbox := HBoxContainer.new()
	bb_hbox.add_theme_constant_override("separation", 8)
	bottom_bar.add_child(bb_hbox)

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.add_theme_constant_override("separation", 2)
	bb_hbox.add_child(info_vbox)

	_sel_title_lbl = Label.new()
	_sel_title_lbl.text = "Campo #1"
	_sel_title_lbl.add_theme_font_size_override("font_size", 13)
	_sel_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.66))
	info_vbox.add_child(_sel_title_lbl)

	_sel_desc_lbl = Label.new()
	_sel_desc_lbl.text = "Tocca un luogo sulla mappa"
	_sel_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sel_desc_lbl.add_theme_font_size_override("font_size", 11)
	_sel_desc_lbl.add_theme_color_override("font_color", Color(0.88, 0.84, 0.76))
	info_vbox.add_child(_sel_desc_lbl)

	var bp_btn := _make_bottom_btn("Zaino", Color(0.48, 0.34, 0.20))
	bp_btn.custom_minimum_size = Vector2(62, 38)
	bp_btn.pressed.connect(func() -> void:
		if _backpack_panel.visible:
			_backpack_panel.visible = false
		else:
			_backpack_panel.open_panel(GameState.inventory, GameState.crops_db)
	)
	bb_hbox.add_child(bp_btn)

	_sel_go_btn = _make_bottom_btn("Vai", Color(0.26, 0.56, 0.28))
	_sel_go_btn.custom_minimum_size = Vector2(76, 38)
	_sel_go_btn.pressed.connect(func() -> void:
		_on_landmark_activated(_map_view.selected_id)
	)
	bb_hbox.add_child(_sel_go_btn)


func _make_zoom_btn(txt: String) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.custom_minimum_size = Vector2(32, 32)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 14)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.20, 0.14, 0.10, 0.92)
	sb.border_width_top = 1
	sb.border_width_bottom = 2
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_color = Color(0.72, 0.54, 0.30)
	sb.corner_radius_top_left = 5
	sb.corner_radius_top_right = 5
	sb.corner_radius_bottom_left = 5
	sb.corner_radius_bottom_right = 5
	btn.add_theme_stylebox_override("normal", sb)
	var sb_h: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = Color(0.30, 0.22, 0.15, 0.96)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)
	return btn


func _make_bottom_btn(txt: String, bg: Color) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 12)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_width_bottom = 2
	sb.border_color = bg.lightened(0.28)
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	btn.add_theme_stylebox_override("normal", sb)
	var sb_h: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = bg.lightened(0.14)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)
	return btn


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false


func _refresh_state() -> void:
	var tw: TimeWeatherManager = GameState.time_weather
	var sim: GridSimulation = GameState.get_active_field()
	_top_bar.update_state(tw, sim, GameState.coins, GameState.energy, GameState.max_energy, "Mappa")

	var tomorrow_short: String = "Sole"
	if tw != null:
		_map_view.season_tint = tw.get_season_tint()
		var tom: Dictionary = tw.get_tomorrow_weather_snapshot()
		tomorrow_short = _weather_short(str(tom.get("weather_type", "sole")))

	var ready_cnt: int = 0
	var planted_cnt: int = 0
	if sim != null:
		for gy: int in range(sim.height):
			for gx: int in range(sim.width):
				var cell: Dictionary = sim.get_cell(gx, gy)
				var crop: Dictionary = cell.get("crop", {})
				if not crop.is_empty() and not bool(crop.get("withered", false)):
					planted_cnt += 1
					if bool(crop.get("harvest_ready", false)):
						ready_cnt += 1

	var field_desc: String = "Pronto da vangare e seminare"
	if ready_cnt > 0:
		field_desc = "%d piante pronte al raccolto · %d coltivate" % [ready_cnt, planted_cnt]
	elif planted_cnt > 0:
		field_desc = "%d piante in crescita" % planted_cnt

	var lms: Array[Dictionary] = [
		{
			"id": "house",
			"name": "Casa del Contadino",
			"short_name": "Casa",
			"desc": "Letto & Barometro (domani: %s)" % tomorrow_short,
			"pos": Vector2(0.355, 0.390),
			"color": Color(0.92, 0.36, 0.28),
			"unlocked": true,
			"screen": "house",
			"action_label": "Entra",
		},
		{
			"id": "field_1",
			"name": "Campo #1 (10x14)",
			"short_name": "Campo #1",
			"desc": field_desc,
			"pos": Vector2(0.365, 0.535),
			"color": Color(0.34, 0.82, 0.36),
			"unlocked": true,
			"screen": "field",
			"action_label": "Vai",
			"ready_badge": ready_cnt,
		},
		{
			"id": "village",
			"name": "Villaggio & Mercato (Lv. %d)" % GameState.village_level,
			"short_name": "Villaggio",
			"desc": "Cammina tra le bancarelle, parla con gli abitanti, ripara attrezzi e vendi i raccolti!",
			"pos": Vector2(0.660, 0.495),
			"color": Color(0.96, 0.72, 0.24),
			"unlocked": true,
			"screen": "village",
			"action_label": "Entra",
		},
		{
			"id": "farm_1",
			"name": "Fattoria #1 (Pascolo)",
			"short_name": "Fattoria",
			"desc": "Recinti, Pollaio & Compostiera — sbloccabile a Villaggio Lv. 2",
			"pos": Vector2(0.315, 0.720),
			"color": Color(0.72, 0.56, 0.34),
			"unlocked": false,
			"screen": "",
			"action_label": "Bloccato",
		},
		{
			"id": "field_2",
			"name": "Campo #2 (Colline Est)",
			"short_name": "Campo #2",
			"desc": "Terrazzamenti panoramici — sbloccabile a Villaggio Lv. 3",
			"pos": Vector2(0.905, 0.545),
			"color": Color(0.56, 0.76, 0.34),
			"unlocked": false,
			"screen": "",
			"action_label": "Bloccato",
		},
		{
			"id": "field_3",
			"name": "Campo #3 (Altopiano Nord)",
			"short_name": "Campo #3",
			"desc": "Grande tenuta montana — sbloccabile a Villaggio Lv. 5",
			"pos": Vector2(0.300, 0.125),
			"color": Color(0.56, 0.76, 0.34),
			"unlocked": false,
			"screen": "",
			"action_label": "Bloccato",
		},
	]

	_landmarks_by_id.clear()
	for lm: Dictionary in lms:
		_landmarks_by_id[str(lm["id"])] = lm
	_map_view.landmarks = lms
	_update_selected_bar(_map_view.selected_id)
	_map_view.queue_redraw()


func _update_selected_bar(lm_id: String) -> void:
	var lm: Dictionary = _landmarks_by_id.get(lm_id, {})
	if lm.is_empty():
		return
	_sel_title_lbl.text = str(lm.get("name", ""))
	_sel_desc_lbl.text = str(lm.get("desc", ""))
	var unlocked: bool = bool(lm.get("unlocked", false))
	_sel_go_btn.text = str(lm.get("action_label", "Vai"))
	_sel_go_btn.disabled = false
	var sb: StyleBoxFlat = _sel_go_btn.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	sb.bg_color = Color(0.26, 0.56, 0.28) if unlocked else Color(0.38, 0.34, 0.30)
	_sel_go_btn.add_theme_stylebox_override("normal", sb)


func _on_landmark_selected(lm_id: String) -> void:
	_update_selected_bar(lm_id)


func _on_landmark_activated(lm_id: String) -> void:
	var lm: Dictionary = _landmarks_by_id.get(lm_id, {})
	if lm.is_empty():
		return
	var target_screen: String = str(lm.get("screen", ""))
	if bool(lm.get("unlocked", false)) and not target_screen.is_empty():
		SceneManager.go_to(target_screen, target_screen == "field")
	else:
		_show_toast(str(lm.get("desc", "Area non ancora sbloccata.")))


func _weather_short(w_type: String) -> String:
	match w_type:
		"pioggia": return "Pioggia"
		"neve": return "Neve"
		"gelata": return "Gelata"
		"ondata_calore": return "Caldo"
		"nuvoloso": return "Nuvoloso"
		_: return "Sole"


func _show_toast(msg: String) -> void:
	_toast_label.text = msg
	_toast_panel.visible = true
	_toast_timer = 3.2


func _on_backpack_eat_requested(container: String, index: int) -> void:
	var res: Dictionary = GameState.eat_item_from_slot(container, index)
	if bool(res.get("ok", false)):
		_backpack_panel.refresh(GameState.inventory, GameState.crops_db)
		_refresh_state()
		_show_toast("Mangiato %s (+%d Energia)!" % [str(res.get("name", "cibo")), int(res.get("energy_gained", 0))])
	elif str(res.get("reason", "")) == "energy_full":
		_show_toast("Energia gia al massimo!")


func _on_backpack_repair_requested(container: String, index: int) -> void:
	var slot: Dictionary = GameState.inventory.get_slot(container, index)
	if slot.is_empty() or not slot.has("durability"):
		return
	var item_id: String = str(slot.get("item_id", ""))
	var item_def: Dictionary = GameState.items_db.get(item_id, {})
	var cost: int = int(item_def.get("repair_cost", 15))
	if GameState.coins < cost:
		_show_toast("Monete insufficienti! Servono %d €." % cost)
		return
	var rep: Dictionary = GameState.inventory.repair_tool_in_slot(container, index)
	if bool(rep.get("ok", false)):
		var actual_cost: int = int(rep.get("cost", cost))
		GameState.coins -= actual_cost
		GameState.record_coins_delta(-actual_cost)
		GameState.sync_state_to_field(GameState.get_active_field())
		SaveManager.save_game(GameState)
		_backpack_panel.refresh(GameState.inventory, GameState.crops_db)
		_refresh_state()
		_show_toast("%s riparato (-%d €)!" % [str(item_def.get("name", item_id)), actual_cost])


func _on_backpack_sell_crops_requested() -> void:
	var res: Dictionary = GameState.inventory.sell_all_crops()
	var sold_count: int = int(res.get("sold_count", 0))
	var earned: int = int(res.get("earned", 0))
	if sold_count <= 0:
		_show_toast("Nessun raccolto da vendere nello Zaino.")
		return
	GameState.coins += earned
	GameState.record_coins_delta(earned)
	GameState.sync_state_to_field(GameState.get_active_field())
	SaveManager.save_game(GameState)
	_backpack_panel.refresh(GameState.inventory, GameState.crops_db)
	_refresh_state()
	_show_toast("Venduti %d raccolti (+%d €)!" % [sold_count, earned])


func _on_backpack_refill_seeds_requested() -> void:
	var added_total: int = 0
	for key: Variant in GameState.items_db.keys():
		var item_id: String = str(key)
		var item_def: Dictionary = GameState.items_db[item_id]
		var cat: String = str(item_def.get("category", ""))
		if cat == "seed" or item_id == "compost":
			added_total += GameState.inventory.add_item(item_id, 10)
	_backpack_panel.refresh(GameState.inventory, GameState.crops_db)
	_show_toast("+10 Semi e Compost aggiunti!" if added_total > 0 else "Zaino pieno!")


func _on_backpack_save_requested() -> void:
	var ok: bool = SaveManager.save_game(GameState)
	_show_toast("Partita salvata!" if ok else "Errore durante il salvataggio.")


func _on_backpack_reset_requested() -> void:
	SaveManager.delete_save()
	GameState.new_game()
	_backpack_panel.visible = false
	_refresh_state()
	_show_toast("Nuova partita avviata!")
