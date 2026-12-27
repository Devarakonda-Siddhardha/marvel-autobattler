class_name CombatEngine
extends Node

## Real-time 3D-ready tactical autobattler combat simulation engine.
## Operates in continuous grid space (x: 0..5, y: 0..5) and emits clean signals
## for Arena3D visuals, VFX, floating damage numbers, and AudioManager.

signal combat_started(entities: Array)
signal unit_moved(entity: UnitEntity, world_pos: Vector2, facing_dir: Vector2)
signal unit_attacked(attacker: UnitEntity, target: UnitEntity, damage: float, is_ranged: bool, is_crit: bool)
signal unit_damaged(entity: UnitEntity, amount: float, is_ability: bool, is_crit: bool)
signal unit_healed(entity: UnitEntity, amount: float)
signal unit_shielded(entity: UnitEntity, amount: float)
signal unit_ability_cast(caster: UnitEntity, ability_type: String, targets: Array, epicenter: Vector2)
signal unit_died(entity: UnitEntity, killer: UnitEntity)
signal unit_stats_changed(entity: UnitEntity)
signal combat_finished(player_won: bool, surviving_enemies: int)

const MAX_COMBAT_TIME: float = 45.0
const SEPARATION_RADIUS: float = 0.72
const MANA_ON_ATTACK: float = 12.0
const MANA_ON_DAMAGE_RATIO: float = 0.05

var _entities: Array[UnitEntity] = []
var _entity_by_uid: Dictionary = {}
var _running: bool = false
var _elapsed: float = 0.0
var _next_enemy_uid: int = 100000


func _ready() -> void:
	set_process(false)
	if GameManager and not GameManager.combat_requested.is_connected(_on_combat_requested):
		GameManager.combat_requested.connect(_on_combat_requested)


func _on_combat_requested(player_units: Array, enemy_units: Array, player_synergies: Dictionary) -> void:
	start_combat(player_units, enemy_units, player_synergies)


func is_running() -> bool:
	return _running


func get_entities() -> Array[UnitEntity]:
	return _entities


func get_entity(uid: int) -> UnitEntity:
	return _entity_by_uid.get(uid, null)


func stop_combat() -> void:
	_running = false
	set_process(false)


func start_combat(player_units: Array, enemy_units: Array, player_synergies: Dictionary) -> void:
	_entities.clear()
	_entity_by_uid.clear()
	_elapsed = 0.0
	_next_enemy_uid = 100000

	# Spawn player units (team 0)
	for inst in player_units:
		var unit_id: String = String(inst.get("id", ""))
		var udata: Dictionary = GameData.get_unit(unit_id)
		if udata.is_empty():
			continue
		var bonuses: Dictionary = _compute_unit_synergy_bonuses(udata, player_synergies)
		var entity := UnitEntity.create_from_data(
			int(inst.get("uid", 0)),
			udata,
			0,
			int(inst.get("star", 1)),
			inst.get("grid_pos", Vector2i(0, 0)),
			bonuses
		)
		_entities.append(entity)
		_entity_by_uid[entity.uid] = entity

	# Compute enemy synergies too so late-game Hollow Court waves feel authentic!
	var enemy_synergies: Dictionary = _compute_team_synergies(enemy_units)
	for einfo in enemy_units:
		var unit_id: String = String(einfo.get("id", ""))
		var udata: Dictionary = GameData.get_unit(unit_id)
		if udata.is_empty():
			continue
		_next_enemy_uid += 1
		var bonuses: Dictionary = _compute_unit_synergy_bonuses(udata, enemy_synergies)
		var entity := UnitEntity.create_from_data(
			_next_enemy_uid,
			udata,
			1,
			int(einfo.get("star", 1)),
			einfo.get("grid_pos", Vector2i(2, 4)),
			bonuses
		)
		_entities.append(entity)
		_entity_by_uid[entity.uid] = entity

	_running = true
	set_process(true)
	combat_started.emit(_entities)

	# Handle edge cases immediately (e.g. 0 player units or 0 enemies)
	_check_combat_end()


