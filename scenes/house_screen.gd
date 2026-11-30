class_name HouseScreen
extends Control
## True 16x16 pixel-art House interior matching FieldRenderer's exact pixel grid & palette.
## Features Y-sorted furniture, 2-layer bed (base under farmer + patchwork quilt over farmer),
## animated 3-frame fireplace, chair sitting, Wall Barometer, Evening Summary, and Backpack.

const BackpackPanelScript := preload("res://ui/backpack_panel.gd")
const EveningSummaryPanelScript := preload("res://ui/evening_summary_panel.gd")
const Lighting25DScript := preload("res://core/lighting_25d.gd")
const HOUSE_ATLAS_PATH := "res://assets/tiles/house_atlas.png"


class HouseRoom extends Control:
	signal bed_tapped
	signal barometer_tapped
	signal door_tapped

	const TILE := 16.0
	const ROOM_W := 10
	const ROOM_H := 11
	const FRAME_PAD := 8.0 # thick cutaway wooden wall border in native pixels
	const FARMER_W := 24.0
	const FARMER_H := 28.0
	const FARMER_SPEED := 72.0 # native px/sec

	enum Pose {
		STANDING,
		WALKING,
		HOPPING_TO_CHAIR,
		SITTING,
		HOPPING_TO_BED,
		IN_BED,
	}

	var daylight_tint: Color = Color.WHITE
	var night_intensity: float = 0.0
	var weather_type: String = "sole"
	var house_atlas: Texture2D = null
	var farmer_sheet: Texture2D = null

	# Native 16x16 pixel coordinates inside the 160x176 room
	var farmer_pos: Vector2 = Vector2(80.0, 124.0)
	var farmer_target: Vector2 = Vector2(80.0, 124.0)
	var _path_waypoints: Array[Vector2] = []
	var farmer_facing_left: bool = false
	var _pose: Pose = Pose.STANDING
	var _hop_start: Vector2 = Vector2.ZERO
	var _hop_end: Vector2 = Vector2.ZERO
	var _hop_elapsed: float = 0.0
	var _hop_duration: float = 0.34
	var _hop_arc_px: float = 9.0
	var _bed_tuck_elapsed: float = 0.0
	var _bed_signal_sent: bool = false
	var _seat_facing_left: bool = false
	var _walk_phase: float = 0.0
	var _anim_time: float = 0.0
	var _pending_action: String = ""

	# Interactive hitboxes in native room pixels
	const BAROMETER_RECT := Rect2(7.0 * TILE, 0.0, TILE, 2.0 * TILE)
	const BED_RECT := Rect2(7.0 * TILE, 2.0 * TILE, 2.0 * TILE, 3.0 * TILE)
	const CHAIR_L_RECT := Rect2(1.0 * TILE, 5.2 * TILE, TILE, 1.5 * TILE)
	const CHAIR_R_RECT := Rect2(4.0 * TILE, 5.2 * TILE, TILE, 1.5 * TILE)
	const DOOR_RECT := Rect2(4.0 * TILE, 9.6 * TILE, 2.0 * TILE, 1.8 * TILE)

	# Solid furniture collision footprints in native room pixels
	const SOLID_RECTS: Array[Rect2] = [
		Rect2(0.95 * TILE, 2.00 * TILE, 2.1 * TILE, 1.10 * TILE), # Fireplace & brick hearth
		Rect2(2.05 * TILE, 5.55 * TILE, 1.9 * TILE, 1.25 * TILE), # Dining table
		Rect2(6.05 * TILE, 2.05 * TILE, 0.9 * TILE, 1.05 * TILE), # Nightstand
		Rect2(7.05 * TILE, 2.05 * TILE, 1.9 * TILE, 2.85 * TILE), # Bed
		Rect2(0.05 * TILE, 7.20 * TILE, 0.9 * TILE, 1.75 * TILE), # Sideboard
		Rect2(0.05 * TILE, 9.05 * TILE, 0.9 * TILE, 0.85 * TILE), # Barrel
		Rect2(9.05 * TILE, 8.95 * TILE, 0.9 * TILE, 0.95 * TILE), # Tall houseplant
	]

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		house_atlas = Lighting25DScript.build_auto_lit_texture(_load_tex(HOUSE_ATLAS_PATH), 0.90, "bevel", 0, 16)
		farmer_sheet = Lighting25DScript.build_auto_lit_texture(_load_tex("res://assets/tiles/farmer_sheet.png"), 1.4, "cylindrical", int(FARMER_W), 0)

	func _load_tex(path: String) -> Texture2D:
		if ResourceLoader.exists(path):
			var loaded: Resource = load(path)
			if loaded is Texture2D:
				return loaded as Texture2D
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
		return null

	func _get_room_transform() -> Dictionary:
		var total_w: float = float(ROOM_W) * TILE + FRAME_PAD * 2.0
		var total_h: float = float(ROOM_H) * TILE + FRAME_PAD * 2.0 + 10.0
		var sc: float = minf(size.x / total_w, size.y / total_h)
		sc = maxf(1.0, floor(sc * 4.0) / 4.0)
		var origin: Vector2 = (size - Vector2(total_w, total_h) * sc) * 0.5 + Vector2(FRAME_PAD, FRAME_PAD) * sc
		return {"scale": sc, "origin": origin}

	func _screen_to_room(pos: Vector2) -> Vector2:
		var tf: Dictionary = _get_room_transform()
		var sc: float = float(tf["scale"])
		var origin: Vector2 = tf["origin"] as Vector2
		return (pos - origin) / maxf(0.1, sc)

	func walk_to_and_trigger(action_name: String) -> void:
		if _pose == Pose.HOPPING_TO_BED or _pose == Pose.IN_BED:
			return
		_pending_action = action_name
		var dest: Vector2 = farmer_pos
		match action_name:
			"bed":
				dest = Vector2(6.55 * TILE, 4.15 * TILE)
			"barometer":
				dest = Vector2(6.4 * TILE, 3.45 * TILE)
			"door":
				dest = Vector2(5.0 * TILE, 10.35 * TILE)
			"chair_left":
				dest = Vector2(1.45 * TILE, 7.15 * TILE)
			"chair_right":
				dest = Vector2(4.55 * TILE, 7.15 * TILE)
			_:
				_pending_action = ""
				return
		_start_walk_to(dest)

	func wake_up_from_bed() -> void:
		_pose = Pose.STANDING
		_path_waypoints.clear()
		_bed_tuck_elapsed = 0.0
		_bed_signal_sent = false
		farmer_pos = Vector2(6.45 * TILE, 4.25 * TILE)
		farmer_target = farmer_pos
		farmer_facing_left = false
		queue_redraw()

	func _is_blocked(p: Vector2) -> bool:
		if p.x < 6.0 or p.x > float(ROOM_W) * TILE - 6.0 or p.y < 2.25 * TILE or p.y > float(ROOM_H) * TILE - 4.0:
			return true
		for r: Rect2 in SOLID_RECTS:
			if r.grow(2.0).has_point(p):
				return true
		return false

	func _start_walk_to(dest: Vector2) -> void:
		var clamped := Vector2(
			clampf(dest.x, 8.0, float(ROOM_W) * TILE - 8.0),
			clampf(dest.y, 2.35 * TILE, float(ROOM_H) * TILE - 6.0)
		)
		_path_waypoints = _compute_bfs_path(farmer_pos, clamped)
		if _path_waypoints.is_empty():
			farmer_target = farmer_pos
			_pose = Pose.STANDING
			if not _pending_action.is_empty():
				_finish_pending_action()
			return
		farmer_target = _path_waypoints[0]
		if absf(farmer_target.x - farmer_pos.x) > 0.5:
			farmer_facing_left = (farmer_target.x < farmer_pos.x)
		_pose = Pose.WALKING
		queue_redraw()

	func _compute_bfs_path(start_pos: Vector2, goal_pos: Vector2) -> Array[Vector2]:
		## Fast half-tile (8px) BFS pathfinder around furniture obstacles.
		const CELL := 8.0
		var cols: int = ROOM_W * 2
		var rows: int = ROOM_H * 2
		var cell_center := func(cx: int, cy: int) -> Vector2:
			return Vector2((float(cx) + 0.5) * CELL, (float(cy) + 0.5) * CELL)

		var scx: int = clampi(int(floor(start_pos.x / CELL)), 0, cols - 1)
		var scy: int = clampi(int(floor(start_pos.y / CELL)), 4, rows - 1)
		var gcx: int = clampi(int(floor(goal_pos.x / CELL)), 0, cols - 1)
		var gcy: int = clampi(int(floor(goal_pos.y / CELL)), 4, rows - 1)

		var start_cell := Vector2i(scx, scy)
		var goal_cell := Vector2i(gcx, gcy)

		# If goal cell is inside a solid obstacle, snap to nearest walkable cell
		if _is_blocked(cell_center.call(goal_cell.x, goal_cell.y)):
			var best_cell: Vector2i = start_cell
			var best_d: float = 1e9
			for cy: int in range(4, rows):
				for cx: int in range(cols):
					var cp: Vector2 = cell_center.call(cx, cy)
					if _is_blocked(cp):
						continue
					var d: float = cp.distance_squared_to(goal_pos)
					if d < best_d:
						best_d = d
						best_cell = Vector2i(cx, cy)
			goal_cell = best_cell
			goal_pos = cell_center.call(goal_cell.x, goal_cell.y)

		if start_cell == goal_cell:
			if start_pos.distance_to(goal_pos) <= 1.5 or _is_blocked(goal_pos):
				return []
			return [goal_pos]

		var queue: Array[Vector2i] = [start_cell]
		var came_from: Dictionary = {start_cell: start_cell}
		var dirs: Array[Vector2i] = [
			Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
			Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
		]
		var found: bool = false
		var head: int = 0
		while head < queue.size():
			var cur: Vector2i = queue[head]
			head += 1
			if cur == goal_cell:
				found = true
				break
			for d: Vector2i in dirs:
				var nxt := cur + d
				if nxt.x < 0 or nxt.x >= cols or nxt.y < 4 or nxt.y >= rows:
					continue
				if came_from.has(nxt):
					continue
				if _is_blocked(cell_center.call(nxt.x, nxt.y)):
					continue
				# Prevent diagonal corner-cutting through solid furniture
				if d.x != 0 and d.y != 0:
					if _is_blocked(cell_center.call(cur.x + d.x, cur.y)) or _is_blocked(cell_center.call(cur.x, cur.y + d.y)):
						continue
				came_from[nxt] = cur
				queue.append(nxt)

		if not found:
			return []

		var rev_cells: Array[Vector2i] = []
		var c: Vector2i = goal_cell
		while c != start_cell:
			rev_cells.append(c)
			c = came_from[c] as Vector2i
		rev_cells.reverse()

		var waypoints: Array[Vector2] = []
		for i: int in range(rev_cells.size()):
			if i == rev_cells.size() - 1 and not _is_blocked(goal_pos):
				waypoints.append(goal_pos)
			else:
				waypoints.append(cell_center.call(rev_cells[i].x, rev_cells[i].y))
		return waypoints

	func _finish_pending_action() -> void:
		var act: String = _pending_action
		_pending_action = ""
		if act == "bed":
			_pose = Pose.HOPPING_TO_BED
			_hop_start = farmer_pos
			_hop_end = Vector2(8.0 * TILE, 3.65 * TILE)
			_hop_elapsed = 0.0
			_hop_duration = 0.42
			_hop_arc_px = 10.0
			farmer_facing_left = false
		elif act == "chair_left":
			_pose = Pose.HOPPING_TO_CHAIR
			_hop_start = farmer_pos
			_hop_end = Vector2(1.55 * TILE, 6.20 * TILE)
			_hop_elapsed = 0.0
			_hop_duration = 0.28
			_hop_arc_px = 7.0
			_seat_facing_left = false
			farmer_facing_left = false
		elif act == "chair_right":
			_pose = Pose.HOPPING_TO_CHAIR
			_hop_start = farmer_pos
			_hop_end = Vector2(4.45 * TILE, 6.20 * TILE)
			_hop_elapsed = 0.0
			_hop_duration = 0.28
			_hop_arc_px = 7.0
			_seat_facing_left = true
			farmer_facing_left = true
		elif act == "barometer":
			_pose = Pose.STANDING
			barometer_tapped.emit()
		elif act == "door":
			_pose = Pose.STANDING
			door_tapped.emit()
		else:
			_pose = Pose.STANDING

	func _gui_input(event: InputEvent) -> void:
		if _pose == Pose.HOPPING_TO_BED or _pose == Pose.IN_BED:
			return
		var tap_pos: Vector2 = Vector2(-1, -1)
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				tap_pos = mb.position
		elif event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			if st.pressed:
				tap_pos = st.position
		if tap_pos.x < 0.0:
			return

		var rp: Vector2 = _screen_to_room(tap_pos)
		if BED_RECT.has_point(rp):
			walk_to_and_trigger("bed")
		elif BAROMETER_RECT.has_point(rp):
			walk_to_and_trigger("barometer")
		elif DOOR_RECT.has_point(rp):
			walk_to_and_trigger("door")
		elif CHAIR_L_RECT.has_point(rp):
			walk_to_and_trigger("chair_left")
		elif CHAIR_R_RECT.has_point(rp):
			walk_to_and_trigger("chair_right")
		else:
			_pending_action = ""
			_start_walk_to(rp)

	func _process(delta: float) -> void:
		_anim_time += delta
		match _pose:
			Pose.WALKING:
				if _path_waypoints.is_empty():
					_finish_pending_action()
				else:
					farmer_target = _path_waypoints[0]
					var diff: Vector2 = farmer_target - farmer_pos
					if diff.length() > 1.2:
						if absf(diff.x) > 0.5:
							farmer_facing_left = diff.x < 0.0
						var step_vec: Vector2 = diff.normalized() * minf(diff.length(), FARMER_SPEED * delta)
						farmer_pos += step_vec
						_walk_phase += delta * 11.0
					else:
						farmer_pos = farmer_target
						_path_waypoints.remove_at(0)
						if _path_waypoints.is_empty():
							_finish_pending_action()
						else:
							var next_diff: Vector2 = _path_waypoints[0] - farmer_pos
							if absf(next_diff.x) > 0.5:
								farmer_facing_left = next_diff.x < 0.0
			Pose.HOPPING_TO_CHAIR:
				_hop_elapsed += delta
				var t: float = clampf(_hop_elapsed / _hop_duration, 0.0, 1.0)
				farmer_pos = _hop_start.lerp(_hop_end, t)
				if t >= 1.0:
					farmer_pos = _hop_end
					farmer_facing_left = _seat_facing_left
					_pose = Pose.SITTING
			Pose.HOPPING_TO_BED:
				_hop_elapsed += delta
				var t: float = clampf(_hop_elapsed / _hop_duration, 0.0, 1.0)
				farmer_pos = _hop_start.lerp(_hop_end, t)
				if t >= 1.0:
					farmer_pos = _hop_end
					_pose = Pose.IN_BED
					_bed_tuck_elapsed = 0.0
					_bed_signal_sent = false
			Pose.IN_BED:
				_bed_tuck_elapsed += delta
				if not _bed_signal_sent and _bed_tuck_elapsed >= 0.90:
					_bed_signal_sent = true
					bed_tapped.emit()
			_:
				pass
		queue_redraw()

	func _src(col: int, row: int, w_tiles: int = 1, h_tiles: int = 1) -> Rect2:
		return Rect2(float(col) * TILE, float(row) * TILE, float(w_tiles) * TILE, float(h_tiles) * TILE)

	func _draw() -> void:
		# Cozy dark charcoal void outside the cutaway wooden cottage walls
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.075, 0.055, 0.045))
		if house_atlas == null:
			return

		var tf: Dictionary = _get_room_transform()
		var sc: float = float(tf["scale"])
		var origin: Vector2 = tf["origin"] as Vector2
		var room_tint: Color = Color.WHITE.lerp(daylight_tint, 0.24)

		draw_set_transform(origin, 0.0, Vector2(sc, sc))

		# === PASS 1: Cutaway outer wall frame + Back Wall + Honey-wood Floor + Rug + Hearth ===
		var rw: float = float(ROOM_W) * TILE
		var rh: float = float(ROOM_H) * TILE

		# Outer cutaway dark outline + warm wood wall cap
		draw_rect(Rect2(-6.0, -6.0, rw + 12.0, rh + 12.0), Color(0.18, 0.11, 0.08))
		draw_rect(Rect2(-5.0, -5.0, rw + 10.0, rh + 10.0), Color(0.56, 0.34, 0.18) * room_tint)
		draw_rect(Rect2(-4.0, -4.0, rw + 8.0, rh + 8.0), Color(0.72, 0.46, 0.24) * room_tint)
		draw_rect(Rect2(-1.0, -1.0, rw + 2.0, rh + 2.0), Color(0.18, 0.11, 0.08))

		# Bottom recessed doorway hallway extension
		draw_rect(Rect2(4.0 * TILE - 5.0, rh, 2.0 * TILE + 10.0, 12.0), Color(0.18, 0.11, 0.08))
		draw_rect(Rect2(4.0 * TILE - 4.0, rh, 2.0 * TILE + 8.0, 11.0), Color(0.72, 0.46, 0.24) * room_tint)
		draw_rect(Rect2(4.0 * TILE, rh - 1.0, 2.0 * TILE, 9.0), Color(0.78, 0.54, 0.27) * room_tint)

		# Back wall rows (y=0 wallpaper, y=1 oak wainscoting)
		for gx: int in range(ROOM_W):
			draw_texture_rect_region(house_atlas, Rect2(float(gx) * TILE, 0.0, TILE, TILE), _src(0, 1), room_tint)
			draw_texture_rect_region(house_atlas, Rect2(float(gx) * TILE, TILE, TILE, TILE), _src(1, 1), room_tint)

		# Floorboards (y=2..10)
		for gy: int in range(2, ROOM_H):
			for gx: int in range(ROOM_W):
				var v: int = (gx * 5 + gy * 3) % 4
				draw_texture_rect_region(house_atlas, Rect2(float(gx) * TILE, float(gy) * TILE, TILE, TILE), _src(v, 0), room_tint)

		# 3/4 Top-Down Interior Wall Ambient Occlusion (grounds walls cleanly onto floorboards!)
		draw_rect(Rect2(0.0, 2.0 * TILE, rw, 3.5), Color(0.08, 0.04, 0.02, 0.30))
		draw_rect(Rect2(0.0, 2.0 * TILE, 2.5, rh - 2.0 * TILE), Color(0.08, 0.04, 0.02, 0.22))
		draw_rect(Rect2(rw - 2.5, 2.0 * TILE, 2.5, rh - 2.0 * TILE), Color(0.08, 0.04, 0.02, 0.22))

		# Continuous brick hearth pad in front of fireplace
		draw_texture_rect_region(house_atlas, Rect2(1.0 * TILE, 2.0 * TILE, TILE, TILE), _src(6, 0), room_tint)
		draw_texture_rect_region(house_atlas, Rect2(2.0 * TILE, 2.0 * TILE, TILE, TILE), _src(6, 0), room_tint)
		draw_rect(Rect2(1.0 * TILE, 2.0 * TILE, 2.0 * TILE, TILE), Color(0.16, 0.09, 0.06), false, 1.0)

		# Unified ornate crimson Persian rug under dining table & chairs (x=1..4, y=5..7)
		var rug_r := Rect2(1.0 * TILE, 5.0 * TILE, 4.0 * TILE, 3.0 * TILE)
		for ry: int in range(5, 8):
			for rx: int in range(1, 5):
				var is_center: bool = (rx == 2 or rx == 3) and ry == 6
				draw_texture_rect_region(house_atlas, Rect2(float(rx) * TILE, float(ry) * TILE, TILE, TILE), _src(4 if is_center else 5, 0), room_tint)
		# Single continuous dark-burgundy & gold woven trim around the entire rug
		draw_rect(rug_r, Color(0.32, 0.06, 0.08) * room_tint, false, 2.0)
		draw_rect(rug_r.grow(-2.5), Color(0.84, 0.64, 0.28) * room_tint, false, 1.0)
		draw_rect(rug_r.grow(-5.0), Color(0.68, 0.16, 0.18) * room_tint, false, 1.0)
		# Delicate gold fringe tassels on left & right rug edges
		for fy: int in range(int(rug_r.position.y) + 2, int(rug_r.end.y) - 1, 4):
			draw_rect(Rect2(rug_r.position.x - 2.0, float(fy), 2.0, 2.0), Color(0.88, 0.72, 0.36) * room_tint)
			draw_rect(Rect2(rug_r.end.x, float(fy), 2.0, 2.0), Color(0.88, 0.72, 0.36) * room_tint)

		# Cozy woven sage & cream bedside runner rug right beside the bed!
		var bed_rug := Rect2(5.95 * TILE, 3.25 * TILE, 1.15 * TILE, 1.55 * TILE)
		draw_rect(bed_rug, Color(0.32, 0.48, 0.28) * room_tint)
		draw_rect(bed_rug, Color(0.18, 0.28, 0.16) * room_tint, false, 1.0)
		draw_rect(bed_rug.grow(-2.0), Color(0.88, 0.82, 0.68) * room_tint, false, 1.0)
		for bfy: int in range(int(bed_rug.position.y) + 4, int(bed_rug.end.y) - 3, 4):
			draw_rect(Rect2(bed_rug.position.x + 3.0, float(bfy), bed_rug.size.x - 6.0, 1.0), Color(0.66, 0.44, 0.28, 0.75) * room_tint)

		# Woven doormat at exit doorway
		draw_texture_rect_region(house_atlas, Rect2(4.5 * TILE, 10.0 * TILE, TILE, TILE), _src(7, 0), room_tint)

		# Wall fixtures: Brick Chimney top + Fireplace, Painting, Sunlit Window, Barometer, Ivy Shelf
		draw_texture_rect_region(house_atlas, Rect2(1.5 * TILE, -0.5 * TILE, TILE, TILE), _src(9, 1), room_tint)
		draw_texture_rect_region(house_atlas, Rect2(1.0 * TILE, 0.0, 2.0 * TILE, 2.0 * TILE), _src(3, 2, 2, 2), room_tint)
		var fire_frame: int = int(floor(_anim_time * 7.0)) % 3
		draw_texture_rect_region(house_atlas, Rect2(1.5 * TILE, 1.0 * TILE, TILE, TILE), _src(5 + fire_frame, 2))
		draw_texture_rect_region(house_atlas, Rect2(3.0 * TILE, 0.0, TILE, TILE), _src(8, 1), room_tint)
		draw_texture_rect_region(house_atlas, Rect2(4.0 * TILE, 0.0, 2.0 * TILE, 2.0 * TILE), _src(0, 2, 2, 2), room_tint)
		draw_texture_rect_region(house_atlas, Rect2(7.0 * TILE, 0.0, TILE, 2.0 * TILE), _src(2, 2, 1, 2), room_tint)
		draw_texture_rect_region(house_atlas, Rect2(8.0 * TILE, 0.0, TILE, TILE), _src(8, 2), room_tint)

		# Warm sunlight beams on floorboards below window (fade out at night)
		var sun_alpha: float = clampf(1.0 - night_intensity * 0.9, 0.0, 1.0)
		if sun_alpha > 0.05:
			var beam_col := Color(1.0, 1.0, 1.0, sun_alpha)
			draw_texture_rect_region(house_atlas, Rect2(4.0 * TILE, 2.0 * TILE, TILE, TILE), _src(8, 0), beam_col)
			draw_texture_rect_region(house_atlas, Rect2(5.0 * TILE, 2.0 * TILE, TILE, TILE), _src(8, 0), beam_col)

		# === PASS 2: Bed BASE (always drawn UNDER the farmer when tucked in!) ===
		draw_texture_rect_region(house_atlas, Rect2(7.0 * TILE, 2.0 * TILE, 2.0 * TILE, 3.0 * TILE), _src(0, 4, 2, 3), room_tint)

		# === PASS 3: True Y-Sorted Furniture + Farmer + Bed Quilt Cover ===
		var draw_list: Array[Dictionary] = [
			{"sort_y": 3.0 * TILE, "kind": "tex", "dst": Rect2(6.0 * TILE, 1.15 * TILE, TILE, 2.0 * TILE), "src": _src(8, 4, 1, 2)},
			{"sort_y": 6.05 * TILE, "kind": "tex", "dst": Rect2(1.0 * TILE, 5.0 * TILE, TILE, 1.5 * TILE), "src": Rect2(6.0 * TILE, 4.0 * TILE, TILE, 24.0)},
			{"sort_y": 6.05 * TILE, "kind": "tex", "dst": Rect2(4.0 * TILE, 5.0 * TILE, TILE, 1.5 * TILE), "src": Rect2(7.0 * TILE, 4.0 * TILE, TILE, 24.0)},
			{"sort_y": 6.85 * TILE, "kind": "tex", "dst": Rect2(2.0 * TILE, 5.0 * TILE, 2.0 * TILE, 2.0 * TILE), "src": _src(4, 4, 2, 2)},
			{"sort_y": 8.90 * TILE, "kind": "tex", "dst": Rect2(0.0, 7.0 * TILE, TILE, 2.0 * TILE), "src": _src(10, 4, 1, 2)},
			{"sort_y": 9.85 * TILE, "kind": "tex", "dst": Rect2(0.0, 8.9 * TILE, TILE, TILE), "src": _src(11, 4, 1, 1)},
			{"sort_y": 9.85 * TILE, "kind": "tex", "dst": Rect2(9.0 * TILE, 8.0 * TILE, TILE, 2.0 * TILE), "src": _src(9, 4, 1, 2)},
			# Bed Quilt Cover sorts right IN FRONT of the farmer when tucked in bed!
			{"sort_y": 4.90 * TILE if _pose == Pose.IN_BED else 3.80 * TILE, "kind": "tex", "dst": Rect2(7.0 * TILE, 2.0 * TILE, 2.0 * TILE, 3.0 * TILE), "src": _src(2, 4, 2, 3)},
			{"sort_y": 4.20 * TILE if _pose == Pose.IN_BED else farmer_pos.y, "kind": "farmer"},
		]
		draw_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["sort_y"]) < float(b["sort_y"])
		)

		for item: Dictionary in draw_list:
			if str(item["kind"]) == "farmer":
				_draw_farmer(room_tint)
			else:
				draw_texture_rect_region(house_atlas, item["dst"] as Rect2, item["src"] as Rect2, room_tint)

		# === PASS 4: Warm flickering fireplace & lamp glow + Zzz when sleeping ===
		var flicker: float = 0.86 + 0.14 * sin(_anim_time * 10.0) * cos(_anim_time * 5.3)
		draw_circle(Vector2(2.0 * TILE, 1.8 * TILE), 20.0 * flicker, Color(1.0, 0.56, 0.16, 0.12 + night_intensity * 0.14))
		draw_circle(Vector2(6.5 * TILE, 1.7 * TILE), 14.0, Color(1.0, 0.84, 0.44, 0.10 + night_intensity * 0.14))

		if _pose == Pose.IN_BED:
			var font: Font = ThemeDB.fallback_font
			if font != null:
				for zi: int in range(3):
					var zt: float = fmod(_bed_tuck_elapsed * 1.05 + float(zi) * 0.33, 1.0)
					var zp := Vector2(8.3 * TILE + zt * 8.0 + sin(zt * 5.0) * 1.8, 2.7 * TILE - zt * 15.0)
					var za: float = sin(zt * PI)
					draw_string(font, zp, "z" if zi == 0 else "Z", HORIZONTAL_ALIGNMENT_CENTER, -1, 7 + zi, Color(0.94, 0.97, 1.0, za))

		draw_set_transform_matrix(Transform2D.IDENTITY)

	func _draw_farmer(room_tint: Color) -> void:
		if farmer_sheet == null:
			return
		var tf: Dictionary = _get_room_transform()
		var sc: float = float(tf["scale"])
		var origin: Vector2 = tf["origin"] as Vector2
		var screen_feet: Vector2 = origin + farmer_pos * sc

		var hop_lift: float = 0.0
		if _pose == Pose.HOPPING_TO_CHAIR or _pose == Pose.HOPPING_TO_BED:
			var ht: float = clampf(_hop_elapsed / maxf(0.01, _hop_duration), 0.0, 1.0)
			hop_lift = sin(ht * PI) * _hop_arc_px

		# Grounded elliptical shadow anchored at exact feet in room-scaled space (never detaches!)
		if _pose != Pose.IN_BED and _pose != Pose.SITTING:
			var sh_s: float = clampf(1.0 - hop_lift / 26.0, 0.65, 1.0)
			draw_set_transform(screen_feet, 0.0, Vector2(sc * sh_s, sc * 0.38 * sh_s))
			draw_circle(Vector2.ZERO, 5.8, Color(0.0, 0.0, 0.0, 0.30))

		var frame_col: int = 0
		if _pose == Pose.WALKING:
			frame_col = int(floor(_walk_phase)) % 4

		var sx: float = -1.0 if farmer_facing_left else 1.0
		if _pose == Pose.IN_BED:
			# Resting head & shoulders on the pillow, body tucked behind the quilt sprite!
			draw_set_transform(screen_feet, 0.0, Vector2(sc, sc))
			var src_bed := Rect2(0.0, 0.0, FARMER_W, 18.0)
			var dst_bed := Rect2(-FARMER_W * 0.5, -16.0, FARMER_W, 18.0)
			draw_texture_rect_region(farmer_sheet, dst_bed, src_bed, room_tint)
		elif _pose == Pose.SITTING:
			# Seated snugly on chair with subtle idle breathing bob (flip cleanly around center)
			var bob: float = sin(_anim_time * 2.6) * 0.45
			draw_set_transform(screen_feet, 0.0, Vector2(sc * sx, sc))
			var src_sit := Rect2(0.0, 0.0, FARMER_W, 23.0)
			var dst_sit := Rect2(-FARMER_W * 0.5, -22.0 + bob, FARMER_W, 23.0)
			draw_texture_rect_region(farmer_sheet, dst_sit, src_sit, room_tint)
		else:
			# Flip cleanly around farmer_pos.x using transform scale (zero horizontal jump!)
			draw_set_transform(screen_feet, 0.0, Vector2(sc * sx, sc))
			var src := Rect2(float(frame_col) * FARMER_W, 0.0, FARMER_W, FARMER_H)
			var dst := Rect2(-FARMER_W * 0.5, -FARMER_H + 2.0 - hop_lift, FARMER_W, FARMER_H)
			draw_texture_rect_region(farmer_sheet, dst, src, room_tint)

		# Restore room transform for remaining Y-sorted furniture
		draw_set_transform(origin, 0.0, Vector2(sc, sc))


