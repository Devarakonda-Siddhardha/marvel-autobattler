extends Node

## Central Auto-Chess / TFT game state machine, economy, shop, bench, board,
## 3-of-a-kind auto-merge, and synergy calculator.
## Autoloaded as `GameManager`.

enum Phase {
	MENU,
	PREP,
	COMBAT,
	ROUND_END,
	VICTORY,
	GAME_OVER,
}

const BOARD_COLS: int = 6
const BOARD_ROWS: int = 6
const PLAYER_MAX_ROW: int = 2 ## Player places units on rows 0..2; enemies spawn on rows 3..5
const BENCH_SIZE: int = 8
const SHOP_SIZE: int = 5
const MAX_LEVEL: int = 9
const MAX_ROUNDS: int = 12
const REROLL_COST: int = 2
const XP_COST: int = 4
const XP_PER_BUY: int = 4
const ROUND_END_DELAY: float = 2.4

signal phase_changed(new_phase: int)
signal economy_changed(gold: int, level: int, xp: int, xp_needed: int, player_hp: int)
signal round_changed(round_num: int, wave_data: Dictionary)
signal shop_updated(shop_slots: Array, locked: bool)
signal bench_updated(bench: Array)
signal board_updated(board: Dictionary)
signal synergies_updated(active_synergies: Dictionary)
signal unit_merged(unit_inst: Dictionary, new_star: int)
signal combat_requested(player_units: Array, enemy_units: Array, player_synergies: Dictionary)
signal round_ended(player_won: bool, damage_taken: int, gold_earned: Dictionary)
signal game_over(victory: bool, final_round: int)
signal combat_speed_changed(speed: float)
signal notification_pushed(text: String, color: Color)

var phase: Phase = Phase.MENU
var round_num: int = 1
var gold: int = 10
var player_hp: int = 100
var max_player_hp: int = 100
var level: int = 2
var xp: int = 0
var win_streak: int = 0
var loss_streak: int = 0
var shop_locked: bool = false
var combat_speed: float = 1.0

var shop_slots: Array = [] ## Size 5: String unit_id or ""
var bench: Array = [] ## Size 8: Dictionary unit instance or null
var board: Dictionary = {} ## Vector2i(col, row) -> Dictionary unit instance
var active_synergies: Dictionary = {} ## trait_id -> {count, tier, threshold, next_threshold, bonus}

var _next_uid: int = 1
var _round_end_timer: float = 0.0

# Ranked Cross-Platform PvP State
var is_ranked_mode: bool = false
var ranked_match_id: String = ""
var ranked_match_data: Dictionary = {}
var ranked_opponent_info: Dictionary = {}
var ranked_round_wins: int = 0
var ranked_opp_wins: int = 0
var ranked_pending_enemy_board: Array = []
var ranked_waiting_sync: bool = false


func _ready() -> void:
	_init_empty_containers()


func _process(delta: float) -> void:
	if phase == Phase.ROUND_END and _round_end_timer > 0.0:
		_round_end_timer -= delta
		if _round_end_timer <= 0.0:
			advance_to_next_round()


func _init_empty_containers() -> void:
	shop_slots.clear()
	for i in range(SHOP_SIZE):
		shop_slots.append("")
	bench.clear()
	for i in range(BENCH_SIZE):
		bench.append(null)
	board.clear()
	active_synergies.clear()


func get_board_snapshot() -> Array:
	var out: Array = []
	for pos in board.keys():
		var inst: Dictionary = board[pos]
		out.append({
			"id": String(inst.get("id", "")),
			"star": int(inst.get("star", 1)),
			"col": int(pos.x),
			"row": int(pos.y),
		})
	return out


