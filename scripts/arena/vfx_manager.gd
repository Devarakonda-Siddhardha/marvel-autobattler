class_name VFXManager
extends Node3D

## Dedicated 3D Superhero VFX & floating damage/crit numbers for Skyforge Tactics.
## Every Hero & Villain has bespoke basic-attack AND ultimate-ability 3D visuals
## built from lightweight procedural meshes + Tweens for smooth Desktop & Android performance.

var _active_effects: Array[Node3D] = []


func clear_all() -> void:
	_pending_dmg.clear()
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


var _pending_dmg: Dictionary = {} ## uid -> {pos, total, is_ability, is_crit, timer}


func _process(delta: float) -> void:
	if _pending_dmg.is_empty():
		return
	var flush_ids: Array = []
	for uid in _pending_dmg.keys():
		_pending_dmg[uid]["timer"] -= delta
		if float(_pending_dmg[uid]["timer"]) <= 0.0:
			flush_ids.append(uid)
	for uid in flush_ids:
		var entry: Dictionary = _pending_dmg[uid]
		_pending_dmg.erase(uid)
		var amt: float = float(entry["total"])
		var crit: bool = bool(entry["is_crit"])
		var abil: bool = bool(entry["is_ability"])
		var col := Color(1.0, 0.92, 0.28) if crit else (Color(0.76, 0.94, 1.0) if abil else Color(0.98, 0.98, 1.0))
		var txt := "%d!" % int(round(amt)) if crit else "%d" % int(round(amt))
		spawn_floating_text(entry["pos"], txt, col, crit)


func queue_damage_number(target_uid: int, world_pos: Vector3, amount: float, is_ability: bool, is_crit: bool) -> void:
	if _pending_dmg.has(target_uid):
		var entry: Dictionary = _pending_dmg[target_uid]
		entry["total"] = float(entry["total"]) + amount
		entry["pos"] = world_pos
		entry["is_ability"] = bool(entry["is_ability"]) or is_ability
		entry["is_crit"] = bool(entry["is_crit"]) or is_crit
	else:
		_pending_dmg[target_uid] = {
			"pos": world_pos,
			"total": amount,
			"is_ability": is_ability,
			"is_crit": is_crit,
			"timer": 0.12,
		}


## Floating 3D damage / heal / shield / crit / ability name text
func spawn_floating_text(world_pos: Vector3, text: String, color: Color = Color.WHITE, is_crit: bool = false) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 120 if is_crit else 88
	lbl.outline_size = 26
	lbl.outline_modulate = Color(0.03, 0.03, 0.06, 0.98)
	lbl.modulate = color
	var jitter := Vector3(randf_range(-0.34, 0.34), 0.0, randf_range(-0.22, 0.22))
	lbl.position = world_pos + Vector3(0.0, 3.25, 0.0) + jitter
	lbl.scale = Vector3.ONE * (1.18 if is_crit else 0.96)
	_register(lbl)

	var tween := lbl.create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "position:y", lbl.position.y + (1.45 if is_crit else 1.05), 0.85).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if is_crit:
		tween.tween_property(lbl, "scale", Vector3.ONE * 0.98, 0.22).set_ease(Tween.EASE_OUT)
	tween.tween_property(lbl, "modulate:a", 0.0, 0.42).set_delay(0.42)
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
		"blink_runner":
			spawn_speed_bolt(from_pos, to_pos)
		"solar_archer":
			spawn_energy_arrow(from_pos, to_pos, false)
		"frost_sentinel":
			spawn_ice_shard(from_pos, to_pos)
		"pyro_nova":
			spawn_fireball(from_pos, to_pos)
		"psion_blade":
			spawn_psi_slash(from_pos, to_pos)
		"star_knight":
			spawn_halberd_arc(from_pos, to_pos)
		"shadow_reaper":
			spawn_scythe_wave(from_pos, to_pos)
		"titan_colossus":
			spawn_rail_bolts(from_pos, to_pos)
		"deadpool":
			spawn_claw_slashes(to_pos, Color(0.95, 0.28, 0.30), 2)
		"daredevil":
			spawn_vibranium_shield_throw(from_pos, to_pos)
		"ghost_rider":
			spawn_beam(from_pos, to_pos, Color(1.0, 0.45, 0.08), 0.12, 0.28)
			spawn_hit_burst(to_pos + Vector3(0.0, 1.0, 0.0), Color(1.0, 0.56, 0.12), 0.75)
		"silver_surfer":
			spawn_beam(from_pos, to_pos, Color(0.32, 0.85, 1.0), 0.12, 0.28)
			spawn_hit_burst(to_pos + Vector3(0.0, 1.1, 0.0), Color(0.76, 0.96, 1.0), 0.72)
		"green_goblin":
			spawn_fireball(from_pos, to_pos)
		"juggernaut":
			spawn_shockwave(to_pos, Color(0.88, 0.32, 0.18), 1.75, 0.30)
			spawn_debris_burst(to_pos, Color(0.72, 0.36, 0.24), 4)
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
func spawn_web_net(world_pos: Vector3, radius: float = 1.6, duration: float = 0.46) -> void:
	var clamped_r := minf(radius, 2.2)
	var clamped_d := minf(duration, 0.48)
	var root := Node3D.new()
	root.position = world_pos + Vector3(0.0, 0.14, 0.0)
	root.scale = Vector3.ONE * 0.18
	_register(root)

	var mat := _make_unshaded_mat(Color(0.96, 0.98, 1.0, 0.94), 1.7, true)

	# 8 radial silk spokes
	for i in range(8):
		var spoke := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.055, 0.04, clamped_r * 2.0)
		spoke.mesh = box
		spoke.rotation_degrees.y = float(i) * 22.5
		spoke.material_override = mat
		root.add_child(spoke)

	# 3 concentric spider-web rings
	for r_mult in [0.35, 0.68, 1.0]:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = clamped_r * r_mult - 0.04
		torus.outer_radius = clamped_r * r_mult + 0.04
		torus.rings = 16
		torus.ring_segments = 6
		ring.mesh = torus
		ring.scale = Vector3(1.0, 0.35, 1.0)
		ring.material_override = mat
		root.add_child(ring)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(root, "scale", Vector3.ONE, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(mat, "albedo_color:a", 0.0, clamped_d * 0.5).set_delay(clamped_d * 0.5)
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
func spawn_energy_dome(world_pos: Vector3, color: Color, max_radius: float = 2.6, duration: float = 0.42) -> void:
	# Step 2.5: thin crisp ring instead of a large board-covering sphere
	var clamped_r := minf(max_radius, 2.6)
	var clamped_d := minf(duration, 0.45)
	spawn_shockwave(world_pos, color, clamped_r, clamped_d)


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


## Reusable short CPUParticles3D burst with clean auto-cleanup
func spawn_particle_burst(world_pos: Vector3, color: Color, count: int = 14, speed: float = 4.5, lifetime: float = 0.35) -> void:
	var particles := CPUParticles3D.new()
	particles.position = world_pos
	particles.amount = maxi(count, 4)
	particles.lifetime = clampf(lifetime, 0.14, 0.48)
	particles.one_shot = true
	particles.explosiveness = 0.92
	particles.randomness = 0.35
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.20
	particles.direction = Vector3(0.0, 0.6, 0.0)
	particles.spread = 180.0
	particles.gravity = Vector3(0.0, -7.8, 0.0)
	particles.initial_velocity_min = speed * 0.55
	particles.initial_velocity_max = speed
	particles.scale_amount_min = 0.55
	particles.scale_amount_max = 1.15

	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, 1.0))
	scale_curve.add_point(Vector2(0.65, 0.72))
	scale_curve.add_point(Vector2(1.0, 0.0))
	particles.scale_amount_curve = scale_curve

	var pmesh := SphereMesh.new()
	pmesh.radius = 0.085
	pmesh.height = 0.17
	pmesh.radial_segments = 6
	pmesh.rings = 3
	pmesh.material = _make_unshaded_mat(Color(color.r, color.g, color.b, 0.96), 3.4, false)
	particles.mesh = pmesh

	_register(particles)
	particles.emitting = true

	var tw := particles.create_tween()
	tw.tween_interval(particles.lifetime + 0.12)
	tw.tween_callback(_cleanup_node.bind(particles))