var _top_bar: TopBar
var _room: HouseRoom
var _canvas_modulate: CanvasModulate
var _window_dir_light: DirectionalLight2D
var _lights_root: Node2D
var _fireplace_light: PointLight2D
var _lamp_light: PointLight2D
var _light_time: float = 0.0
var _barometer_card: PanelContainer
var _barometer_today_lbl: Label
var _barometer_tomorrow_lbl: Label
var _barometer_tip_lbl: Label
var _summary_panel: EveningSummaryPanelScript
var _backpack_panel: BackpackPanelScript
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: float = 0.0


func _ready() -> void:
	SceneManager.current_screen = "house"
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
	_top_bar.set_screen_mode("house")
	_top_bar.map_pressed.connect(func() -> void: SceneManager.go_to("map"))
	_top_bar.field_pressed.connect(func() -> void: SceneManager.go_to("field", true))
	_top_bar.time_cycle_pressed.connect(func() -> void:
		if GameState.time_weather != null:
			var lbl: String = GameState.time_weather.cycle_time_of_day_for_test()
			_refresh_state()
			_show_toast("Luce Casa 2.5D: %s" % lbl)
	)
	root_vbox.add_child(_top_bar)

	var room_area := Control.new()
	room_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	room_area.clip_contents = true
	root_vbox.add_child(room_area)

	var sv_container := SubViewportContainer.new()
	sv_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	sv_container.stretch = true
	sv_container.mouse_filter = Control.MOUSE_FILTER_PASS
	room_area.add_child(sv_container)

	var sv := SubViewport.new()
	sv.handle_input_locally = true
	sv.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	sv_container.add_child(sv)

	_room = HouseRoom.new()
	_room.set_anchors_preset(Control.PRESET_FULL_RECT)
	_room.bed_tapped.connect(_on_sleep_in_bed)
	_room.barometer_tapped.connect(_on_open_barometer)
	_room.door_tapped.connect(func() -> void: SceneManager.go_to("map"))
	sv.add_child(_room)

	_setup_house_25d_lighting(sv)

	# Barometer popup card
	_barometer_card = PanelContainer.new()
	_barometer_card.visible = false
	_barometer_card.set_anchors_preset(Control.PRESET_CENTER)
	_barometer_card.offset_left = -152
	_barometer_card.offset_right = 152
	_barometer_card.offset_top = -125
	_barometer_card.offset_bottom = 125
	var b_sb := StyleBoxFlat.new()
	b_sb.bg_color = Color(0.16, 0.12, 0.09, 0.97)
	b_sb.border_width_top = 2
	b_sb.border_width_bottom = 2
	b_sb.border_width_left = 2
	b_sb.border_width_right = 2
	b_sb.border_color = Color(0.78, 0.62, 0.32)
	b_sb.corner_radius_top_left = 8
	b_sb.corner_radius_top_right = 8
	b_sb.corner_radius_bottom_left = 8
	b_sb.corner_radius_bottom_right = 8
	b_sb.content_margin_left = 12
	b_sb.content_margin_right = 12
	b_sb.content_margin_top = 10
	b_sb.content_margin_bottom = 10
	_barometer_card.add_theme_stylebox_override("panel", b_sb)
	room_area.add_child(_barometer_card)

	var b_vbox := VBoxContainer.new()
	b_vbox.add_theme_constant_override("separation", 8)
	_barometer_card.add_child(b_vbox)

	var b_head := HBoxContainer.new()
	b_vbox.add_child(b_head)
	var b_title := Label.new()
	b_title.text = "Barometro di Casa"
	b_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_title.add_theme_font_size_override("font_size", 14)
	b_title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.58))
	b_head.add_child(b_title)

	var b_close := Button.new()
	b_close.text = "X"
	b_close.custom_minimum_size = Vector2(28, 26)
	b_close.focus_mode = Control.FOCUS_NONE
	b_close.pressed.connect(func() -> void: _barometer_card.visible = false)
	b_head.add_child(b_close)

	_barometer_today_lbl = Label.new()
	_barometer_today_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_barometer_today_lbl.add_theme_font_size_override("font_size", 12)
	_barometer_today_lbl.add_theme_color_override("font_color", Color(0.90, 0.88, 0.82))
	b_vbox.add_child(_barometer_today_lbl)

	_barometer_tomorrow_lbl = Label.new()
	_barometer_tomorrow_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_barometer_tomorrow_lbl.add_theme_font_size_override("font_size", 13)
	_barometer_tomorrow_lbl.add_theme_color_override("font_color", Color(0.62, 0.92, 1.0))
	b_vbox.add_child(_barometer_tomorrow_lbl)

	_barometer_tip_lbl = Label.new()
	_barometer_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_barometer_tip_lbl.add_theme_font_size_override("font_size", 11)
	_barometer_tip_lbl.add_theme_color_override("font_color", Color(0.74, 0.94, 0.66))
	b_vbox.add_child(_barometer_tip_lbl)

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
	room_area.add_child(_backpack_panel)

	# Toast banner
	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast_panel.offset_left = 14
	_toast_panel.offset_right = -14
	_toast_panel.offset_top = 8
	var t_sb := StyleBoxFlat.new()
	t_sb.bg_color = Color(0.14, 0.10, 0.08, 0.94)
	t_sb.border_width_bottom = 1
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
	room_area.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.add_theme_font_size_override("font_size", 12)
	_toast_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.82))
	_toast_panel.add_child(_toast_label)

	# Bottom quick action bar (Bed, Barometer, Backpack, Field)
	var bottom_bar := PanelContainer.new()
	var bb_sb := StyleBoxFlat.new()
	bb_sb.bg_color = Color(0.20, 0.14, 0.11, 0.96)
	bb_sb.border_width_top = 2
	bb_sb.border_color = Color(0.45, 0.31, 0.22, 1.0)
	bb_sb.content_margin_left = 8
	bb_sb.content_margin_right = 8
	bb_sb.content_margin_top = 8
	bb_sb.content_margin_bottom = 10
	bottom_bar.add_theme_stylebox_override("panel", bb_sb)
	root_vbox.add_child(bottom_bar)

	var bb_hbox := HBoxContainer.new()
	bb_hbox.add_theme_constant_override("separation", 6)
	bottom_bar.add_child(bb_hbox)

	var sleep_btn := _make_bottom_btn("Dormi", Color(0.24, 0.42, 0.62))
	sleep_btn.pressed.connect(func() -> void: _room.walk_to_and_trigger("bed"))
	bb_hbox.add_child(sleep_btn)

	var baro_btn := _make_bottom_btn("Barometro", Color(0.56, 0.44, 0.22))
	baro_btn.pressed.connect(func() -> void: _room.walk_to_and_trigger("barometer"))
	bb_hbox.add_child(baro_btn)

	var bp_btn := _make_bottom_btn("Zaino", Color(0.48, 0.34, 0.22))
	bp_btn.pressed.connect(func() -> void:
		_barometer_card.visible = false
		if _backpack_panel.visible:
			_backpack_panel.visible = false
		else:
			_backpack_panel.open_panel(GameState.inventory, GameState.crops_db)
	)
	bb_hbox.add_child(bp_btn)

	var field_btn := _make_bottom_btn("Campo", Color(0.26, 0.54, 0.28))
	field_btn.pressed.connect(func() -> void: SceneManager.go_to("field", true))
	bb_hbox.add_child(field_btn)

	# Fullscreen Evening Summary overlay
	_summary_panel = EveningSummaryPanelScript.new()
	_summary_panel.confirmed.connect(func() -> void:
		_room.wake_up_from_bed()
		_refresh_state()
		_show_toast("Buongiorno! Energia al 100%.")
	)
	add_child(_summary_panel)


