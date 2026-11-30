class_name FieldScreen
extends Control
## Main vertical field screen integrating GameState, 6-slot Hotbar, BackpackPanel, free farmer movement, and touch controls.

const BackpackPanelScript := preload("res://ui/backpack_panel.gd")
const CreativeModalScript := preload("res://ui/creative_modal.gd")
const JournalModalScript := preload("res://ui/journal_modal.gd")
const EveningSummaryPanelScript := preload("res://ui/evening_summary_panel.gd")
const Lighting25DScript := preload("res://core/lighting_25d.gd")
const TILE_SIZE := 16.0
const TAP_THRESHOLD_PX := 8.0

var balance_config: Dictionary = {}
var crops_db: Dictionary = {}
var time_weather: TimeWeatherManager
var simulation: GridSimulation

var _top_bar: TopBar
var _field_area: Control
var _field_container: Control
var _field_renderer: FieldRenderer
var _field_modulate: CanvasModulate
var _field_sun_light: DirectionalLight2D
var _farmer_lantern_light: PointLight2D
var _gate_lantern_light: PointLight2D
var _light_time: float = 0.0
var _inspector: TileInspector
var _backpack_panel: BackpackPanelScript
var _creative_modal: CreativeModalScript
var _journal_modal: JournalModalScript
var _summary_panel: EveningSummaryPanelScript
var _tractor_modal: ColorRect
var _tool_dock: ToolDock
var _toast_panel: PanelContainer
var _toast_label: Label

var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_streams: Dictionary = {}
var _sfx_idx: int = 0

var _scroll_y: float = 0.0
var _field_scale: float = 2.0
var _pointer_down: bool = false
var _pointer_start: Vector2 = Vector2.ZERO
var _pointer_last: Vector2 = Vector2.ZERO
var _pointer_drag_dist: float = 0.0
var _last_worked_tile: Vector2i = Vector2i(-1, -1)
var _toast_timer: float = 0.0
var _midnight_notified: bool = false
var _inspector_paused: bool = false
var _backpack_paused: bool = false
var _summary_paused: bool = false
var _tractor_paused: bool = false


func _ready() -> void:
	SceneManager.current_screen = "field"
	SceneManager.reset_modal_pauses()
	_inspector_paused = false
	_backpack_paused = false
	_summary_paused = false
	_tractor_paused = false

	_bind_from_game_state()
	_setup_audio()
	_build_layout()
	_sync_all_ui()
	if SceneManager.consume_tractor_arrival():
		_apply_scroll(0.0)
		_field_renderer.play_tractor_arrival()
		_play_sfx("spade", 0.72)
	else:
		_show_toast("Benvenuto! Usa Vanga -> Rastrello -> Seme -> Acqua. Tocca il trattore per viaggiare!")


func _exit_tree() -> void:
	if _inspector_paused:
		SceneManager.pop_modal_pause()
		_inspector_paused = false
	if _backpack_paused:
		SceneManager.pop_modal_pause()
		_backpack_paused = false
	if _summary_paused:
		SceneManager.pop_modal_pause()
		_summary_paused = false
	if _tractor_paused:
		SceneManager.pop_modal_pause()
		_tractor_paused = false


func _bind_from_game_state() -> void:
	balance_config = GameState.balance_config
	crops_db = GameState.crops_db
	time_weather = GameState.time_weather
	simulation = GameState.get_active_field()
	GameState.sync_state_to_field(simulation)
	if time_weather != null:
		_midnight_notified = (time_weather.minutes_of_day >= float(time_weather.end_hour * 60))


func _setup_audio() -> void:
	var sounds: Dictionary = {
		"spade": "res://assets/audio/sfx_spade.wav",
		"rake": "res://assets/audio/sfx_rake.wav",
		"water": "res://assets/audio/sfx_water.wav",
		"seed": "res://assets/audio/sfx_seed.wav",
		"harvest": "res://assets/audio/sfx_harvest.wav",
		"tap": "res://assets/audio/sfx_tap.wav",
	}
	for k: Variant in sounds.keys():
		var key_str: String = str(k)
		var path_str: String = str(sounds[k])
		if ResourceLoader.exists(path_str):
			_sfx_streams[key_str] = load(path_str)
	for _i: int in range(4):
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		_sfx_players.append(p)


func _play_sfx(key: String, pitch: float = 1.0) -> void:
	if not _sfx_streams.has(key) or _sfx_players.is_empty():
		return
	var p: AudioStreamPlayer = _sfx_players[_sfx_idx % _sfx_players.size()]
	_sfx_idx += 1
	p.stream = _sfx_streams[key] as AudioStream
	p.pitch_scale = pitch
	p.play()


