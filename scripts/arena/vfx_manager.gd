class_name VFXManager
extends Node3D

## Dedicated 3D Superhero VFX & floating damage/crit numbers for Marvel Autobattler.
## Every Marvel Hero & Villain has bespoke basic-attack AND ultimate-ability 3D visuals
## built from lightweight procedural meshes + Tweens for smooth Desktop & Android performance.

var _active_effects: Array[Node3D] = []


func clear_all() -> void:
	for node in _active_effects:
		if is_instance_valid(node):
			node.queue_free()
	_active_effects.clear()


func _register(node: Node3D) -> void:
	add_child(node)
	_active_effects.append(node)


func _cleanup_node(node: Node3D) -> void:
	_active_effects.erase(node)
	if is_instance_valid(node):
		node.queue_free()


func _make_unshaded_mat(color: Color, emission_energy: float = 2.0, transparent: bool = true) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = Color(color.r, color.g, color.b, 1.0)
	mat.emission_energy_multiplier = emission_energy
	if transparent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _orient_towards(node: Node3D, target: Vector3) -> void:
	var diff := target - node.global_position
	if diff.length_squared() < 0.0001:
		return
	var dir := diff.normalized()
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	node.look_at(target, up)


## Floating 3D damage / heal / shield / crit / ability name text
func spawn_floating_text(world_pos: Vector3, text: String, color: Color = Color.WHITE, is_crit: bool = false) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 46 if is_crit else 34
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0.05, 0.05, 0.08, 0.95)
	lbl.modulate = color
	var jitter := Vector3(randf_range(-0.32, 0.32), 0.0, randf_range(-0.22, 0.22))
	lbl.position = world_pos + Vector3(0.0, 2.45, 0.0) + jitter
	lbl.scale = Vector3.ONE * (1.35 if is_crit else 0.95)
	_register(lbl)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "position:y", lbl.position.y + (1.35 if is_crit else 0.95), 0.78).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if is_crit:
		tween.tween_property(lbl, "scale", Vector3.ONE * 1.05, 0.22).set_ease(Tween.EASE_OUT)
	tween.tween_property(lbl, "modulate:a", 0.0, 0.45).set_delay(0.35)
	tween.chain().tween_callback(_cleanup_node.bind(lbl))


# ==============================================================================
# DEDICATED BASIC ATTACK VFX PER HERO & VILLAIN
# ==============================================================================

func spawn_unit_basic_attack(unit_id: String, from_pos: Vector3, to_pos: Vector3, is_ranged: bool, accent: Color = Color(0.3, 0.85, 1.0)) -> void:
	match unit_id:
		"spider_man":
			spawn_web_shot(from_pos, to_pos, false)
		"iron_man":
			spawn_repulsor_laser(from_pos, to_pos, false)
		"captain_america":
			spawn_vibranium_shield_throw(from_pos, to_pos)
		"thor":
			spawn_jagged_arc(from_pos + Vector3(0.0, 1.4, 0.0), to_pos + Vector3(0.0, 1.1, 0.0), Color(0.55, 0.9, 1.0), 0.08, 0.28)
			spawn_hit_burst(to_pos + Vector3(0.0, 1.1, 0.0), Color(0.65, 0.94, 1.0), 0.72)
		"hulk":
			spawn_shockwave(to_pos, Color(0.24, 0.98, 0.36), 1.65, 0.30)
			spawn_debris_burst(to_pos, Color(0.35, 0.9, 0.35), 4)
		"wolverine":
			spawn_claw_slashes(to_pos, Color(0.88, 0.96, 1.0), 3)
		"black_panther":
			spawn_claw_slashes(to_pos, Color(0.76, 0.34, 1.0), 3)
			spawn_hit_burst(to_pos + Vector3(0.0, 1.1, 0.0), Color(0.7, 0.3, 1.0), 0.65)
		"doctor_strange":
			spawn_eldritch_bolt(from_pos, to_pos)
		"scarlet_witch":
			spawn_chaos_orb_projectile(from_pos, to_pos)
		"storm":
			spawn_jagged_arc(from_pos + Vector3(0.0, 1.5, 0.0), to_pos + Vector3(0.0, 1.1, 0.0), Color(0.62, 0.95, 1.0), 0.07, 0.25)
			spawn_hit_burst(to_pos + Vector3(0.0, 1.1, 0.0), Color(0.7, 0.96, 1.0), 0.6)
		"thanos":
			spawn_beam(from_pos, to_pos, Color(0.86, 0.42, 1.0), 0.14, 0.26)
			spawn_shockwave(to_pos, Color(1.0, 0.82, 0.24), 1.5, 0.28)
		"loki":
			spawn_scepter_bolt(from_pos, to_pos)
		"magneto":
			spawn_metal_shards(from_pos, to_pos)
		"doctor_doom":
			spawn_beam(from_pos, to_pos, Color(0.22, 1.0, 0.46), 0.13, 0.26)
		"ultron":
			spawn_beam(from_pos, to_pos, Color(1.0, 0.16, 0.22), 0.11, 0.24)
		"venom":
			spawn_symbiote_tendril(from_pos, to_pos)
		"minion_drone":
			spawn_dual_blaster(from_pos, to_pos, Color(1.0, 0.24, 0.24))
		_:
			if is_ranged:
				spawn_projectile(from_pos, to_pos, accent, 0.18)
			else:
				spawn_hit_burst(to_pos + Vector3(0.0, 1.05, 0.0), Color(1.0, 0.85, 0.35), 0.55)