func _make_bottom_btn(txt: String, bg: Color) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 38)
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
	btn.add_theme_stylebox_override("normal", sb)
	var sb_h: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = bg.lightened(0.14)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)
	return btn


func _setup_house_25d_lighting(vp_root: Node) -> void:
	_canvas_modulate = CanvasModulate.new()
	_canvas_modulate.color = Color(0.68, 0.66, 0.72, 1.0)
	vp_root.add_child(_canvas_modulate)

	_window_dir_light = DirectionalLight2D.new()
	_window_dir_light.blend_mode = Light2D.BLEND_MODE_ADD
	_window_dir_light.color = Color(1.0, 0.94, 0.80, 1.0)
	_window_dir_light.energy = 0.42
	_window_dir_light.height = 0.42
	_window_dir_light.rotation = deg_to_rad(-28.0)
	vp_root.add_child(_window_dir_light)

	_lights_root = Node2D.new()
	vp_root.add_child(_lights_root)

	var radial_tex: Texture2D = Lighting25DScript.build_radial_light_texture(128)
	var t_px: float = HouseRoom.TILE

	_fireplace_light = PointLight2D.new()
	_fireplace_light.texture = radial_tex
	_fireplace_light.texture_scale = 1.25
	_fireplace_light.position = Vector2(2.0 * t_px, 2.1 * t_px)
	_fireplace_light.color = Color(1.0, 0.58, 0.22, 1.0)
	_fireplace_light.energy = 0.95
	_fireplace_light.height = 0.28
	_fireplace_light.blend_mode = Light2D.BLEND_MODE_ADD
	_lights_root.add_child(_fireplace_light)

	_lamp_light = PointLight2D.new()
	_lamp_light.texture = radial_tex
	_lamp_light.texture_scale = 0.72
	_lamp_light.position = Vector2(6.5 * t_px, 2.0 * t_px)
	_lamp_light.color = Color(1.0, 0.82, 0.44, 1.0)
	_lamp_light.energy = 0.60
	_lamp_light.height = 0.30
	_lamp_light.blend_mode = Light2D.BLEND_MODE_ADD
	_lights_root.add_child(_lamp_light)


