extends Node3D

## 3D Tactical Battle Arena for Skyforge Tactics.
## Renders the Skyforge / Cosmic deck, 6x6 board + 8 bench pads,
## 3D UnitVisuals, VFXManager, CombatEngine integration, and Desktop + Mobile Touch
## drag-and-drop / tap-to-place controls.

signal unit_selected(info: Dictionary)
signal selection_cleared()
signal sell_drag_state_changed(active: bool, sell_value: int)
signal combat_counts_changed(heroes_alive: int, enemies_alive: int)

const BOARD_COLS := 6
const BOARD_ROWS := 6
const PLAYER_ROWS := 3
const BENCH_SLOTS := 8
const TILE_SIZE := 2.05
const BENCH_SPACING := 1.56
const BENCH_Z := 7.15
const DRAG_THRESHOLD_PX := 14.0

# Adaptive Tabletop Camera: fits BOTH full width (board + 8 bench) AND full depth (enemy backline -> bench)
# on ANY screen aspect ratio (20:9 Android Portrait, 16:9 Portrait, or Maximized 16:9 Windows Landscape!)
const CAM_PITCH_RAD := deg_to_rad(55.0)
const CAM_VFOV_DEG := 38.0

@onready var camera: Camera3D = $Camera3D
@onready var combat_engine: CombatEngine = $CombatEngine
@onready var vfx_manager: VFXManager = $VFXManager
@onready var units_root: Node3D = $UnitsRoot
@onready var board_root: Node3D = $BoardRoot
@onready var decor_root: Node3D = $DecorRoot
@onready var hud: CanvasLayer = $HUD

var _board_tiles: Dictionary = {} # Vector2i -> MeshInstance3D
var _bench_pads: Array[MeshInstance3D] = []
var _tile_mats_player: StandardMaterial3D
var _tile_mats_player_alt: StandardMaterial3D
var _tile_mats_enemy: StandardMaterial3D
var _tile_mats_enemy_alt: StandardMaterial3D
var _tile_mat_hover: StandardMaterial3D
var _tile_mat_valid: StandardMaterial3D
var _bench_mat_idle: StandardMaterial3D
var _bench_mat_hover: StandardMaterial3D

# Theme-driven environment materials & lighting refs
var _abyss_mat: StandardMaterial3D
var _hull_mat: StandardMaterial3D
var _hull_trim_mat: StandardMaterial3D
var _deck_mat: StandardMaterial3D
var _frame_mat: StandardMaterial3D
var _groove_mat: StandardMaterial3D
var _accent_glow_mat: StandardMaterial3D
var _accent_core_mat: StandardMaterial3D
var _accent_secondary_mat: StandardMaterial3D
@onready var _world_env: WorldEnvironment = get_node_or_null("WorldEnvironment")
@onready var _key_light: DirectionalLight3D = get_node_or_null("KeyLight")
@onready var _rim_light: DirectionalLight3D = get_node_or_null("RimLight")
@onready var _accent_light_player: OmniLight3D = get_node_or_null("AccentGlowPlayer")
@onready var _accent_light_enemy: OmniLight3D = get_node_or_null("AccentGlowEnemy")

# Round-group act biome prop containers (Act 1: R1-4, Act 2: R5-8, Act 3: R9-12)
var _act1_group: Node3D = null
var _act2_group: Node3D = null
var _act3_group: Node3D = null
var _current_act: int = -1

# Dynamic camera state
var _cam_cur_target: Vector3 = Vector3(0.0, 0.0, 1.5)
var _cam_cur_dist: float = 34.0
var _ult_focus_timer: float = 0.0
var _ult_focus_cooldown: float = 0.0
var _ult_focus_pos: Vector3 = Vector3.ZERO

# Prep-phase visuals
var _player_visuals: Dictionary = {} # uid -> UnitVisual
var _enemy_preview_visuals: Array[UnitVisual] = []

# Combat-phase visuals
var _combat_visuals: Dictionary = {} # entity.uid -> UnitVisual

# Selection & Drag-and-Drop state
var _selected_uid: int = -1
var _selected_inst: Dictionary = {}
var _pointer_down: bool = false
var _pointer_start: Vector2 = Vector2.ZERO
var _dragging_uid: int = -1
var _dragging_inst: Dictionary = {}
var _is_dragging: bool = false
var _hovered_board_tile: Vector2i = Vector2i(-1, -1)
var _hovered_bench_slot: int = -1
var _over_sell_zone: bool = false
var _ground_plane := Plane(Vector3.UP, 0.0)
var _bench_ledge: MeshInstance3D = null


func _ready() -> void:
	if camera:
		camera.keep_aspect = Camera3D.KEEP_HEIGHT
		camera.fov = CAM_VFOV_DEG
	_setup_materials()
	_build_environment_deck()
	_build_board_and_bench()
	_apply_arena_theme()
	_apply_act_biome(GameManager.round_num if GameManager else 1)
	_connect_signals()
	var init_cam := _compute_desired_camera(false)
	_cam_cur_target = init_cam["target"]
	_cam_cur_dist = init_cam["dist"]
	_apply_camera_transform(_cam_cur_target, _cam_cur_dist)

	if hud and hud.has_method("bind_arena"):
		hud.bind_arena(self)

	# If entered directly or from Main Menu, ensure a run is started
	if GameManager:
		if GameManager.phase == GameManager.Phase.MENU:
			GameManager.start_new_game()
		else:
			_refresh_all_prep_visuals()


func _exit_tree() -> void:
	var dm := get_node_or_null("/root/DeckManager")
	if dm and dm.has_signal("customization_changed"):
		if dm.customization_changed.is_connected(_on_customization_changed):
			dm.customization_changed.disconnect(_on_customization_changed)


func _compute_desired_camera(in_combat: bool) -> Dictionary:
	var vp_size := Vector2(720.0, 1280.0)
	if get_viewport() != null:
		vp_size = get_viewport().get_visible_rect().size
	var vp_w := maxf(vp_size.x, 320.0)
	var vp_h := maxf(vp_size.y, 320.0)
	var aspect := vp_w / vp_h
	var tan_v := tan(deg_to_rad(CAM_VFOV_DEG * 0.5))
	var tan_h := tan_v * aspect
	var sin_p := sin(CAM_PITCH_RAD)

	# Exact UI safe fractions (top bar + synergy strip = ~106px; bottom dock = ~242px in PREP, ~78px in COMBAT)
	var top_frac := clampf(106.0 / vp_h, 0.06, 0.22)
	var bot_frac := clampf((78.0 if in_combat else 242.0) / vp_h, 0.07, 0.36)
	var playable_frac := maxf(0.42, 1.0 - top_frac - bot_frac)

	# Baseline full-board framing
	var full_z_min := -6.4 if in_combat else -6.6
	var full_z_max := 6.4 if in_combat else 8.4
	var full_half_w := 6.8 if in_combat else 7.35
	var full_half_z := (full_z_max - full_z_min) * 0.5
	var full_dist_w := full_half_w / maxf(tan_h, 0.1)
	var full_dist_h := ((full_half_z * sin_p) / playable_frac) / tan_v
	var full_dist := maxf(full_dist_w, full_dist_h) * 1.04

	var z_min := full_z_min
	var z_max := full_z_max
	var req_half_w := full_half_w
	var target_x := 0.0
	var dist := full_dist

	if in_combat and combat_engine:
		var min_x := 999.0
		var max_x := -999.0
		var min_z := 999.0
		var max_z := -999.0
		var alive_count := 0
		for ent in combat_engine.get_entities():
			if ent.is_alive:
				var p := grid_f_to_world(ent.world_pos)
				var vis: UnitVisual = _combat_visuals.get(ent.uid, null)
				if vis and is_instance_valid(vis):
					p = vis.position
				min_x = minf(min_x, p.x)
				max_x = maxf(max_x, p.x)
				min_z = minf(min_z, p.z)
				max_z = maxf(max_z, p.z)
				alive_count += 1
		if alive_count > 0:
			# Fit smallest box around all living fighters with >= 2.4 side padding & >= 3.0 behind back row
			target_x = (min_x + max_x) * 0.5
			req_half_w = (max_x - min_x) * 0.5 + 2.4
			z_min = min_z - 3.0
			z_max = max_z + 2.4
			var half_z_live := (z_max - z_min) * 0.5
			var fit_w := req_half_w / maxf(tan_h, 0.1)
			var fit_h := ((half_z_live * sin_p) / playable_frac) / tan_v
			var fit_dist := maxf(fit_w, fit_h) * 1.02
			dist = clampf(fit_dist, full_dist * 0.60, full_dist)

	var z_mid := (z_min + z_max) * 0.5

	# Shift look target so z_mid sits centered in the OPEN gap between Top Bar and Bottom Dock
	var open_center_frac := top_frac + playable_frac * 0.5
	var vertical_offset_frac := 0.5 - open_center_frac
	var total_ground_z := (2.0 * dist * tan_v) / sin_p
	var target_z := z_mid + vertical_offset_frac * total_ground_z
	var goal_target := Vector3(target_x, 0.0, target_z)
	var goal_dist := dist

	# Step 4.5: Smooth slow close-up on special power cast
	if in_combat and _ult_focus_timer > 0.0:
		var is_wide := aspect > 1.2
		var zoom_mult := 0.88 if is_wide else 0.78
		var min_mult := 0.78 if is_wide else 0.58
		var blend_w := 0.35 if is_wide else 0.55
		goal_dist = clampf(goal_dist * zoom_mult, full_dist * min_mult, full_dist)
		var ult_ground_z := (2.0 * goal_dist * tan_v) / sin_p
		var caster_framed := Vector3(
			_ult_focus_pos.x,
			0.0,
			_ult_focus_pos.z + vertical_offset_frac * ult_ground_z
		)
		goal_target = goal_target.lerp(caster_framed, blend_w)

	return {"target": goal_target, "dist": goal_dist}


func _process(delta: float) -> void:
	if camera == null:
		return
	if _ult_focus_timer > 0.0:
		_ult_focus_timer = maxf(0.0, _ult_focus_timer - delta)
	if _ult_focus_cooldown > 0.0:
		_ult_focus_cooldown = maxf(0.0, _ult_focus_cooldown - delta)
	var in_combat := GameManager != null and GameManager.phase == GameManager.Phase.COMBAT
	var desired := _compute_desired_camera(in_combat)
	_shake = move_toward(_shake, 0.0, delta * 2.4)
	var lerp_rate := 2.4 if (in_combat and _ult_focus_timer > 0.0) else (3.6 if in_combat else 5.0)
	var t := clampf(delta * lerp_rate, 0.0, 1.0)
	_cam_cur_target = _cam_cur_target.lerp(desired["target"], t)
	_cam_cur_dist = lerpf(_cam_cur_dist, desired["dist"], t)
	_apply_camera_transform(_cam_cur_target, _cam_cur_dist)