# ==============================================================================
# BESPOKE MARVEL VFX PRIMITIVES
# ==============================================================================

## Spider-Man Web Shooter: crisp twin silk strands from wrist + white web splat
func spawn_web_shot(from_pos: Vector3, to_pos: Vector3, heavy: bool = false) -> void:
	var start := from_pos + Vector3(0.0, 1.25, 0.0)
	var end := to_pos + Vector3(0.0, 1.05, 0.0)
	var diff := end - start
	var length := maxf(diff.length(), 0.2)
	var dur := 0.55 if heavy else 0.30

	var root := Node3D.new()
	root.position = (start + end) * 0.5
	_register(root)
	_orient_towards(root, end)

	var mats: Array[StandardMaterial3D] = []
	var offsets := [Vector3(-0.14, 0.04, 0.0), Vector3(0.14, -0.02, 0.0)] if heavy else [Vector3.ZERO]
	for off in offsets:
		var strand := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.055 if heavy else 0.04
		cyl.bottom_radius = 0.045 if heavy else 0.035
		cyl.height = length
		cyl.radial_segments = 8
		strand.mesh = cyl
		strand.rotation_degrees.x = 90.0
		strand.position = off
		var mat := _make_unshaded_mat(Color(0.97, 0.98, 1.0, 0.96), 1.8, true)
		strand.material_override = mat
		mats.append(mat)
		root.add_child(strand)

	# White silk impact splat on target
	spawn_web_net(to_pos, 1.45 if heavy else 0.85, 0.95 if heavy else 0.36)

	var tween := create_tween()
	tween.set_parallel(true)
	for m in mats:
		tween.tween_property(m, "albedo_color:a", 0.0, dur).set_delay(0.12)
	tween.chain().tween_callback(_cleanup_node.bind(root))