func _build_layout() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vbox.add_theme_constant_override("separation", 0)
	add_child(root_vbox)

	# 1. Top Bar
	_top_bar = TopBar.new()
	_top_bar.set_screen_mode("field")
	_top_bar.map_pressed.connect(func() -> void:
		_play_sfx("tap", 1.05)
		SceneManager.go_to("map")
	)
	_top_bar.journal_pressed.connect(func() -> void:
		_play_sfx("tap", 1.05)
		_set_inspector_visible(false)
		_set_backpack_visible(false)
		_creative_modal.visible = false
		_journal_modal.open_tab("skills")
	)
	_top_bar.creative_pressed.connect(func() -> void:
		_play_sfx("tap", 1.05)
		_set_inspector_visible(false)
		_set_backpack_visible(false)
		_journal_modal.visible = false
		_creative_modal.open_modal()
	)
	root_vbox.add_child(_top_bar)

	# 2. Middle full-width Field area (single-screen, no minimap or vertical scrolling)
	_field_area = Control.new()
	_field_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_field_area.clip_contents = true
	root_vbox.add_child(_field_area)

	_field_container = Control.new()
	_field_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_field_container.clip_contents = true
	_field_container.mouse_filter = Control.MOUSE_FILTER_STOP
	_field_container.gui_input.connect(_on_field_gui_input)
	_field_container.resized.connect(_recompute_field_scale)
	_field_area.add_child(_field_container)

	var sv_container := SubViewportContainer.new()
	sv_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	sv_container.stretch = true
	sv_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_field_container.add_child(sv_container)

	var sv := SubViewport.new()
	sv.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	sv_container.add_child(sv)

	_field_renderer = FieldRenderer.new()
	_field_renderer.simulation = simulation
	_field_renderer.time_weather = time_weather
	_field_renderer.farmer_action_impact.connect(_on_farmer_action_impact)
	_field_renderer.tractor_boarded.connect(_on_tractor_boarded)
	sv.add_child(_field_renderer)

	_field_modulate = CanvasModulate.new()
	sv.add_child(_field_modulate)

	_field_sun_light = DirectionalLight2D.new()
	_field_sun_light.blend_mode = Light2D.BLEND_MODE_ADD
	sv.add_child(_field_sun_light)

	var radial_tex: Texture2D = Lighting25DScript.build_radial_light_texture(128)
	_farmer_lantern_light = PointLight2D.new()
	_farmer_lantern_light.texture = radial_tex
	_farmer_lantern_light.texture_scale = 0.92
	_farmer_lantern_light.color = Color(1.0, 0.80, 0.42, 1.0)
	_farmer_lantern_light.height = 0.30
	_farmer_lantern_light.blend_mode = Light2D.BLEND_MODE_ADD
	_field_renderer.add_child(_farmer_lantern_light)

	_gate_lantern_light = PointLight2D.new()
	_gate_lantern_light.texture = radial_tex
	_gate_lantern_light.texture_scale = 0.85
	_gate_lantern_light.position = Vector2(104.0, -22.0)
	_gate_lantern_light.color = Color(1.0, 0.78, 0.38, 1.0)
	_gate_lantern_light.height = 0.30
	_gate_lantern_light.blend_mode = Light2D.BLEND_MODE_ADD
	_field_renderer.add_child(_gate_lantern_light)

	# Tile Inspector anchored at bottom of field area
	_inspector = TileInspector.new()
	_inspector.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_inspector.closed.connect(func() -> void:
		_set_inspector_visible(false)
		_field_renderer.selected_tile = Vector2i(-1, -1)
		_field_renderer.queue_redraw()
	)
	_field_area.add_child(_inspector)

	# Backpack Modal anchored over field area
	_backpack_panel = BackpackPanelScript.new()
	_backpack_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backpack_panel.offset_left = 8
	_backpack_panel.offset_right = -8
	_backpack_panel.offset_top = 8
	_backpack_panel.offset_bottom = -8
	_backpack_panel.closed.connect(func() -> void:
		_set_backpack_visible(false)
		_play_sfx("tap", 0.95)
	)
	_backpack_panel.inventory_changed.connect(func() -> void:
		_play_sfx("tap", 1.08)
		_tool_dock.refresh_hotbar(GameState.inventory, GameState.selected_hotbar_index)
	)
	_backpack_panel.eat_requested.connect(_on_backpack_eat_requested)
	_backpack_panel.repair_requested.connect(_on_backpack_repair_requested)
	_backpack_panel.save_requested.connect(_on_backpack_save_requested)
	_field_area.add_child(_backpack_panel)

	# Temporary Creative Mode Modal (test catalog + helpers)
	_creative_modal = CreativeModalScript.new()
	_creative_modal.state_updated.connect(func(msg: String) -> void:
		_midnight_notified = false
		_play_sfx("tap", 1.08)
		_sync_all_ui()
		if not msg.is_empty():
			_show_toast(msg)
	)
	_creative_modal.sleep_requested.connect(_on_sleep_pressed)
	_creative_modal.reset_requested.connect(_on_backpack_reset_requested)
	_field_area.add_child(_creative_modal)

	# Journal Modal (Abilita, Ordini, Almanacco, Borgo)
	_journal_modal = JournalModalScript.new()
	_journal_modal.state_updated.connect(func(msg: String) -> void:
		_play_sfx("tap", 1.1)
		_sync_all_ui()
		if not msg.is_empty():
			_show_toast(msg)
	)
	_field_area.add_child(_journal_modal)

	# Toast Banner inside field area (top-centered, above modals so feedback is always visible)
	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast_panel.offset_left = 14
	_toast_panel.offset_right = -14
	_toast_panel.offset_top = 8
	_toast_panel.add_theme_stylebox_override("panel", StardewUI.make_wood_panel(12.0, 12.0, 7.0, 7.0))
	_field_area.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.add_theme_font_size_override("font_size", 12)
	_toast_label.add_theme_color_override("font_color", StardewUI.INK_PRIMARY)
	_toast_panel.add_child(_toast_label)

	# 3. Bottom Thumb Dock
	_tool_dock = ToolDock.new()
	_tool_dock.mode_changed.connect(func(mode: String) -> void:
		_play_sfx("tap")
		_set_backpack_visible(false)
		if mode == "work":
			_set_inspector_visible(false)
			_field_renderer.selected_tile = Vector2i(-1, -1)
			_field_renderer.queue_redraw()
			_tool_dock.refresh_hotbar(GameState.inventory, GameState.selected_hotbar_index)
	)
	_tool_dock.hotbar_slot_selected.connect(func(index: int) -> void:
		GameState.selected_hotbar_index = index
		_set_backpack_visible(false)
		_set_inspector_visible(false)
		_field_renderer.selected_tile = Vector2i(-1, -1)
		_field_renderer.queue_redraw()
		_play_sfx("tap", 1.1)
		_tool_dock.refresh_hotbar(GameState.inventory, GameState.selected_hotbar_index)
	)
	_tool_dock.backpack_pressed.connect(func() -> void:
		_play_sfx("tap", 1.05)
		_set_backpack_visible(not _backpack_panel.visible)
	)
	_tool_dock.harvest_all_pressed.connect(_on_harvest_all_pressed)
	_tool_dock.npk_overlay_toggled.connect(func(enabled: bool) -> void:
		_play_sfx("tap", 1.05 if enabled else 0.95)
		_field_renderer.show_npk_overlay = enabled
		_field_renderer.queue_redraw()
		if enabled:
			_show_toast("Vista N-P-K attiva (usa la Sonda sulle zolle '?')")
	)
	root_vbox.add_child(_tool_dock)

	# Fullscreen Evening Summary overlay
	_summary_panel = EveningSummaryPanelScript.new()
	_summary_panel.confirmed.connect(func() -> void:
		if _summary_paused:
			SceneManager.pop_modal_pause()
			_summary_paused = false
		_play_sfx("tap", 1.05)
		_sync_all_ui()
	)
	add_child(_summary_panel)

	# Fullscreen Tractor Travel Destination Modal
	_tractor_modal = _build_tractor_modal()
	add_child(_tractor_modal)

	call_deferred("_recompute_field_scale")


