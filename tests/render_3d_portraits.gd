extends Node

var _ids: Array[String] = [
	"iron_man", "captain_america", "thor", "hulk", "spider_man",
	"doctor_strange", "scarlet_witch", "wolverine", "black_panther", "storm",
	"thanos", "loki", "magneto", "doctor_doom", "ultron", "venom", "minion_drone",
	"blink_runner", "solar_archer", "frost_sentinel", "pyro_nova",
	"psion_blade", "star_knight", "shadow_reaper", "titan_colossus",
	"deadpool", "daredevil", "ghost_rider", "silver_surfer", "green_goblin", "juggernaut"
]

# Tuned [bust_y, dist, yaw_deg] framing for all 31 Bob 1.3.1 chibi-heroic models
# so big chibi heads, crowns, Loki horns, Hela antlers, Torch flames, and Cap shield stay inside frame.
const FRAMING: Dictionary = {
	"iron_man": [1.45, 3.05, 18.0],
	"captain_america": [1.40, 3.35, -22.0],
	"thor": [1.60, 3.40, 18.0],
	"hulk": [1.74, 3.85, 16.0],
	"spider_man": [1.22, 2.60, 20.0],
	"doctor_strange": [1.53, 3.25, 18.0],
	"scarlet_witch": [1.62, 3.40, 18.0],
	"wolverine": [1.34, 2.85, 20.0],
	"black_panther": [1.30, 2.75, 20.0],
	"storm": [1.68, 3.20, 18.0],
	"thanos": [1.85, 4.05, 16.0],
	"loki": [1.90, 4.00, 18.0],
	"magneto": [1.63, 3.15, 18.0],
	"doctor_doom": [1.66, 3.55, 18.0],
	"ultron": [1.58, 3.35, 18.0],
	"venom": [1.80, 3.95, 16.0],
	"minion_drone": [1.10, 3.35, 22.0],
	"blink_runner": [1.37, 2.90, 20.0],
	"solar_archer": [1.50, 3.20, 18.0],
	"frost_sentinel": [1.61, 3.45, 18.0],
	"pyro_nova": [1.86, 3.70, 18.0],
	"psion_blade": [1.38, 2.95, 20.0],
	"star_knight": [1.74, 3.35, 18.0],
	"shadow_reaper": [1.90, 4.00, 18.0],
	"titan_colossus": [1.86, 4.05, 16.0],
	"deadpool": [1.36, 2.90, 20.0],
	"daredevil": [1.38, 2.95, 20.0],
	"ghost_rider": [1.78, 3.65, 18.0],
	"silver_surfer": [1.65, 3.30, 18.0],
	"green_goblin": [1.74, 3.45, 18.0],
	"juggernaut": [1.88, 4.10, 16.0],
}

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
	env.ambient_light_color = Color(0.72, 0.80, 0.96)
	env.ambient_light_energy = 0.86
	env.glow_enabled = false
	_env.environment = env
	add_child(_env)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-26, 26, 0)
	key.light_color = Color(1.0, 0.97, 0.92)
	key.light_energy = 1.32
	add_child(key)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-12, -62, 0)
	fill.light_color = Color(0.82, 0.90, 1.0)
	fill.light_energy = 0.48
	add_child(fill)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-18, -148, 0)
	rim.light_color = Color(0.50, 0.88, 1.0)
	rim.light_energy = 1.35
	add_child(rim)

	_cam = Camera3D.new()
	_cam.fov = 26.0
	_cam.current = true
	add_child(_cam)

	_holder = Node3D.new()
	add_child(_holder)
	_load_current()


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found := _find_anim_player(c)
		if found != null:
			return found
	return null


func _load_current() -> void:
	for c in _holder.get_children():
		c.queue_free()
	if _idx >= _ids.size():
		print("PORTRAITS_DONE count=%d" % _ids.size())
		get_tree().quit(0)
		return

	var uid: String = _ids[_idx]
	var f: Array = FRAMING.get(uid, [1.58, 2.55, 20.0])
	var bust_y: float = float(f[0])
	var dist: float = float(f[1])
	var yaw_deg: float = float(f[2])

	var path := "res://assets/models/%s.glb" % uid
	var anim_used := "none"
	if ResourceLoader.exists(path):
		var sc := load(path) as PackedScene
		var inst := sc.instantiate() as Node3D
		inst.rotation_degrees.y = yaw_deg
		_holder.add_child(inst)
		var ap := _find_anim_player(inst)
		if ap != null:
			for candidate in ["idle", "idle_loop"]:
				if ap.has_animation(candidate):
					ap.play(candidate)
					ap.advance(0.30)
					anim_used = candidate
					break
	print("LOAD %s anim=%s bust_y=%.2f dist=%.2f yaw=%.0f" % [uid, anim_used, bust_y, dist, yaw_deg])

	_cam.position = Vector3(0.0, bust_y + 0.10, dist)
	_cam.look_at(Vector3(0.0, bust_y, 0.0), Vector3.UP)
	_frame = 0


func _process(_delta: float) -> void:
	_frame += 1
	if _frame == 5 and _idx < _ids.size():
		var uid: String = _ids[_idx]
		var img := get_viewport().get_texture().get_image()
		var out_path := "/tmp/portrait_raw_%s.png" % uid
		img.save_png(out_path)
		print("SAVED ", uid, " size=", img.get_width(), "x", img.get_height())
		_idx += 1
		_load_current()