func start_new_game() -> void:
	is_ranked_mode = false
	ranked_match_id = ""
	ranked_match_data = {}
	ranked_opponent_info = {}
	ranked_round_wins = 0
	ranked_opp_wins = 0
	ranked_pending_enemy_board = []
	ranked_waiting_sync = false

	_init_empty_containers()
	_next_uid = 1
	round_num = 1
	gold = 10
	player_hp = max_player_hp
	level = 2
	xp = 0
	win_streak = 0
	loss_streak = 0
	shop_locked = false
	var dm: Node = get_node_or_null("/root/DeckManager")
	combat_speed = clampf(float(dm.default_speed), 1.0, 2.0) if dm != null else 1.0
	_round_end_timer = 0.0

	# Grant a starter hero from the active deck placed smartly by range
	var starter_id: String = _pick_starter_unit_id(dm)
	var starter_data: Dictionary = GameData.get_unit(starter_id)
	var start_pos := Vector2i(2, 0) if int(starter_data.get("range", 1)) > 1 else Vector2i(2, 2)
	var starter: Dictionary = _create_unit_instance(starter_id, 1, "board", -1, start_pos)
	board[start_pos] = starter

	_recalculate_synergies()
	_roll_shop_internal()
	_set_phase(Phase.PREP)

	_emit_economy()
	round_changed.emit(round_num, GameData.get_wave(round_num))
	board_updated.emit(board)
	bench_updated.emit(bench)
	shop_updated.emit(shop_slots, shop_locked)
	combat_speed_changed.emit(combat_speed)
	notification_pushed.emit("Assemble your Marvel squad! Round 1 Prep.", Color("#74B9FF"))


func start_ranked_match(match_data: Dictionary) -> void:
	is_ranked_mode = true
	ranked_match_id = String(match_data.get("matchId", ""))
	ranked_match_data = match_data.duplicate(true)
	ranked_round_wins = 0
	ranked_opp_wins = 0
	ranked_pending_enemy_board = []
	ranked_waiting_sync = false

	var cc := get_node_or_null("/root/CloudClient")
	var my_uid := String(cc.uid) if cc else ""
	var pa: Dictionary = match_data.get("playerA", {})
	var pb: Dictionary = match_data.get("playerB", {})
	ranked_opponent_info = pb.duplicate(true) if String(pa.get("uid", "")) == my_uid else pa.duplicate(true)

	_init_empty_containers()
	_next_uid = 1
	round_num = 1
	gold = 14
	player_hp = 3
	max_player_hp = 3
	level = 3
	xp = 0
	win_streak = 0
	loss_streak = 0
	shop_locked = false
	var dm: Node = get_node_or_null("/root/DeckManager")
	combat_speed = clampf(float(dm.default_speed), 1.0, 2.0) if dm != null else 1.0
	_round_end_timer = 0.0

	var starter_id: String = _pick_starter_unit_id(dm)
	var starter_data: Dictionary = GameData.get_unit(starter_id)
	var start_pos := Vector2i(2, 0) if int(starter_data.get("range", 1)) > 1 else Vector2i(2, 2)
	board[start_pos] = _create_unit_instance(starter_id, 1, "board", -1, start_pos)

	_recalculate_synergies()
	_roll_shop_internal()
	_set_phase(Phase.PREP)

	_emit_economy()
	var opp_plat := "MOBILE" if String(ranked_opponent_info.get("platform", "")) == "mobile" else "PC"
	round_changed.emit(round_num, {
		"round": round_num,
		"name": "VS %s [%s]" % [String(ranked_opponent_info.get("name", "Rival")), opp_plat],
		"subtitle": "Ranked Duel • Round %d/5" % round_num,
		"is_boss": false,
		"reward_gold": 10,
	})
	board_updated.emit(board)
	bench_updated.emit(bench)
	shop_updated.emit(shop_slots, shop_locked)
	combat_speed_changed.emit(combat_speed)
	notification_pushed.emit("RANKED DUEL! Prep Round 1 vs %s [%s]" % [String(ranked_opponent_info.get("name", "Rival")), opp_plat], Color("#FFD166"))


func _pick_starter_unit_id(dm: Node) -> String:
	if dm != null:
		var tier1: Array[String] = dm.get_active_pool_by_cost(1)
		if "spider_man" in tier1:
			return "spider_man"
		if not tier1.is_empty():
			return tier1[0]
		var full_pool: Array[String] = dm.get_active_pool_ids()
		if not full_pool.is_empty():
			return full_pool[0]
	return "spider_man"


func _set_phase(new_phase: Phase) -> void:
	phase = new_phase
	phase_changed.emit(int(phase))