func _set_inspector_visible(show_panel: bool) -> void:
	if show_panel:
		if not _inspector_paused:
			SceneManager.push_modal_pause()
			_inspector_paused = true
	else:
		_inspector.visible = false
		if _inspector_paused:
			SceneManager.pop_modal_pause()
			_inspector_paused = false


func _set_backpack_visible(show_panel: bool) -> void:
	if show_panel:
		_set_inspector_visible(false)
		_field_renderer.selected_tile = Vector2i(-1, -1)
		_field_renderer.queue_redraw()
		_backpack_panel.open_panel(GameState.inventory, GameState.crops_db)
		if not _backpack_paused:
			SceneManager.push_modal_pause()
			_backpack_paused = true
	else:
		_backpack_panel.visible = false
		if _backpack_paused:
			SceneManager.pop_modal_pause()
			_backpack_paused = false


func _recompute_field_scale() -> void:
	if _field_container == null or simulation == null:
		return
	var avail_w: float = maxf(64.0, _field_container.size.x)
	var side_margin_tiles: float = 0.65
	var world_w: float = (float(simulation.width) + side_margin_tiles * 2.0) * TILE_SIZE
	# Frame the 10x14 plot with lush scenic Eastward meadow, flowerbeds & trees on both sides
	_field_scale = avail_w / world_w
	_field_renderer.scale = Vector2(_field_scale, _field_scale)
	_scroll_y = 0.0
	_field_renderer.position = Vector2(side_margin_tiles * TILE_SIZE * _field_scale, FieldRenderer.ROAD_HEIGHT * _field_scale)


func _apply_scroll(_new_y: float) -> void:
	_scroll_y = 0.0


func _process(delta: float) -> void:
	var is_active: bool = SceneManager.is_clock_running() and not _midnight_notified
	var hit_midnight: bool = time_weather.tick(delta, is_active)
	if hit_midnight and not _midnight_notified:
		_midnight_notified = true
		_show_toast("Mezzanotte! Sali sul trattore per tornare a Casa e dormire.")
	_top_bar.update_state(time_weather, simulation, GameState.coins, GameState.energy, GameState.max_energy)
	_field_renderer.modulate = Color.WHITE
	_light_time += delta
	if _field_modulate != null and _field_sun_light != null and time_weather != null:
		var out_l: Dictionary = Lighting25DScript.compute_outdoor_lighting(time_weather.minutes_of_day / 60.0)
		_field_modulate.color = out_l["ambient"] as Color
		_field_sun_light.color = out_l["sun_color"] as Color
		_field_sun_light.energy = float(out_l["sun_energy"])
		_field_sun_light.height = float(out_l["sun_height"])
		_field_sun_light.rotation = deg_to_rad(float(out_l["sun_rot_deg"]))
		if _farmer_lantern_light != null:
			_farmer_lantern_light.position = _field_renderer.farmer_pos + Vector2(0.0, -10.0)
			var base_e: float = float(out_l["lamp_energy"])
			_farmer_lantern_light.energy = maxf(0.0, (base_e - 0.15) * 0.95 + sin(_light_time * 5.0) * 0.04)
		if _gate_lantern_light != null:
			var g_base: float = float(out_l["lamp_energy"])
			_gate_lantern_light.energy = maxf(0.10, g_base * 0.95 + cos(_light_time * 4.3) * 0.05)

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false


func _screen_to_world(local_pos: Vector2) -> Vector2:
	return (local_pos - _field_renderer.position) / maxf(0.1, _field_scale)


func _screen_to_tile(local_pos: Vector2) -> Vector2i:
	var world_pos: Vector2 = _screen_to_world(local_pos)
	var gx: int = int(floor(world_pos.x / TILE_SIZE))
	var gy: int = int(floor(world_pos.y / TILE_SIZE))
	return Vector2i(gx, gy)


func _on_field_gui_input(event: InputEvent) -> void:
	if _backpack_panel.visible:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_handle_pointer_down(mb.position)
			else:
				_handle_pointer_up(mb.position)
	elif event is InputEventMouseMotion and _pointer_down:
		var mm := event as InputEventMouseMotion
		_handle_pointer_move(mm.position)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_handle_pointer_down(st.position)
		else:
			_handle_pointer_up(st.position)
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_handle_pointer_move(sd.position)


func _handle_pointer_down(pos: Vector2) -> void:
	if _backpack_panel.visible or _tractor_modal.visible:
		return
	if _field_renderer.is_boarding_or_in_tractor():
		return
	var world_pos: Vector2 = _screen_to_world(pos)
	if _field_renderer.is_point_on_tractor(world_pos):
		_pointer_down = false
		_start_tractor_boarding()
		return
	_pointer_down = true
	_pointer_start = pos
	_pointer_last = pos
	_pointer_drag_dist = 0.0
	_last_worked_tile = Vector2i(-1, -1)
	if _tool_dock.current_mode == "work":
		var tile: Vector2i = _screen_to_tile(pos)
		_apply_active_tool(tile, true)
		_last_worked_tile = tile