func _process(delta: float) -> void:
	if not _running:
		return
	var speed: float = GameManager.combat_speed if GameManager else 1.0
	var dt: float = minf(delta, 0.05) * speed
	_elapsed += dt

	# Overtime sudden death damage ramp after 35s to prevent stalemates
	var overtime_mult: float = 1.0
	if _elapsed > 32.0:
		overtime_mult = 1.0 + (_elapsed - 32.0) * 0.18

	for e in _entities:
		if not e.is_alive:
			continue

		# Passive regen & mana gain
		var stats_dirty: bool = false
		if e.hp_regen_pct > 0.0 and e.hp < e.max_hp:
			var healed: float = e.heal(e.max_hp * e.hp_regen_pct * dt)
			if healed > 0.01:
				stats_dirty = true
		if e.mana_per_sec > 0.0 and e.mana < e.max_mana:
			e.add_mana(e.mana_per_sec * dt)
			stats_dirty = true

		# Timers
		if e.taunt_timer > 0.0:
			e.taunt_timer = maxf(0.0, e.taunt_timer - dt)
		if e.stun_timer > 0.0:
			e.stun_timer = maxf(0.0, e.stun_timer - dt)
			if stats_dirty:
				unit_stats_changed.emit(e)
			continue

		if e.attack_cooldown > 0.0:
			e.attack_cooldown = maxf(0.0, e.attack_cooldown - dt)

		# Acquire target
		var target: UnitEntity = _select_target(e)
		if target == null:
			if stats_dirty:
				unit_stats_changed.emit(e)
			continue
		e.target_uid = target.uid

		var to_target: Vector2 = target.world_pos - e.world_pos
		var dist: float = to_target.length()
		if dist > 0.001:
			e.facing_dir = to_target / dist

		var atk_range: float = e.get_attack_range_world()

		# Cast Ultimate if mana is full and in range (or global/self ability)
		if e.mana >= e.max_mana and (dist <= atk_range + 0.6 or _is_self_or_global_ability(e.ability_type)):
			_cast_ability(e, target, overtime_mult)
			continue

		if dist > atk_range:
			# Move toward target with soft separation from other living units
			var move_dir: Vector2 = e.facing_dir + _compute_separation(e) * 0.65
			if move_dir.length_squared() > 0.0001:
				move_dir = move_dir.normalized()
			e.world_pos += move_dir * e.move_speed * dt
			e.world_pos.x = clampf(e.world_pos.x, 0.0, float(GameManager.BOARD_COLS - 1))
			e.world_pos.y = clampf(e.world_pos.y, 0.0, float(GameManager.BOARD_ROWS - 1))
			e.grid_pos = Vector2i(roundi(e.world_pos.x), roundi(e.world_pos.y))
			unit_moved.emit(e, e.world_pos, e.facing_dir)
		elif e.attack_cooldown <= 0.0:
			_perform_basic_attack(e, target, overtime_mult)

		if stats_dirty:
			unit_stats_changed.emit(e)

	_check_combat_end()


func _select_target(attacker: UnitEntity) -> UnitEntity:
	var best_taunter: UnitEntity = null
	var best_taunter_dist: float = INF
	var nearest: UnitEntity = null
	var nearest_dist: float = INF

	for other in _entities:
		if not other.is_alive or other.team == attacker.team:
			continue
		var d: float = attacker.world_pos.distance_to(other.world_pos)
		if other.taunt_timer > 0.0 and d <= 3.0 and d < best_taunter_dist:
			best_taunter = other
			best_taunter_dist = d
		if d < nearest_dist:
			nearest = other
			nearest_dist = d

	if best_taunter != null:
		return best_taunter
	return nearest


func _compute_separation(unit: UnitEntity) -> Vector2:
	var push := Vector2.ZERO
	for other in _entities:
		if other == unit or not other.is_alive:
			continue
		var diff: Vector2 = unit.world_pos - other.world_pos
		var d: float = diff.length()
		if d < SEPARATION_RADIUS and d > 0.001:
			push += (diff / d) * ((SEPARATION_RADIUS - d) / SEPARATION_RADIUS)
	return push


func _perform_basic_attack(attacker: UnitEntity, target: UnitEntity, overtime_mult: float) -> void:
	attacker.attack_cooldown = 1.0 / maxf(attacker.atk_speed, 0.2)
	var is_crit: bool = randf() < attacker.crit_chance
	var raw_dmg: float = attacker.atk * overtime_mult * (attacker.crit_mult if is_crit else 1.0)
	var dealt: float = _deal_damage(attacker, target, raw_dmg, false, is_crit, false)

	attacker.add_mana(MANA_ON_ATTACK)
	if attacker.lifesteal > 0.0 and dealt > 0.0:
		var healed: float = attacker.heal(dealt * attacker.lifesteal)
		if healed > 0.5:
			unit_healed.emit(attacker, healed)

	var is_ranged: bool = attacker.range > 1
	unit_attacked.emit(attacker, target, dealt, is_ranged, is_crit)
	unit_stats_changed.emit(attacker)


