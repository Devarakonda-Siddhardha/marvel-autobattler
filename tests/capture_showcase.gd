extends Node

var _frame := 0
var _combat_frame := -1
var _combat_started := false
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

	if _mode in ["menu", "deck_builder", "customize"]:
		var menu_scene := load("res://scenes/main_menu.tscn") as PackedScene
		_menu = menu_scene.instantiate()
		add_child(_menu)
		if _mode == "deck_builder":
			call_deferred("_open_db_tab", 0)
		elif _mode == "customize":
			call_deferred("_open_db_tab", 1)
	else:
		var arena_scene := load("res://scenes/battle_arena.tscn") as PackedScene
		_arena = arena_scene.instantiate()
		add_child(_arena)
		if GameManager:
			GameManager.start_new_game()
			GameManager.gold = 35
			GameManager.level = 6
			GameManager.round_num = 12
			GameManager.board.clear()
			var heroes := [
				["star_knight", Vector2i(1, 2), 2],
				["frost_sentinel", Vector2i(3, 2), 2],
				["blink_runner", Vector2i(5, 2), 2],
				["pyro_nova", Vector2i(1, 0), 2],
				["iron_man", Vector2i(4, 0), 2],
			]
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
			# Populate bench with showcase units including new Blender sculpts
			for i in range(GameManager.bench.size()):
				GameManager.bench[i] = null
			var bench_ids := ["solar_archer", "psion_blade", "shadow_reaper", "titan_colossus"]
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
			# Show new Blender portraits right inside the shop cards
			GameManager.shop_slots = ["star_knight", "pyro_nova", "frost_sentinel", "shadow_reaper", "titan_colossus"]
			GameManager.board_updated.emit(GameManager.board)
			GameManager.bench_updated.emit(GameManager.bench)
			GameManager.shop_updated.emit(GameManager.shop_slots, false)
			GameManager.round_changed.emit(12, GameData.get_wave(12))
			var hud_node := _arena.get_node_or_null("HUD")
			if hud_node != null and "_toast_label" in hud_node and hud_node._toast_label != null:
				if hud_node._toast_tween != null and hud_node._toast_tween.is_running():
					hud_node._toast_tween.kill()
				hud_node._toast_label.text = ""
				hud_node._toast_label.modulate.a = 0.0
			if _mode == "combat":
				# Give units a moment to spawn on the board before starting combat
				call_deferred("_begin_combat")


func _open_db_tab(tab_idx: int) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if _menu != null and _menu.has_method("open_deck_builder"):
		_menu.open_deck_builder(tab_idx)
		print("OPENED_DECK_BUILDER tab=", tab_idx)


func _begin_combat() -> void:
	for _i in range(4):
		await get_tree().process_frame
	var ok: bool = GameManager.start_combat()
	_combat_started = ok
	_combat_frame = 0
	var ce: CombatEngine = _arena.get_node_or_null("CombatEngine") as CombatEngine
	var cnt := ce.get_entities().size() if ce != null else -1
	print("START_COMBAT ok=", ok, " phase=", GameManager.phase, " entities=", cnt)


func _fire_showcase_vfx() -> void:
	if _arena == null:
		return
	var vfx: VFXManager = _arena.get_node_or_null("VFXManager") as VFXManager
	if vfx == null:
		return
	var p_sk: Vector3 = _arena.grid_to_world(Vector2i(1, 2))
	var p_fs: Vector3 = _arena.grid_to_world(Vector2i(3, 2))
	var p_pn: Vector3 = _arena.grid_to_world(Vector2i(1, 0))
	var p_im: Vector3 = _arena.grid_to_world(Vector2i(4, 0))
	var e_th: Vector3 = _arena.grid_to_world(Vector2i(2, 3))
	var e_tc: Vector3 = _arena.grid_to_world(Vector2i(4, 3))
	var e_dd: Vector3 = _arena.grid_to_world(Vector2i(1, 4))
	vfx.spawn_ability_vfx("starfall_aegis", p_sk, [p_sk, p_fs] as Array[Vector3], p_sk)
	vfx.spawn_ability_vfx("frost_nova", p_fs, [e_th, e_tc] as Array[Vector3], e_th)
	vfx.spawn_ability_vfx("solar_nova", p_pn, [e_dd, e_th] as Array[Vector3], e_dd)
	vfx.spawn_ability_vfx("orbital_strike", e_tc, [p_sk, p_fs] as Array[Vector3], p_fs)
	vfx.spawn_repulsor_laser(p_im, e_tc, true)


func _process(_delta: float) -> void:
	_frame += 1
	if _mode == "combat":
		if _combat_started:
			_combat_frame += 1
			# Trigger showcase VFX mid-clash so live screenshot captures spells in action
			if _combat_frame == 24:
				_fire_showcase_vfx()
			if _combat_frame == 30:
				var ce: CombatEngine = _arena.get_node_or_null("CombatEngine") as CombatEngine
				var alive := 0
				var total := 0
				if ce != null:
					total = ce.get_entities().size()
					for e in ce.get_entities():
						if e != null and e.is_alive:
							alive += 1
				print("SAVING_COMBAT out=", _out, " phase=", GameManager.phase, " (COMBAT=", GameManager.Phase.COMBAT, ") alive=", alive, "/", total, " combat_frame=", _combat_frame)
				get_viewport().get_texture().get_image().save_png(_out)
				get_tree().quit(0)
		elif _frame > 180:
			print("ERROR: combat failed to start in time")
			get_tree().quit(1)
	elif _mode in ["menu", "deck_builder", "customize", "portrait"]:
		var target := 14 if _mode in ["deck_builder", "customize"] else 12
		if _frame == target:
			print("SAVING_MODE mode=", _mode, " out=", _out, " size=", get_viewport().get_visible_rect().size)
			get_viewport().get_texture().get_image().save_png(_out)
			get_tree().quit(0)
	else:
		if _frame == 12:
			get_viewport().get_texture().get_image().save_png(_out)
			get_tree().quit(0)
