class_name VillageScreen
extends Control
## Walkable 16x16 pixel-art Village (Stardew-style golden cobblestone square, cottages,
## central well, south pond park, 4 market stalls, clickable NPCs with BFS pathfinding,
## smooth camera follow, and parked mini-tractor at the north road).

const BackpackPanelScript := preload("res://ui/backpack_panel.gd")
const CreativeModalScript := preload("res://ui/creative_modal.gd")
const JournalModalScript := preload("res://ui/journal_modal.gd")
const MarketModalsScript := preload("res://ui/market_modals.gd")
const Lighting25DScript := preload("res://core/lighting_25d.gd")
const VILLAGE_ATLAS_PATH := "res://assets/tiles/village_atlas.png"
const VILLAGE_NORMAL_PATH := "res://assets/tiles/village_atlas_n.png"


class VillageWorld extends Control:
	signal npc_interacted(npc_data: Dictionary)
	signal stall_interacted(stall_data: Dictionary)
	signal board_interacted
	signal live_stall_sale(sale_info: Dictionary)
	signal tractor_tapped

	const TILE := 16.0
	const MAP_W := 34
	const MAP_H := 28
	const FARMER_W := 24.0
	const FARMER_H := 28.0
	const FARMER_SPEED := 92.0
	const TRACTOR_POS := Vector2(17.0 * TILE, 1.15 * TILE)
	const TRACTOR_HIT := Rect2(15.5 * TILE, 0.0, 3.0 * TILE, 2.2 * TILE)

	var village_atlas: Texture2D = null
	var farmer_sheet: Texture2D = null
	var cloud_tex: Texture2D = null
	var tractor_tex: Texture2D = null
	var town_hall_tex: Texture2D = null
	var daylight_tint: Color = Color.WHITE
	var night_intensity: float = 0.0
	var sun_shadow_params: Dictionary = {
		"skew_x": 0.45,
		"scale_y": 0.34,
		"alpha": 0.28,
	}

	var farmer_pos: Vector2 = Vector2(17.0 * TILE, 9.2 * TILE)
	var farmer_facing_left: bool = false
	var _path: Array[Vector2] = []
	var _walk_phase: float = 0.0
	var _anim_time: float = 0.0
	var _camera_pos: Vector2 = Vector2(17.0 * TILE, 10.8 * TILE)

	# Hold-and-Drag floating thumb joystick state
	var _drag_active: bool = false
	var _drag_moved: bool = false
	var _drag_origin: Vector2 = Vector2.ZERO
	var _drag_current: Vector2 = Vector2.ZERO
	var _drag_dir: Vector2 = Vector2.ZERO

	var _pending_interaction: Dictionary = {}
	var _blocked: Dictionary = {} # Vector2i -> true

	# Static buildings, stalls, trees, well, bulletin board
	var _props: Array[Dictionary] = []
	var _stalls: Array[Dictionary] = []
	var _npcs: Array[Dictionary] = []
	var _butterflies: Array[Dictionary] = []
	var _chimney_smoke: Array[Dictionary] = []
	var _cloud_shadows: Array[Dictionary] = []
	var _floating_sales: Array[Dictionary] = []
	var _crop_icon_cache: Dictionary = {}
	var _smoke_acc: float = 0.0
	var _live_buyer_timer: float = 4.5

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		village_atlas = _build_lit_texture(VILLAGE_ATLAS_PATH, VILLAGE_NORMAL_PATH)
		farmer_sheet = _build_farmer_lit_texture("res://assets/tiles/farmer_sheet.png")
		cloud_tex = _load_tex("res://assets/tiles/cloud_shadows.png")
		tractor_tex = _load_tex("res://assets/tiles/tractor.png")
		town_hall_tex = _load_tex("res://assets/tiles/town_hall.png")
		_setup_village_layout()
		_init_clouds()

	func _build_lit_texture(diffuse_path: String, normal_path: String) -> Texture2D:
		var diff: Texture2D = _load_tex(diffuse_path)
		var norm: Texture2D = _load_tex(normal_path)
		if diff != null and norm != null:
			var ct := CanvasTexture.new()
			ct.diffuse_texture = diff
			ct.normal_texture = norm
			ct.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			return ct
		return diff

	func _build_farmer_lit_texture(diffuse_path: String) -> Texture2D:
		var diff: Texture2D = _load_tex(diffuse_path)
		if diff == null:
			return null
		var img: Image = diff.get_image()
		if img == null or img.is_empty():
			return diff
		var w: int = img.get_width()
		var h: int = img.get_height()
		var nimg := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var frame_w: int = int(FARMER_W)
		for y: int in range(h):
			var ny: float = clampf((float(y) / maxf(1.0, float(h - 1)) - 0.35) * 0.75, -0.55, 0.55)
			for x: int in range(w):
				var col: Color = img.get_pixel(x, y)
				if col.a <= 0.08:
					nimg.set_pixel(x, y, Color(0.5, 0.5, 1.0, 0.0))
					continue
				var lx: float = float(x % frame_w)
				var nx: float = clampf(((lx - float(frame_w) * 0.5) / (float(frame_w) * 0.38)) * 0.72, -0.75, 0.75)
				var nz: float = sqrt(maxf(0.12, 1.0 - minf(0.88, nx * nx + ny * ny)))
				nimg.set_pixel(x, y, Color(nx * 0.5 + 0.5, ny * 0.5 + 0.5, nz * 0.5 + 0.5, 1.0))
		var ct := CanvasTexture.new()
		ct.diffuse_texture = diff
		ct.normal_texture = ImageTexture.create_from_image(nimg)
		ct.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		return ct

	func get_camera_transform_info() -> Dictionary:
		var sc: float = _get_scale()
		return {
			"scale": sc,
			"offset": _get_camera_offset(sc),
		}

	func _init_clouds() -> void:
		_cloud_shadows.clear()
		var rng := RandomNumberGenerator.new()
		rng.seed = 9091
		for i: int in range(5):
			var sc_c: float = rng.randf_range(1.1, 1.6)
			_cloud_shadows.append({
				"x": float(i) * 85.0 - 40.0,
				"y": rng.randf_range(32.0, float(MAP_H) * TILE - 32.0),
				"variant": i % 3,
				"w": 64.0 * sc_c,
				"h": 32.0 * sc_c,
				"speed": rng.randf_range(5.5, 9.5),
			})

	func _load_tex(path: String) -> Texture2D:
		if ResourceLoader.exists(path):
			var loaded: Resource = load(path)
			if loaded is Texture2D:
				return loaded as Texture2D
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
		return null

	func _mark_blocked_rect(x0: int, y0: int, w: int, h: int) -> void:
		for gy: int in range(y0, y0 + h):
			for gx: int in range(x0, x0 + w):
				_blocked[Vector2i(gx, gy)] = true

	func _setup_village_layout() -> void:
		_blocked.clear()
		_props.clear()
		_stalls.clear()
		_npcs.clear()

		# Perimeter borders (open north entrance at x=15..18)
		for gx: int in range(MAP_W):
			if gx < 15 or gx > 18:
				_blocked[Vector2i(gx, 0)] = true
				_blocked[Vector2i(gx, 1)] = true
				_blocked[Vector2i(gx, 2)] = true
			_blocked[Vector2i(gx, MAP_H - 1)] = true
		for gy: int in range(MAP_H):
			_blocked[Vector2i(0, gy)] = true
			_blocked[Vector2i(MAP_W - 1, gy)] = true

		# === NORTH TERRACE RETAINING WALL (y = 6) with 3 wide stone stairways (x=7..8, x=15..18, x=25..26) ===
		for gx: int in range(1, MAP_W - 1):
			if (gx >= 7 and gx <= 8) or (gx >= 15 and gx <= 18) or (gx >= 25 and gx <= 26):
				continue
			_blocked[Vector2i(gx, 6)] = true

		# === SOUTH TERRACE RETAINING WALL (y = 21) with central stairway (x=15..18) + Lv.2 East stairway (x=25..26) ===
		var v_lv: int = GameState.village_level
		for gx: int in range(1, MAP_W - 1):
			if gx >= 15 and gx <= 18:
				continue
			if v_lv >= 2 and (gx == 25 or gx == 26):
				continue
			_blocked[Vector2i(gx, 21)] = true

		# === UPPER TERRACE: MUNICIPIO (West Civic Hill) & HALF-TIMBERED FARMHOUSE (East Hill) ===
		if town_hall_tex != null:
			_props.append({"gx": 5.5, "gy": 0.375, "w": 5.0, "h": 6.0, "src": Rect2(0, 0, 80, 96), "tex": town_hall_tex, "sort_y": 5.95 * TILE})
		else:
			_props.append({"gx": 5.5, "gy": 0.375, "w": 5.0, "h": 6.0, "src": Rect2(0, 208, 80, 96), "sort_y": 5.95 * TILE})
		_mark_blocked_rect(6, 3, 4, 3)
		_props.append({"gx": 23.5, "gy": 0.375, "w": 5.0, "h": 6.0, "src": Rect2(80, 208, 80, 96), "sort_y": 5.95 * TILE})
		_mark_blocked_rect(24, 3, 4, 3)

		# === CENTRAL MARKET PLAZA LANDMARKS (x=10..23, y=7..20) ===
		# Central Stone Well & Community Bulletin Board
		_props.append({"gx": 16, "gy": 12, "w": 2, "h": 2, "src": Rect2(48, 16, 32, 32), "sort_y": 13.85 * TILE})
		_mark_blocked_rect(16, 13, 2, 1)
		_props.append({"gx": 19, "gy": 8, "w": 2, "h": 2, "src": Rect2(80, 16, 32, 32), "sort_y": 9.85 * TILE})
		_mark_blocked_rect(19, 9, 2, 1)

		# Eastward Street Lanterns (frame the plaza festoon string lights, east avenue & lakeside!)
		for lp: Vector2i in [
			Vector2i(13, 8), Vector2i(20, 8),
			Vector2i(13, 15), Vector2i(20, 15),
			Vector2i(6, 12), Vector2i(27, 12),
			Vector2i(12, 22), Vector2i(21, 22),
		]:
			_props.append({"gx": lp.x, "gy": lp.y - 1, "w": 1, "h": 2, "src": Rect2(32, 16, 16, 32), "sort_y": (float(lp.y) + 0.85) * TILE, "lantern": true})
			_blocked[lp] = true

		# Terracotta potted street bushes framing shop doors & stairways
		for bp: Vector2i in [
			Vector2i(14, 7), Vector2i(19, 7),
			Vector2i(9, 10), Vector2i(24, 10),
			Vector2i(9, 17), Vector2i(24, 17),
		]:
			_props.append({"gx": bp.x, "gy": bp.y, "w": 1, "h": 1, "src": Rect2(16, 16, 16, 16), "sort_y": (float(bp.y) + 0.85) * TILE})
			_blocked[bp] = true

		# Cozy park benches around the central well & lakeside
		_props.append({"gx": 13, "gy": 13, "w": 2, "h": 1, "src": Rect2(192, 16, 32, 16), "sort_y": 13.85 * TILE})
		_mark_blocked_rect(13, 13, 2, 1)
		_props.append({"gx": 19, "gy": 13, "w": 2, "h": 1, "src": Rect2(192, 16, 32, 16), "sort_y": 13.85 * TILE})
		_mark_blocked_rect(19, 13, 2, 1)
		_props.append({"gx": 10, "gy": 23, "w": 2, "h": 1, "src": Rect2(192, 16, 32, 16), "sort_y": 23.85 * TILE})
		_mark_blocked_rect(10, 23, 2, 1)

		# Crates & iron-hooped barrels near stalls/shops
		for cp: Vector2i in [Vector2i(7, 15), Vector2i(25, 9), Vector2i(25, 16)]:
			_props.append({"gx": cp.x, "gy": cp.y, "w": 1, "h": 1, "src": Rect2(112, 16, 16, 16), "sort_y": (float(cp.y) + 0.85) * TILE})
			_blocked[cp] = true

		# Majestic 48x64 Stardew Oak & Pine Trees framing the wide village & lakeside park
		var oak_spots: Array[Vector2i] = [
			Vector2i(11, 2), Vector2i(21, 2),
			Vector2i(1, 7), Vector2i(31, 7),
			Vector2i(1, 18), Vector2i(31, 18),
			Vector2i(6, 22), Vector2i(24, 22),
			Vector2i(8, 25), Vector2i(22, 25),
		]
		for tp: Vector2i in oak_spots:
			_props.append({
				"gx": float(tp.x) - 0.5, "gy": float(tp.y) - 1.9, "w": 3.0, "h": 4.0,
				"src": Rect2(400, 208, 48, 64), "sort_y": (float(tp.y) + 1.85) * TILE
			})
			_blocked[Vector2i(tp.x, tp.y + 1)] = true
			_blocked[Vector2i(tp.x + 1, tp.y + 1)] = true

		var pine_spots: Array[Vector2i] = [
			Vector2i(1, 2), Vector2i(31, 2),
			Vector2i(1, 12), Vector2i(31, 12),
			Vector2i(3, 24), Vector2i(30, 24),
		]
		for pp: Vector2i in pine_spots:
			_props.append({
				"gx": float(pp.x) - 0.5, "gy": float(pp.y) - 1.9, "w": 3.0, "h": 4.0,
				"src": Rect2(448, 208, 48, 64), "sort_y": (float(pp.y) + 1.85) * TILE
			})
			_blocked[Vector2i(pp.x, pp.y + 1)] = true
			_blocked[Vector2i(pp.x + 1, pp.y + 1)] = true

		# Ambient pastel butterflies near flowerbeds & lakeside
		_butterflies = [
			{"pos": Vector2(12.0 * TILE, 22.5 * TILE), "home": Vector2(12.5 * TILE, 22.8 * TILE), "col": Color(1.0, 0.90, 0.42), "phase": 0.4},
			{"pos": Vector2(21.0 * TILE, 22.6 * TILE), "home": Vector2(21.2 * TILE, 23.0 * TILE), "col": Color(0.98, 0.68, 0.82), "phase": 2.1},
			{"pos": Vector2(13.0 * TILE, 5.2 * TILE), "home": Vector2(13.0 * TILE, 5.2 * TILE), "col": Color(0.68, 0.90, 1.0), "phase": 4.0},
		]

		# South Pond blocked water (x=13..20, y=23..25, with wooden pier at x=16..17, y=22..23)
		_mark_blocked_rect(13, 23, 8, 3)
		_blocked.erase(Vector2i(16, 23))
		_blocked.erase(Vector2i(17, 23))

		# === 4 WELL-SPACED VILLAGE SHOPS & PLAYER MARKET STALL (West Artisan -> Center Plaza -> East Market!) ===
		_stalls = [
			{
				"id": "player_stall",
				"name": "La Tua Bancarella",
				"desc": "Esponi i tuoi raccolti freschi nelle cassette per venderli agli abitanti del borgo!",
				"gx": 9, "gy": 8, "w": 4, "h": 3, "src": Rect2(128, 48, 64, 48),
				"stand_tile": Vector2i(11, 11),
			},
			{
				"id": "smith_stall",
				"name": "Fucina di Mastro Bruno",
				"desc": "Ripara subito Vanga, Rastrello e Annaffiatoio usurati. Al Villaggio Lv. 2 ottieni lo sconto del 15%!",
				"gx": 3, "gy": 14, "w": 4, "h": 4,
				"draw_x": 2.5, "draw_y": 12.375, "draw_w": 5.0, "draw_h": 6.0,
				"src": Rect2(240, 208, 80, 96),
				"stand_tile": Vector2i(5, 18),
			},
			{
				"id": "seed_stall",
				"name": "Serra & Semi di Nonno Piero",
				"desc": "Semi di stagione freschi, concimi N-P-K, Teli TNT, Campane e Irrigatori!",
				"gx": 26, "gy": 7, "w": 4, "h": 4,
				"draw_x": 25.5, "draw_y": 5.375, "draw_w": 5.0, "draw_h": 6.0,
				"src": Rect2(160, 208, 80, 96),
				"stand_tile": Vector2i(28, 11),
			},
			{
				"id": "wholesale_stall",
				"name": "Emporio Grossista — Gina",
				"desc": "Ritiro immediato di tutti i raccolti nello Zaino all'ingrosso se ti servono monete al volo.",
				"gx": 26, "gy": 14, "w": 4, "h": 4,
				"draw_x": 25.5, "draw_y": 12.375, "draw_w": 5.0, "draw_h": 6.0,
				"src": Rect2(320, 208, 80, 96),
				"stand_tile": Vector2i(28, 18),
			},
		]
		for st: Dictionary in _stalls:
			var sgx: int = int(st["gx"])
			var sgy: int = int(st["gy"])
			var sw: int = int(st.get("w", 4))
			var sh: int = int(st.get("h", 4))
			_mark_blocked_rect(sgx, sgy + 1, sw, sh - 1)

		# Clickable Village NPCs across all quarters
		_npcs = [
			{
				"id": "npc_piero",
				"name": "Nonno Piero (Mercante Semi)",
				"role": "seeds",
				"sprite_idx": 0,
				"pos": Vector2(28.0 * TILE, 11.2 * TILE),
				"home": Vector2(28.0 * TILE, 11.2 * TILE),
				"roam": false,
				"facing_left": true,
				"dialogue": "Benvenuto nella mia serra nel quartiere est! Semi freschi, concimi mirati e irrigatori ti aspettano qui.",
				"stand_offset": Vector2(0.0, 16.0),
			},
			{
				"id": "npc_bruno",
				"name": "Mastro Bruno (Fabbro)",
				"role": "smith",
				"sprite_idx": 1,
				"pos": Vector2(5.0 * TILE, 18.2 * TILE),
				"home": Vector2(5.0 * TILE, 18.2 * TILE),
				"roam": false,
				"facing_left": false,
				"dialogue": "Il fuoco della fucina è sempre vivo! Portami vanga, rastrello o annaffiatoio e te li rimetto a nuovo.",
				"stand_offset": Vector2(0.0, 16.0),
			},
			{
				"id": "npc_gina",
				"name": "Gina (Emporio all'Ingrosso)",
				"role": "wholesale",
				"sprite_idx": 2,
				"pos": Vector2(28.0 * TILE, 18.2 * TILE),
				"home": Vector2(28.0 * TILE, 18.2 * TILE),
				"roam": false,
				"facing_left": true,
				"dialogue": "Hai lo zaino pieno di raccolti e vuoi vendere subito all'ingrosso? Qui all'Emporio pago in contanti!",
				"stand_offset": Vector2(0.0, 16.0),
			},
			{
				"id": "npc_elena",
				"name": "Elena (Abitante del Borgo)",
				"role": "villager",
				"sprite_idx": 3,
				"pos": Vector2(15.0 * TILE, 15.0 * TILE),
				"home": Vector2(15.0 * TILE, 15.0 * TILE),
				"roam": true,
				"waypoints": [Vector2(15.0 * TILE, 15.0 * TILE), Vector2(11.2 * TILE, 11.5 * TILE), Vector2(22.5 * TILE, 11.5 * TILE)],
				"wp_idx": 0,
				"wait_t": 2.0,
				"facing_left": false,
				"dialogue": "Adoro passeggiare tra la piazza e le botteghe ad est! Passo subito dalla tua bancarella a cercare ortaggi freschi.",
				"stand_offset": Vector2(0.0, 16.0),
			},
			{
				"id": "npc_marco",
				"name": "Marco (Abitante del Borgo)",
				"role": "villager",
				"sprite_idx": 4,
				"pos": Vector2(19.0 * TILE, 16.5 * TILE),
				"home": Vector2(19.0 * TILE, 16.5 * TILE),
				"roam": true,
				"waypoints": [Vector2(19.0 * TILE, 16.5 * TILE), Vector2(23.5 * TILE, 14.0 * TILE), Vector2(16.5 * TILE, 20.0 * TILE)],
				"wp_idx": 0,
				"wait_t": 1.4,
				"facing_left": true,
				"dialogue": "Dalla terrazza del Municipio si vede tutta la piazza fino al laghetto! Bel lavoro con la tua bancarella.",
				"stand_offset": Vector2(0.0, 16.0),
			},
			{
				"id": "npc_mayor",
				"name": "Sindaco Lorenzo (Municipio)",
				"role": "mayor",
				"sprite_idx": 0,
				"pos": Vector2(8.0 * TILE, 7.1 * TILE),
				"home": Vector2(8.0 * TILE, 7.1 * TILE),
				"roam": false,
				"facing_left": false,
				"dialogue": "Benvenuto davanti al Municipio! Parla con me quando vuoi investire per ampliare e far fiorire il nostro Borgo.",
				"stand_offset": Vector2(0.0, 16.0),
			},
		]

		# === VILLAGE LV.2 PHYSICAL EXPANSION (Borgo Fiorito — South-East Lakeside Wing!) ===
		if v_lv >= 2:
			_props.append({"gx": 25.0, "gy": 21.8, "w": 5.0, "h": 5.0, "src": Rect2(0, 208, 80, 96), "sort_y": 26.5 * TILE})
			_mark_blocked_rect(25, 24, 4, 3)
			for bp2: Vector2i in [Vector2i(15, 11), Vector2i(18, 11), Vector2i(24, 22), Vector2i(28, 22)]:
				_props.append({"gx": bp2.x, "gy": bp2.y, "w": 1, "h": 1, "src": Rect2(16, 16, 16, 16), "sort_y": (float(bp2.y) + 0.85) * TILE})
				_blocked[bp2] = true
			_props.append({"gx": 22, "gy": 22, "w": 2, "h": 1, "src": Rect2(192, 16, 32, 16), "sort_y": 22.85 * TILE})
			_mark_blocked_rect(22, 22, 2, 1)
			_npcs.append({
				"id": "npc_rosa",
				"name": "Nonna Rosa (Nuova Abitante)",
				"role": "villager",
				"sprite_idx": 3,
				"pos": Vector2(25.5 * TILE, 22.6 * TILE),
				"home": Vector2(25.5 * TILE, 22.6 * TILE),
				"roam": true,
				"waypoints": [Vector2(25.5 * TILE, 22.6 * TILE), Vector2(23.0 * TILE, 19.5 * TILE), Vector2(17.0 * TILE, 22.5 * TILE)],
				"wp_idx": 0,
				"wait_t": 1.6,
				"facing_left": true,
				"dialogue": "Che meraviglia il Borgo Fiorito! Con la nuova ala sul lago e i festoni vengono clienti da tutta la valle!",
				"stand_offset": Vector2(0.0, 16.0),
			})


	func rebuild_for_village_level() -> void:
		_setup_village_layout()
		queue_redraw()

	func _get_scale() -> float:
		# Slightly wider Eastward-style camera framing (~14.5 tiles wide) for full architectural depth!
		return maxf(1.45, size.x / (14.5 * TILE))

	func _get_camera_offset(sc: float) -> Vector2:
		var world_px := Vector2(float(MAP_W) * TILE * sc, float(MAP_H) * TILE * sc)
		var desired: Vector2 = size * 0.5 - _camera_pos * sc
		if world_px.x <= size.x:
			desired.x = (size.x - world_px.x) * 0.5
		else:
			desired.x = clampf(desired.x, size.x - world_px.x, 0.0)
		if world_px.y <= size.y:
			desired.y = (size.y - world_px.y) * 0.5
		else:
			desired.y = clampf(desired.y, size.y - world_px.y, 0.0)
		return desired

	func _screen_to_world(pos: Vector2) -> Vector2:
		var sc: float = _get_scale()
		var off: Vector2 = _get_camera_offset(sc)
		return (pos - off) / maxf(0.1, sc)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_drag_active = true
					_drag_moved = false
					_drag_origin = mb.position
					_drag_current = mb.position
					_drag_dir = Vector2.ZERO
				else:
					var was_drag: bool = _drag_moved
					var rel_pos: Vector2 = mb.position
					_drag_active = false
					_drag_moved = false
					_drag_dir = Vector2.ZERO
					if not was_drag:
						_handle_tap(rel_pos)
		elif event is InputEventMouseMotion and _drag_active:
			_update_drag(event.position)
		elif event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			if st.pressed:
				_drag_active = true
				_drag_moved = false
				_drag_origin = st.position
				_drag_current = st.position
				_drag_dir = Vector2.ZERO
			else:
				var was_drag_t: bool = _drag_moved
				var rel_pos_t: Vector2 = st.position
				_drag_active = false
				_drag_moved = false
				_drag_dir = Vector2.ZERO
				if not was_drag_t:
					_handle_tap(rel_pos_t)
		elif event is InputEventScreenDrag and _drag_active:
			_update_drag(event.position)

	func _update_drag(pos: Vector2) -> void:
		_drag_current = pos
		var delta_v: Vector2 = pos - _drag_origin
		if delta_v.length() >= 12.0:
			_drag_moved = true
			_drag_dir = delta_v.normalized()
			_path.clear()
			_pending_interaction.clear()
		elif _drag_moved:
			_drag_dir = Vector2.ZERO

	func _is_walkable_world_pos(wp: Vector2) -> bool:
		var tx: int = int(floor(wp.x / TILE))
		var ty: int = int(floor(wp.y / TILE))
		if tx < 1 or tx >= MAP_W - 1 or ty < 1 or ty >= MAP_H - 1:
			return false
		return not _blocked.has(Vector2i(tx, ty))

	func _handle_tap(tap_pos: Vector2) -> void:
		var wp: Vector2 = _screen_to_world(tap_pos)

		# 1. Check Tractor at north entrance
		if TRACTOR_HIT.has_point(wp):
			_pending_interaction = {"kind": "tractor"}
			_walk_to_world(Vector2(17.0 * TILE, 2.5 * TILE))
			return

		# 2. Check Clickable NPCs (generous tap radius = 16 native px)
		for npc: Dictionary in _npcs:
			var np: Vector2 = npc["pos"] as Vector2
			if wp.distance_to(np + Vector2(0.0, -10.0)) <= 16.0:
				_pending_interaction = {"kind": "npc", "data": npc}
				var stand_pos: Vector2 = np + (npc["stand_offset"] as Vector2)
				_walk_to_world(stand_pos)
				return

		# 2.4 Check Municipio (Town Hall, upper-west terrace) -> walks to Sindaco Lorenzo!
		if Rect2(5.5 * TILE, 0.4 * TILE, 5.0 * TILE, 6.0 * TILE).has_point(wp):
			for npc: Dictionary in _npcs:
				if str(npc.get("role", "")) == "mayor":
					_pending_interaction = {"kind": "npc", "data": npc}
					var np_m: Vector2 = npc["pos"] as Vector2
					_walk_to_world(np_m + (npc["stand_offset"] as Vector2))
					return

		# 2.5 Check Community Bulletin Board (x=19..20, y=8..9)
		if Rect2(19.0 * TILE, 8.0 * TILE, 2.0 * TILE, 2.0 * TILE).has_point(wp):
			_pending_interaction = {"kind": "board"}
			_walk_to_world(Vector2(19.8 * TILE, 10.4 * TILE))
			return

		# 3. Check Market Stalls & Shops (uses visual draw bounds so tapping tall roofs works!)
		for st: Dictionary in _stalls:
			var dx: float = float(st.get("draw_x", st["gx"]))
			var dy: float = float(st.get("draw_y", st["gy"]))
			var dw: float = float(st.get("draw_w", st.get("w", 4)))
			var dh: float = float(st.get("draw_h", st.get("h", 4)))
			var sr := Rect2(dx * TILE, dy * TILE, dw * TILE, dh * TILE)
			if sr.has_point(wp):
				_pending_interaction = {"kind": "stall", "data": st}
				var st_tile: Vector2i = st["stand_tile"] as Vector2i
				_walk_to_world(Vector2((float(st_tile.x) + 0.5) * TILE, (float(st_tile.y) + 0.5) * TILE))
				return

		# 4. Free walk to tapped point via BFS
		_pending_interaction.clear()
		_walk_to_world(wp)

	func _walk_to_world(goal_pos: Vector2) -> void:
		var start_t := Vector2i(
			clampi(int(floor(farmer_pos.x / TILE)), 1, MAP_W - 2),
			clampi(int(floor(farmer_pos.y / TILE)), 1, MAP_H - 2)
		)
		var goal_t := Vector2i(
			clampi(int(floor(goal_pos.x / TILE)), 1, MAP_W - 2),
			clampi(int(floor(goal_pos.y / TILE)), 1, MAP_H - 2)
		)
		if _blocked.has(goal_t):
			# Snap to nearest walkable tile
			var best_t: Vector2i = start_t
			var best_d: float = 1e9
			for gy: int in range(1, MAP_H - 1):
				for gx: int in range(1, MAP_W - 1):
					var c := Vector2i(gx, gy)
					if _blocked.has(c):
						continue
					var d: float = Vector2(c).distance_squared_to(Vector2(goal_t))
					if d < best_d:
						best_d = d
						best_t = c
			goal_t = best_t

		if start_t == goal_t:
			_path.clear()
			_trigger_pending()
			return

		var q: Array[Vector2i] = [start_t]
		var came: Dictionary = {start_t: start_t}
		var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		var head: int = 0
		var found: bool = false
		while head < q.size():
			var cur: Vector2i = q[head]
			head += 1
			if cur == goal_t:
				found = true
				break
			for d: Vector2i in dirs:
				var nxt := cur + d
				if nxt.x < 1 or nxt.x >= MAP_W - 1 or nxt.y < 1 or nxt.y >= MAP_H - 1:
					continue
				if came.has(nxt) or _blocked.has(nxt):
					continue
				came[nxt] = cur
				q.append(nxt)

		_path.clear()
		if not found:
			_trigger_pending()
			return
		var rev: Array[Vector2i] = []
		var c: Vector2i = goal_t
		while c != start_t:
			rev.append(c)
			c = came[c] as Vector2i
		rev.reverse()
		for cell: Vector2i in rev:
			_path.append(Vector2((float(cell.x) + 0.5) * TILE, (float(cell.y) + 0.5) * TILE))
		if not _path.is_empty():
			var dx: float = _path[0].x - farmer_pos.x
			if absf(dx) > 0.5:
				farmer_facing_left = dx < 0.0

	func _trigger_pending() -> void:
		if _pending_interaction.is_empty():
			return
		var inter: Dictionary = _pending_interaction
		_pending_interaction = {}
		var kind: String = str(inter.get("kind", ""))
		if kind == "tractor":
			tractor_tapped.emit()
		elif kind == "board":
			board_interacted.emit()
		elif kind == "npc":
			var npc: Dictionary = inter["data"] as Dictionary
			var np: Vector2 = npc["pos"] as Vector2
			farmer_facing_left = (np.x < farmer_pos.x)
			npc["facing_left"] = (farmer_pos.x < np.x)
			npc_interacted.emit(npc)
		elif kind == "stall":
			stall_interacted.emit(inter["data"] as Dictionary)

	func _process(delta: float) -> void:
		_anim_time += delta

		# Move Farmer via Hold-and-Drag joystick OR BFS path
		var walk_spd: float = FARMER_SPEED * (GameState.progression.get_walk_speed_multiplier() if GameState.progression != null else 1.0)
		if _drag_active and _drag_moved and _drag_dir.length_squared() > 0.01:
			var step_v: Vector2 = _drag_dir * walk_spd * delta
			if absf(step_v.x) > 0.05:
				farmer_facing_left = step_v.x < 0.0
			var try_x := Vector2(farmer_pos.x + step_v.x, farmer_pos.y)
			if _is_walkable_world_pos(try_x):
				farmer_pos.x = try_x.x
			var try_y := Vector2(farmer_pos.x, farmer_pos.y + step_v.y)
			if _is_walkable_world_pos(try_y):
				farmer_pos.y = try_y.y
			_walk_phase += delta * 11.0
		elif not _path.is_empty():
			var tgt: Vector2 = _path[0]
			var diff: Vector2 = tgt - farmer_pos
			if diff.length() > 1.2:
				if absf(diff.x) > 0.5:
					farmer_facing_left = diff.x < 0.0
				farmer_pos += diff.normalized() * minf(diff.length(), walk_spd * delta)
				_walk_phase += delta * 11.0
			else:
				farmer_pos = tgt
				_path.remove_at(0)
				if _path.is_empty():
					_trigger_pending()

		# Gentle roaming for villager NPCs
		for npc: Dictionary in _npcs:
			if not bool(npc.get("roam", false)):
				continue
			# Pause roaming while farmer is heading to talk to this NPC
			if not _pending_interaction.is_empty() and str(_pending_interaction.get("kind", "")) == "npc":
				var target_npc: Dictionary = _pending_interaction["data"] as Dictionary
				if str(target_npc.get("id", "")) == str(npc.get("id", "")):
					continue
			var wt: float = float(npc.get("wait_t", 0.0))
			if wt > 0.0:
				npc["wait_t"] = wt - delta
				continue
			var wps: Array = npc.get("waypoints", [])
			if wps.is_empty():
				continue
			var idx: int = int(npc.get("wp_idx", 0)) % wps.size()
			var dest: Vector2 = wps[idx] as Vector2
			var np: Vector2 = npc["pos"] as Vector2
			var d: Vector2 = dest - np
			if d.length() > 1.5:
				npc["facing_left"] = (d.x < 0.0)
				npc["pos"] = np + d.normalized() * minf(d.length(), 22.0 * delta)
			else:
				npc["wp_idx"] = (idx + 1) % wps.size()
				npc["wait_t"] = 2.6

		# Ambient chimney smoke puffs from the 3/4 Stardew cottages, Fucina & Emporio chimneys
		_smoke_acc += delta
		if _smoke_acc >= 0.44:
			_smoke_acc = 0.0
			for ch: Vector2 in [
				Vector2(5.25 * TILE, 0.85 * TILE),
				Vector2(18.38 * TILE, 0.92 * TILE),
				Vector2(4.50 * TILE, 12.68 * TILE),
				Vector2(18.38 * TILE, 12.92 * TILE),
			]:
				_chimney_smoke.append({
					"pos": ch,
					"vel": Vector2(randf_range(2.0, 5.0), randf_range(-10.0, -7.0)),
					"life": 1.6,
					"max_life": 1.6,
					"r": 2.2,
				})
		for i: int in range(_chimney_smoke.size() - 1, -1, -1):
			var sm: Dictionary = _chimney_smoke[i]
			sm["life"] = float(sm["life"]) - delta
			sm["pos"] = (sm["pos"] as Vector2) + (sm["vel"] as Vector2) * delta
			sm["r"] = float(sm["r"]) + delta * 1.8
			if float(sm["life"]) <= 0.0:
				_chimney_smoke.remove_at(i)

		# Live NPC buyer check when player has stocked crates on their stall!
		if GameState.market != null and GameState.market.get_total_stocked_items() > 0:
			_live_buyer_timer -= delta
			if _live_buyer_timer <= 0.0:
				_live_buyer_timer = randf_range(5.5, 9.5)
				var sale: Dictionary = GameState.market.buy_one_live_from_stall(GameState.items_db)
				if bool(sale.get("ok", false)):
					var earned: int = int(sale.get("earned", 0))
					GameState.coins += earned
					GameState.record_coins_delta(earned)
					SaveManager.save_game(GameState)
					_floating_sales.append({
						"pos": Vector2(4.0 * TILE, 8.2 * TILE),
						"text": "+%d € (%dx %s)" % [earned, int(sale["qty"]), str(sale["name"])],
						"life": 1.8,
						"max_life": 1.8,
					})
					live_stall_sale.emit(sale)

		for i: int in range(_floating_sales.size() - 1, -1, -1):
			var fs: Dictionary = _floating_sales[i]
			fs["life"] = float(fs["life"]) - delta
			fs["pos"] = (fs["pos"] as Vector2) + Vector2(0.0, -10.0 * delta)
			if float(fs["life"]) <= 0.0:
				_floating_sales.remove_at(i)

		var map_px_w: float = float(MAP_W) * TILE
		for cs: Dictionary in _cloud_shadows:
			var nx: float = float(cs["x"]) + float(cs["speed"]) * delta
			if nx > map_px_w + 70.0:
				nx = -70.0
			cs["x"] = nx

		# Smooth camera follow
		_camera_pos = _camera_pos.lerp(farmer_pos, clampf(delta * 7.5, 0.0, 1.0))
		queue_redraw()

	func _src(col: int, row: int, wt: int = 1, ht: int = 1) -> Rect2:
		return Rect2(float(col) * TILE, float(row) * TILE, float(wt) * TILE, float(ht) * TILE)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.18, 0.34, 0.16))
		if village_atlas == null:
			return
		var sc: float = _get_scale()
		var off: Vector2 = _get_camera_offset(sc)
		# Lighting & time-of-day tint are now driven by Godot 4 2D CanvasModulate + DirectionalLight2D + PointLight2D!
		var tint: Color = Color.WHITE

		draw_set_transform(off, 0.0, Vector2(sc, sc))

		# === PASS 1: Ground Tiles (3 Eastward Terraces: Upper Village, Market Plaza, Lakeside Park) ===
		for gy: int in range(MAP_H):
			for gx: int in range(MAP_W):
				var dst := Rect2(float(gx) * TILE, float(gy) * TILE, TILE, TILE)
				# North dirt entrance road
				if gy <= 1:
					draw_texture_rect_region(village_atlas, dst, _src(7, 0), tint)
					continue
				# North Terrace Retaining Wall & 3 Wide Stone Stairways (y = 6)
				if gy == 6 and gx >= 1 and gx <= MAP_W - 2:
					if (gx >= 7 and gx <= 8) or (gx >= 15 and gx <= 18) or (gx >= 25 and gx <= 26):
						draw_texture_rect_region(village_atlas, dst, _src(13, 0), tint)
					else:
						draw_texture_rect_region(village_atlas, dst, _src(12, 0), tint)
					continue
				# South Terrace Retaining Wall & Central Stone Stairway (y = 21) + Lv.2 East Stairway (x=25..26)
				if gy == 21 and gx >= 1 and gx <= MAP_W - 2:
					if (gx >= 15 and gx <= 18) or (GameState.village_level >= 2 and (gx == 25 or gx == 26)):
						draw_texture_rect_region(village_atlas, dst, _src(13, 0), tint)
					else:
						draw_texture_rect_region(village_atlas, dst, _src(12, 0), tint)
					continue
				# South crystal-blue pond (x=13..20, y=23..25)
				if gx >= 13 and gx <= 20 and gy >= 23 and gy <= 25:
					var has_lily: bool = (gx == 14 and gy == 24) or (gx == 19 and gy == 25) or (gx == 18 and gy == 23)
					draw_texture_rect_region(village_atlas, dst, _src(9 if has_lily else 8, 0), tint)
					continue

				# Upper avenue (x=15..18, y=2..5) + Main Market Plaza & East/West Quarters (x=3..30, y=7..20) + Pier Approach
				var in_upper_av: bool = (gx >= 15 and gx <= 18 and gy >= 2 and gy <= 5)
				var in_plaza: bool = (gx >= 3 and gx <= 30 and gy >= 7 and gy <= 20)
				var in_pier_path: bool = (gx >= 15 and gx <= 18 and gy == 22)
				if in_upper_av or in_plaza or in_pier_path:
					# Warm terracotta brick aprons in front of the 4 shops/stalls
					var in_shop_apron: bool = (
						(gx >= 9 and gx <= 12 and gy == 11)
						or (gx >= 3 and gx <= 6 and gy == 18)
						or (gx >= 26 and gx <= 29 and (gy == 11 or gy == 18))
					)
					if in_shop_apron:
						draw_texture_rect_region(village_atlas, dst, _src(14, 0), tint)
					elif (gx == 14 and gy == 11) or (gx == 19 and gy == 11) or (gx == 14 and gy == 16) or (gx == 19 and gy == 16):
						draw_texture_rect_region(village_atlas, dst, _src(15, 0), tint)
					else:
						var cob_v: int = (gx + gy) % 2
						draw_texture_rect_region(village_atlas, dst, _src(4 + cob_v, 0), tint)
						# Grey stone curb trim along outer plaza edges
						if (gy == 7 or gy == 20) and (gx < 15 or gx > 18):
							draw_texture_rect_region(village_atlas, dst, _src(6, 0), tint)
				else:
					var gv: int = (gx * 5 + gy * 7) % 4
					draw_texture_rect_region(village_atlas, dst, _src(gv, 0), tint)

		# Deep 3D Terrace Wall Drop-Shadows (Eastward signature verticality!)
		draw_rect(Rect2(1.0 * TILE, 7.0 * TILE, float(MAP_W - 2) * TILE, 4.0), Color(0.0, 0.0, 0.0, 0.28))
		draw_rect(Rect2(1.0 * TILE, 22.0 * TILE, float(MAP_W - 2) * TILE, 4.0), Color(0.0, 0.0, 0.0, 0.28))

		# Organic Stardew 3/4 Lakeside Bank (pixel-crisp earthy bank lip, deep water edge, grass corners & reeds!)
		var pond_rect := Rect2(13.0 * TILE, 23.0 * TILE, 8.0 * TILE, 3.0 * TILE)
		var g_grass := Color(0.353, 0.573, 0.243) * tint
		var g_dark := Color(0.220, 0.431, 0.188) * tint
		var g_deep := Color(0.141, 0.298, 0.141) * tint
		var bank_earth := Color(0.42, 0.30, 0.19) * tint
		var bank_dark := Color(0.26, 0.18, 0.12) * tint
		# Deep water shadow under north & side overhanging banks
		draw_rect(Rect2(pond_rect.position.x, pond_rect.position.y, pond_rect.size.x, 7.0), Color(0.10, 0.28, 0.44, 0.72))
		draw_rect(Rect2(pond_rect.position.x, pond_rect.position.y, 4.0, pond_rect.size.y), Color(0.10, 0.28, 0.44, 0.45))
		draw_rect(Rect2(pond_rect.end.x - 4.0, pond_rect.position.y, 4.0, pond_rect.size.y), Color(0.10, 0.28, 0.44, 0.35))
		# 3/4 recessed earthen shoreline cliff lip on north bank + crisp pixel grass overhang
		draw_rect(Rect2(pond_rect.position.x + 4.0, pond_rect.position.y, pond_rect.size.x - 8.0, 4.0), bank_earth)
		draw_rect(Rect2(pond_rect.position.x + 4.0, pond_rect.position.y + 3.0, pond_rect.size.x - 8.0, 1.0), bank_dark)
		draw_rect(Rect2(pond_rect.position.x + 2.0, pond_rect.position.y - 1.0, pond_rect.size.x - 4.0, 2.0), g_dark)
		draw_rect(Rect2(pond_rect.position.x + 2.0, pond_rect.end.y - 1.0, pond_rect.size.x - 4.0, 2.0), g_dark)
		draw_rect(Rect2(pond_rect.position.x - 1.0, pond_rect.position.y + 2.0, 2.0, pond_rect.size.y - 4.0), g_dark)
		draw_rect(Rect2(pond_rect.end.x - 1.0, pond_rect.position.y + 2.0, 2.0, pond_rect.size.y - 4.0), g_dark)
		# Crisp stepped pixel-art rounded grass corners (blends seamlessly with meadow, ZERO neon circles!)
		var corners: Array[Array] = [
			[pond_rect.position, Vector2(1, 1)],
			[Vector2(pond_rect.end.x, pond_rect.position.y), Vector2(-1, 1)],
			[Vector2(pond_rect.position.x, pond_rect.end.y), Vector2(1, -1)],
			[pond_rect.end, Vector2(-1, -1)],
		]
		for cr: Array in corners:
			var cp: Vector2 = cr[0] as Vector2
			var d: Vector2 = cr[1] as Vector2
			var bx: float = cp.x if d.x > 0 else cp.x - 7.0
			var by: float = cp.y if d.y > 0 else cp.y - 5.0
			draw_rect(Rect2(bx, by, 7.0, 3.0), g_grass)
			draw_rect(Rect2(cp.x if d.x > 0 else cp.x - 4.0, cp.y if d.y > 0 else cp.y - 7.0, 4.0, 7.0), g_grass)
			draw_rect(Rect2(cp.x if d.x > 0 else cp.x - 5.0, (cp.y + 3.0) if d.y > 0 else (cp.y - 4.0), 5.0, 1.0), g_dark)
			draw_rect(Rect2((cp.x + 4.0) if d.x > 0 else (cp.x - 5.0), cp.y if d.y > 0 else cp.y - 5.0, 1.0, 5.0), g_dark)
		# Lakeside cattails & reeds sprouting naturally near pond edges
		for reed_p: Vector2 in [
			Vector2(pond_rect.position.x + 3.0, pond_rect.position.y + 4.0),
			Vector2(pond_rect.position.x + 6.0, pond_rect.position.y + 6.0),
			Vector2(pond_rect.end.x - 6.0, pond_rect.position.y + 5.0),
			Vector2(pond_rect.position.x + 5.0, pond_rect.end.y - 4.0),
			Vector2(pond_rect.end.x - 7.0, pond_rect.end.y - 3.0),
		]:
			draw_rect(Rect2(reed_p.x, reed_p.y - 6.0, 1.0, 7.0), g_deep)
			draw_rect(Rect2(reed_p.x + 2.0, reed_p.y - 5.0, 1.0, 6.0), g_dark)
			draw_rect(Rect2(reed_p.x - 0.5, reed_p.y - 7.0, 2.0, 2.5), bank_earth)
		var sp_x: float = (14.0 + fmod(_anim_time * 0.6, 5.2)) * TILE
		draw_rect(Rect2(sp_x, 24.4 * TILE, 3.0, 1.0), Color(0.92, 0.98, 1.0, 0.72))
		draw_rect(Rect2(18.2 * TILE, (23.6 + sin(_anim_time * 2.0) * 0.15) * TILE, 2.0, 1.0), Color(0.92, 0.98, 1.0, 0.62))

		# Wooden pier pilings & water reflections below pier (x=16..17)
		for px_p: float in [16.0 * TILE + 1.0, 18.0 * TILE - 3.0]:
			draw_rect(Rect2(px_p, 24.0 * TILE - 1.0, 2.5, 4.5), Color(0.32, 0.19, 0.10) * tint)
			draw_rect(Rect2(px_p, 24.0 * TILE + 3.5, 2.5, 3.5), Color(0.10, 0.24, 0.36, 0.45))
		draw_rect(Rect2(16.0 * TILE, 23.95 * TILE, 2.0 * TILE, 3.0), Color(0.08, 0.20, 0.32, 0.38))

		# Wooden pier drawn cleanly OVER the pond bank and UNDER the farmer!
		draw_texture_rect_region(village_atlas, Rect2(16.0 * TILE, 22.85 * TILE, TILE, TILE + 2.0), _src(10, 0), tint)
		draw_texture_rect_region(village_atlas, Rect2(17.0 * TILE, 22.85 * TILE, TILE, TILE + 2.0), _src(10, 0), tint)

		# Raised stone flowerbeds flanking the upper civic terrace (+ Lv.2 plaza flowerbeds!)
		for fx: int in [13, 14, 19, 20]:
			draw_texture_rect_region(village_atlas, Rect2(float(fx) * TILE, 5.0 * TILE, TILE, TILE), _src(11, 0), tint)
		if GameState.village_level >= 2:
			for fx2: int in [12, 13, 14, 19, 20, 21]:
				draw_texture_rect_region(village_atlas, Rect2(float(fx2) * TILE, 20.0 * TILE, TILE, TILE), _src(11, 0), tint)
			for cx2: int in [24, 25, 26]:
				draw_texture_rect_region(village_atlas, Rect2(float(cx2) * TILE, 22.0 * TILE, TILE, TILE), _src(5, 0), tint)

		# Wooden fences framing the north road
		for fx: int in range(1, MAP_W - 1):
			if fx < 15 or fx > 18:
				draw_texture_rect_region(village_atlas, Rect2(float(fx) * TILE, 2.0 * TILE, TILE, TILE), _src(0, 1), tint)

		# Parked Mini-Tractor on the north dirt road!
		if tractor_tex != null:
			draw_rect(Rect2(TRACTOR_POS.x - 15.0, TRACTOR_POS.y + 4.0, 30.0, 4.0), Color(0, 0, 0, 0.28))
			draw_texture_rect(tractor_tex, Rect2(TRACTOR_POS.x - 16.0, TRACTOR_POS.y - 16.0, 32.0, 24.0), false, tint)

		# === PASS 1.5: Dynamic Sun-Projected 3D Silhouette Shadows for Buildings, Stalls, Trees, Well & Characters ===
		var sh_alpha: float = float(sun_shadow_params.get("alpha", 0.28)) * 0.82
		if sh_alpha > 0.02:
			var sh_skew: float = clampf(float(sun_shadow_params.get("skew_x", 0.45)), -0.75, 0.75)
			var sh_sy: float = float(sun_shadow_params.get("scale_y", 0.34))
			var sh_col := Color(0.06, 0.04, 0.03, sh_alpha)
			var base_xf := Transform2D(Vector2(sc, 0.0), Vector2(0.0, sc), off)

			for pr: Dictionary in _props:
				var pw: float = float(pr["w"]) * TILE
				var ph: float = float(pr["h"]) * TILE
				var pivot := Vector2(float(pr["gx"]) * TILE + pw * 0.5, float(pr["gy"]) * TILE + ph - 4.0)
				var s_xf := base_xf * Transform2D(Vector2(1.0, 0.0), Vector2(-sh_skew, sh_sy), pivot)
				draw_set_transform_matrix(s_xf)
				var pr_tex: Texture2D = pr.get("tex", village_atlas) as Texture2D
				draw_texture_rect_region(pr_tex, Rect2(-pw * 0.5, -ph + 4.0, pw, ph), pr["src"] as Rect2, sh_col)

			for st: Dictionary in _stalls:
				var sx_t: float = float(st.get("draw_x", st["gx"])) * TILE
				var sy_t: float = float(st.get("draw_y", st["gy"])) * TILE
				var sw: float = float(st.get("draw_w", st.get("w", 4))) * TILE
				var sh_h: float = float(st.get("draw_h", st.get("h", 4))) * TILE
				var pivot := Vector2(sx_t + sw * 0.5, sy_t + sh_h - 6.0)
				var s_xf := base_xf * Transform2D(Vector2(1.0, 0.0), Vector2(-sh_skew, sh_sy), pivot)
				draw_set_transform_matrix(s_xf)
				draw_texture_rect_region(village_atlas, Rect2(-sw * 0.5, -sh_h + 6.0, sw, sh_h), st["src"] as Rect2, sh_col)

			for npc: Dictionary in _npcs:
				var np: Vector2 = npc["pos"] as Vector2
				var idx: int = int(npc.get("sprite_idx", 0))
				var sx_n: float = -1.0 if bool(npc.get("facing_left", false)) else 1.0
				var s_xf := base_xf * Transform2D(Vector2(sx_n, 0.0), Vector2(-sh_skew, sh_sy), np)
				draw_set_transform_matrix(s_xf)
				draw_texture_rect_region(village_atlas, Rect2(-12.0, -26.0, 24.0, 28.0), Rect2(float(idx) * 24.0, 176.0, 24.0, 28.0), sh_col)

			if farmer_sheet != null:
				var sx_f: float = -1.0 if farmer_facing_left else 1.0
				var fc_idx: int = (int(floor(_walk_phase)) % 4) if not _path.is_empty() else 0
				var s_xf := base_xf * Transform2D(Vector2(sx_f, 0.0), Vector2(-sh_skew, sh_sy), farmer_pos)
				draw_set_transform_matrix(s_xf)
				draw_texture_rect_region(farmer_sheet, Rect2(-FARMER_W * 0.5, -FARMER_H + 2.0, FARMER_W, FARMER_H), Rect2(float(fc_idx) * FARMER_W, 0.0, FARMER_W, FARMER_H), sh_col)

			draw_set_transform(off, 0.0, Vector2(sc, sc))

		# === PASS 2: Y-Sorted Cottages, Stalls, Well, Trees, Lanterns, NPCs & Farmer ===
		var draw_list: Array[Dictionary] = []
		for pr: Dictionary in _props:
			draw_list.append({
				"sort_y": float(pr["sort_y"]),
				"kind": "prop",
				"dst": Rect2(float(pr["gx"]) * TILE, float(pr["gy"]) * TILE, float(pr["w"]) * TILE, float(pr["h"]) * TILE),
				"src": pr["src"] as Rect2,
				"tex": pr.get("tex", village_atlas),
				"lantern": bool(pr.get("lantern", false)),
			})
		for st: Dictionary in _stalls:
			var sx_d: float = float(st.get("draw_x", st["gx"]))
			var sy_d: float = float(st.get("draw_y", st["gy"]))
			var sw_t: float = float(st.get("draw_w", st.get("w", 4)))
			var sh_t: float = float(st.get("draw_h", st.get("h", 4)))
			var base_y: float = float(st["gy"]) + float(st.get("h", 4))
			draw_list.append({
				"sort_y": (base_y - 0.12) * TILE,
				"kind": "stall",
				"dst": Rect2(sx_d * TILE, sy_d * TILE, sw_t * TILE, sh_t * TILE),
				"src": st["src"] as Rect2,
				"data": st,
			})
		for npc: Dictionary in _npcs:
			var np: Vector2 = npc["pos"] as Vector2
			draw_list.append({
				"sort_y": np.y,
				"kind": "npc",
				"data": npc,
			})
		draw_list.append({
			"sort_y": farmer_pos.y,
			"kind": "farmer",
		})

		draw_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["sort_y"]) < float(b["sort_y"])
		)

		for item: Dictionary in draw_list:
			var k: String = str(item["kind"])
			if k == "prop" or k == "stall":
				var d_r: Rect2 = item["dst"] as Rect2
				var draw_tex: Texture2D = item.get("tex", village_atlas) as Texture2D
				draw_texture_rect_region(draw_tex, d_r, item["src"] as Rect2, tint)
				if k == "stall":
					var sdata: Dictionary = item.get("data", {}) as Dictionary
					if str(sdata.get("id", "")) == "player_stall":
						_draw_player_stall_crates(d_r, tint)
				if bool(item.get("lantern", false)):
					var lc := d_r.position + Vector2(8.0, 8.0)
					draw_circle(lc, 13.0, Color(1.0, 0.86, 0.44, 0.14 + night_intensity * 0.25))
			elif k == "npc":
				_draw_npc(item["data"] as Dictionary, sc, off, tint)
			elif k == "farmer":
				_draw_farmer(sc, off, tint)

		# Rising cottage chimney smoke puffs & fluttering butterflies
		for sm: Dictionary in _chimney_smoke:
			var a: float = clampf(float(sm["life"]) / maxf(0.01, float(sm["max_life"])), 0.0, 1.0) * 0.48
			draw_circle(sm["pos"] as Vector2, float(sm["r"]), Color(0.94, 0.94, 0.96, a))

		for bf: Dictionary in _butterflies:
			var ph: float = float(bf["phase"])
			var home: Vector2 = bf["home"] as Vector2
			var bp := home + Vector2(sin(_anim_time * 1.4 + ph) * 14.0, cos(_anim_time * 1.9 + ph) * 8.0)
			var wing: float = 1.5 + absf(sin(_anim_time * 14.0 + ph)) * 1.2
			var bc: Color = bf["col"] as Color
			draw_rect(Rect2(bp.x - wing, bp.y - 1.0, wing * 2.0, 2.0), bc)

		# Drifting soft cloud shadows across village rooftops & plaza for living depth
		if cloud_tex != null and night_intensity < 0.7:
			var c_alpha: float = 0.09 * (1.0 - night_intensity)
			var c_tint := Color(1.0, 1.0, 1.0, c_alpha)
			for cs: Dictionary in _cloud_shadows:
				var cw: float = float(cs["w"])
				var ch: float = float(cs["h"])
				var v_i: int = int(cs["variant"]) % 3
				draw_texture_rect_region(
					cloud_tex,
					Rect2(float(cs["x"]) - cw * 0.5, float(cs["y"]) - ch * 0.5, cw, ch),
					Rect2(float(v_i) * 64.0, 0.0, 64.0, 32.0),
					c_tint
				)

		# Eastward Signature Overhead Festoon String Lights across the central plaza!
		_draw_festoon_lights()

		# Subtle crisp screen-space sign badges over key shops, stall, mayor, board & tractor
		_draw_world_tag("Trattore (Esci)", TRACTOR_POS + Vector2(0.0, -18.0), sc, off)
		_draw_world_tag("La Tua Bancarella", Vector2(11.0 * TILE, 7.6 * TILE), sc, off)
		_draw_world_tag("Serra Semi", Vector2(28.0 * TILE, 5.2 * TILE), sc, off)
		_draw_world_tag("Fucina", Vector2(5.0 * TILE, 12.2 * TILE), sc, off)
		_draw_world_tag("Emporio", Vector2(28.0 * TILE, 12.2 * TILE), sc, off)
		_draw_world_tag("Municipio", Vector2(8.0 * TILE, 0.55 * TILE), sc, off)
		_draw_world_tag("Ordini", Vector2(20.0 * TILE, 7.7 * TILE), sc, off)
		var mayor_tag: String = "Sindaco (!)" if (GameState.village_level < 2 and GameState.coins >= ProgressionManager.VILLAGE_LV2_COST) else "Sindaco"
		_draw_world_tag(mayor_tag, Vector2(8.0 * TILE, 5.2 * TILE), sc, off)
		if GameState.village_level >= 2:
			_draw_world_tag("Nuova Ala Borgo", Vector2(27.5 * TILE, 21.5 * TILE), sc, off)

		# Floating Hold-and-Drag Thumb Joystick overlay (screen-space)
		if _drag_active and _drag_moved:
			draw_set_transform_matrix(Transform2D.IDENTITY)
			var clamped_off: Vector2 = (_drag_current - _drag_origin).limit_length(34.0)
			draw_circle(_drag_origin, 34.0, Color(0.14, 0.09, 0.05, 0.28))
			draw_arc(_drag_origin, 34.0, 0.0, TAU, 24, Color(0.96, 0.86, 0.62, 0.65), 2.0)
			draw_circle(_drag_origin + clamped_off, 14.0, Color(0.98, 0.88, 0.60, 0.78))
			draw_arc(_drag_origin + clamped_off, 14.0, 0.0, TAU, 16, Color(0.32, 0.18, 0.08, 0.85), 2.0)
			draw_set_transform(off, 0.0, Vector2(sc, sc))

		# Floating live NPC sale popups over the player's stall!
		var f_font: Font = ThemeDB.fallback_font
		if f_font != null:
			for fs: Dictionary in _floating_sales:
				var fa: float = clampf(float(fs["life"]) / maxf(0.01, float(fs["max_life"])), 0.0, 1.0)
				draw_string(f_font, fs["pos"] as Vector2, str(fs["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 6, Color(1.0, 0.92, 0.34, fa))

		draw_set_transform_matrix(Transform2D.IDENTITY)

	func _get_crop_icon(item_id: String) -> Texture2D:
		if item_id.is_empty():
			return null
		if _crop_icon_cache.has(item_id):
			return _crop_icon_cache[item_id] as Texture2D
		var idef: Dictionary = GameState.items_db.get(item_id, {})
		var path: String = str(idef.get("icon", ""))
		if path.is_empty():
			return null
		var tex: Texture2D = _load_tex(path)
		if tex != null:
			_crop_icon_cache[item_id] = tex
		return tex

	func _draw_player_stall_crates(stall_dst: Rect2, tint: Color) -> void:
		## Renders 3/4-perspective wooden crates with real pixel-art picked produce piles nestled INSIDE!
		if GameState.market == null:
			return
		var crates_arr: Array[Dictionary] = GameState.market.crates
		var total: int = crates_arr.size()
		var cap: int = maxi(1, GameState.market.get_crate_capacity())
		var ox: float = stall_dst.position.x
		var oy: float = stall_dst.position.y

		for i: int in range(mini(total, 9)):
			var col: int = i % 3
			var row: int = i / 3
			var cx: float = ox + 12.0 + float(col) * 14.5
			var cy: float = oy + 20.0
			if row == 1:
				cy = oy + 28.0
			elif row == 2:
				cy = oy + 35.0

			# 1) Countertop drop shadow + Back & Interior of wooden crate
			draw_rect(Rect2(cx + 1.0, cy + 8.5, 10.0, 2.0), Color(0.0, 0.0, 0.0, 0.32))
			draw_rect(Rect2(cx, cy, 11.0, 9.0), Color(0.16, 0.09, 0.06) * tint)
			draw_rect(Rect2(cx + 1.0, cy + 1.0, 9.0, 5.0), Color(0.78, 0.54, 0.28) * tint) # back/side rim
			draw_rect(Rect2(cx + 2.0, cy + 2.0, 7.0, 4.0), Color(0.24, 0.14, 0.08) * tint) # recessed interior

			# 2) Picked produce mound nestled INSIDE the crate (before drawing front wooden wall!)
			var crate: Dictionary = crates_arr[i]
			if not crate.is_empty():
				var cid: String = str(crate.get("item_id", ""))
				var qty: int = int(crate.get("qty", 0))
				if qty > 0:
					var is_full: bool = (qty >= maxi(2, cap / 2))
					_draw_crate_produce_pile(cx, cy, cid, is_full, tint)

			# 3) Front wooden slat wall drawn OVER the bottom of the produce so it sits INSIDE the crate!
			draw_rect(Rect2(cx, cy + 5.0, 11.0, 4.0), Color(0.16, 0.09, 0.06) * tint)
			draw_rect(Rect2(cx + 1.0, cy + 5.5, 9.0, 3.0), Color(0.58, 0.36, 0.18) * tint)
			draw_rect(Rect2(cx + 1.0, cy + 5.5, 9.0, 1.0), Color(0.86, 0.64, 0.36) * tint) # sunlit front rim
			draw_rect(Rect2(cx + 1.0, cy + 7.2, 9.0, 0.6), Color(0.36, 0.20, 0.10) * tint) # plank slat gap
			# Corner wooden posts/nails on front face
			draw_rect(Rect2(cx + 1.0, cy + 5.5, 1.2, 3.0), Color(0.42, 0.24, 0.12) * tint)
			draw_rect(Rect2(cx + 8.8, cy + 5.5, 1.2, 3.0), Color(0.42, 0.24, 0.12) * tint)

	func _draw_crate_produce_pile(cx: float, cy: float, cid: String, is_full: bool, tint: Color) -> void:
		var out_c := Color(0.18, 0.10, 0.08) * tint
		match cid:
			"pomodoro":
				# Glossy picked red tomatoes with tiny green stems & specular highlights
				var spots: Array[Vector2] = [Vector2(2.5, 2.2), Vector2(5.5, 2.4)]
				if is_full:
					spots.append(Vector2(4.0, 0.4))
					spots.append(Vector2(7.0, 1.4))
				for sp: Vector2 in spots:
					var px: float = cx + sp.x
					var py: float = cy + sp.y
					draw_rect(Rect2(px - 0.5, py - 0.5, 3.5, 3.5), out_c)
					draw_rect(Rect2(px, py, 2.5, 2.5), Color(0.86, 0.20, 0.16) * tint)
					draw_rect(Rect2(px + 0.3, py + 0.3, 1.0, 0.9), Color(1.0, 0.56, 0.44) * tint)
					draw_rect(Rect2(px + 0.8, py - 0.6, 1.0, 0.8), Color(0.30, 0.64, 0.24) * tint)
			"ravanello":
				# Plump crimson-pink radishes with white root tips & leafy green tufts
				var spots: Array[Vector2] = [Vector2(2.4, 2.2), Vector2(5.8, 2.3)]
				if is_full:
					spots.append(Vector2(4.1, 0.7))
				for sp: Vector2 in spots:
					var px: float = cx + sp.x
					var py: float = cy + sp.y
					draw_rect(Rect2(px + 0.3, py - 1.4, 2.0, 1.6), Color(0.32, 0.68, 0.26) * tint)
					draw_rect(Rect2(px + 0.7, py - 1.8, 1.2, 1.0), Color(0.52, 0.84, 0.34) * tint)
					draw_rect(Rect2(px - 0.4, py, 3.2, 3.2), out_c)
					draw_rect(Rect2(px, py + 0.3, 2.4, 2.0), Color(0.90, 0.24, 0.34) * tint)
					draw_rect(Rect2(px + 0.5, py + 2.0, 1.4, 0.9), Color(0.96, 0.94, 0.88) * tint)
			"cavolo_verza":
				# Chunky ruffled round sage-green cabbage heads
				var spots: Array[Vector2] = [Vector2(2.2, 1.6), Vector2(5.6, 1.8)]
				if is_full:
					spots.append(Vector2(3.9, 0.1))
				for sp: Vector2 in spots:
					var px: float = cx + sp.x
					var py: float = cy + sp.y
					draw_rect(Rect2(px - 0.4, py - 0.4, 4.0, 4.0), out_c)
					draw_rect(Rect2(px, py, 3.2, 3.2), Color(0.36, 0.62, 0.34) * tint)
					draw_rect(Rect2(px + 0.5, py + 0.4, 2.2, 2.0), Color(0.58, 0.80, 0.48) * tint)
					draw_rect(Rect2(px + 1.0, py + 0.8, 1.2, 1.0), Color(0.82, 0.92, 0.68) * tint)
			"piselli":
				# Crisp bright-green pea pods piled neatly
				var pods: Array[Vector2] = [Vector2(2.2, 2.4), Vector2(4.6, 1.8), Vector2(6.0, 2.8)]
				if is_full:
					pods.append(Vector2(3.4, 0.8))
					pods.append(Vector2(5.4, 0.9))
				for sp: Vector2 in pods:
					var px: float = cx + sp.x
					var py: float = cy + sp.y
					draw_rect(Rect2(px - 0.4, py - 0.4, 3.8, 2.2), out_c)
					draw_rect(Rect2(px, py, 3.0, 1.4), Color(0.36, 0.72, 0.26) * tint)
					draw_rect(Rect2(px + 0.4, py + 0.2, 0.8, 0.8), Color(0.68, 0.92, 0.46) * tint)
					draw_rect(Rect2(px + 1.7, py + 0.2, 0.8, 0.8), Color(0.68, 0.92, 0.46) * tint)
			_:
				var tex: Texture2D = _get_crop_icon(cid)
				if tex != null:
					draw_texture_rect(tex, Rect2(cx + 2.0, cy - 0.5, 7.0, 7.0), false, tint)

	func _draw_world_tag(txt: String, world_pos: Vector2, sc: float, off: Vector2) -> void:
		var font: Font = ThemeDB.fallback_font
		if font == null:
			return
		var sp: Vector2 = off + world_pos * sc
		var fsize: int = 10
		var ts: Vector2 = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
		var r := Rect2(sp.x - ts.x * 0.5 - 5.0, sp.y - 12.0, ts.x + 10.0, 15.0)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		draw_rect(r, Color(0.12, 0.09, 0.07, 0.86))
		draw_rect(r, Color(0.80, 0.62, 0.32, 0.92), false, 1.0)
		draw_string(font, Vector2(r.position.x + 5.0, r.position.y + 11.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(1.0, 0.96, 0.82))
		draw_set_transform(off, 0.0, Vector2(sc, sc))

	func _draw_festoon_lights() -> void:
		## Overhead horizontal catenary string lights across the central plaza (Eastward cozy market vibe!).
		var spans: Array[Array] = [
			[Vector2(13.5 * TILE, 7.55 * TILE), Vector2(20.5 * TILE, 7.55 * TILE)],
			[Vector2(13.5 * TILE, 14.55 * TILE), Vector2(20.5 * TILE, 14.55 * TILE)],
		]
		var wire_col := Color(0.18, 0.14, 0.12, 0.72)
		var glow_boost: float = 0.34 + night_intensity * 0.66
		for sp: Array in spans:
			var p0: Vector2 = sp[0] as Vector2
			var p1: Vector2 = sp[1] as Vector2
			var prev: Vector2 = p0
			var steps: int = 8
			for i: int in range(1, steps + 1):
				var t: float = float(i) / float(steps)
				var sag: float = sin(t * PI) * 8.5
				var pt: Vector2 = p0.lerp(p1, t) + Vector2(0.0, sag)
				draw_line(prev, pt, wire_col, 0.85)
				if i < steps:
					if GameState.village_level >= 2:
						var flag_cols: Array[Color] = [
							Color(0.88, 0.28, 0.24),
							Color(0.96, 0.78, 0.22),
							Color(0.28, 0.68, 0.36),
							Color(0.32, 0.62, 0.90),
						]
						var fc: Color = flag_cols[i % flag_cols.size()]
						draw_colored_polygon(
							PackedVector2Array([
								pt + Vector2(-2.6, 0.5),
								pt + Vector2(2.6, 0.5),
								pt + Vector2(0.0, 5.5),
							]),
							fc
						)
					var bulb_col := Color(1.0, 0.90, 0.50, glow_boost)
					if i % 2 == 0:
						bulb_col = Color(1.0, 0.70, 0.36, glow_boost)
					draw_circle(pt + Vector2(0.0, 1.2), 4.0, Color(bulb_col.r, bulb_col.g, bulb_col.b, 0.18 * glow_boost))
					draw_rect(Rect2(pt.x - 1.0, pt.y, 2.0, 2.0), bulb_col)
				prev = pt

	func _draw_npc(npc: Dictionary, sc: float, off: Vector2, tint: Color) -> void:
		var np: Vector2 = npc["pos"] as Vector2
		var idx: int = int(npc.get("sprite_idx", 0))
		var left: bool = bool(npc.get("facing_left", false))
		var sx: float = -1.0 if left else 1.0
		var bob: float = sin(_anim_time * 3.0 + float(idx)) * 0.4
		var src := Rect2(float(idx) * 24.0, 176.0, 24.0, 28.0)
		draw_set_transform(off + np * sc, 0.0, Vector2(sc * sx, sc))
		draw_texture_rect_region(village_atlas, Rect2(-12.0, -26.0 + bob, 24.0, 28.0), src, tint)
		draw_set_transform(off, 0.0, Vector2(sc, sc))

	func _draw_farmer(sc: float, off: Vector2, tint: Color) -> void:
		if farmer_sheet == null:
			return
		var frame_col: int = 0
		if not _path.is_empty() or (_drag_active and _drag_moved and _drag_dir.length_squared() > 0.01):
			frame_col = int(floor(_walk_phase)) % 4
		var sx: float = -1.0 if farmer_facing_left else 1.0
		var src := Rect2(float(frame_col) * FARMER_W, 0.0, FARMER_W, FARMER_H)
		draw_set_transform(off + farmer_pos * sc, 0.0, Vector2(sc * sx, sc))
		draw_texture_rect_region(farmer_sheet, Rect2(-FARMER_W * 0.5, -FARMER_H + 2.0, FARMER_W, FARMER_H), src, tint)
		draw_set_transform(off, 0.0, Vector2(sc, sc))



var _top_bar: TopBar
var _world: VillageWorld
var _canvas_modulate: CanvasModulate
var _sun_light: DirectionalLight2D
var _lights_root: Node2D
var _lantern_lights: Array[PointLight2D] = []
var _window_lights: Array[PointLight2D] = []
var _forge_light: PointLight2D = null
var _stall_light: PointLight2D = null
var _light_time: float = 0.0
var _dialog_panel: PanelContainer
var _dialog_title: Label
var _dialog_body: Label
var _dialog_action_btn: Button
var _dialog_action_cb: Callable = Callable()
var _market_modals: MarketModalsScript
var _backpack_panel: BackpackPanelScript
var _creative_modal: CreativeModalScript
var _journal_modal: JournalModalScript
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: float = 0.0


func _ready() -> void:
	SceneManager.current_screen = "village"
	SceneManager.reset_modal_pauses()
	_build_layout()
	_refresh_state()
	_show_toast("Benvenuto al Villaggio!")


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
	_top_bar.journal_pressed.connect(func() -> void:
		_dialog_panel.visible = false
		_backpack_panel.visible = false
		_market_modals.visible = false
		_creative_modal.visible = false
		_journal_modal.open_tab("orders")
	)
	_top_bar.creative_pressed.connect(func() -> void:
		_dialog_panel.visible = false
		_backpack_panel.visible = false
		_market_modals.visible = false
		_journal_modal.visible = false
		_creative_modal.open_modal()
	)
	root_vbox.add_child(_top_bar)

	var area := Control.new()
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.clip_contents = true
	root_vbox.add_child(area)

	# Isolated SubViewport for Eastward / Core Keeper 2.5D dynamic lighting (keeps HUD & modals 100% crisp)
	var sv_container := SubViewportContainer.new()
	sv_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	sv_container.stretch = true
	sv_container.mouse_filter = Control.MOUSE_FILTER_PASS
	area.add_child(sv_container)

	var sv := SubViewport.new()
	sv.handle_input_locally = true
	sv.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	sv_container.add_child(sv)

	_world = VillageWorld.new()
	_world.set_anchors_preset(Control.PRESET_FULL_RECT)
	_world.npc_interacted.connect(_on_npc_interacted)
	_world.stall_interacted.connect(_on_stall_interacted)
	_world.board_interacted.connect(func() -> void:
		_dialog_panel.visible = false
		_journal_modal.open_tab("orders")
	)
	_world.live_stall_sale.connect(func(sale: Dictionary) -> void:
		_refresh_state()
		_show_toast("Un cliente ha comprato %dx %s (+%d €)!" % [int(sale["qty"]), str(sale["name"]), int(sale["earned"])])
	)
	_world.tractor_tapped.connect(func() -> void: SceneManager.go_to("map"))
	sv.add_child(_world)

	_setup_25d_lighting(sv)

	# Stardew-style bottom Dialogue / Interaction Panel (Sunlit Parchment + Dark Espresso Ink!)
	_dialog_panel = PanelContainer.new()
	_dialog_panel.visible = false
	_dialog_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dialog_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dialog_panel.offset_left = 10
	_dialog_panel.offset_right = -10
	_dialog_panel.offset_top = -152
	_dialog_panel.offset_bottom = -10
	_dialog_panel.add_theme_stylebox_override("panel", StardewUI.make_parchment_panel(14.0, 14.0, 10.0, 12.0))
	area.add_child(_dialog_panel)

	var d_vbox := VBoxContainer.new()
	d_vbox.add_theme_constant_override("separation", 6)
	_dialog_panel.add_child(d_vbox)

	var d_head := HBoxContainer.new()
	d_vbox.add_child(d_head)
	_dialog_title = Label.new()
	_dialog_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dialog_title.add_theme_font_size_override("font_size", 13)
	_dialog_title.add_theme_color_override("font_color", Color(0.42, 0.16, 0.08))
	d_head.add_child(_dialog_title)

	var d_close := _make_btn("X", Color(0.56, 0.24, 0.18))
	d_close.size_flags_horizontal = Control.SIZE_SHRINK_END
	d_close.custom_minimum_size = Vector2(26, 24)
	d_close.pressed.connect(func() -> void: _dialog_panel.visible = false)
	d_head.add_child(d_close)

	_dialog_body = Label.new()
	_dialog_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialog_body.add_theme_font_size_override("font_size", 12)
	_dialog_body.add_theme_color_override("font_color", Color(0.22, 0.13, 0.07))
	d_vbox.add_child(_dialog_body)

	_dialog_action_btn = _make_btn("Azione", Color(0.28, 0.56, 0.30))
	_dialog_action_btn.custom_minimum_size = Vector2(0, 32)
	_dialog_action_btn.visible = false
	_dialog_action_btn.pressed.connect(func() -> void:
		if _dialog_action_cb.is_valid():
			_dialog_action_cb.call()
	)
	d_vbox.add_child(_dialog_action_btn)

	# Backpack modal
	_backpack_panel = BackpackPanelScript.new()
	_backpack_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backpack_panel.offset_left = 8
	_backpack_panel.offset_right = -8
	_backpack_panel.offset_top = 8
	_backpack_panel.offset_bottom = -8
	_backpack_panel.closed.connect(func() -> void: _backpack_panel.visible = false)
	_backpack_panel.eat_requested.connect(_on_backpack_eat)
	_backpack_panel.repair_requested.connect(_on_backpack_repair)
	_backpack_panel.save_requested.connect(func() -> void:
		SaveManager.save_game(GameState)
		_show_toast("Partita salvata!")
	)
	area.add_child(_backpack_panel)

	# Interactive Market Modals (Player Stall, Seed Shop, Blacksmith Repair)
	_market_modals = MarketModalsScript.new()
	_market_modals.state_updated.connect(func(msg: String) -> void:
		_refresh_state()
		if not msg.is_empty():
			_show_toast(msg)
	)
	area.add_child(_market_modals)

	# Temporary Creative Mode Modal (test catalog + helpers)
	_creative_modal = CreativeModalScript.new()
	_creative_modal.state_updated.connect(func(msg: String) -> void:
		_refresh_state()
		if not msg.is_empty():
			_show_toast(msg)
	)
	_creative_modal.sleep_requested.connect(func() -> void:
		GameState.advance_day(true)
		_refresh_state()
		_show_toast("Nuovo giorno! %s G.%d" % [GameState.time_weather.get_season_label(), GameState.time_weather.day_in_season])
	)
	_creative_modal.reset_requested.connect(func() -> void:
		SaveManager.delete_save()
		GameState.new_game()
		_refresh_state()
		_show_toast("Nuova partita avviata!")
	)
	area.add_child(_creative_modal)

	# Journal Modal (Abilita, Ordini, Almanacco, Borgo)
	_journal_modal = JournalModalScript.new()
	_journal_modal.state_updated.connect(func(msg: String) -> void:
		_refresh_state()
		if not msg.is_empty():
			_show_toast(msg)
	)
	area.add_child(_journal_modal)

	# Toast banner
	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast_panel.offset_left = 14
	_toast_panel.offset_right = -14
	_toast_panel.offset_top = 8
	_toast_panel.add_theme_stylebox_override("panel", StardewUI.make_wood_panel(12.0, 12.0, 8.0, 8.0))
	area.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.add_theme_font_size_override("font_size", 12)
	_toast_label.add_theme_color_override("font_color", StardewUI.INK_PRIMARY)
	_toast_panel.add_child(_toast_label)

	# Bottom compact bar
	var bottom := PanelContainer.new()
	bottom.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bottom.add_theme_stylebox_override("panel", StardewUI.make_wood_panel(10.0, 10.0, 10.0, 10.0))
	root_vbox.add_child(bottom)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	bottom.add_child(hbox)

	var bp_btn := _make_btn("Zaino", Color(0.48, 0.34, 0.20))
	bp_btn.pressed.connect(func() -> void:
		_dialog_panel.visible = false
		if _backpack_panel.visible:
			_backpack_panel.visible = false
		else:
			_backpack_panel.open_panel(GameState.inventory, GameState.crops_db)
	)
	hbox.add_child(bp_btn)

	var map_btn := _make_btn("Mappa Valle", Color(0.26, 0.52, 0.32))
	map_btn.pressed.connect(func() -> void: SceneManager.go_to("map"))
	hbox.add_child(map_btn)


func _build_radial_light_texture() -> Texture2D:
	return Lighting25DScript.build_radial_light_texture(128)


func _setup_25d_lighting(viewport_root: Node) -> void:
	_canvas_modulate = CanvasModulate.new()
	_canvas_modulate.color = Color(0.72, 0.76, 0.86, 1.0)
	viewport_root.add_child(_canvas_modulate)

	_sun_light = DirectionalLight2D.new()
	_sun_light.blend_mode = Light2D.BLEND_MODE_ADD
	_sun_light.color = Color(1.0, 0.92, 0.74, 1.0)
	_sun_light.energy = 0.68
	_sun_light.height = 0.42
	_sun_light.rotation = deg_to_rad(-38.0)
	viewport_root.add_child(_sun_light)

	_lights_root = Node2D.new()
	viewport_root.add_child(_lights_root)

	var radial_tex: Texture2D = _build_radial_light_texture()
	var t_px: float = VillageWorld.TILE

	# Warm Street Lanterns (plaza festoon corners, east/west quarters & lakeside park)
	_lantern_lights.clear()
	for lp: Vector2i in [
		Vector2i(13, 8), Vector2i(20, 8),
		Vector2i(13, 15), Vector2i(20, 15),
		Vector2i(6, 12), Vector2i(27, 12),
		Vector2i(12, 22), Vector2i(21, 22),
	]:
		var pl := PointLight2D.new()
		pl.texture = radial_tex
		pl.texture_scale = 0.92
		pl.position = Vector2((float(lp.x) + 0.5) * t_px, (float(lp.y) - 0.45) * t_px)
		pl.color = Color(1.0, 0.78, 0.38, 1.0)
		pl.energy = 0.25
		pl.height = 0.30
		pl.blend_mode = Light2D.BLEND_MODE_ADD
		_lights_root.add_child(pl)
		_lantern_lights.append(pl)

	# 4 Warm Cottage & Shop Window Glows (2 upper cottages + Seed Greenhouse + Wholesale Emporium)
	_window_lights.clear()
	for cp: Vector2 in [
		Vector2(4.0 * t_px, 4.9 * t_px),
		Vector2(20.0 * t_px, 4.9 * t_px),
		Vector2(20.0 * t_px, 9.8 * t_px),
		Vector2(20.0 * t_px, 16.8 * t_px),
	]:
		var wl := PointLight2D.new()
		wl.texture = radial_tex
		wl.texture_scale = 0.85
		wl.position = cp
		wl.color = Color(1.0, 0.74, 0.36, 1.0)
		wl.energy = 0.15
		wl.height = 0.26
		wl.blend_mode = Light2D.BLEND_MODE_ADD
		_lights_root.add_child(wl)
		_window_lights.append(wl)

	# Mastro Bruno's Blacksmith Forge Brazier (aligned with right open forge bay!)
	_forge_light = PointLight2D.new()
	_forge_light.texture = radial_tex
	_forge_light.texture_scale = 0.78
	_forge_light.position = Vector2(5.25 * t_px, 17.0 * t_px)
	_forge_light.color = Color(1.0, 0.50, 0.18, 1.0)
	_forge_light.energy = 0.80
	_forge_light.height = 0.24
	_forge_light.blend_mode = Light2D.BLEND_MODE_ADD
	_lights_root.add_child(_forge_light)

	# Player Market Stall warm counter lamp (highlights 3D crates & vegetables at dusk/night)
	_stall_light = PointLight2D.new()
	_stall_light.texture = radial_tex
	_stall_light.texture_scale = 0.82
	_stall_light.position = Vector2(4.5 * t_px, 9.5 * t_px)
	_stall_light.color = Color(1.0, 0.84, 0.50, 1.0)
	_stall_light.energy = 0.22
	_stall_light.height = 0.34
	_stall_light.blend_mode = Light2D.BLEND_MODE_ADD
	_lights_root.add_child(_stall_light)


func _update_25d_lighting() -> void:
	if _canvas_modulate == null or _sun_light == null:
		return
	var tw: TimeWeatherManager = GameState.time_weather
	var hour: float = 8.0
	if tw != null:
		hour = tw.minutes_of_day / 60.0

	var amb := Color(0.72, 0.76, 0.86, 1.0)
	var sun_col := Color(1.0, 0.92, 0.74, 1.0)
	var sun_energy: float = 0.68
	var sun_height: float = 0.42
	var sun_rot_deg: float = -38.0
	var lamp_base: float = 0.20
	var win_base: float = 0.12
	var phase_label: String = "Mattina"

	if hour < 10.5:
		# Crisp Golden Morning: warm low-east sun vs cool sky shadows
		amb = Color(0.68, 0.74, 0.86, 1.0)
		sun_col = Color(1.0, 0.88, 0.64, 1.0)
		sun_energy = 0.78
		sun_height = 0.28
		sun_rot_deg = -52.0
		lamp_base = 0.22
		win_base = 0.12
		phase_label = "Mattina"
	elif hour < 16.5:
		# Bright Midday: high crisp sun carving roof & awning normal maps
		amb = Color(0.74, 0.78, 0.86, 1.0)
		sun_col = Color(1.0, 0.96, 0.84, 1.0)
		sun_energy = 0.66
		sun_height = 0.56
		sun_rot_deg = -18.0
		lamp_base = 0.08
		win_base = 0.05
		phase_label = "Giorno"
	elif hour < 20.5:
		# Dramatic Eastward Sunset: low fiery orange sun + purple-indigo ambient + glowing lanterns!
		amb = Color(0.46, 0.40, 0.58, 1.0)
		sun_col = Color(1.0, 0.56, 0.26, 1.0)
		sun_energy = 0.92
		sun_height = 0.20
		sun_rot_deg = 54.0
		lamp_base = 0.95
		win_base = 0.75
		phase_label = "Tramonto"
	else:
		# Cozy Core-Keeper Night: deep indigo ambient + pale moonlight + warm pools of lantern light!
		amb = Color(0.22, 0.26, 0.42, 1.0)
		sun_col = Color(0.52, 0.68, 0.98, 1.0)
		sun_energy = 0.34
		sun_height = 0.38
		sun_rot_deg = 32.0
		lamp_base = 1.45
		win_base = 1.15
		phase_label = "Notte"

	_canvas_modulate.color = amb
	_sun_light.color = sun_col
	_sun_light.energy = sun_energy
	_sun_light.height = sun_height
	_sun_light.rotation = deg_to_rad(sun_rot_deg)

	var flicker: float = sin(_light_time * 5.2) * 0.05 + cos(_light_time * 8.7) * 0.03
	for i: int in range(_lantern_lights.size()):
		var lf: float = sin(_light_time * 4.5 + float(i) * 1.7) * 0.06
		_lantern_lights[i].energy = maxf(0.0, lamp_base + lf)
	for wl: PointLight2D in _window_lights:
		wl.energy = maxf(0.0, win_base + flicker * 0.5)
	if _forge_light != null:
		_forge_light.energy = (0.65 + lamp_base * 0.55) + sin(_light_time * 11.0) * 0.14
	if _stall_light != null:
		_stall_light.energy = maxf(0.12, lamp_base * 0.85 + flicker * 0.4)


func _make_btn(txt: String, bg: Color) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 36)
	var variant: String = "parchment"
	if bg.g > bg.r + 0.12:
		variant = "green"
	elif bg.r > bg.g + 0.18 and bg.g < 0.30:
		variant = "red"
	elif bg.r > 0.42 and bg.g > 0.28:
		variant = "gold"
	StardewUI.style_button(btn, variant, 12, 8.0, 4.0)
	return btn


func _process(delta: float) -> void:
	_light_time += delta
	if _world != null and _lights_root != null:
		var cam: Dictionary = _world.get_camera_transform_info()
		var sc: float = float(cam.get("scale", 2.0))
		_lights_root.position = cam.get("offset", Vector2.ZERO) as Vector2
		_lights_root.scale = Vector2(sc, sc)
	_update_25d_lighting()
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false


func _refresh_state() -> void:
	var tw: TimeWeatherManager = GameState.time_weather
	var sim: GridSimulation = GameState.get_active_field()
	_top_bar.update_state(tw, sim, GameState.coins, GameState.energy, GameState.max_energy, "Villaggio Lv.%d" % GameState.village_level)
	if tw != null:
		_world.daylight_tint = tw.get_daylight_modulate()
		_world.night_intensity = tw.get_night_intensity()
		_world.sun_shadow_params = tw.get_sun_shadow_params()
		_world.queue_redraw()
	_update_25d_lighting()


func _on_npc_interacted(npc: Dictionary) -> void:
	_dialog_title.text = str(npc.get("name", "Abitante"))
	_dialog_body.text = str(npc.get("dialogue", "Ciao!"))
	var role: String = str(npc.get("role", "villager"))
	if role == "seeds":
		_dialog_action_btn.text = "Apri Negozio Semi"
		_dialog_action_btn.visible = true
		_dialog_action_cb = func() -> void:
			_dialog_panel.visible = false
			_market_modals.open_seed_shop()
	elif role == "smith":
		_dialog_action_btn.text = "Apri Banco Riparazioni"
		_dialog_action_btn.visible = true
		_dialog_action_cb = func() -> void:
			_dialog_panel.visible = false
			_market_modals.open_smith()
	elif role == "wholesale":
		_dialog_action_btn.text = "Vendi Raccolti all'Ingrosso (80%)"
		_dialog_action_btn.visible = true
		_dialog_action_cb = func() -> void:
			_dialog_panel.visible = false
			_on_backpack_sell_wholesale()
	elif role == "mayor":
		if GameState.village_level < 2:
			var cost: int = ProgressionManager.VILLAGE_LV2_COST
			_dialog_body.text = "Borgo Lv. 1 — Investi %d € per costruire la Nuova Ala Sud-Est, la scalinata sul lago, i festoni in piazza e attirare nuovi clienti (+15%% Bancarella, -15%% Fabbro, +15%% Ordini)!" % cost
			_dialog_action_btn.text = "Potenzia Borgo a Lv. 2 (%d €)" % cost
			_dialog_action_btn.disabled = (GameState.coins < cost)
			_dialog_action_btn.visible = true
			_dialog_action_cb = func() -> void:
				var up_res: Dictionary = GameState.upgrade_village()
				if bool(up_res.get("ok", false)):
					_dialog_panel.visible = false
					_world.rebuild_for_village_level()
					_refresh_state()
					_show_toast("Borgo Fiorito (Lv. 2) costruito! Nuova ala sud-est e festoni sbloccati!")
				else:
					_show_toast("Servono %d € per ampliare il Borgo!" % cost)
		else:
			_dialog_body.text = "Il nostro Borgo Fiorito (Lv. 2) splende! La nuova ala sul lago e i festoni stanno attirando clienti da tutta la valle. (Prossimo progetto: Locanda al Lv. 3!)"
			_dialog_action_btn.visible = false
			_dialog_action_cb = Callable()
	else:
		_dialog_action_btn.visible = false
		_dialog_action_cb = Callable()
	if role != "mayor":
		_dialog_action_btn.disabled = false
	_dialog_panel.visible = true


func _on_stall_interacted(stall: Dictionary) -> void:
	var sid: String = str(stall.get("id", ""))
	_dialog_panel.visible = false
	if sid == "player_stall":
		_market_modals.open_stall()
	elif sid == "seed_stall":
		_market_modals.open_seed_shop()
	elif sid == "smith_stall":
		_market_modals.open_smith()
	else:
		_dialog_title.text = str(stall.get("name", "Bancarella"))
		_dialog_body.text = str(stall.get("desc", ""))
		_dialog_action_btn.text = "Vendi Raccolti all'Ingrosso (80%)"
		_dialog_action_btn.visible = true
		_dialog_action_cb = func() -> void:
			_dialog_panel.visible = false
			_on_backpack_sell_wholesale()
		_dialog_panel.visible = true


func _on_backpack_sell_wholesale() -> void:
	var res: Dictionary = GameState.inventory.sell_all_crops()
	var sold_count: int = int(res.get("sold_count", 0))
	var raw_earned: int = int(res.get("earned", 0))
	if sold_count <= 0:
		_show_toast("Nessun raccolto da vendere nello Zaino.")
		return
	var earned: int = maxi(1, int(round(float(raw_earned) * 0.80)))
	GameState.coins += earned
	GameState.record_coins_delta(earned)
	GameState.sync_state_to_field(GameState.get_active_field())
	SaveManager.save_game(GameState)
	_refresh_state()
	_show_toast("Venduti %d raccolti all'ingrosso (+%d €)!" % [sold_count, earned])


func _on_backpack_eat(container: String, index: int) -> void:
	var res: Dictionary = GameState.eat_item_from_slot(container, index)
	if bool(res.get("ok", false)):
		_backpack_panel.refresh(GameState.inventory, GameState.crops_db)
		_refresh_state()
		_show_toast("Mangiato %s (+%d Energia)!" % [str(res.get("name", "cibo")), int(res.get("energy_gained", 0))])
	elif str(res.get("reason", "")) == "energy_full":
		_show_toast("Energia gia al massimo!")


func _on_backpack_repair(container: String, index: int) -> void:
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


func _show_toast(msg: String) -> void:
	_toast_label.text = msg
	_toast_panel.visible = true
	_toast_timer = 3.2