func _update_house_25d_lighting() -> void:
	if _canvas_modulate == null or _room == null:
		return
	var tf: Dictionary = _room._get_room_transform()
	var sc: float = float(tf["scale"])
	_lights_root.position = tf["origin"] as Vector2
	_lights_root.scale = Vector2(sc, sc)

	var hour: float = 8.0
	if GameState.time_weather != null:
		hour = GameState.time_weather.minutes_of_day / 60.0
	var out_l: Dictionary = Lighting25DScript.compute_outdoor_lighting(hour)
	var amb: Color = (out_l["ambient"] as Color).lerp(Color(0.56, 0.50, 0.54, 1.0), 0.35)
	_canvas_modulate.color = amb
	_window_dir_light.color = out_l["sun_color"] as Color
	_window_dir_light.energy = float(out_l["sun_energy"]) * 0.55
	_window_dir_light.height = float(out_l["sun_height"])
	_window_dir_light.rotation = deg_to_rad(float(out_l["sun_rot_deg"]))

	var flicker: float = sin(_light_time * 9.5) * 0.12 + cos(_light_time * 5.1) * 0.06
	var night_boost: float = float(out_l["lamp_energy"]) * 0.45
	_fireplace_light.energy = 0.82 + night_boost + flicker
	_lamp_light.energy = 0.35 + night_boost * 0.9 + sin(_light_time * 3.8) * 0.03