## Crisp single bright impact flash spark
func spawn_hit_flash_spark(world_pos: Vector3, color: Color = Color(1.0, 0.96, 0.85), scale_mult: float = 1.0) -> void:
	var root := Node3D.new()
	root.position = world_pos
	root.scale = Vector3.ONE * 0.28
	_register(root)

	var core_mat := _make_unshaded_mat(Color(1.0, 1.0, 0.98, 0.98), 4.6, true)
	var core := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.18
	sph.height = 0.36
	sph.radial_segments = 8
	sph.rings = 4
	core.mesh = sph
	core.material_override = core_mat
	root.add_child(core)

	var ray_mat := _make_unshaded_mat(Color(color.r, color.g, color.b, 0.95), 4.0, true)
	for rot_z in [35.0, -35.0]:
		var ray := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.95, 0.065, 0.065)
		ray.mesh = box
		ray.rotation_degrees = Vector3(0.0, randf_range(-25.0, 25.0), rot_z)
		ray.material_override = ray_mat
		root.add_child(ray)

	var target_scale := Vector3.ONE * clampf(scale_mult, 0.55, 1.45)
	var tw := root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(root, "scale", target_scale, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tw.tween_property(core_mat, "albedo_color:a", 0.0, 0.16)
	tw.tween_property(ray_mat, "albedo_color:a", 0.0, 0.16)
	tw.chain().tween_callback(_cleanup_node.bind(root))


## Golden critical hit spark + particle burst
func spawn_crit_burst(world_pos: Vector3) -> void:
	var p := world_pos + Vector3(0.0, 1.12, 0.0)
	spawn_hit_flash_spark(p, Color(1.0, 0.92, 0.30), 1.35)
	spawn_particle_burst(p, Color(1.0, 0.88, 0.24), 18, 5.4, 0.38)


## Unit KO pop burst + short shockwave
func spawn_ko_burst(world_pos: Vector3, color: Color = Color(1.0, 0.56, 0.22)) -> void:
	var p := world_pos + Vector3(0.0, 0.95, 0.0)
	spawn_hit_flash_spark(p, color, 1.3)
	spawn_particle_burst(p, color, 20, 5.6, 0.42)
	spawn_shockwave(world_pos, color, 2.2, 0.38)


## Quick melee/ranged hit spark burst
func spawn_hit_burst(world_pos: Vector3, color: Color = Color(1.0, 0.85, 0.3), max_scale: float = 0.65) -> void:
	spawn_hit_flash_spark(world_pos, color, clampf(max_scale * 1.1, 0.55, 1.35))
	var pcount := clampi(int(round(max_scale * 13.0)), 8, 16)
	spawn_particle_burst(world_pos, color, pcount, 4.4, 0.32)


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
func spawn_shockwave(world_pos: Vector3, color: Color = Color(0.25, 1.0, 0.4), max_radius: float = 2.6, duration: float = 0.42) -> void:
	var clamped_r := minf(max_radius, 2.6)
	var clamped_d := minf(duration, 0.45)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.88
	torus.outer_radius = 1.0
	torus.rings = 22
	torus.ring_segments = 8
	ring.mesh = torus
	var mat := _make_unshaded_mat(Color(color.r, color.g, color.b, 0.72), 1.8, true)
	ring.material_override = mat
	ring.position = world_pos + Vector3(0.0, 0.14, 0.0)
	ring.scale = Vector3(0.35, 0.25, 0.35)
	_register(ring)

	var tween := ring.create_tween()
	tween.set_parallel(true)
	tween.tween_property(ring, "scale", Vector3(clamped_r, 0.10, clamped_r), clamped_d).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tween.tween_property(mat, "albedo_color:a", 0.0, clamped_d)
	tween.chain().tween_callback(_cleanup_node.bind(ring))


## Rotating mystic mandala rings (Doctor Strange portal, Scarlet Witch chaos hex, Loki illusions)
func spawn_mystic_rings(world_pos: Vector3, color: Color = Color(1.0, 0.58, 0.15), radius: float = 2.0, duration: float = 0.45) -> void:
	var clamped_r := minf(radius, 2.4)
	var clamped_d := minf(duration, 0.48)
	var root := Node3D.new()
	root.position = world_pos + Vector3(0.0, 0.35, 0.0)
	_register(root)

	var mats: Array[StandardMaterial3D] = []
	for i in range(2):
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = clamped_r * (0.78 - i * 0.25)
		torus.outer_radius = clamped_r * (0.88 - i * 0.25)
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
	tween.tween_property(root, "rotation_degrees:y", 220.0, clamped_d).set_ease(Tween.EASE_OUT)
	tween.tween_property(root, "scale", Vector3.ONE * 1.15, clamped_d).set_ease(Tween.EASE_OUT)
	for m in mats:
		tween.tween_property(m, "albedo_color:a", 0.0, clamped_d * 0.6).set_delay(clamped_d * 0.4)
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
# NEW ORIGINAL ROSTER BASIC ATTACK & ULTIMATE VFX HELPERS
# ==============================================================================

## Quasar Dash: gold lightning dash bolt + streak + burst
func spawn_speed_bolt(from_pos: Vector3, to_pos: Vector3) -> void:
	var start := from_pos + Vector3(0.0, 1.15, 0.0)
	var end := to_pos + Vector3(0.0, 1.05, 0.0)
	spawn_jagged_arc(start, end, Color(1.0, 0.86, 0.18), 0.09, 0.24)
	spawn_jagged_arc(start + Vector3(0.0, 0.18, 0.0), end + Vector3(0.0, -0.10, 0.0), Color(1.0, 0.96, 0.65), 0.05, 0.18)
	spawn_hit_burst(end, Color(1.0, 0.82, 0.2), 0.72)


## Flarebow: amber energy arrow streak
func spawn_energy_arrow(from_pos: Vector3, to_pos: Vector3, heavy: bool = false) -> void:
	var start := from_pos + Vector3(0.0, 1.32, 0.0)
	var end := to_pos + Vector3(0.0, 1.10, 0.0)
	var arrow := Node3D.new()
	arrow.position = start
	_register(arrow)
	_orient_towards(arrow, end)

	var shaft := MeshInstance3D.new()
	var scyl := CylinderMesh.new()
	scyl.top_radius = 0.035 if not heavy else 0.05
	scyl.bottom_radius = 0.035 if not heavy else 0.05
	scyl.height = 0.95 if not heavy else 1.25
	scyl.radial_segments = 6
	shaft.mesh = scyl
	shaft.rotation_degrees.x = 90.0
	shaft.material_override = _make_unshaded_mat(Color(1.0, 0.68, 0.14, 0.98), 4.0, false)
	arrow.add_child(shaft)

	var tip := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.01
	cone.bottom_radius = 0.10 if not heavy else 0.14
	cone.height = 0.26
	cone.radial_segments = 6
	tip.mesh = cone
	tip.rotation_degrees.x = -90.0
	tip.position = Vector3(0.0, 0.0, -0.56 if not heavy else -0.72)
	tip.material_override = _make_unshaded_mat(Color(1.0, 0.95, 0.62, 1.0), 4.8, false)
	arrow.add_child(tip)

	var tween := arrow.create_tween()
	tween.tween_property(arrow, "position", end, 0.18 if not heavy else 0.24).set_ease(Tween.EASE_IN)
	tween.tween_callback(func():
		spawn_hit_burst(end, Color(1.0, 0.72, 0.18), 0.72 if not heavy else 1.05)
		_cleanup_node(arrow)
	)


## Helper: multi-spike radiant starburst impact burst (for Arrow Volley)
func _spawn_starburst(world_pos: Vector3, color: Color, radius: float = 1.1) -> void:
	var root := Node3D.new()
	root.position = world_pos
	root.scale = Vector3.ONE * 0.25
	_register(root)
	var mat := _make_unshaded_mat(color, 4.4, true)
	for i in range(6):
		var spike := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(radius * 1.9, 0.08, 0.08)
		spike.mesh = box
		spike.rotation_degrees = Vector3(0.0, float(i) * 30.0, (i % 3 - 1) * 32.0)
		spike.material_override = mat
		root.add_child(spike)
	var tween := root.create_tween()
	tween.set_parallel(true)
	tween.tween_property(root, "scale", Vector3.ONE * 1.35, 0.26).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tween.tween_property(root, "rotation_degrees:y", 65.0, 0.26)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.26)
	tween.chain().tween_callback(_cleanup_node.bind(root))