func _is_self_or_global_ability(ability_type: String) -> bool:
	return ability_type in [
		"shield_taunt",
		"heal_portal",
		"infinity_snap",
		"kinetic_burst",
		"psion_blink",
		"starfall_aegis",
	]


func _cast_ability(caster: UnitEntity, primary_target: UnitEntity, overtime_mult: float) -> void:
	caster.mana = 0.0
	caster.attack_cooldown = maxf(caster.attack_cooldown, 0.45)
	var power: float = caster.get_effective_ability_power() * overtime_mult
	var targets: Array = []
	var epicenter: Vector2 = primary_target.world_pos if primary_target != null else caster.world_pos

	match caster.ability_type:
		"web_snare":
			# Spider-Man: Ranged web-snare strike + 1.6s stun
			if primary_target != null and primary_target.is_alive:
				targets.append(primary_target)
				primary_target.stun_timer = maxf(primary_target.stun_timer, 1.6)
				_deal_damage(caster, primary_target, power, true, false, false)

		"berserk_slash":
			# Wolverine: Multi-hit Adamantium slash on target + self heal
			if primary_target != null and primary_target.is_alive:
				targets.append(primary_target)
				_deal_damage(caster, primary_target, power, true, true, false)
			var healed: float = caster.heal(caster.max_hp * 0.22)
			if healed > 0.5:
				unit_healed.emit(caster, healed)

		"kinetic_burst":
			# Black Panther: AoE Vibranium kinetic pulse around self + self shield
			epicenter = caster.world_pos
			var shield_amt: float = power * 0.95
			caster.add_shield(shield_amt)
			unit_shielded.emit(caster, shield_amt)
			for foe in _get_enemies_in_radius(caster.team, epicenter, 2.0):
				targets.append(foe)
				_deal_damage(caster, foe, power, true, false, false)

		"shield_taunt":
			# Captain America: Big Vibranium shield + taunt + shield throw damage
			epicenter = caster.world_pos
			var shield_amt: float = power * 1.45
			caster.add_shield(shield_amt)
			caster.taunt_timer = 3.0
			unit_shielded.emit(caster, shield_amt)
			var foes: Array[UnitEntity] = _get_nearest_enemies(caster.team, caster.world_pos, 2)
			for foe in foes:
				targets.append(foe)
				_deal_damage(caster, foe, power * 0.65, true, false, false)

		"chain_lightning":
			# Storm / Thor: Lightning jumps across up to 4-5 enemies
			var max_jumps: int = 5 if caster.id == "thor" else 4
			var chain: Array[UnitEntity] = _get_nearest_enemies(caster.team, epicenter, max_jumps)
			for i in range(chain.size()):
				var foe: UnitEntity = chain[i]
				targets.append(foe)
				var falloff: float = pow(0.88, float(i))
				_deal_damage(caster, foe, power * falloff, true, false, false)

		"aoe_blast":
			# Iron Man: Arc Reactor Unibeam explosive blast around target
			for foe in _get_enemies_in_radius(caster.team, epicenter, 2.1):
				targets.append(foe)
				_deal_damage(caster, foe, power, true, false, false)

		"stun_slam":
			# Hulk: Gamma smash around self, AoE damage + 1.8s stun
			epicenter = caster.world_pos
			for foe in _get_enemies_in_radius(caster.team, epicenter, 2.2):
				targets.append(foe)
				foe.stun_timer = maxf(foe.stun_timer, 1.8)
				_deal_damage(caster, foe, power, true, false, false)

		"heal_portal":
			# Doctor Strange: Heals up to 3 lowest-HP allies + damages nearest foe
			var allies: Array[UnitEntity] = _get_living_allies(caster.team)
			allies.sort_custom(func(a: UnitEntity, b: UnitEntity) -> bool:
				return (a.hp / maxf(a.max_hp, 1.0)) < (b.hp / maxf(b.max_hp, 1.0))
			)
			var heal_count: int = mini(3, allies.size())
			for i in range(heal_count):
				var ally: UnitEntity = allies[i]
				targets.append(ally)
				var healed: float = ally.heal(power)
				if healed > 0.5:
					unit_healed.emit(ally, healed)
				unit_stats_changed.emit(ally)
			if primary_target != null and primary_target.is_alive:
				_deal_damage(caster, primary_target, power * 0.75, true, false, false)

		"chaos_hex":
			# Scarlet Witch: Massive AoE chaos magic nova
			for foe in _get_enemies_in_radius(caster.team, epicenter, 2.8):
				targets.append(foe)
				_deal_damage(caster, foe, power, true, false, true)

		"symbiote_bite":
			# Venom: Mid-range symbiote tendril strike + heavy self-heal
			if primary_target != null and primary_target.is_alive:
				targets.append(primary_target)
				var dealt: float = _deal_damage(caster, primary_target, power, true, false, false)
				var healed: float = caster.heal(dealt * 0.65 + 60.0)
				if healed > 0.5:
					unit_healed.emit(caster, healed)

		"illusion_strike":
			# Loki: Strikes lowest-HP enemy + grants self shield
			var foes: Array[UnitEntity] = _get_living_enemies(caster.team)
			foes.sort_custom(func(a: UnitEntity, b: UnitEntity) -> bool: return a.hp < b.hp)
			if not foes.is_empty():
				var prey: UnitEntity = foes[0]
				epicenter = prey.world_pos
				targets.append(prey)
				_deal_damage(caster, prey, power, true, true, false)
			var shield_amt: float = power * 0.7
			caster.add_shield(shield_amt)
			unit_shielded.emit(caster, shield_amt)

		"drone_barrage":
			# Ultron / Ultron Drone: Laser salvo hitting up to 3 enemies
			var count: int = 1 if caster.id == "minion_drone" else 3
			var foes: Array[UnitEntity] = _get_nearest_enemies(caster.team, caster.world_pos, count)
			for foe in foes:
				targets.append(foe)
				_deal_damage(caster, foe, power * 0.78, true, false, false)

		"magnetic_pull":
			# Magneto: Pulls nearby enemies toward epicenter, deals AoE + brief stun
			for foe in _get_enemies_in_radius(caster.team, epicenter, 2.6):
				targets.append(foe)
				foe.world_pos = foe.world_pos.lerp(epicenter, 0.45)
				foe.grid_pos = Vector2i(roundi(foe.world_pos.x), roundi(foe.world_pos.y))
				foe.stun_timer = maxf(foe.stun_timer, 1.1)
				unit_moved.emit(foe, foe.world_pos, foe.facing_dir)
				_deal_damage(caster, foe, power, true, false, false)

		"doom_beam":
			# Doctor Doom: Heavy Latverian plasma blast + personal barrier
			var shield_amt: float = power * 0.85
			caster.add_shield(shield_amt)
			unit_shielded.emit(caster, shield_amt)
			for foe in _get_enemies_in_radius(caster.team, epicenter, 1.9):
				targets.append(foe)
				_deal_damage(caster, foe, power, true, false, false)

		"infinity_snap":
			# Thanos: Hits ALL living enemies across the entire arena!
			epicenter = caster.world_pos
			for foe in _get_living_enemies(caster.team):
				targets.append(foe)
				var snap_dmg: float = power * 0.72 + foe.max_hp * 0.14
				_deal_damage(caster, foe, snap_dmg, true, false, true)

		"speed_blitz":
			# Quicksilver: Rapid 3-hit barrage ending with a crit + instant cooldown reset
			var current_foe: UnitEntity = primary_target
			for hit_idx in range(3):
				if current_foe == null or not current_foe.is_alive:
					var next_foes: Array[UnitEntity] = _get_nearest_enemies(caster.team, caster.world_pos, 1)
					if next_foes.is_empty():
						break
					current_foe = next_foes[0]
				if not (current_foe in targets):
					targets.append(current_foe)
				epicenter = current_foe.world_pos
				var is_hit_crit: bool = (hit_idx == 2) or (randf() < caster.crit_chance)
				var base_mult: float = 0.36 if hit_idx < 2 else 0.48
				var hit_dmg: float = power * base_mult * (1.3 if is_hit_crit else 1.0)
				_deal_damage(caster, current_foe, hit_dmg, true, is_hit_crit, false)
			caster.attack_cooldown = 0.12

		"arrow_volley":
			# Hawkeye: Fires trick arrows at up to 3 nearest enemies with crit chance on primary
			var foes: Array[UnitEntity] = _get_nearest_enemies(caster.team, caster.world_pos, 3)
			for i in range(foes.size()):
				var foe: UnitEntity = foes[i]
				targets.append(foe)
				var is_hit_crit: bool = (i == 0) and (randf() < maxf(caster.crit_chance, 0.45))
				var arrow_dmg: float = power * (0.95 if i == 0 else 0.72) * (1.45 if is_hit_crit else 1.0)
				_deal_damage(caster, foe, arrow_dmg, true, is_hit_crit, false)
			if not foes.is_empty():
				epicenter = foes[0].world_pos

		"frost_nova":
			# Iceman (ranged!): AoE frost eruption on target epicenter, freezing foes for 1.7s
			for foe in _get_enemies_in_radius(caster.team, epicenter, 2.3):
				targets.append(foe)
				foe.stun_timer = maxf(foe.stun_timer, 1.7)
				_deal_damage(caster, foe, power, true, false, false)

		"solar_nova":
			# Human Torch: Wide blazing supernova blast with armor-ignoring burn damage
			for foe in _get_enemies_in_radius(caster.team, epicenter, 2.6):
				targets.append(foe)
				_deal_damage(caster, foe, power, true, false, true)

		"psion_blink":
			# Psylocke: Blinks to lowest-HP enemy, deals heavy crit strike + grants small shield
			var foes: Array[UnitEntity] = _get_living_enemies(caster.team)
			foes.sort_custom(func(a: UnitEntity, b: UnitEntity) -> bool: return a.hp < b.hp)
			if not foes.is_empty():
				var prey: UnitEntity = foes[0]
				var offset_dir: Vector2 = caster.world_pos - prey.world_pos
				if offset_dir.length_squared() < 0.001:
					offset_dir = Vector2(0.0, -1.0 if caster.team == 0 else 1.0)
				else:
					offset_dir = offset_dir.normalized()
				var dest: Vector2 = prey.world_pos + offset_dir * 0.85
				dest.x = clampf(dest.x, 0.0, float(GameManager.BOARD_COLS - 1))
				dest.y = clampf(dest.y, 0.0, float(GameManager.BOARD_ROWS - 1))
				caster.world_pos = dest
				caster.grid_pos = Vector2i(roundi(dest.x), roundi(dest.y))
				var face: Vector2 = prey.world_pos - caster.world_pos
				if face.length_squared() > 0.0001:
					caster.facing_dir = face.normalized()
				unit_moved.emit(caster, caster.world_pos, caster.facing_dir)
				epicenter = prey.world_pos
				targets.append(prey)
				_deal_damage(caster, prey, power * 1.15, true, true, false)
			var shield_amt: float = power * 0.55
			caster.add_shield(shield_amt)
			unit_shielded.emit(caster, shield_amt)

		"starfall_aegis":
			# Nova: Heals up to 2 lowest-HP allies, shields self, and deals AoE damage
			epicenter = caster.world_pos
			var shield_amt: float = power * 0.85
			caster.add_shield(shield_amt)
			unit_shielded.emit(caster, shield_amt)
			var allies: Array[UnitEntity] = _get_living_allies(caster.team)
			allies.sort_custom(func(a: UnitEntity, b: UnitEntity) -> bool:
				return (a.hp / maxf(a.max_hp, 1.0)) < (b.hp / maxf(b.max_hp, 1.0))
			)
			var heal_count: int = mini(2, allies.size())
			for i in range(heal_count):
				var ally: UnitEntity = allies[i]
				var healed: float = ally.heal(power * 0.72)
				if healed > 0.5:
					unit_healed.emit(ally, healed)
				unit_stats_changed.emit(ally)
			for foe in _get_enemies_in_radius(caster.team, epicenter, 2.2):
				targets.append(foe)
				_deal_damage(caster, foe, power * 0.85, true, false, false)

		"soul_siphon":
			# Hela: Hurls Necroswords at up to 2 nearest foes, heals for 55% of total damage dealt
			var foes: Array[UnitEntity] = _get_nearest_enemies(caster.team, caster.world_pos, 2)
			var total_dealt: float = 0.0
			for foe in foes:
				targets.append(foe)
				total_dealt += _deal_damage(caster, foe, power * 0.88, true, false, false)
			if not foes.is_empty():
				epicenter = foes[0].world_pos
			var healed: float = caster.heal(total_dealt * 0.55)
			if healed > 0.5:
				unit_healed.emit(caster, healed)

		"orbital_strike":
			# Sentinel: Massive crimson orbital blast with heavy armor-ignoring damage
			for foe in _get_enemies_in_radius(caster.team, epicenter, 2.8):
				targets.append(foe)
				_deal_damage(caster, foe, power, true, false, true)

		"katana_frenzy":
			# Deadpool: Rapid dual-katana flurry hitting nearby enemies + self-healing factor
			var foes: Array[UnitEntity] = _get_nearest_enemies(caster.team, caster.world_pos, 3)
			for i in range(foes.size()):
				var foe: UnitEntity = foes[i]
				targets.append(foe)
				_deal_damage(caster, foe, power * (0.85 if i == 0 else 0.58), true, i == 0, false)
			var healed: float = caster.heal(caster.max_hp * 0.24)
			if healed > 0.5:
				unit_healed.emit(caster, healed)

		"radar_strike":
			# Daredevil: Precision ricochet billy-club combo that stuns primary target
			var foes: Array[UnitEntity] = _get_nearest_enemies(caster.team, caster.world_pos, 2)
			for i in range(foes.size()):
				var foe: UnitEntity = foes[i]
				targets.append(foe)
				if i == 0:
					foe.stun_timer = maxf(foe.stun_timer, 1.4)
				_deal_damage(caster, foe, power * (0.95 if i == 0 else 0.65), true, i == 0, false)

		"penance_chain":
			# Ghost Rider: Hellfire chain blast + Penance Stare armor-ignoring burn & stun
			for foe in _get_enemies_in_radius(caster.team, epicenter, 2.4):
				targets.append(foe)
				foe.stun_timer = maxf(foe.stun_timer, 1.3)
				_deal_damage(caster, foe, power, true, false, true)
			var shield_amt: float = power * 0.6
			caster.add_shield(shield_amt)
			unit_shielded.emit(caster, shield_amt)

		"power_cosmic_wave":
			# Silver Surfer: Massive cosmic wave blasting up to 4 foes + heals lowest ally
			var foes: Array[UnitEntity] = _get_nearest_enemies(caster.team, epicenter, 4)
			for foe in foes:
				targets.append(foe)
				_deal_damage(caster, foe, power * 0.92, true, false, true)
			var allies: Array[UnitEntity] = _get_living_allies(caster.team)
			allies.sort_custom(func(a: UnitEntity, b: UnitEntity) -> bool:
				return (a.hp / maxf(a.max_hp, 1.0)) < (b.hp / maxf(b.max_hp, 1.0))
			)
			if not allies.is_empty():
				var h: float = allies[0].heal(power * 0.65)
				if h > 0.5:
					unit_healed.emit(allies[0], h)

		"pumpkin_barrage":
			# Green Goblin: Hurls 3 explosive pumpkin bombs across enemies
			var foes: Array[UnitEntity] = _get_nearest_enemies(caster.team, epicenter, 3)
			for foe in foes:
				targets.append(foe)
				for splash in _get_enemies_in_radius(caster.team, foe.world_pos, 1.2):
					_deal_damage(caster, splash, power * 0.62, true, false, false)

		"unstoppable_charge":
			# Juggernaut: Massive shield + wide knock-stun shockwave smash
			epicenter = caster.world_pos
			var shield_amt: float = power * 1.15
			caster.add_shield(shield_amt)
			unit_shielded.emit(caster, shield_amt)
			for foe in _get_enemies_in_radius(caster.team, epicenter, 2.5):
				targets.append(foe)
				foe.stun_timer = maxf(foe.stun_timer, 1.6)
				_deal_damage(caster, foe, power * 0.95, true, false, false)

		_:
			if primary_target != null and primary_target.is_alive:
				targets.append(primary_target)
				_deal_damage(caster, primary_target, power, true, false, false)

	unit_ability_cast.emit(caster, caster.ability_type, targets, epicenter)
	unit_stats_changed.emit(caster)


