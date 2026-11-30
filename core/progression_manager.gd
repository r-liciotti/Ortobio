class_name ProgressionManager
extends RefCounted
## Pure v0.3d progression manager: Farmer XP & 6 Skills (with Lv.5 Talents),
## Weekly Order Board (zero expiry penalty), Village Lv.1->2 upgrade, and Almanac collection.

const MAX_SKILL_LEVEL := 5
const VILLAGE_LV2_COST := 350

const SKILL_ORDER: Array[String] = [
	"agilita",
	"destrezza",
	"resistenza",
	"agronomia",
	"selezione_semi",
	"commercio",
]

const SKILL_DEFS: Dictionary = {
	"agilita": {
		"name": "Agilita",
		"desc": "+6% velocita camminata per livello",
		"talent": "Passo Lesto (Lv.5): +15% velocita extra",
	},
	"destrezza": {
		"name": "Destrezza",
		"desc": "-10% usura attrezzi per livello",
		"talent": "Mani d'Oro (Lv.5): -25% costo riparazioni",
	},
	"resistenza": {
		"name": "Resistenza",
		"desc": "+10 Energia Max per livello",
		"talent": "Tempra Contadina (Lv.5): +20 Energia Max extra",
	},
	"agronomia": {
		"name": "Agronomia",
		"desc": "+6% velocita crescita colture per livello",
		"talent": "Pollice Verde (Lv.5): +12% crescita extra",
	},
	"selezione_semi": {
		"name": "Selezione Semi",
		"desc": "+6% probabilita +1 raccolto bonus",
		"talent": "Semi Antichi (Lv.5): +15% raccolto bonus extra",
	},
	"commercio": {
		"name": "Commercio",
		"desc": "+5% guadagno vendite mercato per livello",
		"talent": "Mercante Nato (Lv.5): +15% domanda clienti",
	},
}

const ORDER_VILLAGERS: Array[String] = [
	"Nonna Rosa",
	"Oste Beppe",
	"Mastro Bruno",
	"Gina del Borgo",
	"Nonno Piero",
]

var xp: int = 0
var level: int = 1
var skill_points: int = 0
var skills: Dictionary = {}
var harvested_totals: Dictionary = {}
var orders: Array[Dictionary] = []
var last_order_week: int = -1
var completed_orders_count: int = 0
var _next_order_id: int = 1


func _init() -> void:
	reset()


func reset() -> void:
	xp = 0
	level = 1
	skill_points = 0
	skills.clear()
	for sid: String in SKILL_ORDER:
		skills[sid] = 0
	harvested_totals.clear()
	orders.clear()
	last_order_week = -1
	completed_orders_count = 0
	_next_order_id = 1


func get_xp_for_next_level() -> int:
	return 60 + (level - 1) * 40


func add_xp(amount: int) -> Dictionary:
	if amount <= 0:
		return {"leveled_up": false, "level": level, "points_gained": 0}
	xp += amount
	var gained_pts: int = 0
	while xp >= get_xp_for_next_level():
		xp -= get_xp_for_next_level()
		level += 1
		skill_points += 1
		gained_pts += 1
	return {
		"leveled_up": gained_pts > 0,
		"level": level,
		"points_gained": gained_pts,
	}


func get_skill_level(skill_id: String) -> int:
	return clampi(int(skills.get(skill_id, 0)), 0, MAX_SKILL_LEVEL)


func has_talent(skill_id: String) -> bool:
	return get_skill_level(skill_id) >= MAX_SKILL_LEVEL


func spend_skill_point(skill_id: String) -> Dictionary:
	if not SKILL_DEFS.has(skill_id):
		return {"ok": false, "reason": "unknown_skill"}
	if skill_points <= 0:
		return {"ok": false, "reason": "no_points"}
	var cur: int = get_skill_level(skill_id)
	if cur >= MAX_SKILL_LEVEL:
		return {"ok": false, "reason": "max_level"}
	skills[skill_id] = cur + 1
	skill_points -= 1
	return {
		"ok": true,
		"skill_id": skill_id,
		"new_level": cur + 1,
		"talent_unlocked": (cur + 1) >= MAX_SKILL_LEVEL,
	}


func get_walk_speed_multiplier() -> float:
	var lv: int = get_skill_level("agilita")
	return 1.0 + float(lv) * 0.06 + (0.15 if has_talent("agilita") else 0.0)


func get_max_energy_bonus() -> int:
	var lv: int = get_skill_level("resistenza")
	return lv * 10 + (20 if has_talent("resistenza") else 0)


func get_growth_speed_multiplier() -> float:
	var lv: int = get_skill_level("agronomia")
	return 1.0 + float(lv) * 0.06 + (0.12 if has_talent("agronomia") else 0.0)


func get_bonus_harvest_chance() -> float:
	var lv: int = get_skill_level("selezione_semi")
	return float(lv) * 0.06 + (0.15 if has_talent("selezione_semi") else 0.0)


func get_sell_price_multiplier() -> float:
	var lv: int = get_skill_level("commercio")
	return 1.0 + float(lv) * 0.05