## Cryo Guard: cyan crystalline ice shard projectile
func spawn_ice_shard(from_pos: Vector3, to_pos: Vector3) -> void:
	var start := from_pos + Vector3(0.0, 1.28, 0.0)
	var end := to_pos + Vector3(0.0, 1.12, 0.0)
	var shard := Node3D.new()
	shard.position = start
	_register(shard)
	_orient_towards(shard, end)

	var front := MeshInstance3D.new()
	var c1 := CylinderMesh.new()
	c1.top_radius = 0.01
	c1.bottom_radius = 0.16
	c1.height = 0.56
	c1.radial_segments = 5
	front.mesh = c1
	front.rotation_degrees.x = -90.0
	front.position = Vector3(0.0, 0.0, -0.22)
	front.material_override = _make_unshaded_mat(Color(0.55, 0.92, 1.0, 0.94), 3.6, true)
	shard.add_child(front)

	var back := MeshInstance3D.new()
	var c2 := CylinderMesh.new()
	c2.top_radius = 0.16
	c2.bottom_radius = 0.02
	c2.height = 0.30
	c2.radial_segments = 5
	back.mesh = c2
	back.rotation_degrees.x = -90.0
	back.position = Vector3(0.0, 0.0, 0.20)
	back.material_override = _make_unshaded_mat(Color(0.86, 0.98, 1.0, 0.96), 4.0, true)
	shard.add_child(back)

	var tween := shard.create_tween()
	tween.set_parallel(true)
	tween.tween_property(shard, "position", end, 0.22).set_ease(Tween.EASE_IN)
	tween.tween_property(shard, "rotation_degrees:z", 180.0, 0.22)
	tween.chain().tween_callback(func():
		spawn_hit_burst(end, Color(0.58, 0.94, 1.0), 0.78)
		spawn_debris_burst(to_pos, Color(0.75, 0.96, 1.0), 4)
		_cleanup_node(shard)
	)


## Solar Flare: blazing orange fireball projectile
func spawn_fireball(from_pos: Vector3, to_pos: Vector3) -> void:
	var start := from_pos + Vector3(0.0, 1.35, 0.0)
	var end := to_pos + Vector3(0.0, 1.12, 0.0)
	var root := Node3D.new()
	root.position = start
	_register(root)

	var core := MeshInstance3D.new()
	var s1 := SphereMesh.new()
	s1.radius = 0.20
	s1.height = 0.40
	core.mesh = s1
	core.material_override = _make_unshaded_mat(Color(1.0, 0.95, 0.55, 1.0), 4.8, false)
	root.add_child(core)

	var halo := MeshInstance3D.new()
	var s2 := SphereMesh.new()
	s2.radius = 0.34
	s2.height = 0.68
	halo.mesh = s2
	halo.material_override = _make_unshaded_mat(Color(1.0, 0.42, 0.06, 0.78), 3.6, true)
	root.add_child(halo)

	var tween := root.create_tween()
	tween.set_parallel(true)
	tween.tween_property(root, "position", end, 0.24).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(halo, "scale", Vector3(1.25, 1.25, 1.25), 0.24)
	tween.chain().tween_callback(func():
		spawn_shockwave(to_pos, Color(1.0, 0.52, 0.10), 1.55, 0.30)
		spawn_hit_burst(end, Color(1.0, 0.72, 0.16), 0.95)
		_cleanup_node(root)
	)


## Helper: curved crescent slash wave mesh
func _make_crescent_wave(radius: float, thickness: float, color: Color) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = maxf(radius - thickness, 0.1)
	torus.outer_radius = radius
	torus.rings = 16
	torus.ring_segments = 6
	mesh_inst.mesh = torus
	mesh_inst.scale = Vector3(1.0, 0.28, 0.55)
	mesh_inst.material_override = _make_unshaded_mat(color, 4.2, true)
	return mesh_inst