## Spider-Man 3D Radial Spider-Web Net (8 silk spokes + 3 concentric web rings!)
func spawn_web_net(world_pos: Vector3, radius: float = 1.6, duration: float = 1.1) -> void:
	var root := Node3D.new()
	root.position = world_pos + Vector3(0.0, 0.14, 0.0)
	root.scale = Vector3.ONE * 0.18
	_register(root)

	var mat := _make_unshaded_mat(Color(0.96, 0.98, 1.0, 0.94), 1.7, true)

	# 8 radial silk spokes
	for i in range(8):
		var spoke := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.055, 0.04, radius * 2.0)
		spoke.mesh = box
		spoke.rotation_degrees.y = float(i) * 22.5
		spoke.material_override = mat
		root.add_child(spoke)

	# 3 concentric spider-web rings
	for r_mult in [0.35, 0.68, 1.0]:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = radius * r_mult - 0.04
		torus.outer_radius = radius * r_mult + 0.04
		torus.rings = 16
		torus.ring_segments = 6
		ring.mesh = torus
		ring.scale = Vector3(1.0, 0.35, 1.0)
		ring.material_override = mat
		root.add_child(ring)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(root, "scale", Vector3.ONE, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(mat, "albedo_color:a", 0.0, duration * 0.45).set_delay(duration * 0.55)
	tween.chain().tween_callback(_cleanup_node.bind(root))


## Iron Man Repulsor / Unibeam Laser Cannon (multi-layer beam + energy rings + muzzle flash!)
func spawn_repulsor_laser(from_pos: Vector3, to_pos: Vector3, is_unibeam: bool = false) -> void:
	var start := from_pos + Vector3(0.0, 1.32, 0.0)
	var end := to_pos + Vector3(0.0, 1.1, 0.0)
	var diff := end - start
	var length := maxf(diff.length(), 0.2)
	var rad := 0.32 if is_unibeam else 0.11
	var dur := 0.56 if is_unibeam else 0.26

	var root := Node3D.new()
	root.position = (start + end) * 0.5
	_register(root)
	_orient_towards(root, end)

	var mats: Array[StandardMaterial3D] = []

	# Outer electric cyan plasma sheath
	var outer := MeshInstance3D.new()
	var ocyl := CylinderMesh.new()
	ocyl.top_radius = rad
	ocyl.bottom_radius = rad * 1.25
	ocyl.height = length
	ocyl.radial_segments = 12
	outer.mesh = ocyl
	outer.rotation_degrees.x = 90.0
	var omat := _make_unshaded_mat(Color(0.18, 0.86, 1.0, 0.92), 4.0, true)
	outer.material_override = omat
	mats.append(omat)
	root.add_child(outer)

	# Blinding white-hot inner laser core
	var core := MeshInstance3D.new()
	var icyl := CylinderMesh.new()
	icyl.top_radius = rad * 0.48
	icyl.bottom_radius = rad * 0.54
	icyl.height = length
	icyl.radial_segments = 8
	core.mesh = icyl
	core.rotation_degrees.x = 90.0
	var cmat := _make_unshaded_mat(Color(1.0, 1.0, 1.0, 0.98), 4.8, true)
	core.material_override = cmat
	mats.append(cmat)
	root.add_child(core)

	# Glowing muzzle orb at Iron Man's arc reactor / palm
	var muzzle := MeshInstance3D.new()
	var msph := SphereMesh.new()
	msph.radius = 0.44 if is_unibeam else 0.22
	msph.height = msph.radius * 2.0
	muzzle.mesh = msph
	muzzle.position = Vector3(0.0, 0.0, length * 0.5)
	var mmat := _make_unshaded_mat(Color(0.7, 0.96, 1.0, 0.95), 4.5, true)
	muzzle.material_override = mmat
	mats.append(mmat)
	root.add_child(muzzle)

	# Pulsing energy rings along the Unibeam
	if is_unibeam:
		for i in range(4):
			var ring := MeshInstance3D.new()
			var tor := TorusMesh.new()
			tor.inner_radius = rad * 1.15
			tor.outer_radius = rad * 1.55
			tor.rings = 14
			tor.ring_segments = 8
			ring.mesh = tor
			ring.rotation_degrees.x = 90.0
			var z_pos := lerpf(length * 0.4, -length * 0.4, float(i) / 3.0)
			ring.position = Vector3(0.0, 0.0, z_pos)
			var rmat := _make_unshaded_mat(Color(1.0, 0.85, 0.25, 0.92), 3.6, true)
			ring.material_override = rmat
			mats.append(rmat)
			root.add_child(ring)
		spawn_shockwave(to_pos, Color(0.25, 0.92, 1.0), 3.4, 0.52)
		spawn_hit_burst(end, Color(1.0, 0.86, 0.35), 1.65)
	else:
		spawn_hit_burst(end, Color(0.3, 0.92, 1.0), 0.72)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(outer, "scale", Vector3(0.18, 1.0, 0.18), dur).set_ease(Tween.EASE_IN)
	for m in mats:
		tween.tween_property(m, "albedo_color:a", 0.0, dur)
	tween.chain().tween_callback(_cleanup_node.bind(root))


## Captain America Boomeranging Red/White/Blue Vibranium Shield
func spawn_vibranium_shield_throw(from_pos: Vector3, to_pos: Vector3) -> void:
	var shield := Node3D.new()
	shield.position = from_pos + Vector3(0.0, 1.2, 0.0)
	_register(shield)

	# Red outer rim, white middle ring, blue star core
	var layers := [
		[0.52, 0.07, Color(0.88, 0.14, 0.16)],
		[0.36, 0.085, Color(0.96, 0.97, 1.0)],
		[0.21, 0.10, Color(0.12, 0.36, 0.86)],
	]
	for spec in layers:
		var disc := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = spec[0]
		cyl.bottom_radius = spec[0]
		cyl.height = spec[1]
		cyl.radial_segments = 16
		disc.mesh = cyl
		disc.material_override = _make_unshaded_mat(spec[2], 1.8, false)
		shield.add_child(disc)

	var target := to_pos + Vector3(0.0, 1.15, 0.0)
	var home := from_pos + Vector3(0.0, 1.2, 0.0)
	var tween := create_tween()
	tween.tween_property(shield, "position", target, 0.18).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(shield, "rotation_degrees:y", 720.0, 0.36)
	tween.tween_callback(func():
		spawn_hit_burst(target, Color(0.35, 0.85, 1.0), 0.78)
		spawn_shockwave(to_pos, Color(0.28, 0.78, 1.0), 1.4, 0.24)
	)
	tween.tween_property(shield, "position", home, 0.18).set_ease(Tween.EASE_IN)
	tween.tween_callback(_cleanup_node.bind(shield))


## Doctor Strange Golden Eldritch Mandala Bolt
func spawn_eldritch_bolt(from_pos: Vector3, to_pos: Vector3) -> void:
	spawn_mystic_rings(from_pos, Color(1.0, 0.62, 0.14), 0.85, 0.32)
	spawn_projectile(from_pos, to_pos, Color(1.0, 0.66, 0.18), 0.20)


## Scarlet Witch Crimson Chaos Hex Orb
func spawn_chaos_orb_projectile(from_pos: Vector3, to_pos: Vector3) -> void:
	spawn_projectile(from_pos, to_pos, Color(0.98, 0.12, 0.38), 0.22)
	spawn_shockwave(to_pos, Color(0.95, 0.14, 0.42), 1.3, 0.28)


## Loki Emerald Scepter Bolt
func spawn_scepter_bolt(from_pos: Vector3, to_pos: Vector3) -> void:
	spawn_beam(from_pos, to_pos, Color(0.2, 0.96, 0.56), 0.10, 0.24)


## Magneto Twin Chrome Metal Shards with Magenta Trail
func spawn_metal_shards(from_pos: Vector3, to_pos: Vector3) -> void:
	for side in [-0.32, 0.32]:
		var shard := MeshInstance3D.new()
		var prism := BoxMesh.new()
		prism.size = Vector3(0.14, 0.14, 0.58)
		shard.mesh = prism
		shard.material_override = _make_unshaded_mat(Color(0.88, 0.72, 1.0), 2.8, false)
		shard.position = from_pos + Vector3(side, 1.35, 0.0)
		_register(shard)
		var target := to_pos + Vector3(0.0, 1.1, 0.0)
		_orient_towards(shard, target)
		var tween := create_tween()
		tween.tween_property(shard, "position", target, 0.20).set_ease(Tween.EASE_IN)
		tween.tween_callback(func():
			spawn_hit_burst(target, Color(0.92, 0.28, 0.88), 0.55)
			_cleanup_node(shard)
		)


## Venom Symbiote Black Tendril Lash
func spawn_symbiote_tendril(from_pos: Vector3, to_pos: Vector3) -> void:
	var start := from_pos + Vector3(0.0, 1.15, 0.0)
	var end := to_pos + Vector3(0.0, 1.05, 0.0)
	var diff := end - start
	var length := maxf(diff.length(), 0.2)
	var root := Node3D.new()
	root.position = (start + end) * 0.5
	_register(root)
	_orient_towards(root, end)

	var tendril := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.06
	cyl.bottom_radius = 0.16
	cyl.height = length
	cyl.radial_segments = 8
	tendril.mesh = cyl
	tendril.rotation_degrees.x = 90.0
	var mat := _make_unshaded_mat(Color(0.08, 0.08, 0.12, 0.96), 0.6, true)
	tendril.material_override = mat
	root.add_child(tendril)

	spawn_hit_burst(end, Color(0.92, 0.15, 0.28), 0.65)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(tendril, "scale", Vector3(0.15, 1.0, 0.15), 0.26)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.26)
	tween.chain().tween_callback(_cleanup_node.bind(root))


