class_name VFXManager
extends Node3D

## Punchy 3D procedural VFX & floating damage/crit numbers for Marvel Autobattler.
## Uses lightweight procedural meshes + Tweens so it runs smoothly on both Desktop and Android.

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


## Floating 3D damage / heal / shield / crit / status text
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
	lbl.position = world_pos + Vector3(0.0, 2.35, 0.0) + jitter
	lbl.scale = Vector3.ONE * (1.35 if is_crit else 0.95)
	_register(lbl)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "position:y", lbl.position.y + (1.35 if is_crit else 0.95), 0.78).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if is_crit:
		tween.tween_property(lbl, "scale", Vector3.ONE * 1.05, 0.22).set_ease(Tween.EASE_OUT)
	tween.tween_property(lbl, "modulate:a", 0.0, 0.45).set_delay(0.35)
	tween.chain().tween_callback(_cleanup_node.bind(lbl))


## Basic ranged projectile bolt
func spawn_projectile(from_pos: Vector3, to_pos: Vector3, color: Color = Color(0.3, 0.85, 1.0), duration: float = 0.22) -> void:
	var bolt := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.16
	sphere.height = 0.32
	bolt.mesh = sphere
	bolt.material_override = _make_unshaded_mat(color, 3.0, false)
	bolt.position = from_pos + Vector3(0.0, 1.2, 0.0)
	_register(bolt)

	var target := to_pos + Vector3(0.0, 1.1, 0.0)
	var tween := create_tween()
	tween.tween_property(bolt, "position", target, duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(func():
		spawn_hit_burst(target, color, 0.45)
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
	tween.tween_property(burst, "scale", Vector3.ONE * max_scale, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.22)
	tween.chain().tween_callback(_cleanup_node.bind(burst))


## Energy beam (Iron Man repulsor, Doctor Doom beam, Ultron barrage)
func spawn_beam(from_pos: Vector3, to_pos: Vector3, color: Color = Color(0.25, 0.9, 1.0), radius: float = 0.16, duration: float = 0.34) -> void:
	var start := from_pos + Vector3(0.0, 1.25, 0.0)
	var end := to_pos + Vector3(0.0, 1.15, 0.0)
	var diff := end - start
	var length := maxf(diff.length(), 0.2)

	var root := Node3D.new()
	root.position = (start + end) * 0.5
	_register(root)

	if length > 0.01:
		var dir := diff.normalized()
		var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		root.look_at(end, up)

	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 1.35
	cyl.height = length
	cyl.radial_segments = 10
	beam.mesh = cyl
	beam.rotation_degrees.x = 90.0
	var mat := _make_unshaded_mat(color, 3.6, true)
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
	var core_mat := _make_unshaded_mat(Color(1.0, 1.0, 1.0, 0.95), 4.0, true)
	core.material_override = core_mat
	root.add_child(core)

	spawn_hit_burst(end, color, 1.15)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(beam, "scale", Vector3(0.15, 1.0, 0.15), duration).set_ease(Tween.EASE_IN)
	tween.tween_property(mat, "albedo_color:a", 0.0, duration)
	tween.tween_property(core_mat, "albedo_color:a", 0.0, duration * 0.85)
	tween.chain().tween_callback(_cleanup_node.bind(root))


## Thor / Storm lightning bolt from sky or chain between targets
func spawn_lightning_strike(target_pos: Vector3, color: Color = Color(0.55, 0.88, 1.0)) -> void:
	var root := Node3D.new()
	root.position = target_pos
	_register(root)

	var segments := 5
	var top_y := 7.0
	var prev := Vector3(0.0, top_y, 0.0)
	var mats: Array[StandardMaterial3D] = []

	for i in range(1, segments + 1):
		var t := float(i) / float(segments)
		var next_pt := Vector3(
			randf_range(-0.35, 0.35) * (1.0 - t),
			lerpf(top_y, 0.2, t),
			randf_range(-0.35, 0.35) * (1.0 - t)
		)
		var seg_diff := next_pt - prev
		var seg_len := maxf(seg_diff.length(), 0.1)
		var seg_holder := Node3D.new()
		seg_holder.position = (prev + next_pt) * 0.5
		root.add_child(seg_holder)
		var dir := seg_diff.normalized()
		var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		seg_holder.look_at(root.to_global(next_pt), up)

		var seg_mesh := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.09
		cyl.bottom_radius = 0.12
		cyl.height = seg_len
		cyl.radial_segments = 6
		seg_mesh.mesh = cyl
		seg_mesh.rotation_degrees.x = 90.0
		var mat := _make_unshaded_mat(color, 4.2, true)
		seg_mesh.material_override = mat
		mats.append(mat)
		seg_holder.add_child(seg_mesh)
		prev = next_pt

	spawn_shockwave(target_pos, color, 2.1, 0.36)

	var tween := create_tween()
	tween.set_parallel(true)
	for m in mats:
		tween.tween_property(m, "albedo_color:a", 0.0, 0.34)
	tween.chain().tween_callback(_cleanup_node.bind(root))


## Expanding ground shockwave ring (Hulk slam, Thanos snap, Black Panther kinetic burst, Cap shield pulse)
func spawn_shockwave(world_pos: Vector3, color: Color = Color(0.25, 1.0, 0.4), max_radius: float = 3.2, duration: float = 0.45) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 1.0
	torus.rings = 16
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
func spawn_mystic_rings(world_pos: Vector3, color: Color = Color(1.0, 0.55, 0.15), radius: float = 2.0, duration: float = 0.65) -> void:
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
		var mat := _make_unshaded_mat(color, 3.2, true)
		ring.material_override = mat
		mats.append(mat)
		root.add_child(ring)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(root, "rotation_degrees:y", 220.0, duration).set_ease(Tween.EASE_OUT)
	tween.tween_property(root, "scale", Vector3(1.25, 1.25, 1.25), duration).set_ease(Tween.EASE_OUT)
	for m in mats:
		tween.tween_property(m, "albedo_color:a", 0.0, duration * 0.6).set_delay(duration * 0.4)
	tween.chain().tween_callback(_cleanup_node.bind(root))


## Spider-Man web snare strands
func spawn_web_snare(from_pos: Vector3, to_pos: Vector3) -> void:
	spawn_beam(from_pos, to_pos, Color(0.92, 0.96, 1.0, 0.95), 0.07, 0.28)
	spawn_shockwave(to_pos, Color(0.9, 0.95, 1.0, 0.85), 1.6, 0.4)


## Wolverine triple claw slash arc
func spawn_slash_arcs(world_pos: Vector3, color: Color = Color(1.0, 0.85, 0.2)) -> void:
	var root := Node3D.new()
	root.position = world_pos + Vector3(0.0, 1.15, 0.0)
	root.rotation_degrees.y = randf_range(0.0, 360.0)
	_register(root)

	var mats: Array[StandardMaterial3D] = []
	for i in range(3):
		var blade := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.6, 0.06, 0.14)
		blade.mesh = box
		blade.position = Vector3(0.0, (i - 1) * 0.22, 0.0)
		blade.rotation_degrees.z = -24.0
		var mat := _make_unshaded_mat(color, 3.6, true)
		blade.material_override = mat
		mats.append(mat)
		root.add_child(blade)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(root, "scale", Vector3(1.45, 1.1, 1.45), 0.24).set_ease(Tween.EASE_OUT)
	tween.tween_property(root, "rotation_degrees:y", root.rotation_degrees.y + 55.0, 0.24)
	for m in mats:
		tween.tween_property(m, "albedo_color:a", 0.0, 0.24)
	tween.chain().tween_callback(_cleanup_node.bind(root))


## Golden merge / upgrade pillar burst
func spawn_merge_burst(world_pos: Vector3, star_level: int = 2) -> void:
	var gold := Color(1.0, 0.84, 0.2, 0.95) if star_level < 3 else Color(1.0, 0.55, 0.1, 1.0)
	spawn_shockwave(world_pos, gold, 2.6 if star_level == 2 else 3.8, 0.65)
	spawn_mystic_rings(world_pos, gold, 1.45, 0.75)

	var pillar := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.65
	cyl.bottom_radius = 0.95
	cyl.height = 5.5
	pillar.mesh = cyl
	var mat := _make_unshaded_mat(gold, 3.4, true)
	pillar.material_override = mat
	pillar.position = world_pos + Vector3(0.0, 2.75, 0.0)
	_register(pillar)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(pillar, "scale", Vector3(1.4, 1.1, 1.4), 0.55).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.55)
	tween.chain().tween_callback(_cleanup_node.bind(pillar))