## Mindblade: magenta psi-slash wave
func spawn_psi_slash(from_pos: Vector3, to_pos: Vector3) -> void:
	var start := from_pos + Vector3(0.0, 1.20, 0.0)
	var end := to_pos + Vector3(0.0, 1.15, 0.0)
	var root := Node3D.new()
	root.position = start
	_register(root)
	_orient_towards(root, end)

	var wave := _make_crescent_wave(0.85, 0.20, Color(1.0, 0.24, 0.72, 0.95))
	wave.rotation_degrees = Vector3(0.0, 0.0, 28.0)
	var wmat := wave.material_override as StandardMaterial3D
	root.add_child(wave)

	var core := _make_crescent_wave(0.76, 0.09, Color(1.0, 0.90, 0.98, 0.98))
	core.rotation_degrees = Vector3(0.0, 0.0, 28.0)
	var cmat := core.material_override as StandardMaterial3D
	root.add_child(core)

	var tween := root.create_tween()
	tween.set_parallel(true)
	tween.tween_property(root, "position", end, 0.20).set_ease(Tween.EASE_OUT)
	tween.tween_property(root, "scale", Vector3(1.35, 1.2, 1.25), 0.22)
	tween.tween_property(wmat, "albedo_color:a", 0.0, 0.24).set_delay(0.06)
	tween.tween_property(cmat, "albedo_color:a", 0.0, 0.22).set_delay(0.04)
	tween.chain().tween_callback(func():
		spawn_hit_burst(end, Color(1.0, 0.38, 0.78), 0.75)
		_cleanup_node(root)
	)


## Star Warden: radiant gold halberd arc slash
func spawn_halberd_arc(from_pos: Vector3, to_pos: Vector3) -> void:
	var target := to_pos + Vector3(0.0, 1.20, 0.0)
	var root := Node3D.new()
	root.position = target
	_register(root)
	_orient_towards(root, from_pos + Vector3(0.0, 1.20, 0.0))

	var arc := _make_crescent_wave(1.35, 0.26, Color(1.0, 0.86, 0.24, 0.96))
	arc.rotation_degrees = Vector3(0.0, 0.0, -18.0)
	var amat := arc.material_override as StandardMaterial3D
	root.add_child(arc)

	var rim := _make_crescent_wave(1.18, 0.14, Color(0.35, 0.74, 1.0, 0.90))
	rim.rotation_degrees = Vector3(0.0, 0.0, -18.0)
	var rmat := rim.material_override as StandardMaterial3D
	root.add_child(rim)

	root.rotation_degrees.y += -45.0
	spawn_hit_burst(target, Color(1.0, 0.92, 0.45), 0.82)

	var tween := root.create_tween()
	tween.set_parallel(true)
	tween.tween_property(root, "rotation_degrees:y", root.rotation_degrees.y + 115.0, 0.24).set_ease(Tween.EASE_OUT)
	tween.tween_property(root, "scale", Vector3(1.25, 1.15, 1.25), 0.24)
	tween.tween_property(amat, "albedo_color:a", 0.0, 0.24).set_delay(0.05)
	tween.tween_property(rmat, "albedo_color:a", 0.0, 0.22).set_delay(0.04)
	tween.chain().tween_callback(_cleanup_node.bind(root))


## Dusk Wraith: emerald spectral scythe wave
func spawn_scythe_wave(from_pos: Vector3, to_pos: Vector3) -> void:
	var start := from_pos + Vector3(0.0, 1.22, 0.0)
	var end := to_pos + Vector3(0.0, 1.12, 0.0)
	var root := Node3D.new()
	root.position = start
	_register(root)
	_orient_towards(root, end)

	var blade := _make_crescent_wave(1.05, 0.24, Color(0.08, 0.96, 0.56, 0.92))
	blade.rotation_degrees = Vector3(0.0, 0.0, -32.0)
	var bmat := blade.material_override as StandardMaterial3D
	root.add_child(blade)

	var aura := _make_crescent_wave(1.18, 0.14, Color(0.56, 0.20, 0.88, 0.78))
	aura.rotation_degrees = Vector3(0.0, 0.0, -32.0)
	var amat := aura.material_override as StandardMaterial3D
	root.add_child(aura)

	var tween := root.create_tween()
	tween.set_parallel(true)
	tween.tween_property(root, "position", end, 0.22).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(root, "rotation_degrees:z", 35.0, 0.22)
	tween.tween_property(bmat, "albedo_color:a", 0.0, 0.22).set_delay(0.08)
	tween.tween_property(amat, "albedo_color:a", 0.0, 0.20).set_delay(0.08)
	tween.chain().tween_callback(func():
		spawn_hit_burst(end, Color(0.12, 0.96, 0.58), 0.76)
		_cleanup_node(root)
	)


## Siegebreaker: twin crimson rail-bolts
func spawn_rail_bolts(from_pos: Vector3, to_pos: Vector3) -> void:
	var start_base := from_pos + Vector3(0.0, 1.55, 0.0)
	var end := to_pos + Vector3(0.0, 1.12, 0.0)
	var right := Vector3.RIGHT
	var fwd := end - start_base
	fwd.y = 0.0
	if fwd.length_squared() > 0.001:
		right = fwd.normalized().cross(Vector3.UP).normalized()

	for side in [-0.42, 0.42]:
		var s: Vector3 = start_base + right * float(side)
		var bolt := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.12, 0.12, 0.95)
		bolt.mesh = box
		bolt.position = s
		bolt.material_override = _make_unshaded_mat(Color(1.0, 0.18, 0.22, 1.0), 4.6, false)
		_register(bolt)
		_orient_towards(bolt, end)
		spawn_hit_burst(s, Color(1.0, 0.42, 0.16), 0.42)
		var tween := bolt.create_tween()
		tween.tween_property(bolt, "position", end, 0.16).set_ease(Tween.EASE_IN)
		tween.tween_callback(func():
			spawn_hit_burst(end, Color(1.0, 0.26, 0.20), 0.72)
			_cleanup_node(bolt)
		)