## Ultron / Minion Drone Twin Blaster Bolts
func spawn_dual_blaster(from_pos: Vector3, to_pos: Vector3, color: Color) -> void:
	for side in [-0.28, 0.28]:
		spawn_projectile(from_pos + Vector3(side, 0.0, 0.0), to_pos, color, 0.18)


## Flying rock/metal debris chunks (Hulk slam, Magneto vortex)
func spawn_debris_burst(world_pos: Vector3, color: Color, count: int = 6) -> void:
	for i in range(count):
		var chunk := MeshInstance3D.new()
		var box := BoxMesh.new()
		var s := randf_range(0.18, 0.34)
		box.size = Vector3(s, s, s)
		chunk.mesh = box
		var mat := _make_unshaded_mat(color, 1.6, true)
		chunk.material_override = mat
		chunk.position = world_pos + Vector3(0.0, 0.25, 0.0)
		_register(chunk)

		var ang := (TAU / float(count)) * float(i) + randf_range(-0.25, 0.25)
		var dist := randf_range(1.1, 2.4)
		var end_pos := world_pos + Vector3(cos(ang) * dist, randf_range(0.8, 1.9), sin(ang) * dist)
		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_property(chunk, "position", end_pos, 0.38).set_ease(Tween.EASE_OUT)
		tween.tween_property(chunk, "rotation_degrees", Vector3(240, 320, 180), 0.38)
		tween.tween_property(mat, "albedo_color:a", 0.0, 0.38)
		tween.chain().tween_callback(_cleanup_node.bind(chunk))


