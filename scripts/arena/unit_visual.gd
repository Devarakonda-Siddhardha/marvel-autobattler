class_name UnitVisual
extends Node3D

## 3D visual representation of a Skyforge Tactics unit.
## Loads Bob .glb models from res://assets/models/<id>.glb with graceful procedural fallback,
## renders 3D overhead HP/Shield/Mana bars & star badges, team/aura rings, and animations.

var uid: int = -1
var unit_id: String = ""
var star: int = 1
var team: int = 0 # 0 = player, 1 = enemy
var unit_data: Dictionary = {}

var _model_pivot: Node3D
var _model_root: Node3D
var _anim_player: AnimationPlayer = null
var _team_ring: MeshInstance3D
var _team_ring_mat: StandardMaterial3D
var _aura_ring: MeshInstance3D
var _select_ring: MeshInstance3D

# Overhead HUD (camera-facing)
var _overhead_root: Node3D
var _hp_fill: MeshInstance3D
var _shield_fill: MeshInstance3D
var _mana_fill: MeshInstance3D
var _star_label: Label3D
var _name_label: Label3D
var _hp_mat: StandardMaterial3D

var _base_scale: float = 1.0
var _bob_time: float = 0.0
var _bob_phase: float = 0.0
var _is_ko: bool = false
var _is_stunned: bool = false
var _is_dragging: bool = false
var _is_moving: bool = false
var _lunge_tween: Tween = null
var _flash_tween: Tween = null
var _overlay_tween: Tween = null
var _overlay_mat: StandardMaterial3D = null
var _target_pos: Vector3 = Vector3.ZERO
var _has_target: bool = false
var _mesh_nodes: Array[MeshInstance3D] = []

const BAR_WIDTH := 1.48
const HP_HEIGHT := 0.18
const MANA_HEIGHT := 0.09


func _init() -> void:
	_bob_phase = randf() * TAU


func _exit_tree() -> void:
	var dm := get_node_or_null("/root/DeckManager")
	if dm and dm.has_signal("customization_changed"):
		if dm.customization_changed.is_connected(_on_customization_changed):
			dm.customization_changed.disconnect(_on_customization_changed)


func setup(p_uid: int, p_unit_id: String, p_star: int, p_team: int, p_data: Dictionary) -> void:
	uid = p_uid
	unit_id = p_unit_id
	star = clampi(p_star, 1, 3)
	team = p_team
	unit_data = p_data

	_build_base_rings()
	_build_model()
	_build_overhead_ui()
	set_star(star)

	if team == 0:
		var dm := get_node_or_null("/root/DeckManager")
		if dm and dm.has_signal("customization_changed"):
			if not dm.customization_changed.is_connected(_on_customization_changed):
				dm.customization_changed.connect(_on_customization_changed)

	# Default facing: player units face -Z (toward enemy rows 3..5), enemies face +Z (toward player rows 0..2)
	if team == 0:
		_model_pivot.rotation.y = PI
	else:
		_model_pivot.rotation.y = 0.0
	call_deferred("play_spawn_pop")


func _get_player_aura_color() -> Color:
	var dm := get_node_or_null("/root/DeckManager")
	if dm and dm.has_method("get_aura_color"):
		var c: Color = dm.get_aura_color()
		return Color(c.r, c.g, c.b, 0.88)
	return Color(0.18, 0.85, 1.0, 0.88)


func refresh_aura_color() -> void:
	if team != 0 or _team_ring_mat == null:
		return
	var ring_color := _get_player_aura_color()
	_team_ring_mat.albedo_color = ring_color
	_team_ring_mat.emission = Color(ring_color.r, ring_color.g, ring_color.b, 1.0)


func _on_customization_changed() -> void:
	refresh_aura_color()