func _create_unit_instance(
	unit_id: String,
	star: int,
	location: String,
	slot: int,
	grid_pos: Vector2i
) -> Dictionary:
	var inst: Dictionary = {
		"uid": _next_uid,
		"id": unit_id,
		"star": star,
		"location": location,
		"slot": slot,
		"grid_pos": grid_pos,
	}
	_next_uid += 1
	return inst


func get_deployed_count() -> int:
	return board.size()


func get_max_deployed() -> int:
	return level


func get_unit_by_uid(uid: int) -> Dictionary:
	for pos in board.keys():
		var inst: Dictionary = board[pos]
		if int(inst.get("uid", -1)) == uid:
			return inst
	for item in bench:
		if item != null and int(item.get("uid", -1)) == uid:
			return item
	return {}


func get_sell_value(unit_inst: Dictionary) -> int:
	var udata: Dictionary = GameData.get_unit(String(unit_inst.get("id", "")))
	var cost: int = int(udata.get("cost", 1))
	var star: int = int(unit_inst.get("star", 1))
	if star <= 1:
		return cost
	elif star == 2:
		return maxi(cost * 3 - 1, cost * 2)
	else:
		return maxi(cost * 9 - 2, cost * 6)


# ==================== SHOP & ECONOMY ====================

func _roll_shop_internal() -> void:
	var odds: Array = GameData.get_shop_odds(level)
	var dm: Node = get_node_or_null("/root/DeckManager")
	for i in range(SHOP_SIZE):
		var cost_tier: int = _pick_cost_tier(odds)
		var pool: Array[String] = _get_shop_pool_for_cost(dm, cost_tier)
		shop_slots[i] = pool[randi() % pool.size()]


func _get_shop_pool_for_cost(dm: Node, cost_tier: int) -> Array[String]:
	if dm != null:
		var exact: Array[String] = dm.get_active_pool_by_cost(cost_tier)
		if not exact.is_empty():
			return exact
		for dist in range(1, 5):
			var lower: int = cost_tier - dist
			if lower >= 1:
				var lower_pool: Array[String] = dm.get_active_pool_by_cost(lower)
				if not lower_pool.is_empty():
					return lower_pool
			var higher: int = cost_tier + dist
			if higher <= 5:
				var higher_pool: Array[String] = dm.get_active_pool_by_cost(higher)
				if not higher_pool.is_empty():
					return higher_pool
		var active_full: Array[String] = dm.get_active_pool_ids()
		if not active_full.is_empty():
			return active_full

	var fallback: Array[String] = GameData.get_units_by_cost(cost_tier)
	if fallback.is_empty():
		fallback = GameData.get_shop_unit_ids()
	return fallback


func _pick_cost_tier(odds: Array) -> int:
	var r: float = randf()
	var acc: float = 0.0
	for i in range(odds.size()):
		acc += float(odds[i])
		if r <= acc:
			return i + 1
	return 1


func reroll_shop() -> bool:
	if phase != Phase.PREP and phase != Phase.COMBAT:
		return false
	if gold < REROLL_COST:
		notification_pushed.emit("Need %dg to reroll shop!" % REROLL_COST, Color("#FF7675"))
		return false
	gold -= REROLL_COST
	shop_locked = false
	_roll_shop_internal()
	_emit_economy()
	shop_updated.emit(shop_slots, shop_locked)
	return true


func toggle_shop_lock() -> void:
	shop_locked = not shop_locked
	shop_updated.emit(shop_slots, shop_locked)


func buy_xp() -> bool:
	if phase != Phase.PREP and phase != Phase.COMBAT:
		return false
	if level >= MAX_LEVEL:
		notification_pushed.emit("Already at Max Level!", Color("#F1C40F"))
		return false
	if gold < XP_COST:
		notification_pushed.emit("Need %dg to buy XP!" % XP_COST, Color("#FF7675"))
		return false
	gold -= XP_COST
	_add_xp(XP_PER_BUY)
	_emit_economy()
	return true