func _deal_damage(
	attacker: UnitEntity,
	target: UnitEntity,
	raw_damage: float,
	is_ability: bool,
	is_crit: bool,
	ignore_armor: bool
) -> float:
	if target == null or not target.is_alive:
		return 0.0
	var was_alive: bool = target.is_alive
	var dealt: float = target.apply_damage(raw_damage, ignore_armor)
	if dealt > 0.0:
		target.add_mana(clampf(dealt * MANA_ON_DAMAGE_RATIO, 2.0, 14.0))
		unit_damaged.emit(target, dealt, is_ability, is_crit)
		unit_stats_changed.emit(target)
	if was_alive and not target.is_alive:
		unit_died.emit(target, attacker)
	return dealt


func _get_living_enemies(team: int) -> Array[UnitEntity]:
	var res: Array[UnitEntity] = []
	for e in _entities:
		if e.is_alive and e.team != team:
			res.append(e)
	return res


func _get_living_allies(team: int) -> Array[UnitEntity]:
	var res: Array[UnitEntity] = []
	for e in _entities:
		if e.is_alive and e.team == team:
			res.append(e)
	return res


func _get_enemies_in_radius(team: int, center: Vector2, radius: float) -> Array[UnitEntity]:
	var res: Array[UnitEntity] = []
	for e in _entities:
		if e.is_alive and e.team != team and e.world_pos.distance_to(center) <= radius:
			res.append(e)
	return res