func _apply_camera_transform(target: Vector3, dist: float) -> void:
	if camera == null:
		return
	var cam_pos := Vector3(
		target.x,
		dist * sin(CAM_PITCH_RAD),
		target.z + dist * cos(CAM_PITCH_RAD)
	)
	if _shake > 0.001:
		cam_pos += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0) * 0.6, randf_range(-1.0, 1.0) * 0.4) * (_shake * 0.14)
	camera.position = cam_pos
	camera.look_at(target, Vector3.UP)


func get_combat_counts() -> Vector2i:
	var heroes := 0
	var enemies := 0
	if combat_engine:
		for ent in combat_engine.get_entities():
			if ent.is_alive:
				if ent.team == 0:
					heroes += 1
				else:
					enemies += 1
	return Vector2i(heroes, enemies)


func _setup_materials() -> void:
	# Rich, balanced Chessboard alternating squares (zero overexposure):
	_tile_mats_player = StandardMaterial3D.new()
	_tile_mats_player.albedo_color = Color(0.76, 0.60, 0.42)
	_tile_mats_player.metallic = 0.06
	_tile_mats_player.roughness = 0.72

	_tile_mats_player_alt = StandardMaterial3D.new()
	_tile_mats_player_alt.albedo_color = Color(0.50, 0.34, 0.21)
	_tile_mats_player_alt.metallic = 0.08
	_tile_mats_player_alt.roughness = 0.76

	_tile_mats_enemy = StandardMaterial3D.new()
	_tile_mats_enemy.albedo_color = Color(0.42, 0.46, 0.58)
	_tile_mats_enemy.metallic = 0.12
	_tile_mats_enemy.roughness = 0.70

	_tile_mats_enemy_alt = StandardMaterial3D.new()
	_tile_mats_enemy_alt.albedo_color = Color(0.22, 0.25, 0.35)
	_tile_mats_enemy_alt.metallic = 0.14
	_tile_mats_enemy_alt.roughness = 0.74

	_tile_mat_hover = StandardMaterial3D.new()
	_tile_mat_hover.albedo_color = Color(0.24, 0.74, 0.96)
	_tile_mat_hover.metallic = 0.15
	_tile_mat_hover.roughness = 0.35
	_tile_mat_hover.emission_enabled = true
	_tile_mat_hover.emission = Color(0.22, 0.80, 1.0)
	_tile_mat_hover.emission_energy_multiplier = 0.65

	_tile_mat_valid = StandardMaterial3D.new()
	_tile_mat_valid.albedo_color = Color(0.86, 0.70, 0.38)
	_tile_mat_valid.metallic = 0.12
	_tile_mat_valid.roughness = 0.55
	_tile_mat_valid.emission_enabled = true
	_tile_mat_valid.emission = Color(0.90, 0.72, 0.28)
	_tile_mat_valid.emission_energy_multiplier = 0.24

	_bench_mat_idle = StandardMaterial3D.new()
	_bench_mat_idle.albedo_color = Color(0.58, 0.43, 0.29)
	_bench_mat_idle.metallic = 0.12
	_bench_mat_idle.roughness = 0.68

	_bench_mat_hover = StandardMaterial3D.new()
	_bench_mat_hover.albedo_color = Color(0.92, 0.76, 0.30)
	_bench_mat_hover.metallic = 0.2
	_bench_mat_hover.roughness = 0.35
	_bench_mat_hover.emission_enabled = true
	_bench_mat_hover.emission = Color(0.95, 0.80, 0.25)
	_bench_mat_hover.emission_energy_multiplier = 0.65

	# Shared theme-controlled environment materials
	_abyss_mat = StandardMaterial3D.new()
	_abyss_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_abyss_mat.albedo_color = Color(0.55, 0.58, 0.72)

	_hull_mat = StandardMaterial3D.new()
	_hull_mat.albedo_color = Color(0.09, 0.12, 0.19)
	_hull_mat.metallic = 0.65
	_hull_mat.roughness = 0.42

	_hull_trim_mat = StandardMaterial3D.new()
	_hull_trim_mat.albedo_color = Color(0.15, 0.19, 0.28)
	_hull_trim_mat.metallic = 0.55
	_hull_trim_mat.roughness = 0.48

	_deck_mat = StandardMaterial3D.new()
	_deck_mat.albedo_color = Color(0.14, 0.12, 0.16)
	_deck_mat.metallic = 0.35
	_deck_mat.roughness = 0.55

	_frame_mat = StandardMaterial3D.new()
	_frame_mat.albedo_color = Color(0.56, 0.38, 0.22)
	_frame_mat.metallic = 0.28
	_frame_mat.roughness = 0.52

	_groove_mat = StandardMaterial3D.new()
	_groove_mat.albedo_color = Color(0.28, 0.19, 0.15)
	_groove_mat.roughness = 0.8

	_accent_glow_mat = StandardMaterial3D.new()
	_accent_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_accent_glow_mat.albedo_color = Color(0.45, 0.88, 1.0)
	_accent_glow_mat.emission_enabled = true
	_accent_glow_mat.emission = Color(0.45, 0.88, 1.0)
	_accent_glow_mat.emission_energy_multiplier = 2.6

	_accent_core_mat = StandardMaterial3D.new()
	_accent_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_accent_core_mat.albedo_color = Color(1.0, 0.82, 0.32)
	_accent_core_mat.emission_enabled = true
	_accent_core_mat.emission = Color(1.0, 0.82, 0.32)
	_accent_core_mat.emission_energy_multiplier = 2.4

	_accent_secondary_mat = StandardMaterial3D.new()
	_accent_secondary_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_accent_secondary_mat.albedo_color = Color(0.76, 0.36, 1.0)
	_accent_secondary_mat.emission_enabled = true
	_accent_secondary_mat.emission = Color(0.76, 0.36, 1.0)
	_accent_secondary_mat.emission_energy_multiplier = 2.4

	_apply_arena_theme()


func _get_active_arena_theme() -> Dictionary:
	var dm := get_node_or_null("/root/DeckManager")
	if dm and dm.has_method("get_arena_theme"):
		var theme: Variant = dm.get_arena_theme()
		if theme is Dictionary and not theme.is_empty():
			return theme
	return {
		"player_tile": Color(0.76, 0.60, 0.42),
		"player_tile_alt": Color(0.50, 0.34, 0.21),
		"enemy_tile": Color(0.42, 0.46, 0.58),
		"enemy_tile_alt": Color(0.22, 0.25, 0.35),
		"bench_tile": Color(0.58, 0.43, 0.29),
		"hull_color": Color(0.09, 0.12, 0.19),
		"hull_trim": Color(0.15, 0.19, 0.28),
		"accent_glow": Color(0.45, 0.88, 1.0),
		"sky_tint": Color(0.55, 0.58, 0.72),
		"ambient_color": Color(0.46, 0.52, 0.68),
	}


func _apply_arena_theme() -> void:
	var theme := _get_active_arena_theme()
	var p_tile := _safe_color(theme.get("player_tile", Color(0.76, 0.60, 0.42)))
	var p_alt := _safe_color(theme.get("player_tile_alt", Color(0.50, 0.34, 0.21)))
	var e_tile := _safe_color(theme.get("enemy_tile", Color(0.42, 0.46, 0.58)))
	var e_alt := _safe_color(theme.get("enemy_tile_alt", Color(0.22, 0.25, 0.35)))
	var b_tile := _safe_color(theme.get("bench_tile", Color(0.58, 0.43, 0.29)))
	var hull_col := _safe_color(theme.get("hull_color", Color(0.09, 0.12, 0.19)))
	var hull_trim := _safe_color(theme.get("hull_trim", Color(0.15, 0.19, 0.28)))
	var accent := _safe_color(theme.get("accent_glow", Color(0.45, 0.88, 1.0)))
	var sky_tint := _safe_color(theme.get("sky_tint", Color(0.55, 0.58, 0.72)))
	var ambient := _safe_color(theme.get("ambient_color", Color(0.46, 0.52, 0.68)))

	if _tile_mats_player:
		_tile_mats_player.albedo_color = p_tile
	if _tile_mats_player_alt:
		_tile_mats_player_alt.albedo_color = p_alt
	if _tile_mats_enemy:
		_tile_mats_enemy.albedo_color = e_tile
	if _tile_mats_enemy_alt:
		_tile_mats_enemy_alt.albedo_color = e_alt
	if _bench_mat_idle:
		_bench_mat_idle.albedo_color = b_tile
	if _tile_mat_hover:
		_tile_mat_hover.albedo_color = accent.lerp(Color.WHITE, 0.12)
		_tile_mat_hover.emission = accent
	if _hull_mat:
		_hull_mat.albedo_color = hull_col
	if _hull_trim_mat:
		# Keep large wings & rear bridge dark metallic titanium with a subtle trim tint
		_hull_trim_mat.albedo_color = hull_col.lerp(hull_trim, 0.14)
	if _deck_mat:
		_deck_mat.albedo_color = hull_col.lerp(hull_trim, 0.18)
	if _frame_mat:
		# Calm, darker warm-brown board frame so it never competes with heroes
		_frame_mat.albedo_color = b_tile.darkened(0.45)
	if _groove_mat:
		_groove_mat.albedo_color = hull_col.lerp(p_alt, 0.45)
	if _abyss_mat:
		# Lift dark sky_tint values so multiplying arena_sky_bg.png doesn't crush the skyline to black
		_abyss_mat.albedo_color = sky_tint.lerp(Color(0.88, 0.90, 1.0), 0.72)
	if _accent_glow_mat:
		_accent_glow_mat.albedo_color = accent
		_accent_glow_mat.emission = accent
	if _accent_core_mat:
		var core_col := accent.lerp(Color(1.0, 0.88, 0.42), 0.55)
		_accent_core_mat.albedo_color = core_col
		_accent_core_mat.emission = core_col
	if _accent_secondary_mat:
		var sec_col := accent.lerp(Color(0.76, 0.38, 1.0), 0.45)
		_accent_secondary_mat.albedo_color = sec_col
		_accent_secondary_mat.emission = sec_col

	if _world_env and _world_env.environment:
		# Keep neutral near-white ambient so red, green, and gold heroes stay true to colour
		_world_env.environment.ambient_light_color = Color(0.8, 0.84, 0.95)
		if _world_env.environment.sky and _world_env.environment.sky.sky_material is ProceduralSkyMaterial:
			var sky_mat := _world_env.environment.sky.sky_material as ProceduralSkyMaterial
			sky_mat.sky_top_color = sky_tint.lerp(accent, 0.14).darkened(0.18)
			sky_mat.sky_horizon_color = sky_tint.lerp(accent, 0.34)
			sky_mat.ground_bottom_color = sky_tint.darkened(0.28)
			sky_mat.ground_horizon_color = sky_tint.lerp(accent, 0.22)
	if _rim_light:
		_rim_light.light_color = Color(0.78, 0.85, 0.96)
	if _accent_light_player:
		_accent_light_player.light_energy = 0.0
	if _accent_light_enemy:
		_accent_light_enemy.light_energy = 0.0