func _add_xp(amount: int) -> void:
	if level >= MAX_LEVEL:
		return
	xp += amount
	var leveled_up: bool = false
	while level < MAX_LEVEL:
		var needed: int = GameData.get_xp_to_level(level)
		if needed <= 0 or xp < needed:
			break
		xp -= needed
		level += 1
		leveled_up = true
	if leveled_up:
		notification_pushed.emit("Level Up! Now Level %d (Max %d units)" % [level, level], Color("#55EFC4"))


func buy_shop_slot(slot_idx: int) -> bool:
	if phase != Phase.PREP and phase != Phase.COMBAT:
		return false
	if slot_idx < 0 or slot_idx >= SHOP_SIZE:
		return false
	var unit_id: String = String(shop_slots[slot_idx])
	if unit_id.is_empty():
		return false
	var udata: Dictionary = GameData.get_unit(unit_id)
	if udata.is_empty():
		return false
	var cost: int = int(udata.get("cost", 1))
	if gold < cost:
		notification_pushed.emit("Not enough gold (%dg required)!" % cost, Color("#FF7675"))
		return false

	var free_bench_idx: int = _find_free_bench_slot()
	var can_merge_on_full: bool = _count_matching_units(unit_id, 1) >= 2
	if free_bench_idx == -1 and not can_merge_on_full:
		notification_pushed.emit("Bench is full! Sell or deploy a unit.", Color("#FAB1A0"))
		return false

	gold -= cost
	shop_slots[slot_idx] = ""

	if free_bench_idx != -1:
		var inst: Dictionary = _create_unit_instance(unit_id, 1, "bench", free_bench_idx, Vector2i(-1, -1))
		bench[free_bench_idx] = inst
	else:
		# Bench is full, but buying completes a 3-of-a-kind merge!
		var temp_inst: Dictionary = _create_unit_instance(unit_id, 1, "bench", -1, Vector2i(-1, -1))
		_perform_merge_with_extra(unit_id, temp_inst)

	_try_auto_merge(unit_id)
	_recalculate_synergies()
	_emit_economy()
	shop_updated.emit(shop_slots, shop_locked)
	bench_updated.emit(bench)
	board_updated.emit(board)
	return true


func sell_unit(uid: int) -> bool:
	if phase != Phase.PREP and phase != Phase.COMBAT:
		return false

	# Check bench first (allowed during PREP and COMBAT)
	for i in range(BENCH_SIZE):
		var item = bench[i]
		if item != null and int(item.get("uid", -1)) == uid:
			var val: int = get_sell_value(item)
			bench[i] = null
			gold += val
			_emit_economy()
			bench_updated.emit(bench)
			notification_pushed.emit("Sold for +%dg" % val, Color("#F1C40F"))
			return true

	# Check board (only during PREP)
	if phase != Phase.PREP:
		notification_pushed.emit("Cannot sell deployed units during combat!", Color("#FF7675"))
		return false

	for pos in board.keys():
		var inst: Dictionary = board[pos]
		if int(inst.get("uid", -1)) == uid:
			var val: int = get_sell_value(inst)
			board.erase(pos)
			gold += val
			_recalculate_synergies()
			_emit_economy()
			board_updated.emit(board)
			notification_pushed.emit("Sold for +%dg" % val, Color("#F1C40F"))
			return true

	return false


# ==================== BOARD & BENCH PLACEMENT ====================

func is_valid_player_tile(grid_pos: Vector2i) -> bool:
	return grid_pos.x >= 0 and grid_pos.x < BOARD_COLS and grid_pos.y >= 0 and grid_pos.y <= PLAYER_MAX_ROW


func move_bench_to_board(bench_idx: int, grid_pos: Vector2i) -> bool:
	if phase != Phase.PREP:
		notification_pushed.emit("Wait for Prep phase to deploy units.", Color("#FAB1A0"))
		return false
	if bench_idx < 0 or bench_idx >= BENCH_SIZE or bench[bench_idx] == null:
		return false
	if not is_valid_player_tile(grid_pos):
		return false

	var moving: Dictionary = bench[bench_idx]
	if board.has(grid_pos):
		# Swap bench unit with existing board unit
		var existing: Dictionary = board[grid_pos]
		existing["location"] = "bench"
		existing["slot"] = bench_idx
		existing["grid_pos"] = Vector2i(-1, -1)
		bench[bench_idx] = existing

		moving["location"] = "board"
		moving["slot"] = -1
		moving["grid_pos"] = grid_pos
		board[grid_pos] = moving
	else:
		if get_deployed_count() >= get_max_deployed():
			notification_pushed.emit("Max team size (%d/%d)! Buy XP to level up." % [get_deployed_count(), get_max_deployed()], Color("#FF7675"))
			return false
		bench[bench_idx] = null
		moving["location"] = "board"
		moving["slot"] = -1
		moving["grid_pos"] = grid_pos
		board[grid_pos] = moving

	_recalculate_synergies()
	bench_updated.emit(bench)
	board_updated.emit(board)
	return true


