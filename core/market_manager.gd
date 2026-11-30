class_name MarketManager
extends RefCounted
## Manages daily Village Demand & Supply, the player's upgradeable Market Stall & Crates,
## NPC buyer simulation, Seed Shop catalog, and anti-soft-lock emergency seeds.

const STALL_CRATE_COUNTS: Array[int] = [3, 5, 7, 9]
const STALL_UPGRADE_COSTS: Array[int] = [0, 180, 420, 800]
const CRATE_CAPACITIES: Array[int] = [6, 10, 15, 20]
const CRATE_UPGRADE_COSTS: Array[int] = [0, 140, 320, 620]

const DEMAND_MULTIPLIERS := {
	"low": 0.75,
	"normal": 1.0,
	"high": 1.3,
	"hot": 1.6,
}

const DEMAND_LABELS := {
	"low": "Bassa (0.75x)",
	"normal": "Normale (1.0x)",
	"high": "Alta (1.3x)",
	"hot": "Richiestissimo! (1.6x)",
}

const TRACKED_CROPS: Array[String] = ["ravanello", "pomodoro", "cavolo_verza", "piselli"]

var stall_level: int = 1
var crate_level: int = 1
var crates: Array[Dictionary] = []
var demand_by_crop: Dictionary = {}
var saturation_by_crop: Dictionary = {}

var _rng := RandomNumberGenerator.new()


func _init(seed_val: int = 0) -> void:
	if seed_val != 0:
		_rng.seed = seed_val
	else:
		_rng.randomize()
	reset_new_game()


func reset_new_game() -> void:
	stall_level = 1
	crate_level = 1
	crates.clear()
	_sync_crate_slots()
	saturation_by_crop.clear()
	for cid: String in TRACKED_CROPS:
		saturation_by_crop[cid] = 0
	roll_daily_demand()


func get_max_crates() -> int:
	return STALL_CRATE_COUNTS[clampi(stall_level - 1, 0, STALL_CRATE_COUNTS.size() - 1)]


func get_crate_capacity() -> int:
	return CRATE_CAPACITIES[clampi(crate_level - 1, 0, CRATE_CAPACITIES.size() - 1)]


func get_next_stall_upgrade_cost() -> int:
	if stall_level >= STALL_CRATE_COUNTS.size():
		return -1
	return STALL_UPGRADE_COSTS[stall_level]


func get_next_crate_upgrade_cost() -> int:
	if crate_level >= CRATE_CAPACITIES.size():
		return -1
	return CRATE_UPGRADE_COSTS[crate_level]


func _sync_crate_slots() -> void:
	var target: int = get_max_crates()
	while crates.size() < target:
		crates.append({})
	while crates.size() > target:
		crates.pop_back()


func upgrade_stall(coins: int) -> Dictionary:
	var cost: int = get_next_stall_upgrade_cost()
	if cost < 0:
		return {"ok": false, "reason": "max_level"}
	if coins < cost:
		return {"ok": false, "reason": "no_coins", "cost": cost}
	stall_level += 1
	_sync_crate_slots()
	return {"ok": true, "cost": cost, "stall_level": stall_level, "max_crates": get_max_crates()}


func upgrade_crates(coins: int) -> Dictionary:
	var cost: int = get_next_crate_upgrade_cost()
	if cost < 0:
		return {"ok": false, "reason": "max_level"}
	if coins < cost:
		return {"ok": false, "reason": "no_coins", "cost": cost}
	crate_level += 1
	return {"ok": true, "cost": cost, "crate_level": crate_level, "capacity": get_crate_capacity()}


func get_demand_tier(crop_id: String) -> String:
	return str(demand_by_crop.get(crop_id, "normal"))


func get_demand_multiplier(crop_id: String) -> float:
	var tier: String = get_demand_tier(crop_id)
	return float(DEMAND_MULTIPLIERS.get(tier, 1.0))


func get_demand_label(crop_id: String) -> String:
	var tier: String = get_demand_tier(crop_id)
	return str(DEMAND_LABELS.get(tier, "Normale (1.0x)"))


func get_sell_price(crop_id: String, items_db: Dictionary) -> int:
	var item_def: Dictionary = items_db.get(crop_id, {})
	var base_price: int = int(item_def.get("sell_price", 10))
	return maxi(1, int(round(float(base_price) * get_demand_multiplier(crop_id))))


