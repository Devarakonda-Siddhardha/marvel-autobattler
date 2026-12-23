extends Node

var _failures: Array[String] = []
var _checks: int = 0


func _assert(cond: bool, msg: String) -> void:
	_checks += 1
	if cond:
		print("[PASS] ", msg)
	else:
		push_error("[FAIL] " + msg)
		print("[FAIL] ", msg)
		_failures.append(msg)


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var args := OS.get_cmdline_user_args()
	var core_only := "--core-only" in args
	print("=== MARVEL AUTOBATTLER HEADLESS VERIFICATION (core_only=%s) ===" % str(core_only))

	var gd = get_node_or_null("/root/GameData")
	var gm = get_node_or_null("/root/GameManager")
	var am = get_node_or_null("/root/AudioManager")

	_assert(gd != null, "Autoload GameData exists")
	_assert(gm != null, "Autoload GameManager exists")
	_assert(am != null, "Autoload AudioManager exists")

	if gd == null or gm == null or am == null:
		_finish()
		return

	# 1. Roster & Asset Path Verification
	var shop_ids: Array = gd.get_shop_unit_ids()
	_assert(shop_ids.size() == 16, "GameData has 16 playable shop units (got %d)" % shop_ids.size())
	_assert(gd.UNITS.size() >= 17, "GameData.UNITS has >= 17 entries including minion_drone (got %d)" % gd.UNITS.size())
	_assert(gd.UNITS.has("minion_drone"), "GameData.UNITS includes minion_drone")

	var missing_portraits: Array[String] = []
	var missing_models: Array[String] = []
	for uid in gd.UNITS.keys():
		var u: Dictionary = gd.UNITS[uid]
		var ppath: String = u.get("portrait_path", "")
		var mpath: String = u.get("model_path", "")
		if not FileAccess.file_exists(ppath):
			missing_portraits.append(ppath)
		if not FileAccess.file_exists(mpath):
			missing_models.append(mpath)

	_assert(missing_portraits.is_empty(), "All %d roster unit portrait_path files exist (missing: %s)" % [gd.UNITS.size(), str(missing_portraits)])
	if not core_only:
		_assert(missing_models.is_empty(), "All %d roster unit model_path GLBs exist (missing: %s)" % [gd.UNITS.size(), str(missing_models)])
		var failed_glb_loads: Array[String] = []
		var all_glbs: Array[String] = [
			"res://assets/models/arena_tile.glb",
			"res://assets/models/arena_pedestal.glb",
		]
		for uid in gd.UNITS.keys():
			all_glbs.append(gd.UNITS[uid].get("model_path", ""))
		for gpath in all_glbs:
			var res = ResourceLoader.load(gpath)
			if res == null or not (res is PackedScene):
				failed_glb_loads.append(gpath)
		_assert(failed_glb_loads.is_empty(), "All %d GLB models import & load as PackedScene in Godot (failed: %s)" % [all_glbs.size(), str(failed_glb_loads)])

	# 2. AudioManager Verification
	var loaded_sfx: Array = am.get_loaded_sfx_names()
	_assert(loaded_sfx.size() >= 18, "AudioManager loaded >= 18 SFX streams (got %d)" % loaded_sfx.size())
	am.play_sfx("ui_click")
	am.play_ability_sfx("infinity_snap")
	var vo_res: bool = am.play_voice("iron_man", "ult")
	_assert(vo_res == false, "AudioManager.play_voice gracefully returns false when optional VO file is absent")
	var muted_after: bool = am.toggle_mute()
	_assert(muted_after == true, "AudioManager.toggle_mute toggles mute on")
	am.set_muted(false)

	# 3. GameManager Economy, Buy, 3-of-a-kind 2-star Merge, Board Placement, Synergies
	gm.start_new_game()
	_assert(gm.phase == gm.Phase.PREP, "start_new_game enters PREP phase")
	_assert(gm.shop_slots.size() == 5, "Shop has 5 slots")

	var merge_events: Array = []
	var on_merge := func(inst: Dictionary, new_star: int) -> void:
		merge_events.append({"id": inst.get("id", ""), "star": new_star})
	gm.unit_merged.connect(on_merge)

	# Clear starter board/bench for deterministic test, give enough gold
	gm.gold = 50
	gm.level = 4 # allow deploying up to 4 units
	# Force 3 copies of spider_man (Avengers, Striker, cost 1) + 1 iron_man (Avengers, Tech, Striker, cost 3)
	gm.shop_slots = ["spider_man", "spider_man", "spider_man", "iron_man", "black_panther"]
	_assert(gm.buy_shop_slot(0), "Buy spider_man copy #1")
	_assert(gm.buy_shop_slot(1), "Buy spider_man copy #2")
	_assert(gm.buy_shop_slot(2), "Buy spider_man copy #3 -> triggers 2-star merge")
	_assert(merge_events.size() >= 1 and merge_events[0]["star"] == 2, "3-of-a-kind auto-merge triggered 2-star spider_man")

	_assert(gm.buy_shop_slot(3), "Buy iron_man")

	# Find spider_man 2* (may already be on board if starter unit was spider_man!) and iron_man on bench
	var spidey_on_board := false
	for pos in gm.board.keys():
		var b_inst = gm.board[pos]
		if b_inst != null and b_inst["id"] == "spider_man" and b_inst["star"] == 2:
			spidey_on_board = true
			break

	var spidey_bench := -1
	var iron_bench := -1
	for i in range(gm.bench.size()):
		if gm.bench[i] != null:
			if gm.bench[i]["id"] == "spider_man" and gm.bench[i]["star"] == 2 and spidey_bench == -1:
				spidey_bench = i
			elif gm.bench[i]["id"] == "iron_man" and iron_bench == -1:
				iron_bench = i

	_assert(spidey_on_board or spidey_bench != -1, "2-star spider_man found on board or bench")
	_assert(iron_bench != -1, "iron_man found on bench")

	if not spidey_on_board and spidey_bench != -1:
		var target_pos := Vector2i(1, 1)
		if gm.board.has(target_pos):
			gm.move_board_to_bench(target_pos)
		_assert(gm.move_bench_to_board(spidey_bench, target_pos), "Place 2-star spider_man on board (1,1)")
	if iron_bench != -1:
		var target_pos2 := Vector2i(2, 0)
		if gm.board.has(target_pos2):
			gm.move_board_to_bench(target_pos2)
		_assert(gm.move_bench_to_board(iron_bench, target_pos2), "Place iron_man on board (2,0)")

	var syn: Dictionary = gm.active_synergies
	_assert(syn.has("Avengers") and syn["Avengers"].get("tier", 0) >= 1, "Avengers synergy active (tier >= 1) with Spider-Man + Iron Man")
	_assert(syn.has("Striker") and syn["Striker"].get("tier", 0) >= 1, "Striker synergy active (tier >= 1) with Spider-Man + Iron Man")

	# 4. Automated Combat Simulation to completion
	var engine := CombatEngine.new()
	add_child(engine)

	var combat_done := [false, false] # [finished, player_won]
	var on_combat_done := func(player_won: bool, _surviving: int) -> void:
		combat_done[0] = true
		combat_done[1] = player_won
	engine.combat_finished.connect(on_combat_done)

	var started: bool = gm.start_combat()
	_assert(started, "GameManager.start_combat() succeeded")
	_assert(engine.is_running(), "CombatEngine is running after start_combat")

	var steps := 0
	while engine.is_running() and steps < 1200:
		engine._process(0.05)
		steps += 1

	_assert(combat_done[0], "Combat simulation ran to completion in %d steps (player_won=%s)" % [steps, str(combat_done[1])])
	_assert(gm.phase == gm.Phase.ROUND_END or gm.phase == gm.Phase.PREP or gm.phase == gm.Phase.VICTORY or gm.phase == gm.Phase.GAME_OVER,
		"GameManager transitioned cleanly after combat (phase=%d)" % gm.phase)

	engine.queue_free()

	# 5. Scene Instantiation Tests (full mode)
	if not core_only:
		var scenes := [
			"res://scenes/main_menu.tscn",
			"res://scenes/hud.tscn",
			"res://scenes/battle_arena.tscn",
		]
		for spath in scenes:
			var exists := ResourceLoader.exists(spath)
			_assert(exists, "Scene exists: %s" % spath)
			if exists:
				var packed = load(spath)
				_assert(packed != null and packed is PackedScene, "Scene loads as PackedScene: %s" % spath)
				if packed is PackedScene:
					var inst = packed.instantiate()
					_assert(inst != null, "Scene instantiates cleanly: %s" % spath)
					if inst != null:
						add_child(inst)
						await get_tree().process_frame
						inst.queue_free()
						await get_tree().process_frame

	_finish()


func _finish() -> void:
	print("=== VERIFICATION COMPLETE: %d checks, %d failures ===" % [_checks, _failures.size()])
	if not _failures.is_empty():
		for f in _failures:
			print("  FAILURE: ", f)
	get_tree().quit(0 if _failures.is_empty() else 1)