func move_board_to_bench(from_pos: Vector2i, bench_idx: int = -1) -> bool:
	if phase != Phase.PREP:
		return false
	if not board.has(from_pos):
		return false

	var target_slot: int = bench_idx
	if target_slot < 0 or target_slot >= BENCH_SIZE:
		target_slot = _find_free_bench_slot()
		if target_slot == -1:
			notification_pushed.emit("Bench is full!", Color("#FAB1A0"))
			return false

	var moving: Dictionary = board[from_pos]
	if bench[target_slot] != null:
		# Swap with unit at target_slot
		var swapped: Dictionary = bench[target_slot]
		swapped["location"] = "board"
		swapped["slot"] = -1
		swapped["grid_pos"] = from_pos
		board[from_pos] = swapped
	else:
		board.erase(from_pos)

	moving["location"] = "bench"
	moving["slot"] = target_slot
	moving["grid_pos"] = Vector2i(-1, -1)
	bench[target_slot] = moving

	_recalculate_synergies()
	bench_updated.emit(bench)
	board_updated.emit(board)
	return true


func move_board_to_board(from_pos: Vector2i, to_pos: Vector2i) -> bool:
	if phase != Phase.PREP:
		return false
	if from_pos == to_pos or not board.has(from_pos) or not is_valid_player_tile(to_pos):
		return false

	var moving: Dictionary = board[from_pos]
	if board.has(to_pos):
		var other: Dictionary = board[to_pos]
		other["grid_pos"] = from_pos
		board[from_pos] = other
	else:
		board.erase(from_pos)

	moving["grid_pos"] = to_pos
	board[to_pos] = moving
	board_updated.emit(board)
	return true


func swap_bench_slots(idx_a: int, idx_b: int) -> bool:
	if idx_a < 0 or idx_a >= BENCH_SIZE or idx_b < 0 or idx_b >= BENCH_SIZE or idx_a == idx_b:
		return false
	var tmp = bench[idx_a]
	bench[idx_a] = bench[idx_b]
	bench[idx_b] = tmp
	if bench[idx_a] != null:
		bench[idx_a]["slot"] = idx_a
	if bench[idx_b] != null:
		bench[idx_b]["slot"] = idx_b
	bench_updated.emit(bench)
	return true


func _find_free_bench_slot() -> int:
	for i in range(BENCH_SIZE):
		if bench[i] == null:
			return i
	return -1


# ==================== 3-OF-A-KIND AUTO-MERGE ====================

func _count_matching_units(unit_id: String, star: int) -> int:
	var count: int = 0
	for pos in board.keys():
		var inst: Dictionary = board[pos]
		if String(inst.get("id", "")) == unit_id and int(inst.get("star", 1)) == star:
			count += 1
	for item in bench:
		if item != null and String(item.get("id", "")) == unit_id and int(item.get("star", 1)) == star:
			count += 1
	return count


func _collect_matching_units(unit_id: String, star: int) -> Array:
	var matches: Array = []
	# Board units first so upgrades preserve deployed board position!
	for pos in board.keys():
		var inst: Dictionary = board[pos]
		if String(inst.get("id", "")) == unit_id and int(inst.get("star", 1)) == star:
			matches.append(inst)
	for item in bench:
		if item != null and String(item.get("id", "")) == unit_id and int(item.get("star", 1)) == star:
			matches.append(item)
	return matches


