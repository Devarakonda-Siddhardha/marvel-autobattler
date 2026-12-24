extends Node

var _ids: Array[String] = [
	"iron_man", "captain_america", "thor", "hulk", "spider_man",
	"doctor_strange", "scarlet_witch", "wolverine", "black_panther", "storm",
	"thanos", "loki", "magneto", "doctor_doom", "ultron", "venom", "minion_drone"
]
var _idx := 0
var _frame := 0
var _holder: Node3D
var _cam: Camera3D
var _env: WorldEnvironment

func _ready() -> void:
	get_viewport().transparent_bg = true
	_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.70, 0.78, 0.94)
	env.ambient_light_energy = 1.05
	env.glow_enabled = false
	_env.environment = env
	add_child(_env)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-28, 24, 0)
	key.light_energy = 1.55
	add_child(key)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-16, -145, 0)
	rim.light_color = Color(0.55, 0.88, 1.0)
	rim.light_energy = 1.35
	add_child(rim)

	_cam = Camera3D.new()
	_cam.fov = 26.0
	_cam.current = true
	add_child(_cam)

	_holder = Node3D.new()
	add_child(_holder)
	_load_current()

func _load_current() -> void:
	for c in _holder.get_children():
		c.queue_free()
	if _idx >= _ids.size():
		print("PORTRAITS_DONE")
		get_tree().quit(0)
		return
	var uid: String = _ids[_idx]

	var path := "res://assets/models/%s.glb" % uid
	if ResourceLoader.exists(path):
		var sc := load(path) as PackedScene
		var inst := sc.instantiate() as Node3D
		inst.rotation_degrees.y = 20.0
		_holder.add_child(inst)

	var bust_y := 1.48
	var dist := 2.25
	if uid in ["hulk", "thanos"]:
		bust_y = 1.80
		dist = 2.85
	elif uid == "loki":
		bust_y = 1.62
		dist = 2.60
	elif uid in ["venom", "thor", "doctor_doom", "ultron"]:
		bust_y = 1.60
		dist = 2.50
	elif uid == "spider_man":
		bust_y = 1.42
		dist = 2.08
	elif uid == "minion_drone":
		bust_y = 0.90
		dist = 2.15
	_cam.position = Vector3(0.0, bust_y + 0.12, dist)
	_cam.look_at(Vector3(0.0, bust_y, 0.0), Vector3.UP)
	_frame = 0

func _process(_delta: float) -> void:
	_frame += 1
	if _frame == 4 and _idx < _ids.size():
		var uid: String = _ids[_idx]
		var img := get_viewport().get_texture().get_image()
		img.save_png("/tmp/portrait_raw_%s.png" % uid)
		print("SAVED ", uid)
		_idx += 1
		_load_current()