func _handle_pointer_move(pos: Vector2) -> void:
	var delta: Vector2 = pos - _pointer_last
	_pointer_last = pos
	_pointer_drag_dist += delta.length()

	if _tool_dock.current_mode == "work":
		var tile: Vector2i = _screen_to_tile(pos)
		if tile != _last_worked_tile:
			_apply_active_tool(tile, false)
			_last_worked_tile = tile


func _handle_pointer_up(pos: Vector2) -> void:
	if not _pointer_down:
		return
	_pointer_down = false
	if _tool_dock.current_mode == "explore" and _pointer_drag_dist < TAP_THRESHOLD_PX:
		var tile: Vector2i = _screen_to_tile(pos)
		var world_pos: Vector2 = _screen_to_world(pos)
		_handle_explore_tap(tile, world_pos)


func _stand_pos_beside_tile(tile: Vector2i) -> Vector2:
	var tile_center := Vector2((float(tile.x) + 0.5) * TILE_SIZE, (float(tile.y) + 0.5) * TILE_SIZE)
	var field_w: float = float(simulation.width) * TILE_SIZE
	var field_h: float = float(simulation.height) * TILE_SIZE
	var left_x: float = clampf(tile_center.x - 9.0, 9.0, field_w - 9.0)
	var right_x: float = clampf(tile_center.x + 9.0, 9.0, field_w - 9.0)
	var stand_x: float = left_x if absf(_field_renderer.farmer_pos.x - left_x) <= absf(_field_renderer.farmer_pos.x - right_x) else right_x
	var stand_y: float = clampf(tile_center.y + 3.0, 14.0, field_h - 4.0)
	return Vector2(stand_x, stand_y)


func _handle_explore_tap(tile: Vector2i, world_pos: Vector2) -> void:
	if _field_renderer.is_point_on_tractor(world_pos):
		_start_tractor_boarding()
		return
	if not simulation.is_valid(tile.x, tile.y):
		return
	var cell: Dictionary = simulation.get_cell(tile.x, tile.y)
	var crop: Dictionary = cell["crop"]
	var s_state: int = int(cell["soil_state"])

	if not crop.is_empty() and (bool(crop.get("harvest_ready", false)) or bool(crop.get("withered", false))):
		var crop_id: String = str(crop.get("crop_id", ""))
		var crop_def: Dictionary = crops_db.get(crop_id, {})
		var is_gm: bool = bool(crop_def.get("is_green_manure", false))
		if bool(crop.get("harvest_ready", false)) and not bool(crop.get("withered", false)) and is_gm:
			_field_renderer.command_farmer_walk_to(_stand_pos_beside_tile(tile))
			_field_renderer.selected_tile = tile
			_field_renderer.queue_redraw()
			_inspector.inspect_cell(cell, simulation, time_weather)
			_set_inspector_visible(true)
			_play_sfx("tap")
			_show_toast("Trifoglio maturo! Passa a Lavora -> Vanga per interrarlo (+N/P/K).")
			return
		var act_name: String = "harvest" if bool(crop.get("harvest_ready", false)) else "rake"
		_field_renderer.enqueue_farmer_action({
			"gx": tile.x,
			"gy": tile.y,
			"action": act_name,
			"tool_id": "harvest_or_clear",
			"crop_id": crop_id,
		})
		_set_inspector_visible(false)
		_field_renderer.selected_tile = Vector2i(-1, -1)
		_field_renderer.queue_redraw()
		return

	if s_state == GridSimulation.SoilState.INCOLTO:
		_set_inspector_visible(false)
		_field_renderer.selected_tile = Vector2i(-1, -1)
		_field_renderer.command_farmer_walk_to(world_pos)
		return

	_field_renderer.command_farmer_walk_to(_stand_pos_beside_tile(tile))
	_field_renderer.selected_tile = tile
	_field_renderer.queue_redraw()
	_inspector.inspect_cell(cell, simulation, time_weather)
	_set_inspector_visible(true)
	_play_sfx("tap")


func _resolve_active_hotbar_action(show_feedback: bool) -> Dictionary:
	var slot_idx: int = clampi(GameState.selected_hotbar_index, 0, InventoryManager.HOTBAR_SIZE - 1)
	var slot: Dictionary = GameState.inventory.get_slot("hotbar", slot_idx)
	if slot.is_empty():
		if show_feedback:
			_show_toast("Slot vuoto! Apri lo Zaino per equipaggiare un oggetto.")
		return {}
	if GameState.inventory.is_tool_broken(slot):
		if show_feedback:
			_show_toast("Attrezzo rotto! Riparalo nello Zaino.")
		return {}

	var item_id: String = str(slot.get("item_id", ""))
	var item_def: Dictionary = GameState.items_db.get(item_id, {})
	var category: String = str(item_def.get("category", ""))
	var tid: String = ""
	if category == "tool":
		tid = str(item_def.get("tool_action", ""))
	elif category == "amendment":
		tid = str(item_def.get("tool_action", "compost"))
	elif category == "structure":
		var sid: String = str(item_def.get("structure_id", item_id))
		if not sid.is_empty():
			tid = "build:" + sid
	elif category == "seed":
		var crop_id: String = str(item_def.get("crop_id", ""))
		if not crop_id.is_empty():
			tid = "seed:" + crop_id
	else:
		if show_feedback:
			_show_toast("Questo e un raccolto, non uno strumento.")
		return {}

	if tid.is_empty():
		return {}

	return {
		"slot_index": slot_idx,
		"item_id": item_id,
		"tool_id": tid,
	}