func _process(delta: float) -> void:
	_light_time += delta
	_update_house_25d_lighting()
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false


func _refresh_state() -> void:
	var tw: TimeWeatherManager = GameState.time_weather
	var sim: GridSimulation = GameState.get_active_field()
	_top_bar.update_state(tw, sim, GameState.coins, GameState.energy, GameState.max_energy, "Casa")
	if tw != null:
		_room.daylight_tint = Color.WHITE
		_room.night_intensity = tw.get_night_intensity()
		_room.weather_type = tw.weather_type
		_room.queue_redraw()
	_update_house_25d_lighting()


func _on_open_barometer() -> void:
	var tw: TimeWeatherManager = GameState.time_weather
	if tw == null:
		return
	var today_lbl: String = tw.get_weather_icon_text()
	_barometer_today_lbl.text = "Oggi (%s G.%d): %s · %d°C / %d°C" % [
		tw.get_season_label(),
		tw.day_in_season,
		today_lbl,
		int(round(tw.temp_min)),
		int(round(tw.temp_max)),
	]
	var tom: Dictionary = tw.get_tomorrow_weather_snapshot()
	var tom_type: String = str(tom.get("weather_type", "sole"))
	_barometer_tomorrow_lbl.text = "Domani (%s G.%d): %s · %d°C / %d°C" % [
		str(tom.get("season_label", tw.get_season_label())),
		int(tom.get("day", tw.day_in_season + 1)),
		_weather_label(tom_type),
		int(round(float(tom.get("temp_min", 10.0)))),
		int(round(float(tom.get("temp_max", 20.0)))),
	]
	_barometer_tip_lbl.text = _weather_tip(tom_type)
	_backpack_panel.visible = false
	_barometer_card.visible = true


