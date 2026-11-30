extends Node
## Autoload GameState: central persistent state for time/weather, fields, inventory, market, and progression.

const MarketManagerScript := preload("res://core/market_manager.gd")
const ProgressionManagerScript := preload("res://core/progression_manager.gd")

signal state_changed
signal day_advanced(summary: Dictionary)

var balance_config: Dictionary = {}
var crops_db: Dictionary = {}
var items_db: Dictionary = {}

var time_weather: TimeWeatherManager
var fields: Dictionary = {}
var active_field_id: String = "field_1"
var inventory: InventoryManager
var market: MarketManagerScript
var progression: ProgressionManagerScript

var coins: int = 150
var energy: int = 100
var max_energy: int = 100

var village_level: int = 1
var farmer_xp: int = 0
var farmer_level: int = 1
var skill_points: int = 0
var selected_hotbar_index: int = 0

# Daily summary trackers (reset on advance_day)
var day_harvested: Dictionary = {}
var day_sold_coins: int = 0
var day_spent_coins: int = 0
var day_eaten_count: int = 0
var last_day_summary: Dictionary = {}


func _ready() -> void:
	_ensure_data_loaded()
	var save_mgr: Node = _get_save_manager()
	if save_mgr != null and bool(save_mgr.call("has_save")):
		if bool(save_mgr.call("load_game", self)):
			return
	new_game()


func _ensure_data_loaded() -> void:
	if balance_config.is_empty():
		balance_config = DataLoader.load_balance_config()
	if crops_db.is_empty():
		crops_db = DataLoader.load_crops()
	if items_db.is_empty():
		items_db = DataLoader.load_items()


func _get_save_manager() -> Node:
	if is_inside_tree():
		return get_node_or_null("/root/SaveManager")
	return null


func new_game() -> void:
	_ensure_data_loaded()
	var energy_cfg: Dictionary = balance_config.get("energy", {})
	var econ_cfg: Dictionary = balance_config.get("economy", {})
	max_energy = maxi(1, int(energy_cfg.get("max_energy", 100)))
	energy = max_energy
	coins = int(econ_cfg.get("starting_coins", 150))

	village_level = 1
	farmer_xp = 0
	farmer_level = 1
	skill_points = 0
	selected_hotbar_index = 0
	active_field_id = "field_1"
	day_harvested.clear()
	day_sold_coins = 0
	day_spent_coins = 0
	day_eaten_count = 0
	last_day_summary.clear()

	time_weather = TimeWeatherManager.new(balance_config)
	fields.clear()
	var field_1 := GridSimulation.new(balance_config, crops_db)
	sync_state_to_field(field_1)
	fields["field_1"] = field_1

	inventory = InventoryManager.new(items_db)
	inventory.setup_starter_inventory()
	market = MarketManagerScript.new()
	progression = ProgressionManagerScript.new()
	progression.ensure_weekly_orders(time_weather.get_total_day_number(), items_db, village_level)
	_sync_progression_mirrors()
	state_changed.emit()


func get_active_field() -> GridSimulation:
	if fields.has(active_field_id):
		var active_raw: Variant = fields[active_field_id]
		if active_raw is GridSimulation:
			return active_raw
	for key: Variant in fields.keys():
		var raw_field: Variant = fields[key]
		if raw_field is GridSimulation:
			active_field_id = str(key)
			return raw_field
	return null


func sync_field_resources_to_state(field: GridSimulation) -> void:
	if field == null:
		return
	energy = clampi(field.energy, 0, max_energy)
	coins = field.coins
	for key: Variant in fields.keys():
		var raw_other: Variant = fields[key]
		if raw_other is GridSimulation and raw_other != field:
			sync_state_to_field(raw_other)
	state_changed.emit()


func sync_state_to_field(field: GridSimulation) -> void:
	if field == null:
		return
	field.max_energy = max_energy
	field.energy = clampi(energy, 0, max_energy)
	field.coins = coins


func record_harvest(crop_id: String, qty: int) -> void:
	if crop_id.is_empty() or qty <= 0:
		return
	day_harvested[crop_id] = int(day_harvested.get(crop_id, 0)) + qty
	if progression != null:
		progression.record_almanac_harvest(crop_id, qty)
		add_xp(qty * 4)