func _on_customization_changed() -> void:
	_apply_arena_theme()
	_apply_act_biome(GameManager.round_num if GameManager else 1)
	_update_tile_highlights()


func _make_biome_mat(albedo: Color, metallic: float = 0.25, roughness: float = 0.62, emission: Color = Color.BLACK, emission_energy: float = 0.0, unshaded: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	if unshaded:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		mat.metallic = metallic
		mat.roughness = roughness
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	return mat


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = sz
	mi.mesh = box
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material, segs: int = 12, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = top_r
	cyl.bottom_radius = bot_r
	cyl.height = h
	cyl.radial_segments = segs
	mi.mesh = cyl
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _build_environment_deck() -> void:
	# Deep cosmic nebula & skyline backdrop far below/behind the floating Skyforge deck
	var abyss := MeshInstance3D.new()
	var abyss_quad := PlaneMesh.new()
	abyss_quad.size = Vector2(96.0, 68.0)
	abyss.mesh = abyss_quad
	abyss.position = Vector3(0.0, -4.4, -2.0)
	if ResourceLoader.exists("res://assets/ui/arena_sky_bg.png"):
		_abyss_mat.albedo_texture = load("res://assets/ui/arena_sky_bg.png")
	abyss.material_override = _abyss_mat
	decor_root.add_child(abyss)

	# Glowing cosmic nebula starfield dots floating around the Skyforge deck
	var star_mats := [_accent_glow_mat, _accent_core_mat, _accent_secondary_mat]
	var rng := RandomNumberGenerator.new()
	rng.seed = 202604
	for i in range(65):
		var sx := rng.randf_range(-24.0, 24.0)
		var sz := rng.randf_range(-22.0, 18.0)
		if absf(sx) < 8.5 and sz > -8.5 and sz < 9.5:
			continue
		var st := MeshInstance3D.new()
		var sph := SphereMesh.new()
		var r := rng.randf_range(0.08, 0.20)
		sph.radius = r
		sph.height = r * 2.0
		st.mesh = sph
		st.position = Vector3(sx, rng.randf_range(-3.6, -1.2), sz)
		st.material_override = star_mats[i % 3]
		decor_root.add_child(st)

	# Stepped Dark Titanium Skyforge Flight Deck surrounding the chessboard
	_add_box(decor_root, Vector3(20.4, 0.72, 22.0), Vector3(0.0, -0.78, 0.8), _hull_mat)

	# Flanking Skyforge Wing Decks (left & right base structural decks)
	for side in [-1.0, 1.0]:
		_add_box(decor_root, Vector3(7.6, 0.45, 18.0), Vector3(side * 12.6, -0.95, 0.4), _hull_trim_mat)
		# Glowing energy conduit edge strips along hull sides
		_add_box(decor_root, Vector3(0.18, 0.08, 20.6), Vector3(side * 9.5, -0.40, 0.8), _accent_glow_mat)

	# Stepped Grand Rear Command Deck behind the enemy half (replaces flat road)
	_add_box(decor_root, Vector3(13.2, 0.46, 9.6), Vector3(0.0, -0.84, -13.6), _hull_mat)
	_add_box(decor_root, Vector3(9.8, 0.34, 8.8), Vector3(0.0, -0.56, -13.4), _hull_trim_mat)
	for bx in [-3.9, 0.0, 3.9]:
		_add_box(decor_root, Vector3(0.16, 0.08, 8.2), Vector3(bx, -0.36, -13.4), _accent_core_mat if bx == 0.0 else _accent_secondary_mat)
	for rz in [-10.4, -12.6, -14.8, -17.0]:
		_add_box(decor_root, Vector3(11.4, 0.14, 0.36), Vector3(0.0, -0.40, rz), _hull_mat)
	for side in [-1.0, 1.0]:
		_add_box(decor_root, Vector3(1.1, 0.95, 9.2), Vector3(side * 5.8, -0.38, -13.4), _hull_mat)
		_add_box(decor_root, Vector3(0.18, 0.12, 8.8), Vector3(side * 5.8, 0.14, -13.4), _accent_glow_mat)

	# Raised tactile tabletop chessboard base
	var board_w := BOARD_COLS * TILE_SIZE
	var board_h := BOARD_ROWS * TILE_SIZE
	_add_box(decor_root, Vector3(board_w + 1.1, 0.44, board_h + 1.1), Vector3(0.0, -0.26, 0.0), _deck_mat)

	# Sculpted square chessboard frame (4 raised border beams)
	var half_w := board_w * 0.5 + 0.34
	var half_h := board_h * 0.5 + 0.34
	for side in [-1.0, 1.0]:
		_add_box(decor_root, Vector3(0.56, 0.22, board_h + 1.24), Vector3(side * half_w, 0.04, 0.0), _frame_mat)
		_add_box(decor_root, Vector3(board_w + 1.24, 0.22, 0.56), Vector3(0.0, 0.04, side * half_h), _frame_mat)

	# Center glowing tactical divider line between player rows (0..2) and enemy rows (3..5)
	_add_box(decor_root, Vector3(board_w + 0.1, 0.05, 0.09), Vector3(0.0, 0.025, 0.0), _accent_core_mat)

	# Ornate Front Bench Ledge Rail right below the chessboard
	var bench_ledge := _add_box(decor_root, Vector3(BENCH_SLOTS * BENCH_SPACING + 0.8, 0.36, 1.72), Vector3(0.0, -0.18, BENCH_Z), _frame_mat)
	_bench_ledge = bench_ledge

	# 4 Corner Skyforge Pylons (using arena_pedestal.glb) + glowing theme crystals
	var pedestal_scene: PackedScene = null
	if ResourceLoader.exists("res://assets/models/arena_pedestal.glb"):
		var res := load("res://assets/models/arena_pedestal.glb")
		if res is PackedScene:
			pedestal_scene = res

	var corners := [
		Vector3(-7.65, -0.42, -7.15),
		Vector3(7.65, -0.42, -7.15),
		Vector3(-7.65, -0.42, 7.65),
		Vector3(7.65, -0.42, 7.65),
	]
	for pos in corners:
		if pedestal_scene:
			var p := pedestal_scene.instantiate()
			if p is Node3D:
				p.position = pos
				p.scale = Vector3.ONE * 1.0
				_apply_pedestal_theme_mats(p)
				decor_root.add_child(p)
		var crystal := MeshInstance3D.new()
		var cmesh := SphereMesh.new()
		cmesh.radius = 0.28
		cmesh.height = 0.72
		cmesh.radial_segments = 4
		cmesh.rings = 2
		crystal.mesh = cmesh
		crystal.position = pos + Vector3(0.0, 2.95, 0.0)
		crystal.material_override = _accent_glow_mat
		decor_root.add_child(crystal)

	# Step 4.1: Grounded foreground apron/catwalk beneath the bench & perimeter framing
	_build_foreground_apron()
	_build_perimeter_props()

	# Step 4.2: Three distinct round-group biome prop groups
	_build_act_biome_groups()


func _build_foreground_apron() -> void:
	# Lower armored flight-deck apron & recessed catwalk extending forward beneath the bench
	# Kept strictly below y = -0.10 so it NEVER blocks the bench pads or heroes!
	var apron := Node3D.new()
	apron.name = "ForegroundApron"
	decor_root.add_child(apron)

	# Primary stepped lower apron slab (eliminates empty blue void under bench)
	_add_box(apron, Vector3(24.0, 0.56, 8.8), Vector3(0.0, -0.96, 12.6), _hull_mat)
	_add_box(apron, Vector3(17.6, 0.24, 6.8), Vector3(0.0, -0.62, 11.8), _hull_trim_mat)
	# Recessed center runway plates
	_add_box(apron, Vector3(12.2, 0.12, 6.4), Vector3(0.0, -0.50, 11.6), _deck_mat)

	# Structural cross-ribs across the foreground catwalk
	for cz in [8.75, 10.35, 12.05, 13.75, 15.45]:
		_add_box(apron, Vector3(18.4, 0.14, 0.30), Vector3(0.0, -0.54, cz), _hull_mat)

	# Glowing deck chevrons pointing toward the tactical board
	for idx in range(3):
		var cz := 9.55 + float(idx) * 1.75
		var mat: Material = _accent_core_mat if idx == 0 else _accent_glow_mat
		for side in [-1.0, 1.0]:
			_add_box(apron, Vector3(2.4, 0.05, 0.18), Vector3(side * 1.05, -0.43, cz), mat, Vector3(0.0, side * 26.0, 0.0))

	# Outer foreground wing aprons & low mooring bollards (never obstructing board)
	for side in [-1.0, 1.0]:
		_add_box(apron, Vector3(5.4, 0.38, 7.6), Vector3(side * 13.2, -1.04, 12.0), _hull_trim_mat)
		_add_box(apron, Vector3(0.18, 0.08, 7.2), Vector3(side * 9.8, -0.54, 12.0), _accent_glow_mat)
		# Armored deck consoles / low tie-down bollards on foreground flanks
		for bz in [9.6, 12.4]:
			_add_box(apron, Vector3(1.15, 0.58, 1.15), Vector3(side * 10.5, -0.46, bz), _hull_mat)
			_add_box(apron, Vector3(0.75, 0.12, 0.75), Vector3(side * 10.5, -0.14, bz), _frame_mat)
			_add_box(apron, Vector3(0.42, 0.06, 0.16), Vector3(side * 10.5, -0.06, bz), _accent_core_mat)

	# Low armored safety railing posts & horizontal rail along the front catwalk edge
	var rail_z := 14.9
	_add_box(apron, Vector3(18.2, 0.10, 0.14), Vector3(0.0, -0.26, rail_z), _hull_trim_mat)
	_add_box(apron, Vector3(18.0, 0.05, 0.06), Vector3(0.0, -0.18, rail_z), _accent_glow_mat)
	for px in [-8.8, -6.6, -4.4, -2.2, 0.0, 2.2, 4.4, 6.6, 8.8]:
		_add_box(apron, Vector3(0.24, 0.62, 0.24), Vector3(px, -0.46, rail_z), _hull_mat)
		_add_box(apron, Vector3(0.30, 0.10, 0.30), Vector3(px, -0.14, rail_z), _frame_mat)

	# Secondary low parapet posts right beneath the bench outer ends
	for px in [-8.4, -7.2, 7.2, 8.4]:
		_add_box(apron, Vector3(0.26, 0.44, 0.26), Vector3(px, -0.44, 8.75), _hull_mat)
		_add_box(apron, Vector3(0.16, 0.06, 0.16), Vector3(px, -0.20, 8.75), _accent_glow_mat)


func _build_perimeter_props() -> void:
	# Grounded flanking armored energy barricades & brazier-beacons outside the 6x6 board
	var perim := Node3D.new()
	perim.name = "PerimeterProps"
	decor_root.add_child(perim)

	# Left & Right armored energy barricades (cleanly outside +-6.77 board frame)
	for side in [-1.0, 1.0]:
		for bz in [-3.8, 0.0, 3.8]:
			_add_box(perim, Vector3(0.72, 0.88, 2.35), Vector3(side * 8.65, -0.04, bz), _hull_mat)
			_add_box(perim, Vector3(0.82, 0.18, 2.50), Vector3(side * 8.65, -0.40, bz), _hull_trim_mat)
			_add_box(perim, Vector3(0.14, 0.12, 2.10), Vector3(side * 8.28, 0.26, bz), _accent_glow_mat)
			_add_box(perim, Vector3(0.24, 0.10, 0.24), Vector3(side * 8.65, 0.45, bz - 0.95), _frame_mat)
			_add_box(perim, Vector3(0.24, 0.10, 0.24), Vector3(side * 8.65, 0.45, bz + 0.95), _frame_mat)

	# Rear tactical parapet walls flanking the command approach
	for side in [-1.0, 1.0]:
		_add_box(perim, Vector3(4.2, 0.78, 0.68), Vector3(side * 5.1, -0.08, -8.35), _hull_mat)
		_add_box(perim, Vector3(3.9, 0.10, 0.16), Vector3(side * 5.1, 0.34, -8.35), _accent_core_mat)

	# Perimeter glowing brazier-beacons (left, right, rear)
	var beacon_positions := [
		Vector3(-9.2, -0.42, -5.6),
		Vector3(9.2, -0.42, -5.6),
		Vector3(-9.2, -0.42, 5.6),
		Vector3(9.2, -0.42, 5.6),
		Vector3(-3.0, -0.42, -8.85),
		Vector3(3.0, -0.42, -8.85),
	]
	for bpos in beacon_positions:
		_add_cyl(perim, 0.42, 0.58, 0.95, bpos + Vector3(0.0, 0.48, 0.0), _hull_mat, 8)
		_add_cyl(perim, 0.54, 0.44, 0.22, bpos + Vector3(0.0, 1.02, 0.0), _frame_mat, 8)
		_add_cyl(perim, 0.10, 0.34, 0.62, bpos + Vector3(0.0, 1.42, 0.0), _accent_core_mat, 6)


func _build_act_biome_groups() -> void:
	# ------------------------------------------------------------------
	# ACT 1 (Rounds 1-4): Helicarrier Outpost
	# Carrier radar towers, dual jet-turbine pods, signal gantry
	# ------------------------------------------------------------------
	_act1_group = Node3D.new()
	_act1_group.name = "Act1_HelicarrierOutpost"
	decor_root.add_child(_act1_group)

	var carrier_steel := _make_biome_mat(Color(0.18, 0.23, 0.32), 0.68, 0.38)
	var carrier_trim := _make_biome_mat(Color(0.32, 0.38, 0.48), 0.60, 0.42)
	var turbine_glow := _make_biome_mat(Color(0.35, 0.88, 1.0), 0.0, 0.2, Color(0.35, 0.88, 1.0), 2.8, true)
	var beacon_red := _make_biome_mat(Color(1.0, 0.32, 0.24), 0.0, 0.2, Color(1.0, 0.32, 0.24), 2.6, true)

	for side in [-1.0, 1.0]:
		# Dual Jet-Turbine Pods per wing (raised nacelles + glowing intake rings)
		for tz in [-4.2, 4.6]:
			var turb_ring := MeshInstance3D.new()
			var tor := TorusMesh.new()
			tor.inner_radius = 1.65
			tor.outer_radius = 2.18
			tor.rings = 24
			tor.ring_segments = 10
			turb_ring.mesh = tor
			turb_ring.position = Vector3(side * 12.5, -0.66, tz)
			turb_ring.material_override = carrier_steel
			_act1_group.add_child(turb_ring)

			var glow_ring := MeshInstance3D.new()
			var gtor := TorusMesh.new()
			gtor.inner_radius = 1.24
			gtor.outer_radius = 1.54
			gtor.rings = 24
			gtor.ring_segments = 8
			glow_ring.mesh = gtor
			glow_ring.position = Vector3(side * 12.5, -0.60, tz)
			glow_ring.material_override = turbine_glow
			_act1_group.add_child(glow_ring)

			_add_cyl(_act1_group, 0.56, 0.56, 0.22, Vector3(side * 12.5, -0.62, tz), _accent_core_mat, 12)
			# Twin turbine intake vanes
			_add_box(_act1_group, Vector3(3.2, 0.14, 0.22), Vector3(side * 12.5, -0.54, tz), carrier_trim)
			_add_box(_act1_group, Vector3(0.22, 0.14, 3.2), Vector3(side * 12.5, -0.54, tz), carrier_trim)

		# Flanking Carrier Radar Watchtowers
		var tw_pos := Vector3(side * 11.4, -0.45, -8.6)
		_add_box(_act1_group, Vector3(2.2, 1.4, 2.2), tw_pos + Vector3(0.0, 0.7, 0.0), carrier_steel)
		_add_box(_act1_group, Vector3(1.4, 3.6, 1.4), tw_pos + Vector3(0.0, 3.1, 0.0), carrier_trim)
		_add_box(_act1_group, Vector3(2.4, 0.85, 1.9), tw_pos + Vector3(0.0, 5.2, 0.0), carrier_steel)
		_add_box(_act1_group, Vector3(2.2, 0.24, 0.16), tw_pos + Vector3(0.0, 5.25, 0.96), turbine_glow)
		# Radar mast & angled dish
		_add_cyl(_act1_group, 0.12, 0.18, 2.2, tw_pos + Vector3(0.0, 6.7, 0.0), carrier_trim, 8)
		_add_box(_act1_group, Vector3(2.1, 0.62, 0.18), tw_pos + Vector3(0.0, 7.2, 0.0), carrier_trim, Vector3(18.0, side * -28.0, 0.0))
		_add_cyl(_act1_group, 0.16, 0.16, 0.24, tw_pos + Vector3(0.0, 7.9, 0.0), beacon_red, 8)

		# Mid-wing radar-conduit pylon
		var py_pos := Vector3(side * 13.8, -0.72, 0.2)
		_add_box(_act1_group, Vector3(1.5, 2.8, 1.5), py_pos + Vector3(0.0, 1.4, 0.0), carrier_steel)
		_add_box(_act1_group, Vector3(0.22, 2.4, 0.22), py_pos + Vector3(-side * 0.72, 1.5, 0.0), turbine_glow)
		_add_cyl(_act1_group, 0.10, 0.14, 1.8, py_pos + Vector3(0.0, 3.6, 0.0), carrier_trim, 8)

	# Rear flight-deck blast deflector & carrier signal gantry
	_add_box(_act1_group, Vector3(8.6, 1.4, 0.45), Vector3(0.0, 0.25, -14.8), carrier_steel, Vector3(-24.0, 0.0, 0.0))
	_add_box(_act1_group, Vector3(8.2, 0.14, 0.14), Vector3(0.0, 0.85, -14.5), turbine_glow)

	# ------------------------------------------------------------------
	# ACT 2 (Rounds 5-8): Sanctum Citadel
	# Tall carved stone obelisks, floating golden rune arches & flame braziers
	# ------------------------------------------------------------------
	_act2_group = Node3D.new()
	_act2_group.name = "Act2_SanctumCitadel"
	decor_root.add_child(_act2_group)

	var sanctum_stone := _make_biome_mat(Color(0.26, 0.22, 0.28), 0.14, 0.82)
	var sanctum_gold := _make_biome_mat(Color(0.76, 0.56, 0.22), 0.68, 0.36)
	var rune_glow := _make_biome_mat(Color(1.0, 0.74, 0.24), 0.0, 0.2, Color(1.0, 0.68, 0.18), 3.0, true)
	var flame_glow := _make_biome_mat(Color(1.0, 0.46, 0.12), 0.0, 0.2, Color(1.0, 0.42, 0.08), 3.2, true)

	# Tall carved stone obelisks on flanks
	var obelisk_coords := [
		Vector3(-10.8, -0.45, -8.2),
		Vector3(10.8, -0.45, -8.2),
		Vector3(-12.2, -0.72, -1.2),
		Vector3(12.2, -0.72, -1.2),
		Vector3(-11.8, -0.72, 5.2),
		Vector3(11.8, -0.72, 5.2),
	]
	for opos in obelisk_coords:
		_add_box(_act2_group, Vector3(2.2, 0.9, 2.2), opos + Vector3(0.0, 0.45, 0.0), sanctum_stone)
		_add_box(_act2_group, Vector3(1.65, 0.32, 1.65), opos + Vector3(0.0, 1.05, 0.0), sanctum_gold)
		_add_cyl(_act2_group, 0.52, 0.82, 5.2, opos + Vector3(0.0, 3.8, 0.0), sanctum_stone, 4, Vector3(0.0, 45.0, 0.0))
		_add_cyl(_act2_group, 0.04, 0.52, 1.1, opos + Vector3(0.0, 6.95, 0.0), sanctum_gold, 4, Vector3(0.0, 45.0, 0.0))
		# Vertical golden rune strip facing the board
		var face_dir := -1.0 if opos.x > 0.0 else 1.0
		_add_box(_act2_group, Vector3(0.12, 3.8, 0.22), opos + Vector3(face_dir * 0.54, 3.7, 0.0), rune_glow)

	# Grand floating golden rune arch behind the enemy side
	var main_arch := MeshInstance3D.new()
	var arch_tor := TorusMesh.new()
	arch_tor.inner_radius = 4.6
	arch_tor.outer_radius = 5.15
	arch_tor.rings = 32
	arch_tor.ring_segments = 10
	main_arch.mesh = arch_tor
	main_arch.position = Vector3(0.0, 2.2, -12.6)
	main_arch.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	main_arch.material_override = sanctum_gold
	_act2_group.add_child(main_arch)

	var inner_rune := MeshInstance3D.new()
	var ir_tor := TorusMesh.new()
	ir_tor.inner_radius = 3.85
	ir_tor.outer_radius = 4.05
	ir_tor.rings = 28
	ir_tor.ring_segments = 8
	inner_rune.mesh = ir_tor
	inner_rune.position = Vector3(0.0, 2.2, -12.4)
	inner_rune.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	inner_rune.material_override = rune_glow
	_act2_group.add_child(inner_rune)

	# Twin flanking floating sanctum rune rings
	for side in [-1.0, 1.0]:
		var sub_arch := MeshInstance3D.new()
		var sa_tor := TorusMesh.new()
		sa_tor.inner_radius = 1.9
		sa_tor.outer_radius = 2.12
		sa_tor.rings = 22
		sa_tor.ring_segments = 8
		sub_arch.mesh = sa_tor
		sub_arch.position = Vector3(side * 7.8, 2.6, -11.4)
		sub_arch.rotation_degrees = Vector3(90.0, side * -20.0, 0.0)
		sub_arch.material_override = rune_glow
		_act2_group.add_child(sub_arch)

	# Glowing stone flame braziers around the perimeter
	var brazier_coords := [
		Vector3(-9.6, -0.45, -4.4),
		Vector3(9.6, -0.45, -4.4),
		Vector3(-9.6, -0.45, 3.6),
		Vector3(9.6, -0.45, 3.6),
		Vector3(-4.6, -0.45, -9.8),
		Vector3(4.6, -0.45, -9.8),
	]
	for fpos in brazier_coords:
		_add_cyl(_act2_group, 0.52, 0.72, 1.35, fpos + Vector3(0.0, 0.68, 0.0), sanctum_stone, 8)
		_add_cyl(_act2_group, 0.84, 0.56, 0.42, fpos + Vector3(0.0, 1.52, 0.0), sanctum_gold, 8)
		_add_cyl(_act2_group, 0.08, 0.52, 1.05, fpos + Vector3(0.0, 2.15, 0.0), flame_glow, 7)
		_add_cyl(_act2_group, 0.04, 0.28, 1.35, fpos + Vector3(0.0, 2.35, 0.0), rune_glow, 6)

	# ------------------------------------------------------------------
	# ACT 3 (Rounds 9-12): Infinity Throne
	# Towering obsidian-and-gold monoliths, cosmic energy spires & asteroid shards
	# ------------------------------------------------------------------
	_act3_group = Node3D.new()
	_act3_group.name = "Act3_InfinityThrone"
	decor_root.add_child(_act3_group)

	var obsidian_mat := _make_biome_mat(Color(0.09, 0.07, 0.13), 0.42, 0.34)
	var throne_gold := _make_biome_mat(Color(0.92, 0.72, 0.22), 0.78, 0.28)
	var cosmic_violet := _make_biome_mat(Color(0.76, 0.32, 1.0), 0.0, 0.2, Color(0.76, 0.32, 1.0), 3.0, true)
	var cosmic_gold := _make_biome_mat(Color(1.0, 0.82, 0.26), 0.0, 0.2, Color(1.0, 0.80, 0.22), 3.2, true)
	var asteroid_mat := _make_biome_mat(Color(0.18, 0.14, 0.20), 0.22, 0.78)

	# Towering obsidian-and-gold monoliths
	var mono_coords := [
		Vector3(-11.0, -0.45, -8.6),
		Vector3(11.0, -0.45, -8.6),
		Vector3(-12.6, -0.72, -1.8),
		Vector3(12.6, -0.72, -1.8),
		Vector3(-12.0, -0.72, 4.8),
		Vector3(12.0, -0.72, 4.8),
		Vector3(-4.6, -0.50, -12.4),
		Vector3(4.6, -0.50, -12.4),
	]
	for mpos in mono_coords:
		_add_box(_act3_group, Vector3(2.3, 1.1, 2.3), mpos + Vector3(0.0, 0.55, 0.0), obsidian_mat)
		_add_box(_act3_group, Vector3(1.55, 6.2, 1.55), mpos + Vector3(0.0, 4.1, 0.0), obsidian_mat)
		# Gold edge veins & floating crown cap
		_add_box(_act3_group, Vector3(1.66, 0.26, 1.66), mpos + Vector3(0.0, 2.6, 0.0), throne_gold)
		_add_box(_act3_group, Vector3(1.66, 0.26, 1.66), mpos + Vector3(0.0, 5.4, 0.0), throne_gold)
		_add_box(_act3_group, Vector3(0.18, 5.4, 1.64), mpos + Vector3(0.0, 4.1, 0.0), cosmic_gold)
		_add_box(_act3_group, Vector3(1.1, 1.1, 1.1), mpos + Vector3(0.0, 8.2, 0.0), throne_gold, Vector3(35.0, 45.0, 35.0))

	# Cosmic energy spires behind the board with orbiting energy halos
	var spire_coords := [
		Vector3(0.0, -0.50, -15.2),
		Vector3(-8.2, -0.50, -11.6),
		Vector3(8.2, -0.50, -11.6),
	]
	for spos in spire_coords:
		_add_cyl(_act3_group, 0.14, 0.95, 7.6, spos + Vector3(0.0, 3.8, 0.0), obsidian_mat, 6)
		_add_cyl(_act3_group, 0.06, 0.36, 2.2, spos + Vector3(0.0, 8.6, 0.0), cosmic_violet, 6)
		for ring_y in [3.2, 5.4]:
			var halo := MeshInstance3D.new()
			var htor := TorusMesh.new()
			htor.inner_radius = 1.35
			htor.outer_radius = 1.52
			htor.rings = 22
			htor.ring_segments = 8
			halo.mesh = htor
			halo.position = spos + Vector3(0.0, ring_y, 0.0)
			halo.rotation_degrees = Vector3(16.0 if ring_y < 4.0 else -16.0, 0.0, 12.0)
			halo.material_override = cosmic_gold if ring_y < 4.0 else cosmic_violet
			_act3_group.add_child(halo)

	# Floating asteroid shards behind the board and outer flanks
	var shard_specs := [
		[Vector3(-15.2, 2.8, -11.8), Vector3(2.2, 1.6, 1.8), Vector3(18.0, 32.0, -14.0)],
		[Vector3(15.2, 3.2, -11.4), Vector3(2.4, 1.5, 2.0), Vector3(-22.0, -28.0, 16.0)],
		[Vector3(-14.8, 1.8, -5.4), Vector3(1.6, 1.3, 1.5), Vector3(28.0, 14.0, 22.0)],
		[Vector3(14.8, 2.1, -5.2), Vector3(1.7, 1.2, 1.6), Vector3(-16.0, 42.0, -18.0)],
		[Vector3(-7.4, 4.8, -15.8), Vector3(2.1, 1.4, 1.7), Vector3(12.0, -35.0, 24.0)],
		[Vector3(7.4, 4.6, -15.6), Vector3(2.0, 1.5, 1.8), Vector3(-14.0, 38.0, -20.0)],
		[Vector3(0.0, 6.2, -17.4), Vector3(2.8, 1.7, 2.0), Vector3(16.0, 22.0, 12.0)],
	]
	for spec in shard_specs:
		var spos: Vector3 = spec[0]
		var ssz: Vector3 = spec[1]
		var srot: Vector3 = spec[2]
		_add_box(_act3_group, ssz, spos, asteroid_mat, srot)
		_add_box(_act3_group, Vector3(ssz.x * 0.25, ssz.y * 0.92, ssz.z * 0.25), spos, cosmic_violet, srot)


func _apply_act_biome(round_num: int) -> void:
	var act := 1
	if round_num >= 9:
		act = 3
	elif round_num >= 5:
		act = 2
	_current_act = act

	if _act1_group:
		_act1_group.visible = (act == 1)
	if _act2_group:
		_act2_group.visible = (act == 2)
	if _act3_group:
		_act3_group.visible = (act == 3)

	# Subtle per-act atmospheric fog & warm-sun tinting
	# CRITICAL: keep ambient_light_color near-white (0.8, 0.84, 0.95) and KeyLight bright (1.2)
	var fog_col := Color(0.46, 0.56, 0.72)
	var sun_col := Color(1.0, 0.97, 0.92)
	var fog_energy := 0.55
	match act:
		1:
			# Helicarrier Outpost: warm daylight sun, crisp blue-grey distant fog
			fog_col = Color(0.46, 0.56, 0.72)
			sun_col = Color(1.0, 0.97, 0.92)
			fog_energy = 0.55
		2:
			# Sanctum Citadel: warm amber-twilight sun, subtle violet-slate fog
			fog_col = Color(0.36, 0.30, 0.48)
			sun_col = Color(1.0, 0.91, 0.80)
			fog_energy = 0.55
		3:
			# Infinity Throne: dramatic golden sun, deep cosmic-amber fog
			fog_col = Color(0.42, 0.28, 0.18)
			sun_col = Color(1.0, 0.90, 0.70)
			fog_energy = 0.58

	if _world_env and _world_env.environment:
		var env := _world_env.environment
		env.ambient_light_color = Color(0.8, 0.84, 0.95)
		env.ambient_light_energy = 0.8
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_light_color = fog_col
		env.fog_light_energy = fog_energy
		env.fog_density = 0.28
		env.fog_depth_begin = 28.0
		env.fog_depth_end = 76.0
		env.fog_depth_curve = 1.1

	if _key_light:
		_key_light.light_color = sun_col
		_key_light.light_energy = 1.2


func _apply_pedestal_theme_mats(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var lower := mi.name.to_lower()
		if "conduit" in lower or "neon" in lower or "crystal" in lower:
			mi.material_override = _accent_glow_mat
		elif "trim" in lower or "gold" in lower:
			mi.material_override = _frame_mat
		elif "pillar" in lower or "body" in lower:
			mi.material_override = _hull_mat
	for child in node.get_children():
		_apply_pedestal_theme_mats(child)


func _build_board_and_bench() -> void:
	# 6x6 crisp square checkerboard tactical tiles
	for row in range(BOARD_ROWS):
		for col in range(BOARD_COLS):
			var gp := Vector2i(col, row)
			var tile := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(TILE_SIZE - 0.10, 0.12, TILE_SIZE - 0.10)
			tile.mesh = box
			tile.position = grid_to_world(gp) + Vector3(0.0, -0.05, 0.0)
			tile.material_override = _get_base_tile_mat(gp)
			board_root.add_child(tile)
			_board_tiles[gp] = tile

			# Subtle center tactical ring inlay on each tile
			var inlay := MeshInstance3D.new()
			var ring := TorusMesh.new()
			ring.inner_radius = 0.38
			ring.outer_radius = 0.46
			ring.rings = 16
			ring.ring_segments = 6
			inlay.mesh = ring
			inlay.position = grid_to_world(gp) + Vector3(0.0, 0.015, 0.0)
			inlay.scale = Vector3(1.0, 0.25, 1.0)
			inlay.material_override = _groove_mat
			decor_root.add_child(inlay)

	# 8 Bench pads along front ledge
	for slot in range(BENCH_SLOTS):
		var pad := MeshInstance3D.new()
		var pbox := BoxMesh.new()
		pbox.size = Vector3(BENCH_SPACING - 0.16, 0.08, 1.38)
		pad.mesh = pbox
		pad.position = bench_to_world(slot) + Vector3(0.0, -0.01, 0.0)
		pad.material_override = _bench_mat_idle
		board_root.add_child(pad)
		_bench_pads.append(pad)


func _get_base_tile_mat(gp: Vector2i) -> StandardMaterial3D:
	var is_alt := (gp.x + gp.y) % 2 == 1
	if gp.y < PLAYER_ROWS:
		return _tile_mats_player_alt if is_alt else _tile_mats_player
	return _tile_mats_enemy_alt if is_alt else _tile_mats_enemy


func _connect_signals() -> void:
	if GameManager:
		GameManager.phase_changed.connect(_on_phase_changed)
		GameManager.board_updated.connect(_on_board_or_bench_updated)
		GameManager.bench_updated.connect(_on_board_or_bench_updated)
		GameManager.round_changed.connect(_on_round_changed)
		GameManager.unit_merged.connect(_on_unit_merged)

	var dm := get_node_or_null("/root/DeckManager")
	if dm and dm.has_signal("customization_changed"):
		if not dm.customization_changed.is_connected(_on_customization_changed):
			dm.customization_changed.connect(_on_customization_changed)

	if combat_engine:
		combat_engine.combat_started.connect(_on_combat_started)
		combat_engine.unit_moved.connect(_on_combat_unit_moved)
		combat_engine.unit_attacked.connect(_on_combat_unit_attacked)
		combat_engine.unit_damaged.connect(_on_combat_unit_damaged)
		combat_engine.unit_healed.connect(_on_combat_unit_healed)
		combat_engine.unit_shielded.connect(_on_combat_unit_shielded)
		combat_engine.unit_ability_cast.connect(_on_combat_unit_ability_cast)
		combat_engine.unit_died.connect(_on_combat_unit_died)
		combat_engine.unit_stats_changed.connect(_on_combat_unit_stats_changed)
		combat_engine.combat_finished.connect(_on_combat_finished)


# ------------------------------------------------------------------------------
# Coordinate Helpers
# ------------------------------------------------------------------------------

func grid_to_world(gp: Vector2i) -> Vector3:
	return Vector3((float(gp.x) - 2.5) * TILE_SIZE, 0.0, (2.5 - float(gp.y)) * TILE_SIZE)


func grid_f_to_world(pos: Vector2) -> Vector3:
	return Vector3((pos.x - 2.5) * TILE_SIZE, 0.0, (2.5 - pos.y) * TILE_SIZE)


func bench_to_world(slot: int) -> Vector3:
	return Vector3((float(slot) - 3.5) * BENCH_SPACING, 0.0, BENCH_Z)


func _screen_to_ground(screen_pos: Vector2) -> Variant:
	if camera == null:
		return null
	var origin := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	return _ground_plane.intersects_ray(origin, dir)


func _world_to_board_tile(wpos: Vector3) -> Vector2i:
	var col := int(round((wpos.x / TILE_SIZE) + 2.5))
	var row := int(round(2.5 - (wpos.z / TILE_SIZE)))
	if col >= 0 and col < BOARD_COLS and row >= 0 and row < BOARD_ROWS:
		var center := grid_to_world(Vector2i(col, row))
		if absf(wpos.x - center.x) <= TILE_SIZE * 0.52 and absf(wpos.z - center.z) <= TILE_SIZE * 0.52:
			return Vector2i(col, row)
	return Vector2i(-1, -1)


func _world_to_bench_slot(wpos: Vector3) -> int:
	if absf(wpos.z - BENCH_Z) > 1.15:
		return -1
	var slot := int(round((wpos.x / BENCH_SPACING) + 3.5))
	if slot >= 0 and slot < BENCH_SLOTS:
		var center := bench_to_world(slot)
		if absf(wpos.x - center.x) <= BENCH_SPACING * 0.52:
			return slot
	return -1


# ------------------------------------------------------------------------------
# Prep Visual Sync
# ------------------------------------------------------------------------------

func _set_bench_visible(show_bench: bool) -> void:
	if _bench_ledge and is_instance_valid(_bench_ledge):
		_bench_ledge.visible = show_bench
	for pad in _bench_pads:
		if is_instance_valid(pad):
			pad.visible = show_bench
	if not show_bench:
		for uid in _player_visuals.keys():
			var vis: UnitVisual = _player_visuals[uid]
			if is_instance_valid(vis):
				vis.visible = false


func _on_phase_changed(new_phase: int) -> void:
	_cancel_drag()
	if new_phase == GameManager.Phase.PREP:
		_ult_focus_timer = 0.0
		_ult_focus_cooldown = 0.0
		_clear_combat_visuals()
		if vfx_manager:
			vfx_manager.clear_all()
		_set_bench_visible(true)
		_refresh_all_prep_visuals()
		_play_music("prep")
	elif new_phase == GameManager.Phase.COMBAT:
		_clear_selection()
		_clear_enemy_preview_visuals()
		_set_bench_visible(false)
		_play_music("combat")
		_play_sfx("round_start")
	elif new_phase == GameManager.Phase.VICTORY:
		_play_sfx("victory")
	elif new_phase == GameManager.Phase.GAME_OVER:
		_play_sfx("defeat")


func _on_round_changed(round_num: int, _wave_data: Dictionary) -> void:
	_apply_act_biome(round_num)
	if GameManager and GameManager.phase == GameManager.Phase.PREP:
		_refresh_enemy_preview()


func _on_board_or_bench_updated(_arg = null) -> void:
	if GameManager and GameManager.phase == GameManager.Phase.PREP:
		_refresh_player_prep_visuals()
	elif GameManager and (GameManager.phase == GameManager.Phase.COMBAT or GameManager.phase == GameManager.Phase.ROUND_END):
		# Trap guard: buying/merging a unit during combat must never reveal bench heroes
		_set_bench_visible(false)


func _refresh_all_prep_visuals() -> void:
	_refresh_player_prep_visuals()
	_refresh_enemy_preview()


func _refresh_player_prep_visuals() -> void:
	if GameManager == null:
		return
	var in_battle := GameManager.phase == GameManager.Phase.COMBAT or GameManager.phase == GameManager.Phase.ROUND_END

	var live_uids: Dictionary = {}

	# Bench units
	for i in range(GameManager.bench.size()):
		var inst = GameManager.bench[i]
		if inst is Dictionary and not inst.is_empty():
			var uid := int(inst["uid"])
			live_uids[uid] = true
			_ensure_prep_visual(inst, bench_to_world(i))

	# Board units
	for gp in GameManager.board.keys():
		var inst = GameManager.board[gp]
		if inst is Dictionary and not inst.is_empty():
			var uid := int(inst["uid"])
			live_uids[uid] = true
			_ensure_prep_visual(inst, grid_to_world(gp))

	# Remove sold/merged visuals
	for uid in _player_visuals.keys():
		if not live_uids.has(uid):
			var vis: UnitVisual = _player_visuals[uid]
			if is_instance_valid(vis):
				vis.queue_free()
			_player_visuals.erase(uid)
			if _selected_uid == uid:
				_clear_selection()

	if in_battle:
		_set_bench_visible(false)
	_update_tile_highlights()


func _ensure_prep_visual(inst: Dictionary, target_pos: Vector3) -> void:
	var uid := int(inst["uid"])
	var unit_id := String(inst["id"])
	var star := int(inst.get("star", 1))
	var udata: Dictionary = GameData.get_unit(unit_id)

	var vis: UnitVisual = _player_visuals.get(uid, null)
	if vis == null or not is_instance_valid(vis):
		vis = UnitVisual.new()
		units_root.add_child(vis)
		vis.setup(uid, unit_id, star, 0, udata)
		_player_visuals[uid] = vis
	else:
		if vis.star != star:
			vis.set_star(star)

	var in_battle := GameManager != null and (GameManager.phase == GameManager.Phase.COMBAT or GameManager.phase == GameManager.Phase.ROUND_END)
	vis.visible = not in_battle
	if not (_is_dragging and _dragging_uid == uid):
		vis.position = target_pos
	var mult := GameData.get_star_multiplier(star)
	var max_hp := float(udata.get("max_hp", 600)) * mult
	var max_mana := float(udata.get("max_mana", 80))
	vis.update_bars(max_hp, max_hp, 0.0, 0.0, max_mana)
	vis.set_bars_visible(String(inst.get("location", "board")) != "bench")
	vis.set_selected(_selected_uid == uid)


func _refresh_enemy_preview() -> void:
	_clear_enemy_preview_visuals()
	if GameManager == null or GameData == null:
		return
	var wave: Dictionary = GameData.get_wave(GameManager.round_num)
	var enemies: Array = wave.get("enemies", [])
	var idx := 0
	for einfo in enemies:
		var unit_id := String(einfo.get("id", ""))
		var star := int(einfo.get("star", 1))
		var gp: Vector2i = einfo.get("grid_pos", Vector2i(2, 4))
		var udata: Dictionary = GameData.get_unit(unit_id)
		if udata.is_empty():
			continue
		var vis := UnitVisual.new()
		units_root.add_child(vis)
		vis.setup(90000 + idx, unit_id, star, 1, udata)
		vis.position = grid_to_world(gp)
		var mult := GameData.get_star_multiplier(star)
		var max_hp := float(udata.get("max_hp", 500)) * mult
		vis.update_bars(max_hp, max_hp, 0.0, 0.0, float(udata.get("max_mana", 80)))
		_enemy_preview_visuals.append(vis)
		idx += 1


func _clear_enemy_preview_visuals() -> void:
	for vis in _enemy_preview_visuals:
		if is_instance_valid(vis):
			vis.queue_free()
	_enemy_preview_visuals.clear()


func _on_unit_merged(unit_inst: Dictionary, new_star: int) -> void:
	_play_sfx("unit_merge")
	var pos := Vector3.ZERO
	if unit_inst.get("location", "bench") == "board":
		pos = grid_to_world(unit_inst.get("grid_pos", Vector2i(2, 1)))
	else:
		pos = bench_to_world(int(unit_inst.get("slot", 0)))
	if vfx_manager:
		vfx_manager.spawn_merge_burst(pos, new_star)
		vfx_manager.spawn_floating_text(pos, "%d★ UPGRADE!" % new_star, Color(1.0, 0.86, 0.2), true)
	_play_voice(String(unit_inst.get("id", "")), "merge")


# ------------------------------------------------------------------------------
# Combat Visual Sync
# ------------------------------------------------------------------------------

func _clear_combat_visuals() -> void:
	for uid in _combat_visuals.keys():
		var vis: UnitVisual = _combat_visuals[uid]
		if is_instance_valid(vis):
			vis.queue_free()
	_combat_visuals.clear()


func _on_combat_started(entities: Array) -> void:
	# Hide bench pads, bench ledge, and ALL prep/bench visuals during battle
	_set_bench_visible(false)

	_clear_enemy_preview_visuals()
	_clear_combat_visuals()

	for entity in entities:
		var vis := UnitVisual.new()
		units_root.add_child(vis)
		vis.setup(entity.uid, entity.id, entity.star, entity.team, entity.data)
		vis.position = grid_f_to_world(entity.world_pos)
		vis.update_bars(entity.hp, entity.max_hp, entity.shield, entity.mana, entity.max_mana)
		_combat_visuals[entity.uid] = vis

	var counts := get_combat_counts()
	combat_counts_changed.emit(counts.x, counts.y)


func _on_combat_unit_moved(entity: UnitEntity, world_pos: Vector2, facing_dir: Vector2) -> void:
	var vis: UnitVisual = _combat_visuals.get(entity.uid, null)
	if vis and is_instance_valid(vis):
		var new_pos := grid_f_to_world(world_pos)
		var moved := vis.move_smooth(new_pos)
		vis.face_direction(Vector2(facing_dir.x, -facing_dir.y))
		vis.set_stunned(entity.stun_timer > 0.0)
		vis.set_moving(moved)


func _on_combat_unit_attacked(attacker: UnitEntity, target: UnitEntity, _damage: float, is_ranged: bool, is_crit: bool) -> void:
	var avis: UnitVisual = _combat_visuals.get(attacker.uid, null)
	var tvis: UnitVisual = _combat_visuals.get(target.uid, null)
	var from_pos := grid_f_to_world(attacker.world_pos)
	var to_pos := grid_f_to_world(target.world_pos)
	if avis and is_instance_valid(avis):
		avis.play_attack_lunge(to_pos, is_ranged)
	if is_crit:
		add_shake(0.3)
		Haptics.pulse(22, 0.6)
	var col: Color = _safe_color(attacker.data.get("color_accent", Color(0.3, 0.88, 1.0)))
	if vfx_manager:
		vfx_manager.spawn_unit_basic_attack(attacker.id, from_pos, to_pos, is_ranged, col)
		if is_crit and vfx_manager.has_method("spawn_crit_burst"):
			vfx_manager.spawn_crit_burst(to_pos)
	if is_ranged:
		_play_sfx("hit_energy")
	else:
		_play_sfx("hit_melee")
	if tvis and is_instance_valid(tvis):
		tvis.play_hit_flash()


func _on_combat_unit_damaged(entity: UnitEntity, amount: float, is_ability: bool, is_crit: bool) -> void:
	var vis: UnitVisual = _combat_visuals.get(entity.uid, null)
	if vis and is_instance_valid(vis):
		vis.update_bars(entity.hp, entity.max_hp, entity.shield, entity.mana, entity.max_mana)
		vis.play_hit_flash()
	if vfx_manager and amount >= 1.0:
		var pos := grid_f_to_world(entity.world_pos)
		if vfx_manager.has_method("queue_damage_number"):
			vfx_manager.queue_damage_number(entity.uid, pos, amount, is_ability, is_crit)
		else:
			var col := Color(1.0, 0.92, 0.28) if is_crit else (Color(0.76, 0.94, 1.0) if is_ability else Color(0.98, 0.98, 1.0))
			var txt := "%d!" % int(round(amount)) if is_crit else "%d" % int(round(amount))
			vfx_manager.spawn_floating_text(pos, txt, col, is_crit)


func _on_combat_unit_healed(entity: UnitEntity, amount: float) -> void:
	var vis: UnitVisual = _combat_visuals.get(entity.uid, null)
	if vis and is_instance_valid(vis):
		vis.update_bars(entity.hp, entity.max_hp, entity.shield, entity.mana, entity.max_mana)
	if vfx_manager and amount >= 1.0:
		vfx_manager.spawn_floating_text(grid_f_to_world(entity.world_pos), "+%d" % int(round(amount)), Color(0.28, 1.0, 0.45), false)


func _on_combat_unit_shielded(entity: UnitEntity, amount: float) -> void:
	var vis: UnitVisual = _combat_visuals.get(entity.uid, null)
	if vis and is_instance_valid(vis):
		vis.update_bars(entity.hp, entity.max_hp, entity.shield, entity.mana, entity.max_mana)
	if vfx_manager and amount >= 1.0:
		vfx_manager.spawn_floating_text(grid_f_to_world(entity.world_pos), "+%d SHD" % int(round(amount)), Color(0.85, 0.94, 1.0), false)


func _on_combat_unit_ability_cast(caster: UnitEntity, ability_type: String, targets: Array, epicenter: Vector2) -> void:
	var cvis: UnitVisual = _combat_visuals.get(caster.uid, null)
	if cvis and is_instance_valid(cvis):
		cvis.play_ability_pulse()
		cvis.update_bars(caster.hp, caster.max_hp, caster.shield, caster.mana, caster.max_mana)

	add_shake(0.55)
	var caster_pos := grid_f_to_world(caster.world_pos)
	var epi_pos := grid_f_to_world(epicenter)
	var tgt_positions: Array[Vector3] = []
	for t in targets:
		if t is UnitEntity:
			tgt_positions.append(grid_f_to_world(t.world_pos))

	# Step 4.5: One slow close-up when a non-minion special power fires
	if caster.id != "minion_drone" and _ult_focus_cooldown <= 0.0:
		_ult_focus_pos = caster_pos
		_ult_focus_timer = 1.05
		_ult_focus_cooldown = 5.5

	if vfx_manager:
		vfx_manager.spawn_ability_vfx(ability_type, caster_pos, tgt_positions, epi_pos)
		vfx_manager.spawn_floating_text(caster_pos + Vector3(0.0, 0.45, 0.0), caster.ability_name.to_upper(), Color(1.0, 0.92, 0.35), true)

	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_ability_sfx"):
		am.play_ability_sfx(ability_type)
	else:
		match ability_type:
			"aoe_blast", "doom_beam", "drone_barrage":
				_play_sfx("ability_beam")
			"chain_lightning":
				_play_sfx("ability_thunder")
			"stun_slam", "kinetic_burst", "shield_taunt":
				_play_sfx("ability_slam")
			"infinity_snap":
				_play_sfx("ability_snap")
			_:
				_play_sfx("ability_mystic")
	_play_voice(caster.id, "ability")


func _on_combat_unit_died(entity: UnitEntity, _killer: UnitEntity) -> void:
	var vis: UnitVisual = _combat_visuals.get(entity.uid, null)
	if vis and is_instance_valid(vis):
		vis.play_ko_fade()
	if vfx_manager and vfx_manager.has_method("spawn_ko_burst"):
		var ko_col := _safe_color(entity.data.get("color_accent", Color(1.0, 0.56, 0.22)))
		vfx_manager.spawn_ko_burst(grid_f_to_world(entity.world_pos), ko_col)
	add_shake(0.2)
	_play_sfx("unit_ko")
	var counts := get_combat_counts()
	combat_counts_changed.emit(counts.x, counts.y)


func _on_combat_unit_stats_changed(entity: UnitEntity) -> void:
	var vis: UnitVisual = _combat_visuals.get(entity.uid, null)
	if vis and is_instance_valid(vis):
		vis.update_bars(entity.hp, entity.max_hp, entity.shield, entity.mana, entity.max_mana)
		vis.set_stunned(entity.stun_timer > 0.0)


func _on_combat_finished(player_won: bool, surviving_enemies: int) -> void:
	if player_won:
		for uid in _combat_visuals.keys():
			var v: UnitVisual = _combat_visuals[uid]
			if is_instance_valid(v) and v.team == 0:
				v.play_victory_hop()
	if GameManager:
		GameManager.on_combat_finished(player_won, surviving_enemies)


# ------------------------------------------------------------------------------
# Desktop + Mobile Touch Drag-and-Drop & Tap-to-Select/Place
# ------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_handle_pointer_down(mb.position)
			else:
				_handle_pointer_up(mb.position)
	elif event is InputEventMouseMotion:
		if _pointer_down:
			_handle_pointer_move((event as InputEventMouseMotion).position)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.index == 0:
			if st.pressed:
				_handle_pointer_down(st.position)
			else:
				_handle_pointer_up(st.position)
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == 0 and _pointer_down:
			_handle_pointer_move(sd.position)


func _handle_pointer_down(screen_pos: Vector2) -> void:
	_pointer_down = true
	_pointer_start = screen_pos
	_is_dragging = false
	_dragging_uid = -1
	_dragging_inst = {}

	var hit: Variant = _screen_to_ground(screen_pos)
	if hit == null:
		return
	var wpos: Vector3 = hit

	if GameManager and GameManager.phase == GameManager.Phase.PREP:
		var found := _find_player_unit_at_world(wpos)
		if not found.is_empty():
			_dragging_uid = int(found["uid"])
			_dragging_inst = found


func _handle_pointer_move(screen_pos: Vector2) -> void:
	if GameManager == null or GameManager.phase != GameManager.Phase.PREP:
		return
	if _dragging_uid == -1:
		return

	if not _is_dragging and screen_pos.distance_to(_pointer_start) >= DRAG_THRESHOLD_PX:
		_is_dragging = true
		var vis: UnitVisual = _player_visuals.get(_dragging_uid, null)
		if vis and is_instance_valid(vis):
			vis.set_dragging(true)
		var val := GameManager.get_sell_value(_dragging_inst)
		sell_drag_state_changed.emit(true, val)

	if _is_dragging:
		var hit: Variant = _screen_to_ground(screen_pos)
		if hit != null:
			var wpos: Vector3 = hit
			var vis: UnitVisual = _player_visuals.get(_dragging_uid, null)
			if vis and is_instance_valid(vis):
				vis.position = Vector3(wpos.x, 0.0, wpos.z)
			_hovered_board_tile = _world_to_board_tile(wpos)
			_hovered_bench_slot = _world_to_bench_slot(wpos)
		var vp_h := get_viewport().get_visible_rect().size.y
		_over_sell_zone = screen_pos.y > vp_h * 0.78
		_update_tile_highlights()


func _handle_pointer_up(screen_pos: Vector2) -> void:
	if not _pointer_down:
		return
	_pointer_down = false

	if _is_dragging:
		_finish_drag(screen_pos)
		return

	# Tap / Click behavior
	var hit: Variant = _screen_to_ground(screen_pos)
	if hit == null:
		_clear_selection()
		return
	var wpos: Vector3 = hit

	if GameManager and GameManager.phase == GameManager.Phase.PREP:
		_handle_prep_tap(wpos)
	elif GameManager and GameManager.phase == GameManager.Phase.COMBAT:
		_handle_combat_tap(wpos)


func _finish_drag(screen_pos: Vector2) -> void:
	var uid := _dragging_uid
	var inst := _dragging_inst
	var vis: UnitVisual = _player_visuals.get(uid, null)
	if vis and is_instance_valid(vis):
		vis.set_dragging(false)

	sell_drag_state_changed.emit(false, 0)
	_is_dragging = false
	_dragging_uid = -1
	_dragging_inst = {}
	_hovered_board_tile = Vector2i(-1, -1)
	_hovered_bench_slot = -1

	if _over_sell_zone:
		_over_sell_zone = false
		if GameManager.sell_unit(uid):
			_play_sfx("unit_sell")
			_clear_selection()
		_refresh_player_prep_visuals()
		return

	var hit: Variant = _screen_to_ground(screen_pos)
	if hit != null:
		var wpos: Vector3 = hit
		var tile := _world_to_board_tile(wpos)
		var bslot := _world_to_bench_slot(wpos)
		if tile.x >= 0 and tile.y >= 0 and tile.y < PLAYER_ROWS:
			_move_inst_to_board(inst, tile)
		elif bslot >= 0:
			_move_inst_to_bench(inst, bslot)

	_refresh_player_prep_visuals()


func _cancel_drag() -> void:
	if _is_dragging:
		var vis: UnitVisual = _player_visuals.get(_dragging_uid, null)
		if vis and is_instance_valid(vis):
			vis.set_dragging(false)
		sell_drag_state_changed.emit(false, 0)
	_is_dragging = false
	_pointer_down = false
	_dragging_uid = -1
	_dragging_inst = {}
	_hovered_board_tile = Vector2i(-1, -1)
	_hovered_bench_slot = -1
	_over_sell_zone = false
	_update_tile_highlights()


func _handle_prep_tap(wpos: Vector3) -> void:
	var tile := _world_to_board_tile(wpos)
	var bslot := _world_to_bench_slot(wpos)

	# If a player unit is already selected, tapping a valid player tile or bench pad moves/swaps it!
	if _selected_uid != -1 and not _selected_inst.is_empty():
		# Tapping the same unit again keeps it selected (or inspects it)
		var tapped_unit := _find_player_unit_at_world(wpos)
		if not tapped_unit.is_empty() and int(tapped_unit["uid"]) == _selected_uid:
			return
		if tile.x >= 0 and tile.y >= 0 and tile.y < PLAYER_ROWS:
			if _move_inst_to_board(_selected_inst, tile):
				_clear_selection()
				return
		elif bslot >= 0:
			if _move_inst_to_bench(_selected_inst, bslot):
				_clear_selection()
				return

	# Check if tapped a player unit
	var punit := _find_player_unit_at_world(wpos)
	if not punit.is_empty():
		_select_player_unit(punit)
		return

	# Check if tapped an enemy preview unit
	if tile.x >= 0 and tile.y >= PLAYER_ROWS:
		var wave: Dictionary = GameData.get_wave(GameManager.round_num)
		for einfo in wave.get("enemies", []):
			if einfo.get("grid_pos", Vector2i(-1, -1)) == tile:
				_clear_selection()
				var udata: Dictionary = GameData.get_unit(String(einfo["id"]))
				if not udata.is_empty():
					unit_selected.emit({
						"is_player": false,
						"uid": -1,
						"id": String(einfo["id"]),
						"star": int(einfo.get("star", 1)),
						"data": udata,
						"sell_value": 0,
					})
				return

	_clear_selection()


func _handle_combat_tap(wpos: Vector3) -> void:
	if combat_engine == null:
		return
	var best_ent: UnitEntity = null
	var best_dist := 1.45
	for ent in combat_engine.get_entities():
		if not ent.is_alive:
			continue
		var d := grid_f_to_world(ent.world_pos).distance_to(wpos)
		if d < best_dist:
			best_dist = d
			best_ent = ent
	if best_ent != null:
		unit_selected.emit({
			"is_player": best_ent.team == 0,
			"uid": best_ent.uid,
			"id": best_ent.id,
			"star": best_ent.star,
			"data": best_ent.data,
			"hp": best_ent.hp,
			"max_hp": best_ent.max_hp,
			"mana": best_ent.mana,
			"max_mana": best_ent.max_mana,
			"sell_value": 0,
		})
	else:
		_clear_selection()


func _move_inst_to_board(inst: Dictionary, target_tile: Vector2i) -> bool:
	var ok := false
	if inst.get("location", "bench") == "bench":
		ok = GameManager.move_bench_to_board(int(inst["slot"]), target_tile)
	else:
		var from_pos: Vector2i = inst.get("grid_pos", Vector2i(-1, -1))
		if from_pos != target_tile:
			ok = GameManager.move_board_to_board(from_pos, target_tile)
	if ok:
		_play_sfx("unit_place")
	return ok


func _move_inst_to_bench(inst: Dictionary, target_slot: int) -> bool:
	var ok := false
	if inst.get("location", "bench") == "bench":
		var from_slot := int(inst["slot"])
		if from_slot != target_slot:
			ok = GameManager.swap_bench_slots(from_slot, target_slot)
	else:
		var from_pos: Vector2i = inst.get("grid_pos", Vector2i(-1, -1))
		ok = GameManager.move_board_to_bench(from_pos, target_slot)
	if ok:
		_play_sfx("unit_place")
	return ok


func _find_player_unit_at_world(wpos: Vector3) -> Dictionary:
	if GameManager == null:
		return {}
	var tile := _world_to_board_tile(wpos)
	if tile.x >= 0 and tile.y >= 0 and tile.y < PLAYER_ROWS:
		if GameManager.board.has(tile):
			return GameManager.board[tile]
	var bslot := _world_to_bench_slot(wpos)
	if bslot >= 0 and bslot < GameManager.bench.size():
		var inst = GameManager.bench[bslot]
		if inst is Dictionary and not inst.is_empty():
			return inst
	return {}


func _select_player_unit(inst: Dictionary) -> void:
	_selected_uid = int(inst["uid"])
	_selected_inst = inst
	for uid in _player_visuals.keys():
		var vis: UnitVisual = _player_visuals[uid]
		if is_instance_valid(vis):
			vis.set_selected(uid == _selected_uid)
	_update_tile_highlights()
	_play_sfx("ui_click")

	var unit_id := String(inst["id"])
	var udata: Dictionary = GameData.get_unit(unit_id)
	unit_selected.emit({
		"is_player": true,
		"uid": _selected_uid,
		"id": unit_id,
		"star": int(inst.get("star", 1)),
		"data": udata,
		"sell_value": GameManager.get_sell_value(inst),
		"can_sell": GameManager.phase == GameManager.Phase.PREP,
	})


func _clear_selection() -> void:
	_selected_uid = -1
	_selected_inst = {}
	for uid in _player_visuals.keys():
		var vis: UnitVisual = _player_visuals[uid]
		if is_instance_valid(vis):
			vis.set_selected(false)
	_update_tile_highlights()
	selection_cleared.emit()


func sell_selected_unit() -> void:
	if _selected_uid != -1 and GameManager and GameManager.phase == GameManager.Phase.PREP:
		if GameManager.sell_unit(_selected_uid):
			_play_sfx("unit_sell")
			_clear_selection()


func _update_tile_highlights() -> void:
	var show_valid := (_is_dragging or _selected_uid != -1) and GameManager != null and GameManager.phase == GameManager.Phase.PREP
	for gp in _board_tiles.keys():
		var tile: MeshInstance3D = _board_tiles[gp]
		if gp.y < PLAYER_ROWS:
			if _is_dragging and gp == _hovered_board_tile:
				tile.material_override = _tile_mat_hover
			elif show_valid:
				tile.material_override = _tile_mat_valid
			else:
				tile.material_override = _get_base_tile_mat(gp)
		else:
			tile.material_override = _get_base_tile_mat(gp)

	for i in range(_bench_pads.size()):
		if _is_dragging and i == _hovered_bench_slot:
			_bench_pads[i].material_override = _bench_mat_hover
		else:
			_bench_pads[i].material_override = _bench_mat_idle


# ------------------------------------------------------------------------------
# Audio Helpers (graceful if AudioManager not yet populated)
# ------------------------------------------------------------------------------

func _play_sfx(sfx_name: String) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx"):
		am.play_sfx(sfx_name)


func _play_music(track: String) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_music"):
		am.play_music(track)


func _play_voice(unit_id: String, cue: String) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_voice"):
		am.play_voice(unit_id, cue)


func _safe_color(val: Variant) -> Color:
	if val is Color:
		return val
	if val is String:
		return Color.from_string(val, Color(0.3, 0.85, 1.0))
	return Color(0.3, 0.85, 1.0)


var _shake: float = 0.0


func add_shake(amount: float) -> void:
	var dm := get_node_or_null("/root/DeckManager")
	if dm and "camera_shake" in dm and not dm.camera_shake:
		_shake = 0.0
		return
	_shake = clampf(maxf(_shake, amount), 0.0, 1.0)
