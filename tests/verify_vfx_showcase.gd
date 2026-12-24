extends Node

var _frame := 0
var _arena: Node = null

func _ready() -> void:
	var scene := load("res://scenes/battle_arena.tscn") as PackedScene
	_arena = scene.instantiate()
	add_child(_arena)

func _process(_delta: float) -> void:
	_frame += 1
	if _frame == 8:
		var vfx: VFXManager = _arena.get_node("VFXManager")
		# Showcase Spider-Man Web Shooter + Radial 3D Spider-Web Net
		vfx.spawn_web_shot(_arena.grid_to_world(Vector2i(1, 1)), _arena.grid_to_world(Vector2i(1, 4)), true)
		# Showcase Iron Man Unibeam Laser Cannon with golden energy rings
		vfx.spawn_repulsor_laser(_arena.grid_to_world(Vector2i(4, 1)), _arena.grid_to_world(Vector2i(4, 4)), true)
		# Showcase Captain America Boomeranging Vibranium Shield
		vfx.spawn_vibranium_shield_throw(_arena.grid_to_world(Vector2i(2, 1)), _arena.grid_to_world(Vector2i(2, 4)))
		# Showcase Thor Sky Lightning
		vfx.spawn_lightning_strike(_arena.grid_to_world(Vector2i(0, 4)), Color(0.55, 0.92, 1.0))
		# Showcase Thanos 6-Stone Infinity Snap
		vfx.spawn_infinity_snap(_arena.grid_to_world(Vector2i(5, 4)))
		# Showcase Wolverine Claw Slashes
		vfx.spawn_claw_slashes(_arena.grid_to_world(Vector2i(3, 3)), Color(0.95, 0.98, 1.0), 4)
	elif _frame == 9:
		get_viewport().get_texture().get_image().save_png("/tmp/verify_vfx_showcase.png")
		get_tree().quit(0)