func _apply_active_tool(tile: Vector2i, is_initial_tap: bool = true) -> void:
	if not simulation.is_valid(tile.x, tile.y):
		return
	var resolved: Dictionary = _resolve_active_hotbar_action(is_initial_tap)
	if resolved.is_empty():
		return

	var tid: String = str(resolved["tool_id"])
	var slot_idx: int = int(resolved["slot_index"])
	var item_id: String = str(resolved["item_id"])

	var cell: Dictionary = simulation.get_cell(tile.x, tile.y)
	var s_state: int = int(cell["soil_state"])
	var crop_dict: Dictionary = cell["crop"]
	var has_crop: bool = not crop_dict.is_empty()
	var existing_struct: String = str(cell.get("structure", ""))

	# Pre-validate so farmer only walks to valid tiles and gives immediate feedback otherwise
	if tid == "spade":
		var can_remove_struct: bool = not existing_struct.is_empty()
		var can_till_incolto: bool = (not has_crop and s_state == GridSimulation.SoilState.INCOLTO)
		var gm_cid: String = str(crop_dict.get("crop_id", ""))
		var gm_def: Dictionary = crops_db.get(gm_cid, {})
		var can_till_gm: bool = (
			has_crop
			and not bool(crop_dict.get("withered", false))
			and bool(crop_dict.get("harvest_ready", false))
			and bool(gm_def.get("is_green_manure", false))
		)
		if not can_remove_struct and not can_till_incolto and not can_till_gm:
			return
	elif tid == "rake":
		if has_crop or GridSimulation.is_sprinkler(existing_struct) or s_state != GridSimulation.SoilState.VANGATO:
			if s_state == GridSimulation.SoilState.INCOLTO:
				_show_toast("Prima dissoda la terra con la Vanga.")
			return
	elif tid == "water" or tid == "compost" or tid == "probe":
		if s_state == GridSimulation.SoilState.INCOLTO:
			_show_toast("Incolto: lavora prima la zolla con la Vanga.")
			return
	elif tid.begins_with("build:"):
		var b_sid: String = tid.substr(6)
		if not existing_struct.is_empty():
			if is_initial_tap:
				_show_toast("C'e gia una struttura qui! Usa la Vanga per rimuoverla.")
			return
		if GridSimulation.is_sprinkler(b_sid):
			if has_crop:
				if is_initial_tap:
					_show_toast("L'Irrigatore va posizionato su una zolla libera (senza coltura).")
				return
		else:
			if s_state == GridSimulation.SoilState.INCOLTO:
				if is_initial_tap:
					_show_toast("Lavora prima la zolla con la Vanga per posare la protezione.")
				return
	elif tid.begins_with("seed:"):
		if has_crop:
			return
		if GridSimulation.is_sprinkler(existing_struct):
			if is_initial_tap:
				_show_toast("Qui c'e un Irrigatore! Semina sulle zolle attorno.")
			return
		if s_state != GridSimulation.SoilState.RASTRELLATO:
			_show_toast("Prepara il letto di semina col Rastrello.")
			return

	var act_type: String = "seed" if (tid.begins_with("seed:") or tid.begins_with("build:")) else tid
	var cid: String = tid.substr(5) if tid.begins_with("seed:") else ""
	_field_renderer.enqueue_farmer_action({
		"gx": tile.x,
		"gy": tile.y,
		"action": act_type,
		"tool_id": tid,
		"crop_id": cid,
		"hotbar_index": slot_idx,
		"item_id": item_id,
	})


