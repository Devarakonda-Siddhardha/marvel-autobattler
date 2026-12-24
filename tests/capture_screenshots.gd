extends Node

var _frame := 0
var _stage := 0
var _prefix := "/tmp/verify"

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--prefix="):
			_prefix = arg.substr(9)
	var scene := load("res://scenes/battle_arena.tscn") as PackedScene
	var arena := scene.instantiate()
	add_child(arena)
	if GameManager:
		GameManager.gold = 20
		GameManager.buy_shop_slot(0)
		GameManager.buy_shop_slot(1)
		GameManager.buy_shop_slot(2)

func _process(_delta: float) -> void:
	_frame += 1
	if _stage == 0 and _frame == 12:
		get_viewport().get_texture().get_image().save_png(_prefix + "_prep.png")
		if GameManager:
			GameManager.start_combat()
		_stage = 1
		_frame = 0
	elif _stage == 1 and _frame == 25:
		get_viewport().get_texture().get_image().save_png(_prefix + "_combat.png")
		get_tree().quit(0)