func _sync_progression_mirrors() -> void:
	if progression == null:
		return
	farmer_xp = progression.xp
	farmer_level = progression.level
	skill_points = progression.skill_points
	var base_e: int = maxi(1, int(balance_config.get("energy", {}).get("max_energy", 100)))
	max_energy = base_e + progression.get_max_energy_bonus()
	energy = clampi(energy, 0, max_energy)


func add_xp(amount: int) -> Dictionary:
	if progression == null:
		progression = ProgressionManagerScript.new()
	var res: Dictionary = progression.add_xp(amount)
	_sync_progression_mirrors()
	state_changed.emit()
	return res


func spend_skill_point(skill_id: String) -> Dictionary:
	if progression == null:
		progression = ProgressionManagerScript.new()
	var prev_max_e: int = max_energy
	var res: Dictionary = progression.spend_skill_point(skill_id)
	if bool(res.get("ok", false)):
		_sync_progression_mirrors()
		if max_energy > prev_max_e:
			energy = mini(max_energy, energy + (max_energy - prev_max_e))
		var field: GridSimulation = get_active_field()
		if field != null:
			sync_state_to_field(field)
		state_changed.emit()
	return res


func complete_order(order_id: int) -> Dictionary:
	if progression == null or inventory == null:
		return {"ok": false, "reason": "not_ready"}
	var res: Dictionary = progression.complete_order(order_id, inventory)
	if bool(res.get("ok", false)):
		var r_coins: int = int(res.get("reward_coins", 0))
		coins += r_coins
		record_coins_delta(r_coins)
		_sync_progression_mirrors()
		var field: GridSimulation = get_active_field()
		if field != null:
			sync_state_to_field(field)
		var save_mgr: Node = _get_save_manager()
		if save_mgr != null:
			save_mgr.call("save_game", self)
		state_changed.emit()
	return res


func upgrade_village() -> Dictionary:
	if village_level >= 2:
		return {"ok": false, "reason": "max_level"}
	var cost: int = ProgressionManagerScript.VILLAGE_LV2_COST
	if coins < cost:
		return {"ok": false, "reason": "no_coins", "cost": cost}
	coins -= cost
	record_coins_delta(-cost)
	village_level = 2
	var field: GridSimulation = get_active_field()
	if field != null:
		sync_state_to_field(field)
	var save_mgr: Node = _get_save_manager()
	if save_mgr != null:
		save_mgr.call("save_game", self)
	state_changed.emit()
	return {"ok": true, "village_level": village_level, "cost": cost}


func record_coins_delta(delta: int) -> void:
	if delta > 0:
		day_sold_coins += delta
	elif delta < 0:
		day_spent_coins += -delta


func eat_item_from_slot(container: String, index: int) -> Dictionary:
	if inventory == null:
		return {"ok": false, "reason": "no_inventory"}
	if energy >= max_energy:
		return {"ok": false, "reason": "energy_full"}
	var res: Dictionary = inventory.eat_from_slot(container, index)
	if not bool(res.get("ok", false)):
		return res
	var restore: int = int(res.get("energy_restore", 0))
	var before: int = energy
	energy = clampi(energy + restore, 0, max_energy)
	var gained: int = energy - before
	day_eaten_count += 1
	var field: GridSimulation = get_active_field()
	if field != null:
		sync_state_to_field(field)
	state_changed.emit()
	res["energy_gained"] = gained
	res["energy"] = energy
	res["max_energy"] = max_energy
	return res