func _on_farmer_action_impact(req: Dictionary) -> void:
	## Executes the actual simulation change right when the farmer arrives and strikes the tile.
	var gx: int = int(req["gx"])
	var gy: int = int(req["gy"])
	var tid: String = str(req.get("tool_id", ""))
	if not simulation.is_valid(gx, gy):
		return

	if tid == "harvest_or_clear":
		GameState.sync_state_to_field(simulation)
		var h_res: Dictionary = simulation.clear_withered_or_harvest(gx, gy)
		if bool(h_res.get("ok", false)):
			if str(h_res.get("action", "")) == "harvested":
				var earned: int = int(h_res.get("earned", 0))
				simulation.coins -= earned
				var crop_id: String = str(h_res.get("crop_id", ""))
				var cname: String = str(h_res.get("crop_name", crop_id))
				var qty: int = int(h_res.get("yield", 1))
				if GameState.progression != null and randf() < GameState.progression.get_bonus_harvest_chance():
					qty += 1
				var added: int = GameState.inventory.add_item(crop_id, qty)
				if added > 0:
					GameState.record_harvest(crop_id, added)
				GameState.sync_field_resources_to_state(simulation)
				_field_renderer.spawn_harvest_pop(gx, gy, crop_id)
				_field_renderer.spawn_action_particles(gx, gy, Color(0.98, 0.85, 0.30), 8)
				_field_renderer.spawn_floating_text(gx, gy, "+%d %s" % [qty, cname], Color(1.0, 0.90, 0.32))
				_play_sfx("harvest")
				if added < qty:
					_show_toast("Zaino pieno! Raccolti %d/%dx %s." % [added, qty, cname])
				else:
					_show_toast("Raccolti %dx %s nello Zaino!" % [qty, cname])
			else:
				GameState.sync_field_resources_to_state(simulation)
				_field_renderer.spawn_action_particles(gx, gy, Color(0.60, 0.45, 0.30), 6)
				_play_sfx("rake")
				_show_toast("Pianta secca rimossa.")
			_sync_all_ui()
		elif str(h_res.get("reason", "")) == "use_spade_green_manure":
			_show_toast("Trifoglio maturo! Passa a Lavora -> Vanga per interrarlo (+N/P/K).")
		return

	var slot_idx: int = int(req.get("hotbar_index", GameState.selected_hotbar_index))
	var expected_item_id: String = str(req.get("item_id", ""))
	var slot: Dictionary = GameState.inventory.get_slot("hotbar", slot_idx)
	if slot.is_empty() or (not expected_item_id.is_empty() and str(slot.get("item_id", "")) != expected_item_id):
		_field_renderer.clear_action_queue()
		_sync_all_ui()
		return
	if GameState.inventory.is_tool_broken(slot):
		_field_renderer.clear_action_queue()
		_show_toast("Attrezzo rotto! Riparalo nello Zaino.")
		_sync_all_ui()
		return

	GameState.sync_state_to_field(simulation)
	var res: Dictionary = {}
	var is_tool_action: bool = false
	var is_consumable_action: bool = false

	if tid == "spade":
		var cell_now: Dictionary = simulation.get_cell(gx, gy)
		if not str(cell_now.get("structure", "")).is_empty():
			var rm: Dictionary = simulation.remove_structure(gx, gy)
			if bool(rm.get("ok", false)):
				var sid_rm: String = str(rm.get("structure_id", ""))
				if GameState.inventory.add_item(sid_rm, 1) > 0:
					res = {"ok": true}
					_field_renderer.spawn_action_particles(gx, gy, Color(0.88, 0.82, 0.64), 5)
					_play_sfx("tap", 1.1)
					var sname: String = str(GameState.items_db.get(sid_rm, {}).get("name", sid_rm))
					_field_renderer.spawn_floating_text(gx, gy, "+1 %s" % sname, Color(0.98, 0.90, 0.56))
					_show_toast("%s recuperato nello Zaino!" % sname)
				else:
					simulation.place_structure(gx, gy, sid_rm)
					_show_toast("Zaino pieno! Libera uno slot per raccogliere la struttura.")
		else:
			is_tool_action = true
			res = simulation.apply_spade(gx, gy)
			if bool(res.get("ok", false)):
				if str(res.get("action", "")) == "green_manure_tilled":
					_field_renderer.spawn_action_particles(gx, gy, Color(0.38, 0.84, 0.36), 6)
					_field_renderer.spawn_action_particles(gx, gy, Color(0.56, 0.38, 0.22), 5)
					_field_renderer.spawn_floating_text(gx, gy, "+N/P/K!", Color(0.45, 0.96, 0.45))
					_play_sfx("spade", randf_range(0.94, 1.06))
					_show_toast("Trifoglio interrato! Suolo rigenerato (+N/P/K).")
				else:
					_field_renderer.spawn_action_particles(gx, gy, Color(0.62, 0.44, 0.28), 6)
					_play_sfx("spade", randf_range(0.94, 1.06))
	elif tid == "rake":
		is_tool_action = true
		res = simulation.apply_rake(gx, gy)
		if bool(res.get("ok", false)):
			_field_renderer.spawn_action_particles(gx, gy, Color(0.52, 0.34, 0.22), 5)
			_play_sfx("rake", randf_range(0.94, 1.08))
	elif tid == "water":
		is_tool_action = true
		res = simulation.apply_water(gx, gy, time_weather.weather_type)
		if bool(res.get("ok", false)):
			_field_renderer.spawn_action_particles(gx, gy, Color(0.35, 0.70, 0.95), 6)
			_play_sfx("water", randf_range(0.95, 1.05))
	elif tid == "compost":
		is_consumable_action = true
		var amend_def: Dictionary = GameState.items_db.get(expected_item_id, {})
		var custom_delta: Dictionary = amend_def.get("npk_delta", {})
		res = simulation.apply_compost(gx, gy, custom_delta)
		if bool(res.get("ok", false)):
			var p_col := Color(0.42, 0.80, 0.36)
			var f_txt := "+Compost"
			if expected_item_id == "concime_n":
				p_col = Color(0.34, 0.86, 0.36)
				f_txt = "+40 N"
			elif expected_item_id == "concime_p":
				p_col = Color(0.94, 0.68, 0.22)
				f_txt = "+40 P"
			elif expected_item_id == "concime_k":
				p_col = Color(0.90, 0.38, 0.56)
				f_txt = "+40 K"
			_field_renderer.spawn_action_particles(gx, gy, Color(0.38, 0.25, 0.16), 4)
			_field_renderer.spawn_action_particles(gx, gy, p_col, 6)
			_field_renderer.spawn_floating_text(gx, gy, f_txt, p_col)
			_play_sfx("rake", randf_range(0.94, 1.06))
	elif tid.begins_with("build:"):
		is_consumable_action = true
		var b_sid: String = tid.substr(6)
		res = simulation.place_structure(gx, gy, b_sid)
		if bool(res.get("ok", false)):
			var sname_b: String = str(GameState.items_db.get(b_sid, {}).get("name", b_sid))
			_field_renderer.spawn_action_particles(gx, gy, Color(0.74, 0.88, 0.98), 6)
			_field_renderer.spawn_floating_text(gx, gy, sname_b, Color(0.98, 0.92, 0.62))
			_play_sfx("tap", 1.15)
			_show_toast("%s posizionato!" % sname_b)
	elif tid == "probe":
		is_tool_action = true
		res = simulation.apply_probe(gx, gy)
		if bool(res.get("ok", false)):
			var n_val: int = int(round(float(res["n"])))
			var p_val: int = int(round(float(res["p"])))
			var k_val: int = int(round(float(res["k"])))
			_field_renderer.spawn_action_particles(gx, gy, Color(0.32, 0.88, 0.94), 5)
			_field_renderer.spawn_action_particles(gx, gy, Color(0.42, 0.86, 0.48), 4)
			_field_renderer.spawn_floating_text(gx, gy, "N%d P%d K%d" % [n_val, p_val, k_val], Color(0.55, 0.96, 0.98))
			_play_sfx("tap", 1.25)
			_show_toast("Analisi zolla: N %d · P %d · K %d" % [n_val, p_val, k_val])
	elif tid.begins_with("seed:"):
		is_consumable_action = true
		var crop_id: String = tid.substr(5)
		res = simulation.plant_seed(gx, gy, crop_id)
		if bool(res.get("ok", false)):
			_field_renderer.spawn_action_particles(gx, gy, Color(0.82, 0.78, 0.45), 4)
			_play_sfx("seed", randf_range(0.95, 1.12))

	GameState.sync_field_resources_to_state(simulation)

	if bool(res.get("ok", false)):
		var xp_res: Dictionary = GameState.add_xp(2)
		if bool(xp_res.get("leveled_up", false)):
			_show_toast("Livello %d raggiunto! Apri il Diario per spendere il Punto Abilita!" % int(xp_res["level"]))
		if is_tool_action:
			var skip_wear: float = GameState.progression.get_tool_wear_skip_chance() if GameState.progression != null else 0.0
			if randf() >= skip_wear:
				var dmg: Dictionary = GameState.inventory.damage_tool_in_slot("hotbar", slot_idx, 1)
				if bool(dmg.get("broken", false)):
					_field_renderer.clear_action_queue()
					_show_toast("Attrezzo rotto! Riparalo nello Zaino.")
		elif is_consumable_action:
			GameState.inventory.consume_from_slot("hotbar", slot_idx, 1)
			if GameState.inventory.get_slot("hotbar", slot_idx).is_empty():
				_field_renderer.clear_action_queue()
	elif str(res.get("reason", "")) == "no_energy":
		_field_renderer.clear_action_queue()
		_show_toast("Energia esaurita! Mangia un ortaggio o torna a Casa per dormire.")

	_sync_all_ui()


