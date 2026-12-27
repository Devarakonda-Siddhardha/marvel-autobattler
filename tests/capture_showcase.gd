extends Node

var _frame := 0
var _combat_elapsed := 0.0
var _combat_started := false
var _vfx_fired := false
var _mode := "menu"
var _out := "/tmp/shot.png"
var _menu: Node = null
var _arena: Node = null


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mode="):
			_mode = arg.substr(7)
		elif arg.begins_with("--out="):
			_out = arg.substr(6)

	if _mode in ["menu", "deck_builder", "customize", "profile", "collection", "ranked", "ranked_lb"]:
		var menu_scene := load("res://scenes/main_menu.tscn") as PackedScene
		_menu = menu_scene.instantiate()
		add_child(_menu)
		if _mode == "deck_builder":
			call_deferred("_open_db_tab", 0)
		elif _mode == "customize":
			call_deferred("_open_db_tab", 1)
		elif _mode == "profile":
			call_deferred("_open_modal", "profile")
		elif _mode == "collection":
			call_deferred("_open_modal", "collection")
		elif _mode == "ranked":
			call_deferred("_open_modal", "ranked")
		elif _mode == "ranked_lb":
			call_deferred("_open_modal", "ranked_lb")
	else:
		var arena_scene := load("res://scenes/battle_arena.tscn") as PackedScene
		_arena = arena_scene.instantiate()
		add_child(_arena)
		_setup_arena_for_mode()


func _setup_arena_for_mode() -> void:
	if not GameManager:
		return
	GameManager.start_new_game()
	GameManager.board.clear()
	for i in range(GameManager.bench.size()):
		GameManager.bench[i] = null

	var round_num := 3
	var heroes: Array = []
	var bench_ids: Array = []
	var shop_ids: Array = []

	if _mode == "prep_act1":
		round_num = 3
		GameManager.gold = 24
		GameManager.level = 5
		# All 5 archetypes: small_fast (spider_man), normal (iron_man), huge (hulk), robed (doctor_strange), floating (storm)
		heroes = [
			["spider_man", Vector2i(1, 2), 2],
			["hulk", Vector2i(3, 2), 2],
			["iron_man", Vector2i(5, 2), 2],
			["doctor_strange", Vector2i(1, 0), 2],
			["storm", Vector2i(4, 0), 2],
		]
		bench_ids = ["captain_america", "wolverine", "thor", "solar_archer"]
		shop_ids = ["captain_america", "wolverine", "thor", "iron_man", "spider_man"]
	elif _mode == "prep_act2":
		round_num = 6
		GameManager.gold = 32
		GameManager.level = 6
		# Act 2 Sanctum Citadel with Villains showcase
		heroes = [
			["venom", Vector2i(2, 2), 2],
			["doctor_doom", Vector2i(4, 2), 2],
			["magneto", Vector2i(1, 0), 2],
			["loki", Vector2i(3, 0), 2],
			["shadow_reaper", Vector2i(5, 0), 2],
		]
		bench_ids = ["thanos", "titan_colossus", "ultron", "scarlet_witch"]
		shop_ids = ["magneto", "loki", "venom", "doctor_doom", "shadow_reaper"]
	elif _mode == "battle_v13":
		round_num = 10
		GameManager.gold = 36
		GameManager.level = 8
		heroes = [
			["deadpool", Vector2i(1, 2), 2],
			["daredevil", Vector2i(2, 2), 2],
			["juggernaut", Vector2i(3, 2), 2],
			["ghost_rider", Vector2i(4, 2), 2],
			["green_goblin", Vector2i(0, 0), 2],
			["spider_man", Vector2i(2, 0), 2],
			["frost_sentinel", Vector2i(3, 0), 2],
			["silver_surfer", Vector2i(5, 0), 2],
		]
		bench_ids = ["venom", "solar_archer", "doctor_doom", "iron_man"]
		shop_ids = ["deadpool", "ghost_rider", "silver_surfer", "green_goblin", "juggernaut"]
	else:
		# battle_act3, desktop_battle, combat
		round_num = 12
		GameManager.gold = 40
		GameManager.level = 7
		heroes = [
			["hulk", Vector2i(2, 2), 2],
			["captain_america", Vector2i(4, 2), 2],
			["thor", Vector2i(3, 1), 2],
			["iron_man", Vector2i(1, 0), 2],
			["pyro_nova", Vector2i(5, 0), 2],
		]
		bench_ids = ["spider_man", "doctor_strange", "storm", "wolverine"]
		shop_ids = ["iron_man", "hulk", "thor", "pyro_nova", "captain_america"]

	GameManager.round_num = round_num
	var next_uid := 700
	for h in heroes:
		GameManager.board[h[1]] = {
			"uid": next_uid,
			"id": h[0],
			"star": h[2],
			"location": "board",
			"slot": -1,
			"grid_pos": h[1],
		}
		next_uid += 1

	for i in range(bench_ids.size()):
		GameManager.bench[i] = {
			"uid": next_uid,
			"id": bench_ids[i],
			"star": 1,
			"location": "bench",
			"slot": i,
			"grid_pos": Vector2i(-1, -1),
		}
		next_uid += 1

	GameManager.shop_slots = shop_ids
	GameManager.board_updated.emit(GameManager.board)
	GameManager.bench_updated.emit(GameManager.bench)
	GameManager.shop_updated.emit(GameManager.shop_slots, false)
	GameManager.round_changed.emit(round_num, GameData.get_wave(round_num))

	var hud_node := _arena.get_node_or_null("HUD")
	if hud_node != null and "_toast_label" in hud_node and hud_node._toast_label != null:
		if hud_node._toast_tween != null and hud_node._toast_tween.is_running():
			hud_node._toast_tween.kill()
		hud_node._toast_label.text = ""
		hud_node._toast_label.modulate.a = 0.0

	if _mode in ["combat", "battle_act3", "desktop_battle", "battle_v13"]:
		call_deferred("_begin_combat")