func advance_day(auto_save: bool = true) -> Dictionary:
	_ensure_data_loaded()
	if time_weather == null:
		time_weather = TimeWeatherManager.new(balance_config)
	if inventory == null:
		inventory = InventoryManager.new(items_db)
	if market == null:
		market = MarketManagerScript.new()
	if progression == null:
		progression = ProgressionManagerScript.new()

	var stall_res: Dictionary = market.simulate_end_of_day_sales(items_db, inventory)
	var raw_stall_earned: int = int(stall_res.get("stall_earned", 0))
	var comm_mult: float = progression.get_sell_price_multiplier() * (1.15 if village_level >= 2 else 1.0)
	var stall_earned: int = int(round(float(raw_stall_earned) * comm_mult)) if raw_stall_earned > 0 else 0
	var stall_sold: int = int(stall_res.get("stall_sold", 0))
	if stall_earned > 0:
		coins += stall_earned
		record_coins_delta(stall_earned)
		add_xp(maxi(2, stall_sold * 2))

	var prev_date: Dictionary = {
		"year": time_weather.year,
		"season": time_weather.get_season_id(),
		"season_label": time_weather.get_season_label(),
		"season_short": time_weather.get_season_short(),
		"day": time_weather.day_in_season,
	}
	var harvested_snapshot: Dictionary = day_harvested.duplicate(true)
	var sold_snapshot: int = day_sold_coins
	var spent_snapshot: int = day_spent_coins
	var eaten_snapshot: int = day_eaten_count

	var weather: Dictionary = time_weather.advance_day()
	energy = max_energy

	var total_grown: int = 0
	var total_ready: int = 0
	var total_stressed: int = 0
	var total_withered: int = 0
	var field_summaries: Dictionary = {}

	var growth_mult: float = progression.get_growth_speed_multiplier() if progression != null else 1.0
	for key: Variant in fields.keys():
		var raw_field: Variant = fields[key]
		if raw_field is GridSimulation:
			var field: GridSimulation = raw_field
			sync_state_to_field(field)
			var f_sum: Dictionary = field.simulate_day_step(weather, growth_mult)
			field_summaries[str(key)] = f_sum
			total_grown += int(f_sum.get("crops_grown", 0))
			total_ready += int(f_sum.get("crops_ready", 0))
			total_stressed += int(f_sum.get("crops_stressed", 0))
			total_withered += int(f_sum.get("crops_withered", 0))

	var freshness: Dictionary = inventory.tick_freshness()
	if progression != null:
		progression.tick_orders_day(time_weather.get_total_day_number(), items_db, village_level)

	day_harvested.clear()
	day_sold_coins = 0
	day_spent_coins = 0
	day_eaten_count = 0

	var summary: Dictionary = {
		"previous_date": prev_date,
		"weather": weather,
		"tomorrow_weather": time_weather.get_tomorrow_weather_snapshot(),
		"harvested": harvested_snapshot,
		"sold_coins": sold_snapshot,
		"stall_earned": stall_earned,
		"stall_sold": stall_sold,
		"spent_coins": spent_snapshot,
		"net_coins": sold_snapshot - spent_snapshot,
		"coins_total": coins,
		"eaten_count": eaten_snapshot,
		"crops_grown": total_grown,
		"crops_ready": total_ready,
		"crops_stressed": total_stressed,
		"crops_withered": total_withered,
		"expired_count": int(freshness.get("expired_count", 0)) + int(stall_res.get("crate_expired", 0)),
		"expired_items": freshness.get("expired_items", []),
		"field_summaries": field_summaries,
		"saved": false,
	}

	if auto_save:
		var save_mgr: Node = _get_save_manager()
		if save_mgr != null:
			summary["saved"] = bool(save_mgr.call("save_game", self))

	last_day_summary = summary.duplicate(true)
	day_advanced.emit(summary)
	state_changed.emit()
	return summary


func to_dict() -> Dictionary:
	if progression != null:
		progression.xp = farmer_xp
		progression.level = farmer_level
		progression.skill_points = skill_points
	var fields_data: Dictionary = {}
	for key: Variant in fields.keys():
		var raw_field: Variant = fields[key]
		if raw_field is GridSimulation:
			var field: GridSimulation = raw_field
			fields_data[str(key)] = field.to_dict()

	return {
		"active_field_id": active_field_id,
		"coins": coins,
		"energy": energy,
		"max_energy": max_energy,
		"village_level": village_level,
		"farmer_xp": farmer_xp,
		"farmer_level": farmer_level,
		"skill_points": skill_points,
		"selected_hotbar_index": selected_hotbar_index,
		"day_harvested": day_harvested.duplicate(true),
		"day_sold_coins": day_sold_coins,
		"day_spent_coins": day_spent_coins,
		"day_eaten_count": day_eaten_count,
		"time_weather": time_weather.to_dict() if time_weather != null else {},
		"inventory": inventory.to_dict() if inventory != null else {},
		"market": market.to_dict() if market != null else {},
		"progression": progression.to_dict() if progression != null else {},
		"fields": fields_data,
	}