func get_repair_cost_multiplier(village_level: int = 1) -> float:
	var mult: float = 1.0
	if has_talent("destrezza"):
		mult *= 0.75
	if village_level >= 2:
		mult *= 0.85
	return mult


func get_tool_wear_skip_chance() -> float:
	return float(get_skill_level("destrezza")) * 0.10


func record_almanac_harvest(crop_id: String, qty: int) -> void:
	if crop_id.is_empty() or qty <= 0:
		return
	harvested_totals[crop_id] = int(harvested_totals.get(crop_id, 0)) + qty


func get_almanac_count(crop_id: String) -> int:
	return int(harvested_totals.get(crop_id, 0))


func ensure_weekly_orders(total_days: int, items_db: Dictionary, village_level: int = 1) -> void:
	var week_idx: int = maxi(0, (total_days - 1) / 7)
	if week_idx == last_order_week and not orders.is_empty():
		return
	last_order_week = week_idx
	orders.clear()

	var pool: Array[String] = ["ravanello", "pomodoro", "piselli", "cavolo_verza"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(week_idx * 9173 + 421)

	var reward_mult: float = 1.15 if village_level >= 2 else 1.0
	for i: int in range(3):
		var cid: String = pool[(week_idx + i + rng.randi_range(0, pool.size() - 1)) % pool.size()]
		var idef: Dictionary = items_db.get(cid, {})
		var base_price: int = int(idef.get("sell_price", 14))
		var qty: int = rng.randi_range(3, 6) if cid != "cavolo_verza" else rng.randi_range(2, 4)
		var reward_coins: int = int(round(float(base_price * qty) * 1.45 * reward_mult))
		var reward_xp: int = 25 + qty * 5
		var villager: String = ORDER_VILLAGERS[(week_idx + i) % ORDER_VILLAGERS.size()]
		orders.append({
			"id": _next_order_id,
			"villager": villager,
			"crop_id": cid,
			"qty": qty,
			"reward_coins": reward_coins,
			"reward_xp": reward_xp,
			"days_left": 7,
			"completed": false,
		})
		_next_order_id += 1


func tick_orders_day(total_days: int, items_db: Dictionary, village_level: int = 1) -> void:
	for ord: Dictionary in orders:
		if not bool(ord.get("completed", false)):
			ord["days_left"] = maxi(0, int(ord.get("days_left", 7)) - 1)
	ensure_weekly_orders(total_days, items_db, village_level)


func complete_order(order_id: int, inv: InventoryManager) -> Dictionary:
	if inv == null:
		return {"ok": false, "reason": "no_inventory"}
	for ord: Dictionary in orders:
		if int(ord.get("id", -1)) != order_id:
			continue
		if bool(ord.get("completed", false)):
			return {"ok": false, "reason": "already_completed"}
		var cid: String = str(ord.get("crop_id", ""))
		var qty: int = int(ord.get("qty", 1))
		if inv.get_total_item_count(cid) < qty:
			return {"ok": false, "reason": "not_enough_items", "need": qty}
		inv.remove_item(cid, qty)
		ord["completed"] = true
		completed_orders_count += 1
		var r_coins: int = int(ord.get("reward_coins", 50))
		var r_xp: int = int(ord.get("reward_xp", 30))
		var xp_res: Dictionary = add_xp(r_xp)
		return {
			"ok": true,
			"reward_coins": r_coins,
			"reward_xp": r_xp,
			"leveled_up": bool(xp_res.get("leveled_up", false)),
			"new_level": int(xp_res.get("level", level)),
		}
	return {"ok": false, "reason": "not_found"}


func to_dict() -> Dictionary:
	return {
		"xp": xp,
		"level": level,
		"skill_points": skill_points,
		"skills": skills.duplicate(true),
		"harvested_totals": harvested_totals.duplicate(true),
		"orders": orders.duplicate(true),
		"last_order_week": last_order_week,
		"completed_orders_count": completed_orders_count,
		"next_order_id": _next_order_id,
	}


func from_dict(data: Dictionary) -> void:
	reset()
	xp = maxi(0, int(data.get("xp", 0)))
	level = maxi(1, int(data.get("level", 1)))
	skill_points = maxi(0, int(data.get("skill_points", 0)))
	var raw_sk: Variant = data.get("skills", {})
	if raw_sk is Dictionary:
		for sid: String in SKILL_ORDER:
			skills[sid] = clampi(int((raw_sk as Dictionary).get(sid, 0)), 0, MAX_SKILL_LEVEL)
	var raw_ht: Variant = data.get("harvested_totals", {})
	if raw_ht is Dictionary:
		for k: Variant in (raw_ht as Dictionary).keys():
			harvested_totals[str(k)] = maxi(0, int((raw_ht as Dictionary)[k]))
	var raw_ord: Variant = data.get("orders", [])
	if raw_ord is Array:
		for entry: Variant in (raw_ord as Array):
			if entry is Dictionary:
				orders.append((entry as Dictionary).duplicate(true))
	last_order_week = int(data.get("last_order_week", -1))
	completed_orders_count = maxi(0, int(data.get("completed_orders_count", 0)))
	_next_order_id = maxi(1, int(data.get("next_order_id", orders.size() + 1)))