func _on_sleep_in_bed() -> void:
	_barometer_card.visible = false
	_backpack_panel.visible = false
	var summary: Dictionary = GameState.advance_day(true)
	_refresh_state()
	_summary_panel.show_summary(summary, GameState.items_db)


func _weather_label(w_type: String) -> String:
	match w_type:
		"pioggia": return "Pioggia"
		"neve": return "Neve"
		"gelata": return "Gelata"
		"ondata_calore": return "Ondata di Calore"
		"nuvoloso": return "Nuvoloso"
		_: return "Soleggiato"


func _weather_tip(w_type: String) -> String:
	match w_type:
		"pioggia":
			return "Consiglio: domani piove! Non servira annaffiare: oggi puoi usare energia per vangare o seminare."
		"gelata":
			return "Consiglio: rischio gelata domani! Le colture estive esposte possono soffrire il freddo."
		"neve":
			return "Consiglio: neve in arrivo! Solo le colture invernali robuste (es. Cavolo Verza) resistono bene."
		"ondata_calore":
			return "Consiglio: giornata molto calda domani. Mantieni le zolle ben irrigate."
		_:
			return "Consiglio: meteo favorevole domani per il lavoro nei campi."


func _show_toast(msg: String) -> void:
	_toast_label.text = msg
	_toast_panel.visible = true
	_toast_timer = 3.0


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
	_barometer_card.visible = false
	_room.wake_up_from_bed()
	_refresh_state()
	_show_toast("Nuova partita avviata!")