func _get_nearest_enemies(team: int, origin: Vector2, max_count: int) -> Array[UnitEntity]:
	var foes: Array[UnitEntity] = _get_living_enemies(team)
	foes.sort_custom(func(a: UnitEntity, b: UnitEntity) -> bool:
		return a.world_pos.distance_squared_to(origin) < b.world_pos.distance_squared_to(origin)
	)
	if foes.size() > max_count:
		foes.resize(max_count)
	return foes


func _check_combat_end() -> void:
	if not _running:
		return
	var player_alive: int = 0
	var enemy_alive: int = 0
	for e in _entities:
		if not e.is_alive:
			continue
		if e.team == 0:
			player_alive += 1
		else:
			enemy_alive += 1

	if enemy_alive == 0:
		_finish_combat(true, 0)
	elif player_alive == 0:
		_finish_combat(false, enemy_alive)
	elif _elapsed >= MAX_COMBAT_TIME:
		# Time-out favors whoever has more survivors (ties go to enemy)
		_finish_combat(player_alive > enemy_alive, enemy_alive)


func _finish_combat(player_won: bool, surviving_enemies: int) -> void:
	_running = false
	set_process(false)
	combat_finished.emit(player_won, surviving_enemies)
	if GameManager:
		GameManager.on_combat_finished(player_won, surviving_enemies)