func _build_base_rings() -> void:
	# Subtle team ring under feet (quieter than the hero)
	_team_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.62
	torus.outer_radius = 0.69
	torus.rings = 20
	torus.ring_segments = 8
	_team_ring.mesh = torus
	_team_ring.position.y = 0.03
	var ring_color := _get_player_aura_color() if team == 0 else Color(0.95, 0.28, 0.32, 0.62)
	ring_color.a = 0.62
	_team_ring_mat = _make_emissive_mat(ring_color, 0.35)
	_team_ring.material_override = _team_ring_mat
	add_child(_team_ring)

	# Golden aura ring for 2-star / 3-star units
	_aura_ring = MeshInstance3D.new()
	var aura_torus := TorusMesh.new()
	aura_torus.inner_radius = 0.72
	aura_torus.outer_radius = 0.84
	aura_torus.rings = 20
	aura_torus.ring_segments = 8
	_aura_ring.mesh = aura_torus
	_aura_ring.position.y = 0.06
	_aura_ring.material_override = _make_emissive_mat(Color(1.0, 0.82, 0.18, 0.9), 2.6)
	_aura_ring.visible = false
	add_child(_aura_ring)

	# Selection ring
	_select_ring = MeshInstance3D.new()
	var sel_torus := TorusMesh.new()
	sel_torus.inner_radius = 0.86
	sel_torus.outer_radius = 0.96
	sel_torus.rings = 20
	sel_torus.ring_segments = 8
	_select_ring.mesh = sel_torus
	_select_ring.position.y = 0.08
	_select_ring.material_override = _make_emissive_mat(Color(1.0, 0.96, 0.45, 0.95), 3.0)
	_select_ring.visible = false
	add_child(_select_ring)


func _build_model() -> void:
	_model_pivot = Node3D.new()
	_model_pivot.name = "ModelPivot"
	add_child(_model_pivot)

	var model_path: String = unit_data.get("model_path", "res://assets/models/%s.glb" % unit_id)
	var loaded: Node3D = null

	if ResourceLoader.exists(model_path):
		var res := load(model_path)
		if res is PackedScene:
			var inst: Node = res.instantiate()
			if inst is Node3D:
				loaded = inst

	if loaded != null:
		_model_root = loaded
		_model_pivot.add_child(_model_root)
		_normalize_loaded_model(_model_root)
		_anim_player = _find_animation_player(_model_root)
		if _anim_player != null:
			for anim_name in _anim_player.get_animation_list():
				if "loop" in String(anim_name).to_lower():
					var anim := _anim_player.get_animation(anim_name)
					if anim != null:
						anim.loop_mode = Animation.LOOP_LINEAR
			if not _anim_player.animation_finished.is_connected(_on_animation_finished):
				_anim_player.animation_finished.connect(_on_animation_finished)
			_play_clip_if_exists(["idle_loop", "idle", "Idle", "IDLE"])
	else:
		_model_root = _build_fallback_mesh()
		_model_pivot.add_child(_model_root)

	_mesh_nodes.clear()
	_collect_meshes(_model_root, _mesh_nodes)
	_tune_loaded_materials()


func _tune_loaded_materials() -> void:
	for mi in _mesh_nodes:
		if not is_instance_valid(mi) or mi.mesh == null:
			continue
		var surf_count := mi.mesh.get_surface_count()
		for si in range(surf_count):
			var orig := mi.get_active_material(si)
			if orig is StandardMaterial3D:
				var mat := orig.duplicate() as StandardMaterial3D
				mat.metallic = mat.metallic * 0.3
				mat.roughness = maxf(mat.roughness, 0.5)
				# Gently lift only near-black surfaces so dark heroes don't turn washed-out grey
				var c := mat.albedo_color
				var lum := 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
				if lum < 0.09:
					var lift := 0.11 - lum
					mat.albedo_color = Color(
						clampf(c.r + lift * 0.85, 0.0, 1.0),
						clampf(c.g + lift * 0.90, 0.0, 1.0),
						clampf(c.b + lift * 1.05, 0.0, 1.0),
						c.a
					)
				if mat.emission_enabled:
					mat.emission_energy_multiplier = minf(mat.emission_energy_multiplier, 1.35)
				mat.rim_enabled = true
				mat.rim = 0.42
				mat.rim_tint = 0.25
				mi.set_surface_override_material(si, mat)