func _open_db_tab(tab_idx: int) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if _menu != null and _menu.has_method("open_deck_builder"):
		_menu.open_deck_builder(tab_idx)
		print("OPENED_DECK_BUILDER tab=", tab_idx)


func _open_modal(which: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if _menu == null:
		return
	if which == "profile" and _menu.has_method("open_profile"):
		_menu.open_profile()
	elif which == "collection" and _menu.has_method("open_collection"):
		_menu.open_collection()
	elif which == "ranked" and _menu.has_method("open_ranked"):
		_menu.open_ranked(0)
	elif which == "ranked_lb" and _menu.has_method("open_ranked"):
		_menu.open_ranked(1)
	print("OPENED_MODAL ", which)


func _begin_combat() -> void:
	for _i in range(4):
		await get_tree().process_frame
	var ok: bool = GameManager.start_combat()
	_combat_started = ok
	_combat_elapsed = 0.0
	var ce: CombatEngine = _arena.get_node_or_null("CombatEngine") as CombatEngine
	var cnt := ce.get_entities().size() if ce != null else -1
	print("START_COMBAT ok=", ok, " phase=", GameManager.phase, " entities=", cnt)


func _fire_showcase_vfx() -> void:
	if _arena == null:
		return
	var vfx: VFXManager = _arena.get_node_or_null("VFXManager") as VFXManager
	if vfx == null:
		return
	if _mode == "battle_v13":
		var p_dp: Vector3 = _arena.grid_to_world(Vector2i(1, 2))
		var p_gr: Vector3 = _arena.grid_to_world(Vector2i(4, 2))
		var p_jg: Vector3 = _arena.grid_to_world(Vector2i(3, 2))
		var p_gg: Vector3 = _arena.grid_to_world(Vector2i(0, 0))
		var p_ss: Vector3 = _arena.grid_to_world(Vector2i(5, 0))
		var p_sp: Vector3 = _arena.grid_to_world(Vector2i(2, 0))
		var e_1: Vector3 = _arena.grid_to_world(Vector2i(1, 3))
		var e_2: Vector3 = _arena.grid_to_world(Vector2i(3, 3))
		var e_3: Vector3 = _arena.grid_to_world(Vector2i(4, 3))
		vfx.spawn_ability_vfx("power_cosmic_wave", p_ss, [e_2, e_3] as Array[Vector3], e_2)
		vfx.spawn_ability_vfx("penance_chain", p_gr, [e_3] as Array[Vector3], e_3)
		vfx.spawn_ability_vfx("pumpkin_barrage", p_gg, [e_1] as Array[Vector3], e_1)
		vfx.spawn_ability_vfx("katana_frenzy", p_dp, [e_1] as Array[Vector3], e_1)
		vfx.spawn_ability_vfx("unstoppable_charge", p_jg, [e_2] as Array[Vector3], e_2)
		vfx.spawn_web_shot(p_sp, e_1)
		vfx.spawn_floating_text(e_2 + Vector3(0.0, 2.2, 0.0), "415!", Color(0.45, 0.92, 1.0), true)
		vfx.spawn_floating_text(e_3 + Vector3(0.0, 2.2, 0.0), "290", Color(1.0, 0.62, 0.16), false)
		return
	var p_hulk: Vector3 = _arena.grid_to_world(Vector2i(2, 2))
	var p_cap: Vector3 = _arena.grid_to_world(Vector2i(4, 2))
	var p_im: Vector3 = _arena.grid_to_world(Vector2i(1, 0))
	var p_ht: Vector3 = _arena.grid_to_world(Vector2i(5, 0))
	var e_th: Vector3 = _arena.grid_to_world(Vector2i(2, 3))
	var e_tc: Vector3 = _arena.grid_to_world(Vector2i(4, 3))
	var e_dd: Vector3 = _arena.grid_to_world(Vector2i(1, 4))
	vfx.spawn_ability_vfx("stun_slam", p_hulk, [e_th, e_tc] as Array[Vector3], e_th)
	vfx.spawn_ability_vfx("solar_nova", p_ht, [e_tc, e_th] as Array[Vector3], e_tc)
	vfx.spawn_repulsor_laser(p_im, e_dd, true)
	vfx.spawn_crit_burst(e_th + Vector3(0.0, 1.2, 0.0))
	vfx.spawn_particle_burst(e_tc + Vector3(0.0, 1.1, 0.0), Color(1.0, 0.55, 0.18), 18, 5.2, 0.45)
	vfx.spawn_floating_text(e_th + Vector3(0.0, 2.2, 0.0), "342!", Color(1.0, 0.88, 0.22), true)
	vfx.spawn_floating_text(e_tc + Vector3(0.0, 2.2, 0.0), "218", Color(1.0, 0.96, 0.92), false)
	vfx.spawn_floating_text(p_cap + Vector3(0.0, 2.0, 0.0), "185", Color(1.0, 0.42, 0.42), false)


func _process(delta: float) -> void:
	_frame += 1
	if _mode in ["combat", "battle_act3", "desktop_battle", "battle_v13"]:
		if _combat_started:
			_combat_elapsed += minf(delta, 0.05)
			var vfx_t := 0.55 if _mode == "battle_v13" else 2.08
			var quit_t := 0.72 if _mode == "battle_v13" else 2.20
			if not _vfx_fired and _combat_elapsed >= vfx_t:
				_vfx_fired = true
				_fire_showcase_vfx()
			if _combat_elapsed >= quit_t:
				var ce: CombatEngine = _arena.get_node_or_null("CombatEngine") as CombatEngine
				var alive := 0
				var total := 0
				if ce != null:
					total = ce.get_entities().size()
					for e in ce.get_entities():
						if e != null and e.is_alive:
							alive += 1
				print("SAVING_COMBAT mode=", _mode, " out=", _out, " phase=", GameManager.phase, " alive=", alive, "/", total, " t=%.2fs" % _combat_elapsed)
				get_viewport().get_texture().get_image().save_png(_out)
				get_tree().quit(0)
		elif _frame > 300:
			print("ERROR: combat failed to start in time")
			get_tree().quit(1)
	elif _mode in ["menu", "deck_builder", "customize", "profile", "collection", "ranked", "ranked_lb", "prep_act1", "prep_act2", "portrait"]:
		var target := 45 if _mode == "ranked_lb" else (18 if _mode in ["deck_builder", "customize", "profile", "collection", "ranked", "prep_act1", "prep_act2"] else 12)
		if _frame == target:
			print("SAVING_MODE mode=", _mode, " out=", _out, " size=", get_viewport().get_visible_rect().size)
			get_viewport().get_texture().get_image().save_png(_out)
			get_tree().quit(0)
	else:
		if _frame == 12:
			get_viewport().get_texture().get_image().save_png(_out)
			get_tree().quit(0)