func _compute_unit_synergy_bonuses(unit_data: Dictionary, active_synergies: Dictionary) -> Dictionary:
	var combined: Dictionary = {}
	var unit_traits: Array = unit_data.get("traits", [])
	for trait_id in active_synergies.keys():
		var syn: Dictionary = active_synergies[trait_id]
		if int(syn.get("tier", 0)) <= 0:
			continue
		var bonus: Dictionary = syn.get("bonus", {})
		# Mystic & Avengers apply team-wide at reduced or full value; traits owned by unit always apply!
		var applies: bool = (trait_id in unit_traits) or (trait_id == "Mystic")
		if not applies:
			continue
		for stat_key in bonus.keys():
			combined[stat_key] = float(combined.get(stat_key, 0.0)) + float(bonus[stat_key])
	return combined


func _compute_team_synergies(unit_list: Array) -> Dictionary:
	var unique_ids: Dictionary = {}
	var trait_counts: Dictionary = {}
	for u in unit_list:
		var uid_str: String = String(u.get("id", ""))
		if uid_str.is_empty() or unique_ids.has(uid_str):
			continue
		unique_ids[uid_str] = true
		var udata: Dictionary = GameData.get_unit(uid_str)
		for t in udata.get("traits", []):
			trait_counts[t] = int(trait_counts.get(t, 0)) + 1

	var result: Dictionary = {}
	for t in trait_counts.keys():
		var tdata: Dictionary = GameData.get_trait(String(t))
		if tdata.is_empty():
			continue
		var count: int = int(trait_counts[t])
		var thresholds: Array = tdata.get("thresholds", [])
		var bonuses: Array = tdata.get("bonuses", [])
		var tier: int = 0
		var active_bonus: Dictionary = {}
		for i in range(thresholds.size()):
			if count >= int(thresholds[i]):
				tier = i + 1
				if i < bonuses.size():
					active_bonus = bonuses[i]
		result[t] = {
			"count": count,
			"tier": tier,
			"bonus": active_bonus,
		}
	return result