func roll_daily_demand() -> void:
	## Rolls fresh daily demand tiers biased downward by recent saturation (rewards crop rotation!).
	demand_by_crop.clear()
	var hot_assigned: bool = false
	for cid: String in TRACKED_CROPS:
		var sat: int = maxi(0, int(saturation_by_crop.get(cid, 0)) - 6)
		saturation_by_crop[cid] = sat
		var roll: float = _rng.randf()
		var tier: String = "normal"
		if sat >= 14:
			tier = "low" if roll < 0.72 else "normal"
		elif sat >= 6:
			if roll < 0.35:
				tier = "low"
			elif roll < 0.85:
				tier = "normal"
			else:
				tier = "high"
		else:
			if roll < 0.14:
				tier = "low"
			elif roll < 0.56:
				tier = "normal"
			elif roll < 0.84:
				tier = "high"
			else:
				tier = "hot"
				hot_assigned = true
		demand_by_crop[cid] = tier

	# Guarantee at least 1 high/hot opportunity each day so the market always feels exciting
	if not hot_assigned and not TRACKED_CROPS.is_empty():
		var pick: String = TRACKED_CROPS[_rng.randi() % TRACKED_CROPS.size()]
		if int(saturation_by_crop.get(pick, 0)) < 12:
			demand_by_crop[pick] = "hot"


func stock_crate_from_slot(crate_idx: int, inv: InventoryManager, container: String, slot_idx: int) -> Dictionary:
	if crate_idx < 0 or crate_idx >= crates.size() or inv == null:
		return {"ok": false, "reason": "invalid_crate"}
	var slot: Dictionary = inv.get_slot(container, slot_idx)
	if slot.is_empty():
		return {"ok": false, "reason": "empty_slot"}
	var item_id: String = str(slot.get("item_id", ""))
	var item_def: Dictionary = inv.items_db.get(item_id, {})
	if str(item_def.get("category", "")) != "crop":
		return {"ok": false, "reason": "not_a_crop"}

	var cap: int = get_crate_capacity()
	var crate: Dictionary = crates[crate_idx]
	var cur_qty: int = int(crate.get("qty", 0))
	if not crate.is_empty() and str(crate.get("item_id", "")) != item_id:
		return {"ok": false, "reason": "different_item"}
	var space: int = cap - cur_qty
	if space <= 0:
		return {"ok": false, "reason": "crate_full"}

	var avail: int = int(slot.get("qty", 0))
	var move_qty: int = mini(space, avail)
	if move_qty <= 0 or not inv.consume_from_slot(container, slot_idx, move_qty):
		return {"ok": false, "reason": "consume_failed"}

	var days_left: int = int(slot.get("days_left", int(item_def.get("shelf_life_days", 6))))
	if crate.is_empty():
		crates[crate_idx] = {
			"item_id": item_id,
			"qty": move_qty,
			"days_left": days_left,
		}
	else:
		crate["qty"] = cur_qty + move_qty
		crate["days_left"] = mini(int(crate.get("days_left", days_left)), days_left)
	return {"ok": true, "item_id": item_id, "moved": move_qty}


func withdraw_crate(crate_idx: int, inv: InventoryManager) -> Dictionary:
	if crate_idx < 0 or crate_idx >= crates.size() or inv == null:
		return {"ok": false, "reason": "invalid_crate"}
	var crate: Dictionary = crates[crate_idx]
	if crate.is_empty():
		return {"ok": false, "reason": "empty_crate"}
	var item_id: String = str(crate.get("item_id", ""))
	var qty: int = int(crate.get("qty", 0))
	var days_left: int = int(crate.get("days_left", -1))
	var added: int = inv.add_item(item_id, qty, days_left)
	if added <= 0:
		return {"ok": false, "reason": "inventory_full"}
	if added >= qty:
		crates[crate_idx] = {}
	else:
		crate["qty"] = qty - added
	return {"ok": true, "item_id": item_id, "returned": added}