## Quasar Dash Ultimate: golden speed-trail beams + glowing dash rings
func spawn_speed_blitz(caster_pos: Vector3, target_positions: Array[Vector3], epicenter: Vector3) -> void:
	var targets: Array[Vector3] = target_positions.duplicate()
	if targets.is_empty():
		targets.append(epicenter)

	spawn_shockwave(caster_pos, Color(1.0, 0.86, 0.18), 2.8, 0.36)
	var prev := caster_pos
	for tp in targets:
		var a := prev + Vector3(0.0, 1.15, 0.0)
		var b := tp + Vector3(0.0, 1.15, 0.0)
		spawn_beam(prev, tp, Color(1.0, 0.84, 0.16), 0.14, 0.34)
		spawn_jagged_arc(a, b, Color(1.0, 0.95, 0.50), 0.08, 0.32)
		for f in [0.2, 0.5, 0.8]:
			var ring := MeshInstance3D.new()
			var tor := TorusMesh.new()
			tor.inner_radius = 0.58
			tor.outer_radius = 0.74
			tor.rings = 16
			tor.ring_segments = 8
			ring.mesh = tor
			var rmat := _make_unshaded_mat(Color(1.0, 0.86, 0.20, 0.92), 4.2, true)
			ring.material_override = rmat
			ring.position = a.lerp(b, f)
			_register(ring)
			_orient_towards(ring, b)
			ring.rotate_object_local(Vector3.RIGHT, PI * 0.5)
			var tw := ring.create_tween()
			tw.set_parallel(true)
			tw.tween_property(ring, "scale", Vector3(1.8, 1.0, 1.8), 0.30).set_ease(Tween.EASE_OUT)
			tw.tween_property(rmat, "albedo_color:a", 0.0, 0.30)
			tw.chain().tween_callback(_cleanup_node.bind(ring))
		spawn_hit_burst(b, Color(1.0, 0.92, 0.35), 1.35)
		spawn_shockwave(tp, Color(1.0, 0.78, 0.14), 2.2, 0.34)
		prev = tp


## Flarebow Ultimate: 3 arcing energy arrows + starburst hit bursts
func spawn_arrow_volley(caster_pos: Vector3, target_positions: Array[Vector3], epicenter: Vector3) -> void:
	var targets: Array[Vector3] = target_positions.duplicate()
	if targets.is_empty():
		targets.append(epicenter)

	var start := caster_pos + Vector3(0.0, 1.45, 0.0)
	for i in range(3):
		var tp := targets[i % targets.size()]
		var spread := Vector3((float(i) - 1.0) * 0.35, 0.0, 0.0) if targets.size() == 1 else Vector3.ZERO
		var end := tp + Vector3(0.0, 1.05, 0.0) + spread
		var ctrl := (start + end) * 0.5 + Vector3((float(i) - 1.0) * 1.15, 3.8 + float(i % 2) * 0.85, 0.0)

		var arrow := Node3D.new()
		arrow.position = start
		_register(arrow)

		var shaft := MeshInstance3D.new()
		var scyl := CylinderMesh.new()
		scyl.top_radius = 0.055
		scyl.bottom_radius = 0.055
		scyl.height = 1.25
		scyl.radial_segments = 6
		shaft.mesh = scyl
		shaft.rotation_degrees.x = 90.0
		shaft.material_override = _make_unshaded_mat(Color(1.0, 0.68, 0.12, 1.0), 4.4, false)
		arrow.add_child(shaft)

		var head := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.01
		cone.bottom_radius = 0.15
		cone.height = 0.32
		cone.radial_segments = 6
		head.mesh = cone
		head.rotation_degrees.x = -90.0
		head.position = Vector3(0.0, 0.0, -0.72)
		head.material_override = _make_unshaded_mat(Color(1.0, 0.96, 0.62, 1.0), 4.8, false)
		arrow.add_child(head)

		var delay := float(i) * 0.07
		var tw := arrow.create_tween()
		tw.tween_interval(delay)
		tw.tween_method(func(t: float):
			if not is_instance_valid(arrow):
				return
			var inv := 1.0 - t
			var pos := inv * inv * start + 2.0 * inv * t * ctrl + t * t * end
			var next_t := minf(t + 0.05, 1.0)
			var ninv := 1.0 - next_t
			var npos := ninv * ninv * start + 2.0 * ninv * next_t * ctrl + next_t * next_t * end
			arrow.position = pos
			if npos.distance_squared_to(pos) > 0.0001:
				_orient_towards(arrow, npos)
		, 0.0, 1.0, 0.32)
		tw.tween_callback(func():
			_spawn_starburst(end, Color(1.0, 0.78, 0.22), 1.35)
			spawn_shockwave(tp, Color(1.0, 0.66, 0.14), 1.8, 0.32)
			_cleanup_node(arrow)
		)


## Helper: cluster of 3D crystal ice spikes erupting from ground
func _spawn_ice_spike_cluster(center: Vector3, count: int, radius: float, height: float) -> void:
	var root := Node3D.new()
	root.position = center
	_register(root)
	var mat := _make_unshaded_mat(Color(0.62, 0.94, 1.0, 0.92), 3.6, true)
	for i in range(count):
		var ang := (TAU / float(count)) * float(i) + randf_range(-0.2, 0.2)
		var spike := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.03
		cyl.bottom_radius = randf_range(0.18, 0.28)
		var h := height * randf_range(0.75, 1.18)
		cyl.height = h
		cyl.radial_segments = 5
		spike.mesh = cyl
		spike.position = Vector3(cos(ang) * radius, h * 0.42, sin(ang) * radius)
		spike.rotation_degrees = Vector3(sin(ang) * 18.0, randf_range(0.0, 360.0), -cos(ang) * 18.0)
		spike.material_override = mat
		root.add_child(spike)
	root.scale = Vector3(0.4, 0.05, 0.4)
	var tw := root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(root, "scale", Vector3.ONE, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.45).set_delay(0.48)
	tw.chain().tween_callback(_cleanup_node.bind(root))


## Cryo Guard Ultimate: 3D crystal ice spikes erupting around frozen targets + frost dome
func spawn_frost_nova(_caster_pos: Vector3, target_positions: Array[Vector3], epicenter: Vector3) -> void:
	spawn_energy_dome(epicenter, Color(0.54, 0.92, 1.0), 3.6, 0.72)
	spawn_shockwave(epicenter, Color(0.78, 0.98, 1.0), 3.8, 0.56)
	_spawn_ice_spike_cluster(epicenter, 8, 1.65, 2.2)
	for tp in target_positions:
		_spawn_ice_spike_cluster(tp, 5, 0.65, 1.45)
		spawn_hit_burst(tp + Vector3(0.0, 1.0, 0.0), Color(0.82, 0.98, 1.0), 1.05)