func _normalize_loaded_model(root: Node3D) -> void:
	# Ensure feet sit cleanly on Y=0 and model height is reasonable (~1.6..2.4)
	var aabb := _compute_hierarchy_aabb(root)
	if aabb.size.y > 0.001:
		var target_h := 2.0
		if unit_id in ["titan_colossus", "juggernaut"]:
			target_h = 2.40
		elif unit_id in ["hulk", "thanos"]:
			target_h = 2.35
		elif unit_id in ["star_knight", "silver_surfer"]:
			target_h = 2.20
		elif unit_id in ["venom", "thor", "shadow_reaper", "ghost_rider"]:
			target_h = 2.15
		elif unit_id == "frost_sentinel":
			target_h = 2.10
		elif unit_id in ["pyro_nova", "green_goblin"]:
			target_h = 2.02
		elif unit_id in ["blink_runner", "psion_blade", "solar_archer", "deadpool", "daredevil"]:
			target_h = 1.88
		elif unit_id == "minion_drone":
			target_h = 1.45
		elif unit_id in ["spider_man", "wolverine"]:
			target_h = 1.8
		# Only rescale if wildly off from target range
		if aabb.size.y < 0.7 or aabb.size.y > 3.5:
			var factor := target_h / aabb.size.y
			root.scale = Vector3.ONE * factor
			aabb.position *= factor
			aabb.size *= factor
		# Align bottom to Y=0 (preserve intentional hover height for floating archetype units)
		if not (unit_id in ["minion_drone", "storm", "magneto", "pyro_nova", "star_knight", "silver_surfer", "green_goblin"]) and absf(aabb.position.y) > 0.05:
			root.position.y -= aabb.position.y


func _compute_hierarchy_aabb(node: Node3D) -> AABB:
	var combined := AABB()
	var has_any := false
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is VisualInstance3D:
			var local_aabb: AABB = cur.get_aabb()
			if local_aabb.size.length_squared() > 0.0001:
				var xform := _get_relative_transform(cur, node)
				var transformed := xform * local_aabb
				if not has_any:
					combined = transformed
					has_any = true
				else:
					combined = combined.merge(transformed)
		for child in cur.get_children():
			stack.append(child)
	return combined


func _get_relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = cur.transform * xf
		cur = cur.get_parent()
	return xf


func _build_fallback_mesh() -> Node3D:
	var root := Node3D.new()
	var primary: Color = _parse_color(unit_data.get("color_primary", Color(0.25, 0.55, 0.95)))
	var accent: Color = _parse_color(unit_data.get("color_accent", Color(1.0, 0.82, 0.2)))

	var mat_primary := StandardMaterial3D.new()
	mat_primary.albedo_color = primary
	mat_primary.metallic = 0.35
	mat_primary.roughness = 0.35

	var mat_accent := StandardMaterial3D.new()
	mat_accent.albedo_color = accent
	mat_accent.metallic = 0.55
	mat_accent.roughness = 0.25
	mat_accent.emission_enabled = true
	mat_accent.emission = accent
	mat_accent.emission_energy_multiplier = 0.6

	# Torso
	var body := MeshInstance3D.new()
	var caps := CapsuleMesh.new()
	caps.radius = 0.36
	caps.height = 1.25
	body.mesh = caps
	body.position.y = 0.72
	body.material_override = mat_primary
	root.add_child(body)

	# Shoulders
	var shoulders := MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Vector3(0.95, 0.24, 0.42)
	shoulders.mesh = sbox
	shoulders.position.y = 1.15
	shoulders.material_override = mat_accent
	root.add_child(shoulders)

	# Head
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.26
	sphere.height = 0.52
	head.mesh = sphere
	head.position.y = 1.56
	head.material_override = mat_primary
	root.add_child(head)

	# Glowing visor facing +Z
	var visor := MeshInstance3D.new()
	var vbox := BoxMesh.new()
	vbox.size = Vector3(0.32, 0.09, 0.1)
	visor.mesh = vbox
	visor.position = Vector3(0.0, 1.58, 0.23)
	visor.material_override = _make_emissive_mat(accent, 2.2)
	root.add_child(visor)

	return root