func buy_one_live_from_stall(items_db: Dictionary) -> Dictionary:
	## Called when a strolling villager NPC visits the player's stocked stall live in VillageScreen!
	var stocked_indices: Array[int] = []
	for i: int in range(crates.size()):
		if not crates[i].is_empty() and int(crates[i].get("qty", 0)) > 0:
			stocked_indices.append(i)
	if stocked_indices.is_empty():
		return {"ok": false}

	var pick_idx: int = stocked_indices[_rng.randi() % stocked_indices.size()]
	var crate: Dictionary = crates[pick_idx]
	var item_id: String = str(crate.get("item_id", ""))
	var cur_qty: int = int(crate.get("qty", 0))
	var tier: String = get_demand_tier(item_id)
	var buy_qty: int = mini(cur_qty, 2 if (tier == "hot" or tier == "high") else 1)
	var unit_price: int = get_sell_price(item_id, items_db)
	var earned: int = buy_qty * unit_price

	if buy_qty >= cur_qty:
		crates[pick_idx] = {}
	else:
		crate["qty"] = cur_qty - buy_qty
	saturation_by_crop[item_id] = int(saturation_by_crop.get(item_id, 0)) + buy_qty

	var item_def: Dictionary = items_db.get(item_id, {})
	return {
		"ok": true,
		"item_id": item_id,
		"name": str(item_def.get("name", item_id)),
		"qty": buy_qty,
		"earned": earned,
	}


func simulate_end_of_day_sales(items_db: Dictionary, inv: InventoryManager) -> Dictionary:
	## Processes remaining NPC purchases on stocked crates at night, ticks crate freshness, and rolls tomorrow's demand.
	var total_earned: int = 0
	var total_sold: int = 0
	var sold_by_item: Dictionary = {}
	var expired_total: int = 0

	for i: int in range(crates.size()):
		var crate: Dictionary = crates[i]
		if crate.is_empty():
			continue
		var item_id: String = str(crate.get("item_id", ""))
		var qty: int = int(crate.get("qty", 0))
		if qty <= 0:
			crates[i] = {}
			continue
		var tier: String = get_demand_tier(item_id)
		var sell_ratio: float = 0.55
		match tier:
			"hot": sell_ratio = _rng.randf_range(0.85, 1.0)
			"high": sell_ratio = _rng.randf_range(0.65, 0.90)
			"normal": sell_ratio = _rng.randf_range(0.40, 0.70)
			"low": sell_ratio = _rng.randf_range(0.15, 0.35)
		var sold_qty: int = clampi(int(ceil(float(qty) * sell_ratio)), 0, qty)
		if sold_qty > 0:
			var unit_price: int = get_sell_price(item_id, items_db)
			total_earned += sold_qty * unit_price
			total_sold += sold_qty
			sold_by_item[item_id] = int(sold_by_item.get(item_id, 0)) + sold_qty
			saturation_by_crop[item_id] = int(saturation_by_crop.get(item_id, 0)) + sold_qty
			qty -= sold_qty

		if qty <= 0:
			crates[i] = {}
		else:
			crate["qty"] = qty
			# Higher crate levels (Lv. 3+) slow spoilage by 50%
			var decay: int = 1 if crate_level < 3 or (_rng.randf() < 0.5) else 0
			var days_left: int = int(crate.get("days_left", 5)) - decay
			if days_left <= 0:
				expired_total += qty
				crates[i] = {}
			else:
				crate["days_left"] = days_left

	if expired_total > 0 and inv != null and items_db.has("scarti_vegetali"):
		inv.add_item("scarti_vegetali", expired_total)

	roll_daily_demand()
	return {
		"stall_earned": total_earned,
		"stall_sold": total_sold,
		"sold_by_item": sold_by_item,
		"crate_expired": expired_total,
	}


func get_total_stocked_items() -> int:
	var tot: int = 0
	for c: Dictionary in crates:
		tot += int(c.get("qty", 0))
	return tot