## Dispatch ability VFX by CombatEngine ability_type
func spawn_ability_vfx(ability_type: String, caster_pos: Vector3, target_positions: Array[Vector3], epicenter_pos: Vector3) -> void:
	match ability_type:
		"aoe_blast":
			var tgt := epicenter_pos if target_positions.is_empty() else target_positions[0]
			spawn_beam(caster_pos, tgt, Color(0.2, 0.92, 1.0), 0.22, 0.42)
			spawn_shockwave(epicenter_pos, Color(0.3, 0.9, 1.0), 2.8, 0.48)
		"chain_lightning":
			var prev := caster_pos
			for tp in target_positions:
				spawn_lightning_strike(tp, Color(0.55, 0.9, 1.0))
				spawn_beam(prev, tp, Color(0.7, 0.95, 1.0), 0.1, 0.28)
				prev = tp
			if target_positions.is_empty():
				spawn_lightning_strike(epicenter_pos, Color(0.55, 0.9, 1.0))
		"stun_slam":
			spawn_shockwave(epicenter_pos, Color(0.25, 1.0, 0.35), 3.4, 0.5)
			spawn_hit_burst(epicenter_pos + Vector3(0.0, 0.6, 0.0), Color(0.45, 1.0, 0.45), 1.6)
		"shield_taunt":
			spawn_shockwave(caster_pos, Color(0.25, 0.65, 1.0), 2.4, 0.48)
			spawn_mystic_rings(caster_pos, Color(0.95, 0.25, 0.3), 1.3, 0.55)
		"heal_portal":
			spawn_mystic_rings(caster_pos, Color(1.0, 0.62, 0.15), 2.1, 0.72)
			for tp in target_positions:
				spawn_mystic_rings(tp, Color(0.35, 1.0, 0.55), 1.1, 0.55)
		"infinity_snap":
			# Dramatic Thanos Snap: golden wave + purple/multi-stone rings
			spawn_shockwave(caster_pos, Color(1.0, 0.85, 0.2), 5.8, 0.75)
			spawn_mystic_rings(caster_pos, Color(0.75, 0.3, 1.0), 3.0, 0.85)
			for tp in target_positions:
				spawn_hit_burst(tp + Vector3(0.0, 1.0, 0.0), Color(1.0, 0.8, 0.25), 1.35)
		"web_snare":
			for tp in target_positions:
				spawn_web_snare(caster_pos, tp)
		"berserk_slash":
			for tp in target_positions:
				spawn_slash_arcs(tp, Color(1.0, 0.88, 0.2))
			if target_positions.is_empty():
				spawn_slash_arcs(epicenter_pos, Color(1.0, 0.88, 0.2))
		"kinetic_burst":
			spawn_shockwave(caster_pos, Color(0.72, 0.25, 1.0), 3.0, 0.48)
			spawn_mystic_rings(caster_pos, Color(0.85, 0.4, 1.0), 1.6, 0.52)
		"chaos_hex":
			spawn_mystic_rings(epicenter_pos, Color(1.0, 0.15, 0.35), 2.5, 0.7)
			spawn_shockwave(epicenter_pos, Color(0.95, 0.1, 0.25), 3.3, 0.55)
		"illusion_strike":
			spawn_mystic_rings(caster_pos, Color(0.2, 0.95, 0.45), 1.4, 0.5)
			for tp in target_positions:
				spawn_beam(caster_pos, tp, Color(0.25, 1.0, 0.5), 0.12, 0.32)
		"magnetic_pull":
			spawn_mystic_rings(epicenter_pos, Color(0.85, 0.2, 0.75), 2.8, 0.65)
			spawn_shockwave(epicenter_pos, Color(0.9, 0.25, 0.4), 3.2, 0.5)
		"doom_beam":
			var dtgt := epicenter_pos if target_positions.is_empty() else target_positions[0]
			spawn_beam(caster_pos, dtgt, Color(0.2, 1.0, 0.4), 0.26, 0.45)
			spawn_mystic_rings(caster_pos, Color(0.2, 0.95, 0.35), 1.4, 0.55)
		"drone_barrage":
			for tp in target_positions:
				spawn_beam(caster_pos, tp, Color(1.0, 0.2, 0.2), 0.14, 0.32)
			if target_positions.is_empty():
				spawn_beam(caster_pos, epicenter_pos, Color(1.0, 0.2, 0.2), 0.18, 0.35)
		"symbiote_bite":
			for tp in target_positions:
				spawn_slash_arcs(tp, Color(0.85, 0.85, 0.95))
				spawn_hit_burst(tp + Vector3(0.0, 1.0, 0.0), Color(0.15, 0.15, 0.2), 1.1)
		_:
			spawn_shockwave(epicenter_pos, Color(0.35, 0.85, 1.0), 2.2, 0.42)