func _remove_unit_instance(inst: Dictionary) -> void:
	var uid: int = int(inst.get("uid", -1))
	for pos in board.keys():
		if int(board[pos].get("uid", -1)) == uid:
			board.erase(pos)
			return
	for i in range(BENCH_SIZE):
		if bench[i] != null and int(bench[i].get("uid", -1)) == uid:
			bench[i] = null
			return


func _perform_merge_with_extra(unit_id: String, _extra_inst: Dictionary) -> void:
	var matches: Array = _collect_matching_units(unit_id, 1)
	if matches.size() < 2:
		return
	var kept: Dictionary = matches[0]
	var consumed: Dictionary = matches[1]
	_remove_unit_instance(consumed)
	kept["star"] = 2
	var uname: String = String(GameData.get_unit(unit_id).get("name", unit_id))
	unit_merged.emit(kept, 2)
	notification_pushed.emit("%s upgraded to 2★!" % uname, Color("#F1C40F"))


func _try_auto_merge(unit_id: String) -> void:
	# Only merge board+bench during PREP; during COMBAT only merge bench units so live board doesn't mutate
	for star in [1, 2]:
		while true:
			var matches: Array = []
			if phase == Phase.PREP:
				matches = _collect_matching_units(unit_id, star)
			else:
				for item in bench:
					if item != null and String(item.get("id", "")) == unit_id and int(item.get("star", 1)) == star:
						matches.append(item)
			if matches.size() < 3:
				break
			var kept: Dictionary = matches[0]
			_remove_unit_instance(matches[1])
			_remove_unit_instance(matches[2])
			var new_star: int = star + 1
			kept["star"] = new_star
			var uname: String = String(GameData.get_unit(unit_id).get("name", unit_id))
			unit_merged.emit(kept, new_star)
			var stars_txt: String = "★★" if new_star == 2 else "★★★"
			notification_pushed.emit("%s merged to %s!" % [uname, stars_txt], Color("#F1C40F"))


# ==================== SYNERGY CALCULATOR ====================

func _recalculate_synergies() -> void:
	var unique_ids: Dictionary = {}
	var trait_counts: Dictionary = {}

	for pos in board.keys():
		var inst: Dictionary = board[pos]
		var uid_str: String = String(inst.get("id", ""))
		if uid_str.is_empty() or unique_ids.has(uid_str):
			continue
		unique_ids[uid_str] = true
		var udata: Dictionary = GameData.get_unit(uid_str)
		for t in udata.get("traits", []):
			trait_counts[t] = int(trait_counts.get(t, 0)) + 1

	active_synergies.clear()
	for trait_id in trait_counts.keys():
		var tdata: Dictionary = GameData.get_trait(String(trait_id))
		if tdata.is_empty():
			continue
		var count: int = int(trait_counts[trait_id])
		var thresholds: Array = tdata.get("thresholds", [])
		var bonuses: Array = tdata.get("bonuses", [])
		var tier: int = 0
		var active_threshold: int = 0
		var next_threshold: int = int(thresholds[0]) if not thresholds.is_empty() else 0
		var active_bonus: Dictionary = {}

		for i in range(thresholds.size()):
			var th: int = int(thresholds[i])
			if count >= th:
				tier = i + 1
				active_threshold = th
				if i < bonuses.size():
					active_bonus = bonuses[i]
				if i + 1 < thresholds.size():
					next_threshold = int(thresholds[i + 1])
				else:
					next_threshold = th

		active_synergies[trait_id] = {
			"count": count,
			"tier": tier,
			"threshold": active_threshold,
			"next_threshold": next_threshold,
			"bonus": active_bonus,
		}

	synergies_updated.emit(active_synergies)


# ==================== COMBAT FLOW & ROUND RESOLUTION ====================

func start_combat() -> bool:
	if phase != Phase.PREP:
		return false

	# Auto-deploy from bench if player forgot to place any units on board
	if board.is_empty():
		var deployed_any: bool = false
		for i in range(BENCH_SIZE):
			if bench[i] != null and get_deployed_count() < get_max_deployed():
				var auto_pos := Vector2i(2 + (i % 3), 1)
				if not board.has(auto_pos):
					move_bench_to_board(i, auto_pos)
					deployed_any = true
		if not deployed_any and board.is_empty():
			notification_pushed.emit("Buy and deploy at least 1 Hero before fighting!", Color("#FF7675"))
			return false

	var player_units: Array = []
	for pos in board.keys():
		player_units.append(board[pos].duplicate(true))

	if is_ranked_mode:
		_start_ranked_combat()
		return true

	var wave: Dictionary = GameData.get_wave(round_num)
	var enemy_units: Array = wave.get("enemies", []).duplicate(true)

	_set_phase(Phase.COMBAT)
	combat_requested.emit(player_units, enemy_units, active_synergies.duplicate(true))
	return true