func from_dict(data: Dictionary) -> void:
	_ensure_data_loaded()
	var energy_cfg: Dictionary = balance_config.get("energy", {})
	var econ_cfg: Dictionary = balance_config.get("economy", {})
	var default_max_e: int = int(energy_cfg.get("max_energy", 100))
	var default_coins: int = int(econ_cfg.get("starting_coins", 150))

	max_energy = maxi(1, int(data.get("max_energy", default_max_e)))
	energy = clampi(int(data.get("energy", max_energy)), 0, max_energy)
	coins = int(data.get("coins", default_coins))
	village_level = maxi(1, int(data.get("village_level", 1)))
	farmer_xp = maxi(0, int(data.get("farmer_xp", 0)))
	farmer_level = maxi(1, int(data.get("farmer_level", 1)))
	skill_points = maxi(0, int(data.get("skill_points", 0)))
	selected_hotbar_index = clampi(int(data.get("selected_hotbar_index", 0)), 0, InventoryManager.HOTBAR_SIZE - 1)
	active_field_id = str(data.get("active_field_id", "field_1"))
	day_harvested.clear()
	var raw_dh: Variant = data.get("day_harvested", {})
	if raw_dh is Dictionary:
		for k: Variant in (raw_dh as Dictionary).keys():
			day_harvested[str(k)] = maxi(0, int((raw_dh as Dictionary)[k]))
	day_sold_coins = maxi(0, int(data.get("day_sold_coins", 0)))
	day_spent_coins = maxi(0, int(data.get("day_spent_coins", 0)))
	day_eaten_count = maxi(0, int(data.get("day_eaten_count", 0)))
	last_day_summary.clear()

	time_weather = TimeWeatherManager.new(balance_config)
	var raw_tw: Variant = data.get("time_weather", {})
	if raw_tw is Dictionary:
		var tw_dict: Dictionary = raw_tw
		if not tw_dict.is_empty():
			time_weather.from_dict(tw_dict)

	inventory = InventoryManager.new(items_db)
	var raw_inv: Variant = data.get("inventory", {})
	if raw_inv is Dictionary:
		var inv_dict: Dictionary = raw_inv
		if not inv_dict.is_empty():
			inventory.from_dict(inv_dict)
		else:
			inventory.setup_starter_inventory()
	else:
		inventory.setup_starter_inventory()

	market = MarketManagerScript.new()
	var raw_mkt: Variant = data.get("market", {})
	if raw_mkt is Dictionary and not (raw_mkt as Dictionary).is_empty():
		market.from_dict(raw_mkt as Dictionary)

	progression = ProgressionManagerScript.new()
	var raw_prog: Variant = data.get("progression", {})
	if raw_prog is Dictionary and not (raw_prog as Dictionary).is_empty():
		progression.from_dict(raw_prog as Dictionary)
	else:
		progression.xp = farmer_xp
		progression.level = farmer_level
		progression.skill_points = skill_points
	progression.ensure_weekly_orders(time_weather.get_total_day_number(), items_db, village_level)
	_sync_progression_mirrors()

	fields.clear()
	var raw_fields: Variant = data.get("fields", {})
	if raw_fields is Dictionary:
		var fields_dict: Dictionary = raw_fields
		for key: Variant in fields_dict.keys():
			var raw_f: Variant = fields_dict[key]
			if raw_f is Dictionary:
				var f_dict: Dictionary = raw_f
				var sim := GridSimulation.new(balance_config, crops_db)
				sim.from_dict(f_dict)
				sync_state_to_field(sim)
				fields[str(key)] = sim

	if fields.is_empty():
		var fallback := GridSimulation.new(balance_config, crops_db)
		sync_state_to_field(fallback)
		fields["field_1"] = fallback

	if not fields.has(active_field_id):
		active_field_id = str(fields.keys()[0])

	state_changed.emit()