## Expanding translucent energy dome (Scarlet Witch Hex, Black Panther Kinetic, Cap Shield)
func spawn_energy_dome(world_pos: Vector3, color: Color, max_radius: float = 3.0, duration: float = 0.55) -> void:
	var dome := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 1.0
	sph.height = 2.0
	dome.mesh = sph
	var mat := _make_unshaded_mat(Color(color.r, color.g, color.b, 0.45), 2.8, true)
	dome.material_override = mat
	dome.position = world_pos + Vector3(0.0, 0.4, 0.0)
	dome.scale = Vector3.ONE * 0.2
	_register(dome)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(dome, "scale", Vector3(max_radius, max_radius * 0.72, max_radius), duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tween.tween_property(mat, "albedo_color:a", 0.0, duration)
	tween.chain().tween_callback(_cleanup_node.bind(dome))


## Jagged point-to-point lightning arc (Thor / Storm chain lightning)
func spawn_jagged_arc(start: Vector3, end: Vector3, color: Color, radius: float = 0.09, duration: float = 0.34) -> void:
	var root := Node3D.new()
	root.position = Vector3.ZERO
	_register(root)

	var segments := 5
	var prev := start
	var mats: Array[StandardMaterial3D] = []
	for i in range(1, segments + 1):
		var t := float(i) / float(segments)
		var pt := start.lerp(end, t)
		if i < segments:
			pt += Vector3(randf_range(-0.32, 0.32), randf_range(-0.18, 0.28), randf_range(-0.32, 0.32))
		var seg_diff := pt - prev
		var seg_len := maxf(seg_diff.length(), 0.08)
		var holder := Node3D.new()
		holder.position = (prev + pt) * 0.5
		root.add_child(holder)
		_orient_towards(holder, pt)

		var mesh := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius
		cyl.bottom_radius = radius
		cyl.height = seg_len
		cyl.radial_segments = 6
		mesh.mesh = cyl
		mesh.rotation_degrees.x = 90.0
		var mat := _make_unshaded_mat(color, 4.4, true)
		mesh.material_override = mat
		mats.append(mat)
		holder.add_child(mesh)
		prev = pt

	var tween := create_tween()
	tween.set_parallel(true)
	for m in mats:
		tween.tween_property(m, "albedo_color:a", 0.0, duration)
	tween.chain().tween_callback(_cleanup_node.bind(root))


## Thanos 6 Infinity Stones Orbit + Blinding Golden Snap Wave
func spawn_infinity_snap(world_pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = world_pos + Vector3(0.0, 2.2, 0.0)
	_register(root)

	var stone_colors := [
		Color(0.68, 0.22, 1.0), # Power (Purple)
		Color(0.18, 0.58, 1.0), # Space (Blue)
		Color(1.0, 0.16, 0.22), # Reality (Red)
		Color(1.0, 0.55, 0.12), # Soul (Orange)
		Color(0.18, 0.96, 0.36), # Time (Green)
		Color(1.0, 0.92, 0.22), # Mind (Yellow)
	]
	var mats: Array[StandardMaterial3D] = []
	for i in range(6):
		var ang := (TAU / 6.0) * float(i)
		var gem := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.24
		sph.height = 0.48
		gem.mesh = sph
		gem.position = Vector3(cos(ang) * 1.45, 0.0, sin(ang) * 1.45)
		var mat := _make_unshaded_mat(stone_colors[i], 4.5, true)
		gem.material_override = mat
		mats.append(mat)
		root.add_child(gem)

	spawn_energy_dome(world_pos, Color(1.0, 0.85, 0.25), 5.6, 0.72)
	spawn_shockwave(world_pos, Color(1.0, 0.86, 0.22), 6.2, 0.72)
	spawn_shockwave(world_pos, Color(0.85, 0.32, 1.0), 4.6, 0.58)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(root, "rotation_degrees:y", 360.0, 0.65).set_ease(Tween.EASE_OUT)
	tween.tween_property(root, "scale", Vector3.ONE * 0.15, 0.38).set_delay(0.26)
	for m in mats:
		tween.tween_property(m, "albedo_color:a", 0.0, 0.35).set_delay(0.32)
	tween.chain().tween_callback(_cleanup_node.bind(root))


## Basic ranged projectile bolt
func spawn_projectile(from_pos: Vector3, to_pos: Vector3, color: Color = Color(0.3, 0.85, 1.0), duration: float = 0.22) -> void:
	var bolt := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.18
	sphere.height = 0.36
	bolt.mesh = sphere
	bolt.material_override = _make_unshaded_mat(color, 3.2, false)
	bolt.position = from_pos + Vector3(0.0, 1.25, 0.0)
	_register(bolt)

	var target := to_pos + Vector3(0.0, 1.1, 0.0)
	var tween := create_tween()
	tween.tween_property(bolt, "position", target, duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(func():
		spawn_hit_burst(target, color, 0.55)
		_cleanup_node(bolt)
	)


## Quick melee/ranged hit spark burst
func spawn_hit_burst(world_pos: Vector3, color: Color = Color(1.0, 0.85, 0.3), max_scale: float = 0.65) -> void:
	var burst := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.35
	sphere.height = 0.7
	burst.mesh = sphere
	var mat := _make_unshaded_mat(color, 2.8, true)
	burst.material_override = mat
	burst.position = world_pos
	burst.scale = Vector3.ONE * 0.2
	_register(burst)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(burst, "scale", Vector3.ONE * max_scale, 0.24).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.24)
	tween.chain().tween_callback(_cleanup_node.bind(burst))


## Energy beam (Doctor Doom beam, Ultron beam, Thanos beam)
func spawn_beam(from_pos: Vector3, to_pos: Vector3, color: Color = Color(0.25, 0.9, 1.0), radius: float = 0.18, duration: float = 0.38) -> void:
	var start := from_pos + Vector3(0.0, 1.25, 0.0)
	var end := to_pos + Vector3(0.0, 1.15, 0.0)
	var diff := end - start
	var length := maxf(diff.length(), 0.2)

	var root := Node3D.new()
	root.position = (start + end) * 0.5
	_register(root)
	_orient_towards(root, end)

	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 1.35
	cyl.height = length
	cyl.radial_segments = 10
	beam.mesh = cyl
	beam.rotation_degrees.x = 90.0
	var mat := _make_unshaded_mat(color, 3.8, true)
	beam.material_override = mat
	root.add_child(beam)

	var core := MeshInstance3D.new()
	var inner_cyl := CylinderMesh.new()
	inner_cyl.top_radius = radius * 0.45
	inner_cyl.bottom_radius = radius * 0.55
	inner_cyl.height = length
	inner_cyl.radial_segments = 8
	core.mesh = inner_cyl
	core.rotation_degrees.x = 90.0
	var core_mat := _make_unshaded_mat(Color(1.0, 1.0, 1.0, 0.95), 4.4, true)
	core.material_override = core_mat
	root.add_child(core)

	spawn_hit_burst(end, color, 1.2)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(beam, "scale", Vector3(0.15, 1.0, 0.15), duration).set_ease(Tween.EASE_IN)
	tween.tween_property(mat, "albedo_color:a", 0.0, duration)
	tween.tween_property(core_mat, "albedo_color:a", 0.0, duration * 0.85)
	tween.chain().tween_callback(_cleanup_node.bind(root))


## Thor / Storm lightning bolt from sky
func spawn_lightning_strike(target_pos: Vector3, color: Color = Color(0.55, 0.9, 1.0)) -> void:
	spawn_jagged_arc(target_pos + Vector3(0.0, 7.5, 0.0), target_pos + Vector3(0.0, 0.2, 0.0), color, 0.14, 0.40)
	spawn_shockwave(target_pos, color, 2.3, 0.38)
	spawn_hit_burst(target_pos + Vector3(0.0, 0.8, 0.0), Color(0.85, 0.97, 1.0), 1.25)


## Expanding ground shockwave ring
func spawn_shockwave(world_pos: Vector3, color: Color = Color(0.25, 1.0, 0.4), max_radius: float = 3.2, duration: float = 0.45) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 1.0
	torus.rings = 18
	torus.ring_segments = 10
	ring.mesh = torus
	var mat := _make_unshaded_mat(color, 3.2, true)
	ring.material_override = mat
	ring.position = world_pos + Vector3(0.0, 0.18, 0.0)
	ring.scale = Vector3(0.25, 0.45, 0.25)
	_register(ring)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(ring, "scale", Vector3(max_radius, 0.12, max_radius), duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tween.tween_property(mat, "albedo_color:a", 0.0, duration)
	tween.chain().tween_callback(_cleanup_node.bind(ring))


## Rotating mystic mandala rings (Doctor Strange portal, Scarlet Witch chaos hex, Loki illusions)
func spawn_mystic_rings(world_pos: Vector3, color: Color = Color(1.0, 0.58, 0.15), radius: float = 2.0, duration: float = 0.65) -> void:
	var root := Node3D.new()
	root.position = world_pos + Vector3(0.0, 0.35, 0.0)
	_register(root)

	var mats: Array[StandardMaterial3D] = []
	for i in range(2):
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = radius * (0.78 - i * 0.25)
		torus.outer_radius = radius * (0.88 - i * 0.25)
		torus.rings = 18
		torus.ring_segments = 8
		ring.mesh = torus
		ring.position.y = float(i) * 0.55
		var mat := _make_unshaded_mat(color, 3.4, true)
		ring.material_override = mat
		mats.append(mat)
		root.add_child(ring)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(root, "rotation_degrees:y", 240.0, duration).set_ease(Tween.EASE_OUT)
	tween.tween_property(root, "scale", Vector3.ONE * 1.25, duration).set_ease(Tween.EASE_OUT)
	for m in mats:
		tween.tween_property(m, "albedo_color:a", 0.0, duration * 0.6).set_delay(duration * 0.4)
	tween.chain().tween_callback(_cleanup_node.bind(root))


## Wolverine / Black Panther claw slash arcs
func spawn_claw_slashes(target_pos: Vector3, color: Color = Color(1.0, 0.92, 0.35), count: int = 3) -> void:
	var root := Node3D.new()
	root.position = target_pos + Vector3(0.0, 1.15, 0.0)
	_register(root)

	var mats: Array[StandardMaterial3D] = []
	for i in range(count):
		var slash := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.55, 0.075, 0.10)
		slash.mesh = box
		slash.position = Vector3(0.0, (float(i) - float(count - 1) * 0.5) * 0.24, 0.0)
		slash.rotation_degrees = Vector3(0.0, randf_range(-25.0, 25.0), 34.0 if i % 2 == 0 else -34.0)
		var mat := _make_unshaded_mat(color, 3.8, true)
		slash.material_override = mat
		mats.append(mat)
		root.add_child(slash)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(root, "scale", Vector3(1.45, 1.25, 1.45), 0.26).set_ease(Tween.EASE_OUT)
	for m in mats:
		tween.tween_property(m, "albedo_color:a", 0.0, 0.26)
	tween.chain().tween_callback(_cleanup_node.bind(root))


## Golden 2-star / 3-star merge celebration burst
func spawn_merge_burst(world_pos: Vector3, new_star: int) -> void:
	var col := Color(1.0, 0.86, 0.22) if new_star == 2 else Color(1.0, 0.52, 0.14)
	spawn_shockwave(world_pos, col, 2.6 if new_star == 2 else 3.6, 0.55)
	spawn_mystic_rings(world_pos, col, 1.5 if new_star == 2 else 2.2, 0.75)
	var pillar := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.65
	cyl.bottom_radius = 0.95
	cyl.height = 4.6
	pillar.mesh = cyl
	var mat := _make_unshaded_mat(Color(col.r, col.g, col.b, 0.72), 3.4, true)
	pillar.material_override = mat
	pillar.position = world_pos + Vector3(0.0, 2.3, 0.0)
	_register(pillar)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(pillar, "scale", Vector3(0.15, 1.35, 0.15), 0.55).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.55)
	tween.chain().tween_callback(_cleanup_node.bind(pillar))


# ==============================================================================
# DEDICATED ULTIMATE ABILITY VFX DISPATCHER (ALL 15 MARVEL ABILITIES)
# ==============================================================================

func spawn_ability_vfx(ability_type: String, caster_pos: Vector3, target_positions: Array[Vector3], epicenter: Vector3) -> void:
	var primary := target_positions[0] if not target_positions.is_empty() else epicenter
	match ability_type:
		"aoe_blast": # Iron Man Unibeam Laser Cannon
			spawn_repulsor_laser(caster_pos, primary, true)
		"chain_lightning": # Thor / Storm Sky Lightning + Chain Arcs
			spawn_lightning_strike(primary, Color(0.55, 0.92, 1.0))
			var prev := primary + Vector3(0.0, 1.15, 0.0)
			for i in range(1, target_positions.size()):
				var next_p := target_positions[i] + Vector3(0.0, 1.15, 0.0)
				spawn_jagged_arc(prev, next_p, Color(0.65, 0.95, 1.0), 0.11, 0.36)
				spawn_lightning_strike(target_positions[i], Color(0.6, 0.94, 1.0))
				prev = next_p
		"stun_slam": # Hulk Gamma Quake Slam
			spawn_shockwave(epicenter, Color(0.22, 1.0, 0.38), 3.9, 0.52)
			spawn_shockwave(epicenter, Color(0.65, 1.0, 0.32), 2.5, 0.38)
			spawn_debris_burst(epicenter, Color(0.28, 0.92, 0.35), 8)
		"shield_taunt": # Captain America Vibranium Shield Ricochet + Protective Dome
			spawn_energy_dome(caster_pos, Color(0.25, 0.78, 1.0), 2.4, 0.55)
			spawn_shockwave(caster_pos, Color(0.95, 0.25, 0.25), 2.8, 0.46)
			for tp in target_positions:
				spawn_vibranium_shield_throw(caster_pos, tp)
		"heal_portal": # Doctor Strange Golden Sling-Ring Portal
			spawn_mystic_rings(caster_pos, Color(1.0, 0.62, 0.14), 2.4, 0.85)
			spawn_energy_dome(epicenter, Color(1.0, 0.72, 0.22), 3.0, 0.65)
			for tp in target_positions:
				spawn_mystic_rings(tp, Color(0.32, 1.0, 0.58), 1.4, 0.65)
		"infinity_snap": # Thanos 6-Infinity-Stone Orbit + Golden Snap Wave
			spawn_infinity_snap(caster_pos)
			for tp in target_positions:
				spawn_hit_burst(tp + Vector3(0.0, 1.2, 0.0), Color(1.0, 0.86, 0.25), 1.35)
		"web_snare": # Spider-Man Twin Web Shooters + Radial 3D Spider-Web Net Trap
			for tp in target_positions:
				spawn_web_shot(caster_pos, tp, true)
			if target_positions.is_empty():
				spawn_web_shot(caster_pos, epicenter, true)
		"berserk_slash": # Wolverine Berserker Triple Adamantium Slash Flurry
			spawn_claw_slashes(primary, Color(0.92, 0.98, 1.0), 6)
			spawn_shockwave(primary, Color(1.0, 0.86, 0.22), 2.0, 0.32)
		"kinetic_burst": # Black Panther Vibranium Kinetic Dome Explosion
			spawn_energy_dome(caster_pos, Color(0.76, 0.26, 1.0), 3.6, 0.52)
			spawn_shockwave(caster_pos, Color(0.86, 0.36, 1.0), 3.8, 0.50)
			spawn_claw_slashes(primary, Color(0.82, 0.42, 1.0), 3)
		"chaos_hex": # Scarlet Witch Crimson Reality Hex Dome
			spawn_energy_dome(epicenter, Color(0.98, 0.12, 0.36), 3.8, 0.65)
			spawn_mystic_rings(epicenter, Color(1.0, 0.22, 0.46), 3.0, 0.78)
			for tp in target_positions:
				spawn_chaos_orb_projectile(caster_pos, tp)
		"illusion_strike": # Loki Asgardian Emerald Illusion Strike
			spawn_mystic_rings(caster_pos, Color(0.18, 0.96, 0.52), 1.8, 0.55)
			for tp in target_positions:
				spawn_beam(caster_pos, tp, Color(0.22, 1.0, 0.56), 0.16, 0.35)
				spawn_mystic_rings(tp, Color(1.0, 0.84, 0.24), 1.3, 0.45)
		"magnetic_pull": # Magneto Magnetic Vortex + Orbiting Metal Debris
			spawn_mystic_rings(epicenter, Color(0.94, 0.24, 0.88), 3.2, 0.75)
			spawn_shockwave(epicenter, Color(0.72, 0.32, 1.0), 3.8, 0.52)
			spawn_debris_burst(epicenter, Color(0.82, 0.86, 0.95), 8)
		"doom_beam": # Doctor Doom Latverian Emerald Doom Ray
			spawn_mystic_rings(caster_pos, Color(0.2, 1.0, 0.45), 1.6, 0.55)
			spawn_beam(caster_pos, primary, Color(0.2, 1.0, 0.45), 0.28, 0.52)
			spawn_shockwave(primary, Color(0.25, 1.0, 0.5), 2.8, 0.46)
		"drone_barrage": # Ultron Orbital Crimson Sky-Laser Barrage
			for tp in target_positions:
				spawn_beam(tp + Vector3(0.0, 7.0, 0.0), tp, Color(1.0, 0.16, 0.22), 0.22, 0.44)
				spawn_shockwave(tp, Color(1.0, 0.22, 0.24), 2.1, 0.38)
			if target_positions.is_empty():
				spawn_beam(caster_pos, epicenter, Color(1.0, 0.18, 0.24), 0.22, 0.42)
		"symbiote_bite": # Venom Symbiote Tendril Eruption & Bite
			spawn_symbiote_tendril(caster_pos, primary)
			spawn_claw_slashes(primary, Color(0.95, 0.14, 0.24), 4)
			spawn_debris_burst(primary, Color(0.08, 0.08, 0.12), 6)
			spawn_shockwave(primary, Color(0.85, 0.12, 0.25), 2.4, 0.42)
		_:
			spawn_shockwave(epicenter, Color(0.4, 0.85, 1.0), 2.8, 0.45)
