class_name UnitEntity
extends RefCounted

## Runtime combat representation of a single unit on the 3D arena grid.

var uid: int = 0
var id: String = ""
var name: String = ""
var faction: String = "hero"
var team: int = 0 ## 0 = player, 1 = enemy
var star: int = 1
var is_alive: bool = true

var grid_pos: Vector2i = Vector2i.ZERO
var world_pos: Vector2 = Vector2.ZERO ## Continuous grid coordinates (x: 0..5, y: 0..5)
var facing_dir: Vector2 = Vector2(0.0, 1.0)

var max_hp: float = 500.0
var hp: float = 500.0
var shield: float = 0.0
var atk: float = 50.0
var armor: float = 20.0
var atk_speed: float = 0.8
var range: int = 1
var max_mana: float = 70.0
var mana: float = 0.0

var ability_name: String = ""
var ability_type: String = ""
var ability_power: float = 150.0
var traits: Array = []
var data: Dictionary = {}

# Synergy-derived combat modifiers
var ability_power_mult: float = 1.0
var lifesteal: float = 0.0
var crit_chance: float = 0.10
var crit_mult: float = 1.6
var hp_regen_pct: float = 0.0
var mana_per_sec: float = 0.0
var move_speed: float = 1.65 ## Grid tiles per second

# Dynamic combat timers / state
var stun_timer: float = 0.0
var taunt_timer: float = 0.0
var attack_cooldown: float = 0.0
var target_uid: int = -1


static func create_from_data(
	p_uid: int,
	p_unit_data: Dictionary,
	p_team: int,
	p_star: int,
	p_grid_pos: Vector2i,
	synergy_bonuses: Dictionary = {}
) -> UnitEntity:
	var e := UnitEntity.new()
	e.uid = p_uid
	e.id = String(p_unit_data.get("id", "unknown"))
	e.name = String(p_unit_data.get("name", "Unit"))
	e.faction = String(p_unit_data.get("faction", "hero"))
	e.team = p_team
	e.star = clampi(p_star, 1, 3)
	e.is_alive = true
	e.grid_pos = p_grid_pos
	e.world_pos = Vector2(float(p_grid_pos.x), float(p_grid_pos.y))
	e.facing_dir = Vector2(0.0, 1.0) if p_team == 0 else Vector2(0.0, -1.0)
	e.data = p_unit_data
	e.traits = p_unit_data.get("traits", []).duplicate()

	var star_mult: float = GameData.get_star_multiplier(e.star)
	var base_hp: float = float(p_unit_data.get("max_hp", 500.0)) * star_mult
	var base_atk: float = float(p_unit_data.get("atk", 50.0)) * star_mult
	var base_armor: float = float(p_unit_data.get("armor", 20.0)) + (e.star - 1) * 8.0
	var base_as: float = float(p_unit_data.get("atk_speed", 0.8))
	var base_ap: float = float(p_unit_data.get("ability_power", 150.0)) * star_mult

	# Apply synergy bonuses
	var hp_flat: float = float(synergy_bonuses.get("hp_flat", 0.0))
	var hp_pct: float = float(synergy_bonuses.get("hp_pct", 0.0))
	var atk_pct: float = float(synergy_bonuses.get("atk_pct", 0.0))
	var as_pct: float = float(synergy_bonuses.get("atk_speed_pct", 0.0))
	var armor_flat: float = float(synergy_bonuses.get("armor_flat", 0.0))
	var ap_pct: float = float(synergy_bonuses.get("ability_power_pct", 0.0))

	e.max_hp = (base_hp + hp_flat) * (1.0 + hp_pct)
	e.hp = e.max_hp
	e.shield = float(synergy_bonuses.get("start_shield", 0.0))
	e.atk = base_atk * (1.0 + atk_pct)
	e.armor = base_armor + armor_flat
	e.atk_speed = clampf(base_as * (1.0 + as_pct), 0.25, 3.5)
	e.range = int(p_unit_data.get("range", 1))
	e.max_mana = float(p_unit_data.get("max_mana", 70.0))
	e.mana = clampf(float(synergy_bonuses.get("start_mana", 0.0)), 0.0, e.max_mana)

	e.ability_name = String(p_unit_data.get("ability_name", "Strike"))
	e.ability_type = String(p_unit_data.get("ability_type", "aoe_blast"))
	e.ability_power = base_ap
	e.ability_power_mult = 1.0 + ap_pct
	e.lifesteal = float(synergy_bonuses.get("lifesteal", 0.0))
	e.crit_chance = clampf(0.10 + float(synergy_bonuses.get("crit_chance", 0.0)), 0.0, 0.90)
	e.hp_regen_pct = float(synergy_bonuses.get("hp_regen_pct", 0.0))
	e.mana_per_sec = float(synergy_bonuses.get("mana_per_sec", 0.0))
	e.attack_cooldown = randf_range(0.05, 0.25)

	if e.id == "blink_runner":
		e.move_speed = 2.45
	elif e.id in ["spider_man", "deadpool", "daredevil", "psion_blade", "black_panther", "silver_surfer", "green_goblin"]:
		e.move_speed = 1.95
	elif e.id in ["hulk", "thanos", "juggernaut", "titan_colossus"]:
		e.move_speed = 1.45
	else:
		e.move_speed = 1.65

	return e


func get_effective_ability_power() -> float:
	return ability_power * ability_power_mult


func get_attack_range_world() -> float:
	# Range 1 = melee (~1.25 tiles), Range 2..4 = ranged
	if range <= 1:
		return 1.25
	return float(range) + 0.35


func apply_damage(raw_damage: float, ignore_armor: bool = false) -> float:
	if not is_alive or raw_damage <= 0.0:
		return 0.0
	var mitigated: float = raw_damage
	if not ignore_armor:
		var reduction: float = 100.0 / (100.0 + maxf(armor, 0.0))
		mitigated = raw_damage * reduction
	mitigated = maxf(mitigated, 1.0)

	var remaining: float = mitigated
	if shield > 0.0:
		var absorbed: float = minf(shield, remaining)
		shield -= absorbed
		remaining -= absorbed

	if remaining > 0.0:
		hp = maxf(0.0, hp - remaining)
		if hp <= 0.0:
			is_alive = false
	return mitigated


func heal(amount: float) -> float:
	if not is_alive or amount <= 0.0:
		return 0.0
	var old_hp: float = hp
	hp = minf(max_hp, hp + amount)
	return hp - old_hp


func add_shield(amount: float) -> void:
	if not is_alive or amount <= 0.0:
		return
	shield += amount


func add_mana(amount: float) -> void:
	if not is_alive or amount <= 0.0:
		return
	mana = minf(max_mana, mana + amount)