func _build_overhead_ui() -> void:
	_overhead_root = Node3D.new()
	_overhead_root.name = "OverheadUI"
	_overhead_root.position = Vector3(0.0, 2.55, 0.0)
	add_child(_overhead_root)

	# Dark backing plate
	var bg := _make_bar_quad(BAR_WIDTH + 0.08, HP_HEIGHT + MANA_HEIGHT + 0.1, Color(0.05, 0.06, 0.1, 0.88))
	bg.position = Vector3(0.0, 0.0, -0.01)
	_overhead_root.add_child(bg)

	# HP Fill
	var hp_color := Color(0.2, 0.92, 0.42) if team == 0 else Color(0.96, 0.24, 0.28)
	_hp_mat = _make_unshaded_bar_mat(hp_color)
	_hp_fill = MeshInstance3D.new()
	var hp_quad := QuadMesh.new()
	hp_quad.size = Vector2(BAR_WIDTH, HP_HEIGHT)
	_hp_fill.mesh = hp_quad
	_hp_fill.material_override = _hp_mat
	_hp_fill.position = Vector3(0.0, 0.05, 0.0)
	_overhead_root.add_child(_hp_fill)

	# Shield overlay
	_shield_fill = _make_bar_quad(BAR_WIDTH, HP_HEIGHT, Color(0.92, 0.96, 1.0, 0.9))
	_shield_fill.position = Vector3(0.0, 0.05, 0.005)
	_shield_fill.visible = false
	_overhead_root.add_child(_shield_fill)

	# Mana Fill
	_mana_fill = _make_bar_quad(BAR_WIDTH, MANA_HEIGHT, Color(0.22, 0.72, 1.0, 0.98))
	_mana_fill.position = Vector3(0.0, -0.075, 0.0)
	_mana_fill.scale.x = 0.001
	_overhead_root.add_child(_mana_fill)

	# Star badge above bar
	_star_label = Label3D.new()
	_star_label.text = "★"
	_star_label.font_size = 84
	_star_label.outline_size = 14
	_star_label.outline_modulate = Color(0.08, 0.05, 0.0, 0.95)
	_star_label.modulate = Color(1.0, 0.86, 0.22)
	_star_label.position = Vector3(0.0, 0.34, 0.0)
	_star_label.no_depth_test = true
	_overhead_root.add_child(_star_label)

	# Hide tiny 3px name label on board (hero is identified by silhouette/portrait/inspector)
	_name_label = Label3D.new()
	_name_label.text = str(unit_data.get("name", unit_id))
	_name_label.font_size = 20
	_name_label.outline_size = 6
	_name_label.outline_modulate = Color(0.04, 0.04, 0.07, 0.9)
	_name_label.modulate = Color(0.92, 0.95, 1.0, 0.92)
	_name_label.position = Vector3(0.0, 0.56, 0.0)
	_name_label.no_depth_test = true
	_name_label.visible = false
	_overhead_root.add_child(_name_label)