func _on_backpack_eat_requested(container: String, index: int) -> void:
	var res: Dictionary = GameState.eat_item_from_slot(container, index)
	if bool(res.get("ok", false)):
		_play_sfx("harvest", 1.15)
		_backpack_panel.refresh(GameState.inventory, GameState.crops_db)
		_sync_all_ui()
		_show_toast("Mangiato %s (+%d Energia)!" % [str(res.get("name", "cibo")), int(res.get("energy_gained", 0))])
	elif str(res.get("reason", "")) == "energy_full":
		_play_sfx("tap", 0.85)
		_show_toast("Energia gia al massimo!")


func _on_backpack_repair_requested(container: String, index: int) -> void:
	var slot: Dictionary = GameState.inventory.get_slot(container, index)
	if slot.is_empty() or not slot.has("durability"):
		return
	var item_id: String = str(slot.get("item_id", ""))
	var item_def: Dictionary = GameState.items_db.get(item_id, {})
	var cost: int = int(item_def.get("repair_cost", 15))
	if GameState.coins < cost:
		_play_sfx("tap", 0.8)
		_show_toast("Monete insufficienti! Servono %d €." % cost)
		return
	var rep: Dictionary = GameState.inventory.repair_tool_in_slot(container, index)
	if bool(rep.get("ok", false)):
		var actual_cost: int = int(rep.get("cost", cost))
		GameState.coins -= actual_cost
		GameState.record_coins_delta(-actual_cost)
		GameState.sync_state_to_field(simulation)
		SaveManager.save_game(GameState)
		_play_sfx("rake", 1.15)
		_backpack_panel.refresh(GameState.inventory, GameState.crops_db)
		_sync_all_ui()
		_show_toast("%s riparato (-%d €)!" % [str(item_def.get("name", item_id)), actual_cost])


func _on_backpack_save_requested() -> void:
	var ok: bool = SaveManager.save_game(GameState)
	_play_sfx("tap", 1.1)
	_show_toast("Partita salvata!" if ok else "Errore durante il salvataggio.")


func _on_backpack_reset_requested() -> void:
	_field_renderer.clear_action_queue()
	SaveManager.delete_save()
	GameState.new_game()
	_bind_from_game_state()
	_field_renderer.simulation = simulation
	_field_renderer.time_weather = time_weather
	_field_renderer.selected_tile = Vector2i(-1, -1)
	_field_renderer.farmer_pos = Vector2(4.5 * TILE_SIZE, 2.5 * TILE_SIZE)
	_field_renderer.farmer_target = _field_renderer.farmer_pos
	_recompute_field_scale()
	_apply_scroll(0.0)
	_set_backpack_visible(false)
	_set_inspector_visible(false)
	_play_sfx("tap", 0.9)
	_sync_all_ui()
	_show_toast("Nuova partita avviata!")


func _on_sleep_pressed() -> void:
	_midnight_notified = false
	_field_renderer.clear_action_queue()
	_set_inspector_visible(false)
	_set_backpack_visible(false)
	var summary: Dictionary = GameState.advance_day(true)
	simulation = GameState.get_active_field()
	_field_renderer.selected_tile = Vector2i(-1, -1)
	_play_sfx("tap", 0.9)
	_sync_all_ui()
	if not _summary_paused:
		SceneManager.push_modal_pause()
		_summary_paused = true
	_summary_panel.show_summary(summary, GameState.items_db)


func _is_edible_harvest_ready(crop: Dictionary) -> bool:
	if crop.is_empty() or bool(crop.get("withered", false)) or not bool(crop.get("harvest_ready", false)):
		return false
	var def: Dictionary = crops_db.get(str(crop.get("crop_id", "")), {})
	return not bool(def.get("is_green_manure", false))


func _on_harvest_all_pressed() -> void:
	var queued: int = 0
	for y: int in range(simulation.height):
		for x: int in range(simulation.width):
			var cell: Dictionary = simulation.get_cell(x, y)
			var crop: Dictionary = cell["crop"]
			if _is_edible_harvest_ready(crop):
				_field_renderer.enqueue_farmer_action({
					"gx": x,
					"gy": y,
					"action": "harvest",
					"tool_id": "harvest_or_clear",
					"crop_id": str(crop.get("crop_id", "")),
				})
				queued += 1
	if queued > 0:
		_set_inspector_visible(false)
		_show_toast("Il contadino sta raccogliendo %d piante..." % queued)