func get_seed_shop_catalog(crops_db: Dictionary) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for cid: String in ["ravanello", "piselli", "pomodoro", "cavolo_verza", "trifoglio"]:
		var cdef: Dictionary = crops_db.get(cid, {})
		if cdef.is_empty():
			continue
		list.append({
			"item_id": "seed_" + cid,
			"name": "Semi " + str(cdef.get("name", cid)),
			"price": int(cdef.get("seed_price", 10)),
			"seasons": cdef.get("ideal_seasons", []),
		})
	list.append({
		"item_id": "compost",
		"name": "Compost (+N/P/K)",
		"price": 12,
		"seasons": ["primavera", "estate", "autunno", "inverno"],
	})
	list.append({
		"item_id": "concime_n",
		"name": "Concime Foglie (+40 N)",
		"price": 14,
		"seasons": ["primavera", "estate", "autunno", "inverno"],
	})
	list.append({
		"item_id": "concime_p",
		"name": "Concime Radici (+40 P)",
		"price": 14,
		"seasons": ["primavera", "estate", "autunno", "inverno"],
	})
	list.append({
		"item_id": "concime_k",
		"name": "Concime Frutti (+40 K)",
		"price": 14,
		"seasons": ["primavera", "estate", "autunno", "inverno"],
	})
	list.append({
		"item_id": "telo_tnt",
		"name": "Telo TNT (Anti-Gelo +4.5°)",
		"price": 22,
		"seasons": ["primavera", "estate", "autunno", "inverno"],
	})
	list.append({
		"item_id": "campana_vetro",
		"name": "Campana Vetro Lv.1 (+7° / +15%)",
		"price": 38,
		"seasons": ["primavera", "estate", "autunno", "inverno"],
	})
	list.append({
		"item_id": "campana_rinforzata",
		"name": "Campana Ferro Lv.2 (+11° / +25%)",
		"price": 75,
		"seasons": ["primavera", "estate", "autunno", "inverno"],
	})
	list.append({
		"item_id": "serra_termica",
		"name": "Serra Termica Lv.3 (+16° / +35%)",
		"price": 140,
		"seasons": ["primavera", "estate", "autunno", "inverno"],
	})
	list.append({
		"item_id": "irrigatore_base",
		"name": "Irrigatore Croce Lv.1 (4+1)",
		"price": 45,
		"seasons": ["primavera", "estate", "autunno", "inverno"],
	})
	list.append({
		"item_id": "irrigatore_qualita",
		"name": "Irrigatore 3x3 Lv.2 (8+1)",
		"price": 95,
		"seasons": ["primavera", "estate", "autunno", "inverno"],
	})
	list.append({
		"item_id": "irrigatore_pro",
		"name": "Irrigatore 5x5 Lv.3 (24+1)",
		"price": 190,
		"seasons": ["primavera", "estate", "autunno", "inverno"],
	})
	return list


func is_soft_locked(coins: int, inv: InventoryManager, field: GridSimulation) -> bool:
	if coins >= 8 or inv == null:
		return false
	if get_total_stocked_items() > 0:
		return false
	for cname: String in ["hotbar", "backpack"]:
		var sz: int = InventoryManager.HOTBAR_SIZE if cname == "hotbar" else InventoryManager.BACKPACK_SIZE
		for i: int in range(sz):
			var s: Dictionary = inv.get_slot(cname, i)
			if s.is_empty():
				continue
			var idef: Dictionary = inv.items_db.get(str(s.get("item_id", "")), {})
			var cat: String = str(idef.get("category", ""))
			if cat == "seed" or cat == "crop":
				return false
	if field != null:
		for cell: Dictionary in field.cells:
			var crop: Dictionary = cell.get("crop", {})
			if not crop.is_empty() and not bool(crop.get("withered", false)):
				return false
	return true


func to_dict() -> Dictionary:
	var c_out: Array[Dictionary] = []
	for c: Dictionary in crates:
		c_out.append({} if c.is_empty() else c.duplicate(true))
	return {
		"stall_level": stall_level,
		"crate_level": crate_level,
		"crates": c_out,
		"demand_by_crop": demand_by_crop.duplicate(true),
		"saturation_by_crop": saturation_by_crop.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	stall_level = clampi(int(data.get("stall_level", 1)), 1, STALL_CRATE_COUNTS.size())
	crate_level = clampi(int(data.get("crate_level", 1)), 1, CRATE_CAPACITIES.size())
	crates.clear()
	var raw_c: Variant = data.get("crates", [])
	if raw_c is Array:
		for entry: Variant in (raw_c as Array):
			if entry is Dictionary and not (entry as Dictionary).is_empty():
				crates.append((entry as Dictionary).duplicate(true))
			else:
				crates.append({})
	_sync_crate_slots()

	demand_by_crop.clear()
	var raw_d: Variant = data.get("demand_by_crop", {})
	if raw_d is Dictionary and not (raw_d as Dictionary).is_empty():
		for k: Variant in (raw_d as Dictionary).keys():
			demand_by_crop[str(k)] = str((raw_d as Dictionary)[k])
	else:
		roll_daily_demand()

	saturation_by_crop.clear()
	var raw_s: Variant = data.get("saturation_by_crop", {})
	if raw_s is Dictionary:
		for k: Variant in (raw_s as Dictionary).keys():
			saturation_by_crop[str(k)] = maxi(0, int((raw_s as Dictionary)[k]))