func _start_ranked_combat() -> void:
	var cc := get_node_or_null("/root/CloudClient")
	if cc != null and not ranked_match_id.is_empty():
		ranked_waiting_sync = true
		notification_pushed.emit("Syncing squad with opponent...", Color("#FFD166"))
		if not cc.ranked_match_updated.is_connected(_on_ranked_match_synced):
			cc.ranked_match_updated.connect(_on_ranked_match_synced)
		cc.submit_ranked_board(ranked_match_id, round_num, get_board_snapshot())
	else:
		_launch_ranked_combat_with_enemies(_fallback_ranked_enemies())


func _on_ranked_match_synced(match_data: Dictionary) -> void:
	if not is_ranked_mode or not ranked_waiting_sync:
		return
	if String(match_data.get("matchId", "")) != ranked_match_id:
		return
	ranked_match_data = match_data.duplicate(true)
	if String(match_data.get("status", "")) != "combat":
		var cc := get_node_or_null("/root/CloudClient")
		if cc != null:
			get_tree().create_timer(1.5).timeout.connect(func():
				if ranked_waiting_sync and is_ranked_mode:
					cc.poll_ranked_match(ranked_match_id)
			)
		return
	ranked_waiting_sync = false
	var cc := get_node_or_null("/root/CloudClient")
	var my_uid := String(cc.uid) if cc else ""
	var pa: Dictionary = match_data.get("playerA", {})
	var pb: Dictionary = match_data.get("playerB", {})
	var opp: Dictionary = pb if String(pa.get("uid", "")) == my_uid else pa
	ranked_opponent_info = opp.duplicate(true)
	var enemy_units: Array = []
	for item in opp.get("board", []):
		if item is Dictionary:
			var col := clampi(int(item.get("col", 2)), 0, BOARD_COLS - 1)
			var row := clampi(int(item.get("row", 0)), 0, PLAYER_MAX_ROW)
			# Mirror opponent rows (0..2 -> 5..3)
			enemy_units.append({
				"id": String(item.get("id", "spider_man")),
				"star": clampi(int(item.get("star", 1)), 1, 3),
				"grid_pos": Vector2i(BOARD_COLS - 1 - col, BOARD_ROWS - 1 - row),
			})
	if enemy_units.is_empty():
		enemy_units = _fallback_ranked_enemies()
	_launch_ranked_combat_with_enemies(enemy_units)


func _fallback_ranked_enemies() -> Array:
	var wave := GameData.get_wave(mini(round_num + 2, MAX_ROUNDS))
	return wave.get("enemies", []).duplicate(true)


func _launch_ranked_combat_with_enemies(enemy_units: Array) -> void:
	var player_units: Array = []
	for pos in board.keys():
		player_units.append(board[pos].duplicate(true))
	_set_phase(Phase.COMBAT)
	combat_requested.emit(player_units, enemy_units, active_synergies.duplicate(true))