func _sync_all_ui() -> void:
	_top_bar.update_state(time_weather, simulation, GameState.coins, GameState.energy, GameState.max_energy)
	var ready_count: int = 0
	for cell: Dictionary in simulation.cells:
		var crop: Dictionary = cell["crop"]
		if _is_edible_harvest_ready(crop):
			ready_count += 1
	_tool_dock.update_ready_count(ready_count)
	_tool_dock.refresh_hotbar(GameState.inventory, GameState.selected_hotbar_index)
	if GameState.progression != null:
		_field_renderer.farmer_speed_mult = GameState.progression.get_walk_speed_multiplier()
	_field_renderer.weather_type = time_weather.weather_type
	_field_renderer.modulate = time_weather.get_daylight_modulate()
	_field_renderer.queue_redraw()


func _show_toast(msg: String) -> void:
	_toast_label.text = msg
	_toast_panel.visible = true
	_toast_timer = 3.2


func _start_tractor_boarding() -> void:
	_set_inspector_visible(false)
	_set_backpack_visible(false)
	_field_renderer.selected_tile = Vector2i(-1, -1)
	_play_sfx("tap", 0.92)
	_field_renderer.command_board_tractor()
	_show_toast("Salgo sul trattore...")


func _on_tractor_boarded() -> void:
	_play_sfx("spade", 0.72)
	if not _tractor_paused:
		SceneManager.push_modal_pause()
		_tractor_paused = true
	_tractor_modal.visible = true


func _close_tractor_modal_and_dismount() -> void:
	_tractor_modal.visible = false
	if _tractor_paused:
		SceneManager.pop_modal_pause()
		_tractor_paused = false
	_field_renderer.dismount_tractor()
	_play_sfx("tap", 0.95)


func _build_tractor_modal() -> ColorRect:
	var overlay := ColorRect.new()
	overlay.visible = false
	overlay.color = Color(0.05, 0.04, 0.03, 0.72)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_left = 18
	center.offset_right = -18
	overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(310, 0)
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override("panel", StardewUI.make_wood_panel(14.0, 14.0, 12.0, 14.0))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "Trattorino · Dove vuoi andare?"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", StardewUI.INK_HEADER)
	vbox.add_child(title)

	vbox.add_child(StardewUI.make_divider())

	var zone_lbl := Label.new()
	zone_lbl.text = "Zona Attuale: Tenuta di Casa (1/3 orti)"
	zone_lbl.add_theme_font_size_override("font_size", 11)
	zone_lbl.add_theme_color_override("font_color", StardewUI.INK_SECONDARY)
	vbox.add_child(zone_lbl)

	var plots_row := HBoxContainer.new()
	plots_row.add_theme_constant_override("separation", 6)
	vbox.add_child(plots_row)

	var p1 := _make_tractor_btn("Orto #1\n(Attuale)", Color(0.28, 0.54, 0.30))
	p1.pressed.connect(_close_tractor_modal_and_dismount)
	plots_row.add_child(p1)

	var p2 := _make_tractor_btn("Orto #2\n(Bloccato)", Color(0.30, 0.26, 0.22))
	p2.pressed.connect(func() -> void:
		_show_toast("Orto #2: prima da sbloccare e poi acquistare!")
	)
	plots_row.add_child(p2)

	var p3 := _make_tractor_btn("Orto #3\n(Bloccato)", Color(0.30, 0.26, 0.22))
	p3.pressed.connect(func() -> void:
		_show_toast("Orto #3: prima da sbloccare e poi acquistare!")
	)
	plots_row.add_child(p3)

	var travel_lbl := Label.new()
	travel_lbl.text = "Viaggia nella Valle"
	travel_lbl.add_theme_font_size_override("font_size", 11)
	travel_lbl.add_theme_color_override("font_color", StardewUI.INK_SECONDARY)
	vbox.add_child(travel_lbl)

	var map_btn := _make_tractor_btn("Apri Mappa Generale", Color(0.26, 0.52, 0.34))
	map_btn.custom_minimum_size = Vector2(0, 40)
	map_btn.pressed.connect(func() -> void:
		_tractor_modal.visible = false
		SceneManager.go_to("map")
	)
	vbox.add_child(map_btn)

	var village_btn := _make_tractor_btn("Vai al Villaggio & Mercato", Color(0.72, 0.48, 0.18))
	village_btn.custom_minimum_size = Vector2(0, 38)
	village_btn.pressed.connect(func() -> void:
		_tractor_modal.visible = false
		SceneManager.go_to("village")
	)
	vbox.add_child(village_btn)

	var house_btn := _make_tractor_btn("Torna a Casa (Letto & Barometro)", Color(0.56, 0.34, 0.22))
	house_btn.custom_minimum_size = Vector2(0, 38)
	house_btn.pressed.connect(func() -> void:
		_tractor_modal.visible = false
		SceneManager.go_to("house")
	)
	vbox.add_child(house_btn)

	var exit_btn := _make_tractor_btn("Scendi dal Trattore", Color(0.34, 0.30, 0.26))
	exit_btn.custom_minimum_size = Vector2(0, 34)
	exit_btn.pressed.connect(_close_tractor_modal_and_dismount)
	vbox.add_child(exit_btn)

	return overlay


func _make_tractor_btn(txt: String, bg: Color) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 42)
	var variant: String = "parchment"
	if bg.g > bg.r + 0.12:
		variant = "green"
	elif bg.r > 0.60 and bg.g > 0.40:
		variant = "gold"
	elif bg.r < 0.36 and bg.g < 0.32:
		variant = "muted"
	StardewUI.style_button(btn, variant, 11, 8.0, 4.0)
	return btn
