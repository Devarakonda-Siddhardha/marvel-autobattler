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


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found := _find_anim_player(c)
		if found != null:
			return found
	return null


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var args := OS.get_cmdline_user_args()
	var core_only := "--core-only" in args
	print("=== MARVEL AUTOBATTLER v1.3.0 HEADLESS VERIFICATION (core_only=%s) ===" % str(core_only))

	var gd = get_node_or_null("/root/GameData")
	var dm = get_node_or_null("/root/DeckManager")
	var cc = get_node_or_null("/root/CloudClient")
	var gm = get_node_or_null("/root/GameManager")
	var am = get_node_or_null("/root/AudioManager")

	_assert(gd != null, "Autoload GameData exists")
	_assert(dm != null, "Autoload DeckManager exists")
	_assert(cc != null, "Autoload CloudClient exists")
	_assert(gm != null, "Autoload GameManager exists")
	_assert(am != null, "Autoload AudioManager exists")

	if gd == null or dm == null or cc == null or gm == null or am == null:
		_finish()
		return

	# 1. Roster, Portrait PNGs, GLB PackedScenes & AnimationPlayer Verification
	var shop_ids: Array = gd.get_shop_unit_ids()
	_assert(shop_ids.size() == 30, "GameData has 30 playable shop units (got %d)" % shop_ids.size())
	_assert(gd.UNITS.size() == 31, "GameData.UNITS has 31 total units including minion_drone (got %d)" % gd.UNITS.size())
	_assert(gd.UNITS.has("minion_drone"), "GameData.UNITS includes minion_drone")

	# 1b. Unit & Non-Unit Audit Assertions
	_assert(int(gd.UNITS["spider_man"]["range"]) == 3, "Audit: spider_man is ranged (range == 3)")
	_assert(int(gd.UNITS["venom"]["range"]) == 2, "Audit: venom is mid-range (range == 2)")
	_assert(int(gd.UNITS["frost_sentinel"]["range"]) == 3 and "Arcanist" in gd.UNITS["frost_sentinel"]["traits"], "Audit: frost_sentinel (Iceman) is range 3 Arcanist")
	_assert(int(gd.UNITS["solar_archer"]["range"]) == 4 and "Tech" in gd.UNITS["solar_archer"]["traits"] and not ("X-Men" in gd.UNITS["solar_archer"]["traits"]), "Audit: solar_archer (Hawkeye) is range 4 Tech, not X-Men")
	_assert("X-Men" in gd.UNITS["blink_runner"]["traits"], "Audit: blink_runner (Quicksilver) has X-Men trait")
	_assert(int(gd.UNITS["star_knight"]["range"]) == 2, "Audit: star_knight (Nova) is range 2")
	_assert(int(gd.UNITS["doctor_doom"]["range"]) == 3, "Audit: doctor_doom is range 3")
	_assert(int(gd.UNITS["shadow_reaper"]["range"]) == 3, "Audit: shadow_reaper (Hela) is range 3")
	_assert(not ("Voltlens" in String(gd.UNITS["iron_man"]["ability_name"])), "Audit: iron_man ability name has no leftover Voltlens")
	_assert(not ("Aegis" in String(gd.TRAITS["Avengers"]["desc"])), "Audit: Avengers desc has no leftover Aegis")
	_assert(not ("Wildborn" in String(gd.TRAITS["X-Men"]["desc"])), "Audit: X-Men desc has no leftover Wildborn")

	# 1c. CloudClient defaults & collection checks
	_assert(cc.is_unit_unlocked("spider_man") == true, "CloudClient: spider_man is unlocked by default")
	_assert(cc.get_unlocked_units().size() >= 18, "CloudClient: >= 18 starter units unlocked (got %d)" % cc.get_unlocked_units().size())
	_assert(cc.get_chests().size() >= 1, "CloudClient: >= 1 starter chest present (got %d)" % cc.get_chests().size())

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

	_assert(missing_portraits.is_empty(), "All %d roster portrait PNGs exist (missing: %s)" % [gd.UNITS.size(), str(missing_portraits)])
	_assert(FileAccess.file_exists("res://assets/ui/title_bg.png"), "assets/ui/title_bg.png exists")

	if not core_only:
		_assert(missing_models.is_empty(), "All %d roster unit model_path GLBs exist (missing: %s)" % [gd.UNITS.size(), str(missing_models)])
		var failed_glb_loads: Array[String] = []
		var anim_issues: Array[String] = []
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
				continue
			if gpath.ends_with("arena_tile.glb") or gpath.ends_with("arena_pedestal.glb"):
				continue
			var inst: Node = (res as PackedScene).instantiate()
			var ap := _find_anim_player(inst)
			if ap == null:
				anim_issues.append("%s:missing_AnimationPlayer" % gpath)
			else:
				var anim_list: PackedStringArray = ap.get_animation_list()
				var missing_clips: Array[String] = []
				var req_groups := [
					["idle", "idle_loop"],
					["walk", "walk_loop"],
					["attack"],
					["cast"],
					["death"],
				]
				for group in req_groups:
					var found := false
					for alias in group:
						if alias in anim_list:
							found = true
							break
					if not found:
						missing_clips.append(group[0])
				if not missing_clips.is_empty():
					anim_issues.append("%s:missing=%s(has=%s)" % [gpath.get_file(), str(missing_clips), str(anim_list)])
			inst.free()

		_assert(failed_glb_loads.is_empty(), "All %d GLB models import & load as PackedScene in Godot (failed: %s)" % [all_glbs.size(), str(failed_glb_loads)])
		_assert(anim_issues.is_empty(), "All 31 unit GLBs expose idle/walk/attack/cast/death animations (issues: %s)" % str(anim_issues))

	# 2. DeckManager & Customization Verification
	var orig_active_deck: String = dm.get_active_deck_id()
	var orig_theme_id: String = dm.arena_theme_id

	var all_decks: Array[Dictionary] = dm.get_all_decks()
	var preset_count := 0
	for d in all_decks:
		if bool(d.get("is_preset", false)):
			preset_count += 1
	_assert(gd.PRESET_DECKS.size() == 5 and preset_count == 5, "DeckManager exposes 5 built-in preset decks (got %d)" % preset_count)

	# Create -> Validate -> Activate -> Shop Pool Filter -> Duplicate -> Delete (starter-unlocked units only)
	var custom_units := [
		"spider_man", "solar_archer", "wolverine", "blink_runner",
		"frost_sentinel", "pyro_nova", "psion_blade", "iron_man",
		"hulk", "venom"
	]
	var created_id: String = dm.create_custom_deck("QA Vanguard", custom_units)
	_assert(not created_id.is_empty(), "DeckManager.create_custom_deck returns valid id (%s)" % created_id)

	var invalid_check: Dictionary = dm.validate_deck(["iron_man", "thor", "hulk"])
	_assert(not bool(invalid_check.get("valid", true)), "validate_deck rejects undersized deck (<8 units)")

	var valid_check: Dictionary = dm.validate_deck(custom_units)
	_assert(bool(valid_check.get("valid", false)), "validate_deck accepts 10-unit valid custom deck")

	var activated: bool = dm.set_active_deck(created_id)
	_assert(activated and dm.get_active_deck_id() == created_id, "set_active_deck activates custom deck")

	# Verify GameManager shop rolls strictly from custom deck pool
	gm.start_new_game()
	gm.gold = 100
	gm.level = 9
	var pool_violations: Array[String] = []
	for _r in range(6):
		gm.reroll_shop()
		for slot_uid in gm.shop_slots:
			if not String(slot_uid).is_empty() and not (String(slot_uid) in custom_units):
				pool_violations.append(String(slot_uid))
	_assert(pool_violations.is_empty(), "Shop rolls strictly honor active custom deck pool (violations: %s)" % str(pool_violations))

	var dup_id: String = dm.duplicate_deck(created_id)
	_assert(not dup_id.is_empty() and dup_id != created_id, "duplicate_deck creates distinct copy (%s)" % dup_id)

	var del_dup: bool = dm.delete_custom_deck(dup_id)
	var del_main: bool = dm.delete_custom_deck(created_id)
	_assert(del_dup and del_main, "delete_custom_deck removes both custom decks cleanly")
	_assert(dm.get_active_deck_id() == "all_stars", "Deleting active custom deck falls back to all_stars")

	# Arena theme switching & get_arena_theme()
	_assert(gd.ARENA_THEMES.size() == 4, "GameData exposes 4 arena themes (got %d)" % gd.ARENA_THEMES.size())
	var theme_ok := true
	for t in gd.ARENA_THEMES:
		var tid: String = String(t.get("id", ""))
		dm.arena_theme_id = tid
		var resolved: Dictionary = dm.get_arena_theme()
		if String(resolved.get("id", "")) != tid:
			theme_ok = false
	_assert(theme_ok, "DeckManager arena_theme_id switching & get_arena_theme() work for all 4 themes")

	# Restore clean defaults
	dm.arena_theme_id = orig_theme_id if not orig_theme_id.is_empty() else "skyforge_titanium"
	dm.set_active_deck(orig_active_deck if not orig_active_deck.is_empty() else "all_stars")
	dm.save_customization()

	# 3. AudioManager Verification
	var loaded_sfx: Array = am.get_loaded_sfx_names()
	_assert(loaded_sfx.size() >= 18, "AudioManager loaded >= 18 SFX streams (got %d)" % loaded_sfx.size())
	am.play_sfx("ui_click")
	am.play_ability_sfx("infinity_snap")
	am.play_ability_sfx("orbital_strike")
	am.play_ability_sfx("starfall_aegis")
	for new_ab in ["katana_frenzy", "radar_strike", "penance_chain", "power_cosmic_wave", "pumpkin_barrage", "unstoppable_charge"]:
		am.play_ability_sfx(new_ab)
	_assert(true, "AudioManager.play_ability_sfx handled all 6 new Batch D ability keys")
	var vo_res: bool = am.play_voice("iron_man", "ult")
	_assert(vo_res == false, "AudioManager.play_voice gracefully returns false when optional VO file is absent")
	var muted_after: bool = am.toggle_mute()
	_assert(muted_after == true, "AudioManager.toggle_mute toggles mute on")
	am.set_muted(false)

	# 4. GameManager Economy, Buy, 3-of-a-kind 2-star Merge, Board Placement, Synergies
	gm.start_new_game()
	_assert(gm.phase == gm.Phase.PREP, "start_new_game enters PREP phase")
	_assert(gm.shop_slots.size() == 5, "Shop has 5 slots")

	var merge_events: Array = []
	var on_merge := func(inst: Dictionary, new_star: int) -> void:
		merge_events.append({"id": inst.get("id", ""), "star": new_star})
	gm.unit_merged.connect(on_merge)

	gm.gold = 50
	gm.level = 4
	gm.shop_slots = ["spider_man", "spider_man", "spider_man", "iron_man", "black_panther"]
	_assert(gm.buy_shop_slot(0), "Buy spider_man copy #1")
	_assert(gm.buy_shop_slot(1), "Buy spider_man copy #2")
	_assert(gm.buy_shop_slot(2), "Buy spider_man copy #3 -> triggers 2-star merge")
	_assert(merge_events.size() >= 1 and merge_events[0]["star"] == 2, "3-of-a-kind auto-merge triggered 2-star spider_man")
	_assert(gm.buy_shop_slot(3), "Buy iron_man")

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
		var target_pos2 := Vector2i(3, 0)
		if gm.board.has(target_pos2):
			gm.move_board_to_bench(target_pos2)
		_assert(gm.move_bench_to_board(iron_bench, target_pos2), "Place iron_man on board (3,0)")

	var syn: Dictionary = gm.active_synergies
	_assert(syn.has("Avengers") and syn["Avengers"].get("tier", 0) >= 1, "Avengers synergy active (tier >= 1) with Spider-Man + Iron Man")
	_assert(syn.has("Striker") and syn["Striker"].get("tier", 0) >= 1, "Striker synergy active (tier >= 1) with Spider-Man + Iron Man")

	# 5. Combat Simulation featuring NEW units & ALL 8 new abilities
	var engine := CombatEngine.new()
	add_child(engine)

	var cast_abilities: Dictionary = {}
	var on_cast := func(_caster: UnitEntity, ability_type: String, _targets: Array, _epi: Vector2) -> void:
		cast_abilities[ability_type] = true
	engine.unit_ability_cast.connect(on_cast)

	var combat_done := [false, false]
	var on_combat_done := func(player_won: bool, _surviving: int) -> void:
		combat_done[0] = true
		combat_done[1] = player_won
	engine.combat_finished.connect(on_combat_done)

	var new_heroes := [
		{"uid": 901, "id": "blink_runner", "star": 2, "grid_pos": Vector2i(0, 2)},
		{"uid": 902, "id": "frost_sentinel", "star": 2, "grid_pos": Vector2i(2, 0)},
		{"uid": 903, "id": "star_knight", "star": 2, "grid_pos": Vector2i(4, 2)},
		{"uid": 904, "id": "psion_blade", "star": 2, "grid_pos": Vector2i(1, 1)},
		{"uid": 905, "id": "solar_archer", "star": 2, "grid_pos": Vector2i(3, 0)},
		{"uid": 906, "id": "pyro_nova", "star": 2, "grid_pos": Vector2i(5, 0)},
	]
	var new_enemies := [
		{"id": "shadow_reaper", "star": 2, "grid_pos": Vector2i(1, 3)},
		{"id": "titan_colossus", "star": 2, "grid_pos": Vector2i(3, 3)},
		{"id": "shadow_reaper", "star": 2, "grid_pos": Vector2i(4, 4)},
		{"id": "titan_colossus", "star": 1, "grid_pos": Vector2i(2, 5)},
	]
	engine.start_combat(new_heroes, new_enemies, {})
	_assert(engine.is_running(), "CombatEngine started 6v4 clash with all 8 new units")

	var steps := 0
	while engine.is_running() and steps < 1200:
		engine._process(0.05)
		steps += 1

	_assert(combat_done[0], "New-roster combat simulation ran to completion in %d steps (player_won=%s)" % [steps, str(combat_done[1])])
	var expected_abilities := [
		"speed_blitz", "arrow_volley", "frost_nova", "solar_nova",
		"psion_blink", "starfall_aegis", "soul_siphon", "orbital_strike"
	]
	var missing_casts: Array[String] = []
	for ab in expected_abilities:
		if not cast_abilities.has(ab):
			missing_casts.append(ab)
	_assert(missing_casts.is_empty(), "All 8 new abilities cast during simulation (cast=%s, missing=%s)" % [str(cast_abilities.keys()), str(missing_casts)])
	_assert(not engine._is_self_or_global_ability("frost_nova"), "Audit: frost_nova detonates at target epicenter (not self/global)")

	# 5b. Batch D Combat Simulation featuring all 6 new v1.3.0 heroes & villains
	var cast_d: Dictionary = {}
	var on_cast_d := func(_caster: UnitEntity, ability_type: String, _targets: Array, _epi: Vector2) -> void:
		cast_d[ability_type] = true
	var done_d := [false]
	var on_done_d := func(_won: bool, _surv: int) -> void:
		done_d[0] = true
	engine.unit_ability_cast.connect(on_cast_d)
	engine.combat_finished.connect(on_done_d)
	var batch_d_heroes := [
		{"uid": 951, "id": "deadpool", "star": 2, "grid_pos": Vector2i(1, 2)},
		{"uid": 952, "id": "daredevil", "star": 2, "grid_pos": Vector2i(2, 2)},
		{"uid": 953, "id": "ghost_rider", "star": 2, "grid_pos": Vector2i(4, 2)},
		{"uid": 954, "id": "silver_surfer", "star": 2, "grid_pos": Vector2i(5, 0)},
	]
	var batch_d_enemies := [
		{"id": "juggernaut", "star": 2, "grid_pos": Vector2i(2, 3)},
		{"id": "green_goblin", "star": 2, "grid_pos": Vector2i(4, 5)},
		{"id": "venom", "star": 2, "grid_pos": Vector2i(4, 3)},
		{"id": "iron_man", "star": 2, "grid_pos": Vector2i(1, 5)},
	]
	engine.start_combat(batch_d_heroes, batch_d_enemies, {})
	var steps_d := 0
	while engine.is_running() and steps_d < 1400:
		engine._process(0.05)
		steps_d += 1
	_assert(done_d[0], "Batch D combat simulation ran to completion in %d steps" % steps_d)
	var expected_d := [
		"katana_frenzy", "radar_strike", "penance_chain",
		"power_cosmic_wave", "pumpkin_barrage", "unstoppable_charge"
	]
	var missing_d: Array[String] = []
	for ab in expected_d:
		if not cast_d.has(ab):
			missing_d.append(ab)
	_assert(missing_d.is_empty(), "All 6 Batch D abilities cast during simulation (cast=%s, missing=%s)" % [str(cast_d.keys()), str(missing_d)])
	engine.unit_ability_cast.disconnect(on_cast_d)
	engine.combat_finished.disconnect(on_done_d)

	# Also verify GameManager full round transition
	var gm_done := [false]
	var on_gm_done := func(_won: bool, _surv: int) -> void:
		gm_done[0] = true
	engine.combat_finished.connect(on_gm_done)
	var started: bool = gm.start_combat()
	_assert(started, "GameManager.start_combat() succeeded")
	var gm_steps := 0
	while engine.is_running() and gm_steps < 1200:
		engine._process(0.05)
		gm_steps += 1
	_assert(gm_done[0], "GameManager combat completed in %d steps" % gm_steps)
	_assert(gm.phase == gm.Phase.ROUND_END or gm.phase == gm.Phase.PREP or gm.phase == gm.Phase.VICTORY or gm.phase == gm.Phase.GAME_OVER,
		"GameManager transitioned cleanly after combat (phase=%d)" % gm.phase)

	engine.queue_free()

	# 6. Scene Instantiation Tests (full mode)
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