## Solar Flare Ultimate: blazing twin orange-gold plasma shockwaves + rising solar pillar
func spawn_solar_nova(_caster_pos: Vector3, target_positions: Array[Vector3], epicenter: Vector3) -> void:
	spawn_shockwave(epicenter, Color(1.0, 0.46, 0.08), 4.6, 0.58)
	spawn_shockwave(epicenter, Color(1.0, 0.88, 0.24), 3.2, 0.46)
	spawn_energy_dome(epicenter, Color(1.0, 0.62, 0.12), 3.4, 0.56)
	spawn_debris_burst(epicenter, Color(1.0, 0.58, 0.12), 8)

	var pillar := Node3D.new()
	pillar.position = epicenter
	pillar.scale = Vector3(1.0, 0.05, 1.0)
	_register(pillar)

	var outer := MeshInstance3D.new()
	var ocyl := CylinderMesh.new()
	ocyl.top_radius = 0.50
	ocyl.bottom_radius = 0.60
	ocyl.height = 6.2
	ocyl.radial_segments = 14
	outer.mesh = ocyl
	outer.position.y = 3.1
	var omat := _make_unshaded_mat(Color(1.0, 0.48, 0.08, 0.42), 2.4, true)
	outer.material_override = omat
	pillar.add_child(outer)

	var inner := MeshInstance3D.new()
	var icyl := CylinderMesh.new()
	icyl.top_radius = 0.22
	icyl.bottom_radius = 0.28
	icyl.height = 6.4
	icyl.radial_segments = 10
	inner.mesh = icyl
	inner.position.y = 3.2
	var imat := _make_unshaded_mat(Color(1.0, 0.94, 0.52, 0.45), 2.8, true)
	inner.material_override = imat
	pillar.add_child(inner)

	for tp in target_positions:
		spawn_hit_burst(tp + Vector3(0.0, 1.15, 0.0), Color(1.0, 0.74, 0.20), 1.1)

	var tw := pillar.create_tween()
	tw.set_parallel(true)
	tw.tween_property(pillar, "scale", Vector3(1.05, 1.05, 1.05), 0.14).set_ease(Tween.EASE_OUT)
	tw.tween_property(outer, "scale", Vector3(0.25, 1.05, 0.25), 0.30).set_delay(0.14).set_ease(Tween.EASE_IN)
	tw.tween_property(omat, "albedo_color:a", 0.0, 0.30).set_delay(0.14)
	tw.tween_property(imat, "albedo_color:a", 0.0, 0.26).set_delay(0.12)
	tw.chain().tween_callback(_cleanup_node.bind(pillar))


## Mindblade Ultimate: magenta teleport rings at origin & destination + twin X katana slashes
func spawn_psion_blink(caster_pos: Vector3, target_positions: Array[Vector3], epicenter: Vector3) -> void:
	var dest := target_positions[0] if not target_positions.is_empty() else epicenter
	spawn_mystic_rings(caster_pos, Color(0.95, 0.24, 0.74), 1.5, 0.55)
	spawn_shockwave(caster_pos, Color(0.75, 0.22, 1.0), 1.9, 0.36)
	spawn_beam(caster_pos, dest, Color(1.0, 0.36, 0.78), 0.09, 0.28)
	spawn_mystic_rings(dest, Color(1.0, 0.38, 0.76), 1.8, 0.62)

	# Twin X katana slashes across destination target
	var root := Node3D.new()
	root.position = dest + Vector3(0.0, 1.22, 0.0)
	root.scale = Vector3.ONE * 0.4
	_register(root)

	var mats: Array[StandardMaterial3D] = []
	for pair_idx in range(2):
		var z_off := -0.22 if pair_idx == 0 else 0.22
		for ang in [42.0, -42.0]:
			var slash := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(2.8, 0.12, 0.08)
			slash.mesh = box
			slash.position = Vector3(0.0, 0.0, z_off)
			slash.rotation_degrees = Vector3(0.0, pair_idx * 35.0 - 17.5, ang)
			var mat := _make_unshaded_mat(Color(1.0, 0.42, 0.80, 0.96) if pair_idx == 0 else Color(1.0, 0.92, 0.98, 0.98), 4.6, true)
			slash.material_override = mat
			mats.append(mat)
			root.add_child(slash)

	spawn_hit_burst(dest + Vector3(0.0, 1.2, 0.0), Color(1.0, 0.48, 0.84), 1.35)
	var tw := root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(root, "scale", Vector3(1.25, 1.25, 1.25), 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	for m in mats:
		tw.tween_property(m, "albedo_color:a", 0.0, 0.28).set_delay(0.14)
	tw.chain().tween_callback(_cleanup_node.bind(root))


## Star Warden Ultimate: sky-to-ground sapphire-gold pillar + healing starlight rings
func spawn_starfall_aegis(caster_pos: Vector3, target_positions: Array[Vector3], _epicenter: Vector3) -> void:
	var pillar := Node3D.new()
	pillar.position = caster_pos
	_register(pillar)

	var outer := MeshInstance3D.new()
	var ocyl := CylinderMesh.new()
	ocyl.top_radius = 1.25
	ocyl.bottom_radius = 1.65
	ocyl.height = 10.0
	ocyl.radial_segments = 16
	outer.mesh = ocyl
	outer.position.y = 5.0
	var omat := _make_unshaded_mat(Color(0.22, 0.58, 1.0, 0.62), 3.6, true)
	outer.material_override = omat
	pillar.add_child(outer)

	var core := MeshInstance3D.new()
	var icyl := CylinderMesh.new()
	icyl.top_radius = 0.55
	icyl.bottom_radius = 0.72
	icyl.height = 10.5
	icyl.radial_segments = 12
	core.mesh = icyl
	core.position.y = 5.25
	var cmat := _make_unshaded_mat(Color(1.0, 0.90, 0.42, 0.92), 4.6, true)
	core.material_override = cmat
	pillar.add_child(core)

	spawn_energy_dome(caster_pos, Color(0.32, 0.72, 1.0), 3.2, 0.66)
	spawn_shockwave(caster_pos, Color(1.0, 0.88, 0.34), 3.8, 0.56)
	spawn_mystic_rings(caster_pos, Color(1.0, 0.90, 0.45), 2.1, 0.82)

	for tp in target_positions:
		spawn_mystic_rings(tp, Color(0.38, 0.92, 1.0), 1.35, 0.72)
		spawn_hit_burst(tp + Vector3(0.0, 1.2, 0.0), Color(1.0, 0.92, 0.52), 0.92)

	var tw := pillar.create_tween()
	tw.set_parallel(true)
	tw.tween_property(outer, "scale", Vector3(0.2, 1.05, 0.2), 0.62).set_ease(Tween.EASE_IN)
	tw.tween_property(omat, "albedo_color:a", 0.0, 0.62)
	tw.tween_property(cmat, "albedo_color:a", 0.0, 0.52)
	tw.chain().tween_callback(_cleanup_node.bind(pillar))


## Dusk Wraith Ultimate: glowing emerald-violet tether beams + healing burst on caster
func spawn_soul_siphon(caster_pos: Vector3, target_positions: Array[Vector3], epicenter: Vector3) -> void:
	var targets: Array[Vector3] = target_positions.duplicate()
	if targets.is_empty():
		targets.append(epicenter)

	var caster_chest := caster_pos + Vector3(0.0, 1.25, 0.0)
	for tp in targets:
		spawn_beam(tp, caster_pos, Color(0.56, 0.22, 0.92), 0.19, 0.56)
		spawn_beam(tp, caster_pos, Color(0.08, 0.98, 0.54), 0.09, 0.50)
		spawn_mystic_rings(tp, Color(0.56, 0.24, 0.92), 1.25, 0.52)

		var orb := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.22
		sph.height = 0.44
		orb.mesh = sph
		var omat := _make_unshaded_mat(Color(0.18, 1.0, 0.58, 0.96), 4.6, true)
		orb.material_override = omat
		orb.position = tp + Vector3(0.0, 1.15, 0.0)
		_register(orb)
		var otw := orb.create_tween()
		otw.tween_property(orb, "position", caster_chest, 0.34).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		otw.tween_callback(func():
			spawn_hit_burst(caster_chest, Color(0.12, 1.0, 0.58), 1.15)
			_cleanup_node(orb)
		)

	spawn_mystic_rings(caster_pos, Color(0.12, 1.0, 0.58), 1.85, 0.72)
	spawn_shockwave(caster_pos, Color(0.18, 0.98, 0.54), 2.4, 0.48)


## Siegebreaker Ultimate: red ground targeting reticle + towering crimson sky-to-ground laser + molten debris
func spawn_orbital_strike(_caster_pos: Vector3, target_positions: Array[Vector3], epicenter: Vector3) -> void:
	var reticle := Node3D.new()
	reticle.position = epicenter + Vector3(0.0, 0.14, 0.0)
	_register(reticle)

	var rmat := _make_unshaded_mat(Color(1.0, 0.14, 0.16, 0.96), 4.2, true)
	for rad in [1.1, 2.35]:
		var ring := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = rad - 0.10
		tor.outer_radius = rad + 0.06
		tor.rings = 24
		tor.ring_segments = 6
		ring.mesh = tor
		ring.scale = Vector3(1.0, 0.3, 1.0)
		ring.material_override = rmat
		reticle.add_child(ring)

	for i in range(4):
		var tick := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.14, 0.05, 1.1)
		tick.mesh = box
		var ang := float(i) * PI * 0.5
		tick.position = Vector3(sin(ang) * 2.0, 0.02, cos(ang) * 2.0)
		tick.rotation.y = ang
		tick.material_override = rmat
		reticle.add_child(tick)

	var rtw := reticle.create_tween()
	rtw.set_parallel(true)
	rtw.tween_property(reticle, "rotation_degrees:y", 120.0, 0.52)
	rtw.tween_property(reticle, "scale", Vector3.ONE * 0.85, 0.18).set_ease(Tween.EASE_OUT)
	rtw.tween_property(rmat, "albedo_color:a", 0.0, 0.24).set_delay(0.42)
	rtw.chain().tween_callback(_cleanup_node.bind(reticle))

	var impact_tw := reticle.create_tween()
	impact_tw.tween_interval(0.16)
	impact_tw.tween_callback(func():
		var laser := Node3D.new()
		laser.position = epicenter
		_register(laser)

		var outer := MeshInstance3D.new()
		var ocyl := CylinderMesh.new()
		ocyl.top_radius = 1.15
		ocyl.bottom_radius = 1.45
		ocyl.height = 14.0
		ocyl.radial_segments = 16
		outer.mesh = ocyl
		outer.position.y = 7.0
		var omat := _make_unshaded_mat(Color(1.0, 0.12, 0.14, 0.84), 4.4, true)
		outer.material_override = omat
		laser.add_child(outer)

		var core := MeshInstance3D.new()
		var icyl := CylinderMesh.new()
		icyl.top_radius = 0.50
		icyl.bottom_radius = 0.65
		icyl.height = 14.5
		icyl.radial_segments = 10
		core.mesh = icyl
		core.position.y = 7.25
		var cmat := _make_unshaded_mat(Color(1.0, 0.92, 0.72, 0.98), 5.0, true)
		core.material_override = cmat
		laser.add_child(core)

		spawn_shockwave(epicenter, Color(1.0, 0.14, 0.16), 5.2, 0.58)
		spawn_shockwave(epicenter, Color(1.0, 0.52, 0.12), 3.6, 0.44)
		spawn_debris_burst(epicenter, Color(1.0, 0.34, 0.10), 10)
		spawn_debris_burst(epicenter, Color(0.22, 0.18, 0.20), 6)
		for tp in target_positions:
			spawn_hit_burst(tp + Vector3(0.0, 1.2, 0.0), Color(1.0, 0.42, 0.16), 1.4)

		var ltw := laser.create_tween()
		ltw.set_parallel(true)
		ltw.tween_property(outer, "scale", Vector3(0.18, 1.0, 0.18), 0.52).set_ease(Tween.EASE_IN)
		ltw.tween_property(omat, "albedo_color:a", 0.0, 0.54)
		ltw.tween_property(cmat, "albedo_color:a", 0.0, 0.44)
		ltw.chain().tween_callback(_cleanup_node.bind(laser))
	)