func _make_bar_quad(w: float, h: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(w, h)
	mi.mesh = quad
	mi.material_override = _make_unshaded_bar_mat(color)
	return mi


func _make_unshaded_bar_mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.render_priority = 2
	return mat


func _make_emissive_mat(color: Color, energy: float = 2.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = Color(color.r, color.g, color.b, 1.0)
	mat.emission_energy_multiplier = energy
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


func set_star(new_star: int) -> void:
	star = clampi(new_star, 1, 3)
	match star:
		1:
			_base_scale = 1.45
			_star_label.text = "★"
			_star_label.modulate = Color(0.95, 0.95, 1.0)
		2:
			_base_scale = 1.58
			_star_label.text = "★★"
			_star_label.modulate = Color(1.0, 0.86, 0.22)
		3:
			_base_scale = 1.75
			_star_label.text = "★★★"
			_star_label.modulate = Color(1.0, 0.58, 0.16)
	# Keep the loud gold second ring hidden so heroes stand out cleanly
	if _aura_ring:
		_aura_ring.visible = false

	if _model_pivot:
		_model_pivot.scale = Vector3.ONE * _base_scale
	if _overhead_root:
		var extra_h := 0.35 if unit_id in ["hulk", "thanos", "titan_colossus"] else (0.18 if unit_id == "star_knight" else 0.0)
		_overhead_root.position.y = (2.45 + extra_h) * _base_scale


func update_bars(hp: float, max_hp: float, shield: float, mana: float, max_mana: float) -> void:
	if _hp_fill == null:
		return
	var hp_ratio := clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	_hp_fill.scale.x = maxf(hp_ratio, 0.001)
	_hp_fill.position.x = -BAR_WIDTH * 0.5 * (1.0 - hp_ratio)

	if shield > 1.0:
		var sh_ratio := clampf(shield / maxf(max_hp, 1.0), 0.0, 1.0)
		_shield_fill.visible = true
		_shield_fill.scale.x = maxf(sh_ratio, 0.001)
		_shield_fill.position.x = -BAR_WIDTH * 0.5 * (1.0 - sh_ratio)
	else:
		_shield_fill.visible = false

	var mana_ratio := clampf(mana / maxf(max_mana, 1.0), 0.0, 1.0)
	_mana_fill.scale.x = maxf(mana_ratio, 0.001)
	_mana_fill.position.x = -BAR_WIDTH * 0.5 * (1.0 - mana_ratio)


func set_selected(selected: bool) -> void:
	if _select_ring:
		_select_ring.visible = selected


func set_dragging(dragging: bool) -> void:
	_is_dragging = dragging
	if _model_pivot:
		_model_pivot.position.y = 0.55 if dragging else 0.0


func set_stunned(stunned: bool) -> void:
	_is_stunned = stunned


func set_bars_visible(show_bars: bool) -> void:
	if _overhead_root == null:
		return
	for child in _overhead_root.get_children():
		if child == _star_label or child == _name_label:
			continue
		if child == _shield_fill:
			if not show_bars:
				child.visible = false
			continue
		child.visible = show_bars
	if _star_label:
		_star_label.position.y = 0.28 if show_bars else 0.0
	if _name_label:
		_name_label.position.y = 0.52 if show_bars else 0.24


func set_moving(moving: bool) -> void:
	_is_moving = moving
	if _is_ko or _anim_player == null:
		return
	var target_clips: Array = ["walk_loop", "walk", "Walk"] if moving else ["idle_loop", "idle", "Idle", "IDLE"]
	var cur := String(_anim_player.current_animation)
	var cur_lower := cur.to_lower()
	if _anim_player.is_playing() and cur_lower in ["attack", "cast", "ability", "ult", "punch", "slash"]:
		return
	for n in target_clips:
		if _anim_player.has_animation(n):
			if cur != n or not _anim_player.is_playing():
				_anim_player.play(n)
			return


func face_direction(dir_2d: Vector2) -> void:
	if dir_2d.length_squared() < 0.0001 or _model_pivot == null:
		return
	# Bob models face +Z. In our 3D world, X = dir_2d.x, Z = -dir_2d.y (or mapped directly).
	# Here dir_2d is expected in world XZ (x, z).
	var target_yaw := atan2(dir_2d.x, dir_2d.y)
	_model_pivot.rotation.y = lerp_angle(_model_pivot.rotation.y, target_yaw, 0.35)


func move_smooth(new_pos: Vector3) -> bool:
	## Smoothly glide toward a combat position. Returns true if the target changed.
	if not _has_target:
		_has_target = true
		_target_pos = new_pos
		position = new_pos
		return false
	var changed := _target_pos.distance_squared_to(new_pos) > 0.0004
	_target_pos = new_pos
	return changed


func play_spawn_pop() -> void:
	if _model_pivot == null or _is_ko:
		return
	var end_scale := Vector3.ONE * _base_scale
	_model_pivot.scale = end_scale * 0.15
	var tw := create_tween()
	tw.tween_property(_model_pivot, "scale", end_scale * 1.14, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_model_pivot, "scale", end_scale, 0.12).set_ease(Tween.EASE_IN_OUT)


func _flash_overlay(col: Color, alpha: float, dur: float) -> void:
	if _is_ko or _mesh_nodes.is_empty():
		return
	if _overlay_mat == null:
		_overlay_mat = StandardMaterial3D.new()
		_overlay_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_overlay_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		for m in _mesh_nodes:
			if is_instance_valid(m):
				m.material_overlay = _overlay_mat
	_overlay_mat.albedo_color = Color(col.r, col.g, col.b, alpha)
	if _overlay_tween and _overlay_tween.is_running():
		_overlay_tween.kill()
	_overlay_tween = create_tween()
	_overlay_tween.tween_property(_overlay_mat, "albedo_color:a", 0.0, dur)


func play_attack_lunge(target_world_pos: Vector3, ranged: bool = false) -> void:
	if _is_ko or _model_pivot == null:
		return
	var dir := target_world_pos - global_position
	dir.y = 0.0
	if dir.length_squared() > 0.001:
		dir = dir.normalized()
		_model_pivot.rotation.y = atan2(dir.x, dir.z)

	var attack_clips: Array[String] = ["attack", "Attack", "ATTACK", "punch", "slash"]
	if _has_clip(attack_clips):
		# Play only the model's attack animation — no extra code push, tilt, or lift
		_play_clip_if_exists(attack_clips)
		return

	# Fallback for models without an attack clip
	if _lunge_tween and _lunge_tween.is_running():
		_lunge_tween.kill()
	_model_pivot.rotation_degrees.x = 0.0
	_lunge_tween = create_tween()
	if ranged:
		_lunge_tween.tween_property(_model_pivot, "rotation_degrees:x", -14.0, 0.08).set_ease(Tween.EASE_OUT)
		_lunge_tween.parallel().tween_property(_model_pivot, "position:y", 0.16, 0.08)
		_lunge_tween.tween_property(_model_pivot, "rotation_degrees:x", 9.0, 0.06).set_ease(Tween.EASE_IN)
		_lunge_tween.tween_property(_model_pivot, "rotation_degrees:x", 0.0, 0.12).set_ease(Tween.EASE_OUT)
		_lunge_tween.parallel().tween_property(_model_pivot, "position:y", 0.0, 0.12)
	else:
		var wind := -dir * 0.12
		var lunge_offset := dir * 0.42
		_lunge_tween.tween_property(_model_pivot, "position", Vector3(wind.x, 0.04, wind.z), 0.06).set_ease(Tween.EASE_OUT)
		_lunge_tween.tween_property(_model_pivot, "position", Vector3(lunge_offset.x, 0.14, lunge_offset.z), 0.08).set_ease(Tween.EASE_IN)
		_lunge_tween.parallel().tween_property(_model_pivot, "rotation_degrees:x", 12.0, 0.08)
		_lunge_tween.tween_property(_model_pivot, "position", Vector3.ZERO, 0.16).set_ease(Tween.EASE_OUT)
		_lunge_tween.parallel().tween_property(_model_pivot, "rotation_degrees:x", 0.0, 0.16)


func play_ability_pulse() -> void:
	if _is_ko or _model_pivot == null:
		return
	var cast_clips: Array[String] = ["cast", "Cast", "ability", "Ability", "ult", "attack", "Attack"]
	var accent := _parse_color(unit_data.get("color_accent", Color(0.4, 0.9, 1.0)))
	_flash_overlay(accent, 0.45, 0.4)
	if _has_clip(cast_clips):
		_play_clip_if_exists(cast_clips)
		return
	var tween := create_tween()
	var big := Vector3.ONE * (_base_scale * 1.24)
	tween.tween_property(_model_pivot, "scale", big, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_model_pivot, "position:y", 0.25, 0.16).set_ease(Tween.EASE_OUT)
	tween.tween_property(_model_pivot, "scale", Vector3.ONE * _base_scale, 0.24).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(_model_pivot, "position:y", 0.0, 0.24).set_ease(Tween.EASE_IN)


func play_hit_flash() -> void:
	if _is_ko or _model_pivot == null:
		return
	_flash_overlay(Color(1, 1, 1), 0.55, 0.16)
	if _flash_tween and _flash_tween.is_running():
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_property(_model_pivot, "scale", Vector3(_base_scale * 1.08, _base_scale * 0.93, _base_scale * 1.08), 0.05)
	_flash_tween.tween_property(_model_pivot, "scale", Vector3.ONE * _base_scale, 0.11)


func play_victory_hop() -> void:
	if _is_ko or _model_pivot == null:
		return
	if _lunge_tween and _lunge_tween.is_running():
		_lunge_tween.kill()
	_lunge_tween = create_tween()
	for i in range(3):
		_lunge_tween.tween_property(_model_pivot, "position:y", 0.45, 0.17).set_ease(Tween.EASE_OUT).set_delay(randf() * 0.05 if i == 0 else 0.0)
		_lunge_tween.tween_property(_model_pivot, "position:y", 0.0, 0.17).set_ease(Tween.EASE_IN)
	_lunge_tween.tween_callback(func(): _model_pivot.rotation_degrees.x = 0.0)


func play_ko_fade() -> void:
	if _is_ko:
		return
	_is_ko = true
	if _lunge_tween and _lunge_tween.is_running():
		_lunge_tween.kill()
	if _flash_tween and _flash_tween.is_running():
		_flash_tween.kill()
	if _overhead_root:
		_overhead_root.visible = false
	if _team_ring:
		_team_ring.visible = false
	if _aura_ring:
		_aura_ring.visible = false
	if _select_ring:
		_select_ring.visible = false

	var death_clips: Array[String] = ["death", "Death", "ko", "KO"]
	if _has_clip(death_clips):
		# Play the full death clip, wait 0.25s, then sink gently over 0.4s (no spin, no shrink)
		_play_clip_if_exists(death_clips)
		var clip_len := _get_clip_length(death_clips)
		var wait_dur := maxf(clip_len, 0.65) + 0.25
		var tween := create_tween()
		tween.tween_interval(wait_dur)
		tween.tween_property(_model_pivot, "position:y", -1.4, 0.4).set_ease(Tween.EASE_IN)
		tween.tween_callback(func(): visible = false)
		return

	# Fallback for models without a death clip
	var fb_tween := create_tween()
	fb_tween.set_parallel(true)
	fb_tween.tween_property(_model_pivot, "rotation_degrees:x", -82.0, 0.35).set_ease(Tween.EASE_IN)
	fb_tween.tween_property(_model_pivot, "position:y", -0.35, 0.45).set_ease(Tween.EASE_IN)
	fb_tween.tween_property(_model_pivot, "scale", Vector3.ONE * 0.05, 0.48).set_delay(0.18)
	fb_tween.chain().tween_callback(func(): visible = false)


func _process(delta: float) -> void:
	if _overhead_root and _overhead_root.visible:
		var cam := get_viewport().get_camera_3d()
		if cam:
			_overhead_root.global_basis = cam.global_basis

	if _is_ko:
		return

	if _has_target and not _is_dragging:
		position = position.lerp(_target_pos, 1.0 - exp(-14.0 * delta))

	_bob_time += delta
	if _select_ring and _select_ring.visible:
		_select_ring.rotation.y -= delta * 2.2

	if _model_pivot and not _is_dragging and (_lunge_tween == null or not _lunge_tween.is_running()):
		if _is_stunned:
			_model_pivot.rotation_degrees.z = sin(_bob_time * 24.0) * 6.0
		else:
			_model_pivot.rotation_degrees.z = 0.0
			# Only bob procedurally when the model has no rigged idle animation
			if _anim_player == null:
				_model_pivot.position.y = sin(_bob_time * 3.2 + _bob_phase) * 0.045
			else:
				_model_pivot.position.y = 0.0


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _on_animation_finished(anim_name: StringName) -> void:
	if _is_ko or _anim_player == null:
		return
	var lower := String(anim_name).to_lower()
	if lower in ["attack", "cast", "ability", "ult", "punch", "slash"]:
		if _is_moving:
			_play_clip_if_exists(["walk_loop", "walk", "Walk"])
		else:
			_play_clip_if_exists(["idle_loop", "idle", "Idle", "IDLE"])


func _has_clip(names: Array[String]) -> bool:
	if _anim_player == null:
		return false
	for n in names:
		if _anim_player.has_animation(n):
			return true
	return false


func _get_clip_length(names: Array[String]) -> float:
	if _anim_player == null:
		return 0.0
	for n in names:
		if _anim_player.has_animation(n):
			var anim := _anim_player.get_animation(n)
			if anim != null:
				return anim.length
	return 0.0


func _play_clip_if_exists(names: Array[String]) -> void:
	if _anim_player == null:
		return
	for n in names:
		if _anim_player.has_animation(n):
			if not ("loop" in n.to_lower()) and String(_anim_player.current_animation) == n:
				_anim_player.stop()
			_anim_player.play(n)
			return


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		_collect_meshes(child, out)


func _parse_color(val: Variant) -> Color:
	if val is Color:
		return val
	if val is String:
		return Color.from_string(val, Color(0.3, 0.6, 1.0))
	return Color(0.3, 0.6, 1.0)