func on_combat_finished(player_won: bool, surviving_enemies: int) -> void:
	if phase != Phase.COMBAT:
		return

	if is_ranked_mode:
		var dmg_r := 0 if player_won else 1
		if player_won:
			ranked_round_wins += 1
		else:
			ranked_opp_wins += 1
			player_hp = maxi(0, player_hp - 1)
		var total_g := 10 + (2 if player_won else 0)
		gold += total_g
		_add_xp(3)
		_emit_economy()
		round_ended.emit(player_won, dmg_r, {"base": 10, "interest": 0, "streak": 0, "win_bonus": 2 if player_won else 0, "total": total_g})

		var cc := get_node_or_null("/root/CloudClient")
		if cc != null and not ranked_match_id.is_empty():
			cc.submit_ranked_round_result(ranked_match_id, round_num, player_won, surviving_enemies)

		var done_ranked := (player_hp <= 0) or (ranked_round_wins >= 3) or (ranked_opp_wins >= 3) or (round_num >= 5)
		if done_ranked:
			var victory_r := ranked_round_wins >= ranked_opp_wins and player_hp > 0
			_set_phase(Phase.VICTORY if victory_r else Phase.GAME_OVER)
			game_over.emit(victory_r, round_num)
			return
		_set_phase(Phase.ROUND_END)
		_round_end_timer = ROUND_END_DELAY
		return

	var wave: Dictionary = GameData.get_wave(round_num)
	var base_gold: int = int(wave.get("reward_gold", 5))
	var interest: int = mini(int(gold / 10), 5)
	var win_bonus: int = 1 if player_won else 0
	var dmg_taken: int = 0

	if player_won:
		win_streak += 1
		loss_streak = 0
	else:
		loss_streak += 1
		win_streak = 0
		dmg_taken = 4 + round_num + surviving_enemies * 3
		player_hp = maxi(0, player_hp - dmg_taken)

	var streak: int = win_streak if player_won else loss_streak
	var streak_bonus: int = 0
	if streak >= 6:
		streak_bonus = 3
	elif streak >= 4:
		streak_bonus = 2
	elif streak >= 2:
		streak_bonus = 1

	var total_gold: int = base_gold + interest + win_bonus + streak_bonus
	gold += total_gold
	_add_xp(2)

	var gold_breakdown: Dictionary = {
		"base": base_gold,
		"interest": interest,
		"streak": streak_bonus,
		"win_bonus": win_bonus,
		"total": total_gold,
	}

	_emit_economy()
	round_ended.emit(player_won, dmg_taken, gold_breakdown)

	var cc_pve := get_node_or_null("/root/CloudClient")
	if player_hp <= 0:
		if cc_pve != null:
			cc_pve.report_pve_result(false, round_num, get_board_snapshot())
		_set_phase(Phase.GAME_OVER)
		game_over.emit(false, round_num)
		return

	if player_won and round_num >= MAX_ROUNDS:
		if cc_pve != null:
			cc_pve.report_pve_result(true, round_num, get_board_snapshot())
		_set_phase(Phase.VICTORY)
		game_over.emit(true, round_num)
		return

	_set_phase(Phase.ROUND_END)
	_round_end_timer = ROUND_END_DELAY


func advance_to_next_round() -> void:
	if phase != Phase.ROUND_END:
		return
	_round_end_timer = 0.0
	var max_r := 5 if is_ranked_mode else MAX_ROUNDS
	round_num = mini(round_num + 1, max_r)

	if not shop_locked:
		_roll_shop_internal()
	else:
		shop_locked = false

	# Check for any pending merges that became eligible after combat
	for uid_str in GameData.get_shop_unit_ids():
		_try_auto_merge(uid_str)

	_recalculate_synergies()
	_set_phase(Phase.PREP)
	if is_ranked_mode:
		var opp_plat := "MOBILE" if String(ranked_opponent_info.get("platform", "")) == "mobile" else "PC"
		round_changed.emit(round_num, {
			"round": round_num,
			"name": "VS %s [%s]" % [String(ranked_opponent_info.get("name", "Rival")), opp_plat],
			"subtitle": "Ranked Duel • %d-%d" % [ranked_round_wins, ranked_opp_wins],
			"is_boss": false,
			"reward_gold": 10,
		})
	else:
		round_changed.emit(round_num, GameData.get_wave(round_num))
	shop_updated.emit(shop_slots, shop_locked)
	board_updated.emit(board)
	bench_updated.emit(bench)


func set_combat_speed(mult: float) -> void:
	combat_speed = clampf(mult, 1.0, 2.0)
	combat_speed_changed.emit(combat_speed)


func toggle_combat_speed() -> float:
	set_combat_speed(2.0 if combat_speed < 1.5 else 1.0)
	return combat_speed


func _emit_economy() -> void:
	var xp_needed: int = GameData.get_xp_to_level(level)
	economy_changed.emit(gold, level, xp, xp_needed, player_hp)