# ==============================================================================
# DEDICATED ULTIMATE ABILITY VFX DISPATCHER (ALL 23 ABILITIES)
# ==============================================================================

func _ability_burst_color(ability_type: String) -> Color:
	match ability_type:
		"aoe_blast", "chain_lightning", "frost_nova", "power_cosmic_wave":
			return Color(0.45, 0.92, 1.0)
		"stun_slam", "illusion_strike", "doom_beam", "soul_siphon":
			return Color(0.24, 1.0, 0.52)
		"shield_taunt", "starfall_aegis":
			return Color(0.42, 0.80, 1.0)
		"heal_portal", "infinity_snap", "speed_blitz", "arrow_volley", "solar_nova", "penance_chain", "pumpkin_barrage":
			return Color(1.0, 0.72, 0.20)
		"kinetic_burst", "magnetic_pull", "psion_blink":
			return Color(0.86, 0.34, 1.0)
		"chaos_hex", "drone_barrage", "symbiote_bite", "orbital_strike", "katana_frenzy", "radar_strike", "unstoppable_charge":
			return Color(1.0, 0.26, 0.30)
		_:
			return Color(0.92, 0.96, 1.0)


func spawn_ability_vfx(ability_type: String, caster_pos: Vector3, target_positions: Array[Vector3], epicenter: Vector3) -> void:
	var primary := target_positions[0] if not target_positions.is_empty() else epicenter
	var burst_col := _ability_burst_color(ability_type)
	spawn_hit_flash_spark(primary + Vector3(0.0, 1.05, 0.0), burst_col, 1.35)
	spawn_particle_burst(primary + Vector3(0.0, 0.95, 0.0), burst_col, 16, 5.2, 0.38)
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
			spawn_shockwave(epicenter, Color(0.22, 1.0, 0.38), 2.6, 0.44)
			spawn_shockwave(epicenter, Color(0.65, 1.0, 0.32), 2.1, 0.36)
			spawn_debris_burst(epicenter, Color(0.28, 0.92, 0.35), 8)
		"shield_taunt": # Captain America Vibranium Shield Ricochet + Protective Dome
			spawn_energy_dome(caster_pos, Color(0.25, 0.78, 1.0), 2.4, 0.44)
			spawn_shockwave(caster_pos, Color(0.95, 0.25, 0.25), 2.5, 0.42)
			for tp in target_positions:
				spawn_vibranium_shield_throw(caster_pos, tp)
		"heal_portal": # Doctor Strange Golden Sling-Ring Portal
			spawn_mystic_rings(caster_pos, Color(1.0, 0.62, 0.14), 2.2, 0.46)
			spawn_energy_dome(epicenter, Color(1.0, 0.72, 0.22), 2.5, 0.45)
			for tp in target_positions:
				spawn_mystic_rings(tp, Color(0.32, 1.0, 0.58), 1.4, 0.44)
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
			spawn_energy_dome(caster_pos, Color(0.76, 0.26, 1.0), 2.6, 0.44)
			spawn_shockwave(caster_pos, Color(0.86, 0.36, 1.0), 2.5, 0.42)
			spawn_claw_slashes(primary, Color(0.82, 0.42, 1.0), 3)
		"chaos_hex": # Scarlet Witch Crimson Reality Hex Dome
			spawn_energy_dome(epicenter, Color(0.98, 0.12, 0.36), 2.6, 0.45)
			spawn_mystic_rings(epicenter, Color(1.0, 0.22, 0.46), 2.4, 0.46)
			for tp in target_positions:
				spawn_chaos_orb_projectile(caster_pos, tp)
		"illusion_strike": # Loki Asgardian Emerald Illusion Strike
			spawn_mystic_rings(caster_pos, Color(0.18, 0.96, 0.52), 1.8, 0.44)
			for tp in target_positions:
				spawn_beam(caster_pos, tp, Color(0.22, 1.0, 0.56), 0.16, 0.35)
				spawn_mystic_rings(tp, Color(1.0, 0.84, 0.24), 1.3, 0.42)
		"magnetic_pull": # Magneto Magnetic Vortex + Orbiting Metal Debris
			spawn_mystic_rings(epicenter, Color(0.94, 0.24, 0.88), 2.4, 0.46)
			spawn_shockwave(epicenter, Color(0.72, 0.32, 1.0), 2.6, 0.44)
			spawn_debris_burst(epicenter, Color(0.82, 0.86, 0.95), 8)
		"doom_beam": # Doctor Doom Latverian Emerald Doom Ray
			spawn_mystic_rings(caster_pos, Color(0.2, 1.0, 0.45), 1.6, 0.44)
			spawn_beam(caster_pos, primary, Color(0.2, 1.0, 0.45), 0.28, 0.44)
			spawn_shockwave(primary, Color(0.25, 1.0, 0.5), 2.5, 0.42)
		"drone_barrage": # Ultron Orbital Crimson Sky-Laser Barrage
			for tp in target_positions:
				spawn_beam(tp + Vector3(0.0, 7.0, 0.0), tp, Color(1.0, 0.16, 0.22), 0.22, 0.42)
				spawn_shockwave(tp, Color(1.0, 0.22, 0.24), 2.1, 0.38)
			if target_positions.is_empty():
				spawn_beam(caster_pos, epicenter, Color(1.0, 0.18, 0.24), 0.22, 0.42)
		"symbiote_bite": # Venom Symbiote Tendril Eruption & Bite
			spawn_symbiote_tendril(caster_pos, primary)
			spawn_claw_slashes(primary, Color(0.95, 0.14, 0.24), 4)
			spawn_debris_burst(primary, Color(0.08, 0.08, 0.12), 6)
			spawn_shockwave(primary, Color(0.85, 0.12, 0.25), 2.4, 0.42)
		"speed_blitz": # Quicksilver golden speed-trail beams + dash rings
			spawn_speed_blitz(caster_pos, target_positions, epicenter)
		"arrow_volley": # Hawkeye 3 arcing energy arrows + starburst hits
			spawn_arrow_volley(caster_pos, target_positions, epicenter)
		"frost_nova": # Iceman crystal ice spikes + frost dome
			spawn_frost_nova(caster_pos, target_positions, epicenter)
		"solar_nova": # Human Torch twin plasma shockwaves + solar pillar
			spawn_solar_nova(caster_pos, target_positions, epicenter)
		"psion_blink": # Psylocke magenta teleport rings + twin X katana slashes
			spawn_psion_blink(caster_pos, target_positions, epicenter)
		"starfall_aegis": # Nova sky-to-ground sapphire-gold pillar + healing rings
			spawn_starfall_aegis(caster_pos, target_positions, epicenter)
		"soul_siphon": # Hela Necrosword emerald-violet tether beams + healing burst
			spawn_soul_siphon(caster_pos, target_positions, epicenter)
		"orbital_strike": # Sentinel targeting reticle + crimson orbital laser + molten debris
			spawn_orbital_strike(caster_pos, target_positions, epicenter)
		"katana_frenzy": # Deadpool twin crimson katana flurry + heal pulse
			for tp in target_positions:
				spawn_claw_slashes(tp, Color(0.98, 0.26, 0.30), 4)
			spawn_shockwave(caster_pos, Color(0.96, 0.24, 0.28), 1.9, 0.36)
		"radar_strike": # Daredevil crimson radar rings + ricochet baton strikes
			spawn_mystic_rings(caster_pos, Color(1.0, 0.28, 0.28), 2.0, 0.38)
			for tp in target_positions:
				spawn_vibranium_shield_throw(caster_pos, tp)
				spawn_hit_burst(tp + Vector3(0.0, 1.1, 0.0), Color(1.0, 0.35, 0.30), 0.9)
		"penance_chain": # Ghost Rider blazing hellfire chain nova
			spawn_energy_dome(epicenter, Color(1.0, 0.45, 0.08), 2.2, 0.40)
			spawn_shockwave(epicenter, Color(1.0, 0.62, 0.14), 2.4, 0.42)
			for tp in target_positions:
				spawn_beam(caster_pos, tp, Color(1.0, 0.50, 0.08), 0.14, 0.38)
		"power_cosmic_wave": # Silver Surfer sapphire cosmic wave + healing aura
			spawn_energy_dome(epicenter, Color(0.32, 0.85, 1.0), 2.6, 0.45)
			spawn_shockwave(epicenter, Color(0.76, 0.96, 1.0), 2.8, 0.44)
			for tp in target_positions:
				spawn_beam(caster_pos, tp, Color(0.38, 0.88, 1.0), 0.16, 0.38)
		"pumpkin_barrage": # Green Goblin exploding orange pumpkin bombs
			for tp in target_positions:
				spawn_fireball(caster_pos, tp)
				spawn_shockwave(tp, Color(1.0, 0.52, 0.08), 2.0, 0.38)
				spawn_debris_burst(tp, Color(0.62, 0.24, 0.92), 5)
		"unstoppable_charge": # Juggernaut crimson Cyttorak dome + heavy stun quake
			spawn_energy_dome(caster_pos, Color(0.92, 0.32, 0.18), 2.5, 0.44)
			spawn_shockwave(epicenter, Color(0.96, 0.38, 0.20), 2.7, 0.46)
			spawn_debris_burst(epicenter, Color(0.75, 0.36, 0.24), 8)
		_:
			spawn_shockwave(epicenter, Color(0.4, 0.85, 1.0), 2.5, 0.44)
