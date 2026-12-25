extends Node

var _frame := 0
var _mode := "menu"
var _out := "/tmp/shot.png"
var _arena: Node = null

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mode="):
			_mode = arg.substr(7)
		elif arg.begins_with("--out="):
			_out = arg.substr(6)

	if _mode == "menu":
		var menu_scene := load("res://scenes/main_menu.tscn") as PackedScene
		add_child(menu_scene.instantiate())
	else:
		var arena_scene := load("res://scenes/battle_arena.tscn") as PackedScene
		_arena = arena_scene.instantiate()
		add_child(_arena)
		if GameManager:
			GameManager.gold = 30
			GameManager.buy_shop_slot(0)
			GameManager.buy_shop_slot(1)
			GameManager.buy_shop_slot(2)
			if _mode == "combat":
				call_deferred("_start_fight")
			if _mode == "vfx":
				# Place iconic Avengers vs Thanos/Villains lineup for showcase screenshot!
				GameManager.board.clear()
				var heroes := [
					["iron_man", Vector2i(1, 1)],
					["spider_man", Vector2i(2, 2)],
					["captain_america", Vector2i(3, 2)],
					["thor", Vector2i(4, 1)],
					["hulk", Vector2i(0, 2)],
					["doctor_strange", Vector2i(5, 0)],
				]
				var next_uid := 500
				for h in heroes:
					GameManager.board[h[1]] = {
						"uid": next_uid, "id": h[0], "star": 2,
						"location": "board", "slot": -1, "grid_pos": h[1]
					}
					next_uid += 1
				GameManager.round_num = 12 # Final Boss Thanos & Cabal wave!
				GameManager.board_updated.emit(GameManager.board)
				GameManager.round_changed.emit(12, GameData.get_wave(12))

func _start_fight() -> void:
	await get_tree().create_timer(0.5).timeout
	print("START_COMBAT ", GameManager.start_combat(), " phase=", GameManager.phase)


func _process(_delta: float) -> void:
	_frame += 1
	if _mode == "vfx" and _frame == 8 and _arena != null:
		var vfx: VFXManager = _arena.get_node("VFXManager")
		vfx.spawn_repulsor_laser(_arena.grid_to_world(Vector2i(1, 1)), _arena.grid_to_world(Vector2i(1, 4)), true)
		vfx.spawn_web_shot(_arena.grid_to_world(Vector2i(2, 2)), _arena.grid_to_world(Vector2i(2, 4)), true)
		vfx.spawn_vibranium_shield_throw(_arena.grid_to_world(Vector2i(3, 2)), _arena.grid_to_world(Vector2i(3, 4)))
		vfx.spawn_lightning_strike(_arena.grid_to_world(Vector2i(4, 4)), Color(0.55, 0.92, 1.0))
		vfx.spawn_infinity_snap(_arena.grid_to_world(Vector2i(3, 5)))
		AudioManager.play_voice("wolverine", "ability")
	var target_frame := 9 if _mode == "vfx" else (260 if _mode == "combat" else 10)
	if _frame == target_frame:
		get_viewport().get_texture().get_image().save_png(_out)
		get_tree().quit(0)
