extends Node

## Manages active hero/villain deck selection, custom deck persistence,
## validation, and player cosmetic/battle preferences.
## Autoloaded as `DeckManager`.

signal deck_changed(deck_id: String)
signal customization_changed()

const DECKS_PATH := "user://decks.json"
const CUSTOMIZATION_PATH := "user://customization.cfg"
const DEFAULT_DECK_ID := "all_stars"
const MIN_DECK_SIZE := 8

var arena_theme_id: String = "skyforge_titanium"
var aura_style_id: String = "cyan_holo"
var commander_name: String = "Commander"
var commander_emblem: String = "trait_avengers"
var default_speed: float = 1.0
var camera_shake: bool = true
var speech_bubbles: bool = true

var _custom_decks: Array[Dictionary] = []
var _active_deck_id: String = DEFAULT_DECK_ID
var _next_custom_seq: int = 1


func _ready() -> void:
	load_decks()
	load_customization()


# ==================== DECK MANAGEMENT ====================

func get_all_decks() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for preset in GameData.PRESET_DECKS:
		var d: Dictionary = preset.duplicate(true)
		d["is_preset"] = true
		result.append(d)
	for custom in _custom_decks:
		var d: Dictionary = custom.duplicate(true)
		d["is_preset"] = false
		result.append(d)
	return result


func get_active_deck() -> Dictionary:
	for d in get_all_decks():
		if String(d.get("id", "")) == _active_deck_id:
			return d
	var fallback: Dictionary = GameData.get_preset_deck(DEFAULT_DECK_ID)
	if not fallback.is_empty():
		return fallback.duplicate(true)
	return {
		"id": DEFAULT_DECK_ID,
		"name": "All-Stars",
		"desc": "Full playable roster.",
		"unit_ids": GameData.get_shop_unit_ids(),
		"is_preset": true,
	}


func get_active_deck_id() -> String:
	return _active_deck_id


func set_active_deck(deck_id: String) -> bool:
	if not _deck_exists(deck_id):
		return false
	_active_deck_id = deck_id
	_save_decks()
	deck_changed.emit(_active_deck_id)
	return true


func get_active_pool_ids() -> Array[String]:
	var deck: Dictionary = get_active_deck()
	var sanitized: Array[String] = _sanitize_unit_ids(deck.get("unit_ids", []))
	var cc := get_node_or_null("/root/CloudClient")
	if cc != null and cc.has_method("is_unit_unlocked"):
		var unlocked_only: Array[String] = []
		for uid in sanitized:
			if bool(cc.is_unit_unlocked(uid)):
				unlocked_only.append(uid)
		if unlocked_only.size() >= MIN_DECK_SIZE:
			return unlocked_only
		for uid in GameData.get_shop_unit_ids():
			if bool(cc.is_unit_unlocked(uid)) and not (uid in unlocked_only):
				unlocked_only.append(uid)
		if not unlocked_only.is_empty():
			return unlocked_only
	if sanitized.is_empty():
		return GameData.get_shop_unit_ids()
	return sanitized


func get_active_pool_by_cost(cost: int) -> Array[String]:
	var result: Array[String] = []
	for uid in get_active_pool_ids():
		var udata: Dictionary = GameData.get_unit(uid)
		if not udata.is_empty() and int(udata.get("cost", 1)) == cost:
			result.append(uid)
	return result


func export_cloud_payload() -> Dictionary:
	return {
		"displayName": commander_name,
		"emblem": commander_emblem,
		"activeDeckId": _active_deck_id,
		"decks": _custom_decks.duplicate(true),
		"customization": {
			"arena_theme_id": arena_theme_id,
			"aura_style_id": aura_style_id,
			"default_speed": default_speed,
			"camera_shake": camera_shake,
			"speech_bubbles": speech_bubbles,
		},
	}


func apply_cloud_profile(remote: Dictionary) -> void:
	if remote.has("displayName"):
		var nm := String(remote.get("displayName", commander_name)).strip_edges()
		if not nm.is_empty():
			commander_name = nm
	if remote.has("emblem"):
		commander_emblem = String(remote.get("emblem", commander_emblem))
	var cust = remote.get("customization", {})
	if cust is Dictionary and not cust.is_empty():
		arena_theme_id = String(cust.get("arena_theme_id", arena_theme_id))
		aura_style_id = String(cust.get("aura_style_id", aura_style_id))
		default_speed = float(cust.get("default_speed", default_speed))
		camera_shake = bool(cust.get("camera_shake", camera_shake))
		speech_bubbles = bool(cust.get("speech_bubbles", speech_bubbles))
	_sanitize_customization_fields()

	var remote_decks = remote.get("decks", null)
	if remote_decks is Array and not remote_decks.is_empty():
		_custom_decks.clear()
		for item in remote_decks:
			if item is Dictionary:
				var did := String(item.get("id", "")).strip_edges()
				if did.is_empty() or _is_preset_id(did):
					continue
				var clean_ids := _sanitize_unit_ids(item.get("unit_ids", []))
				_custom_decks.append({
					"id": did,
					"name": String(item.get("name", "Custom Deck")).strip_edges(),
					"desc": "Custom deck (%d units)" % clean_ids.size(),
					"unit_ids": clean_ids,
					"is_preset": false,
				})
		_save_decks()
	var remote_active := String(remote.get("activeDeckId", ""))
	if not remote_active.is_empty() and _deck_exists(remote_active):
		_active_deck_id = remote_active
		_save_decks()
	save_customization()
	deck_changed.emit(_active_deck_id)


func create_custom_deck(deck_name: String, unit_ids: Array) -> String:
	var clean_name: String = deck_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Custom Squad %d" % _next_custom_seq
	var clean_ids: Array[String] = _sanitize_unit_ids(unit_ids)
	var new_id: String = _generate_custom_deck_id()
	var deck: Dictionary = {
		"id": new_id,
		"name": clean_name,
		"desc": "Custom deck (%d units)" % clean_ids.size(),
		"unit_ids": clean_ids,
		"is_preset": false,
	}
	_custom_decks.append(deck)
	_save_decks()
	deck_changed.emit(_active_deck_id)
	return new_id


func update_custom_deck(deck_id: String, deck_name: String, unit_ids: Array) -> bool:
	for i in range(_custom_decks.size()):
		if String(_custom_decks[i].get("id", "")) == deck_id:
			var clean_name: String = deck_name.strip_edges()
			if clean_name.is_empty():
				clean_name = String(_custom_decks[i].get("name", "Custom Squad"))
			var clean_ids: Array[String] = _sanitize_unit_ids(unit_ids)
			_custom_decks[i]["name"] = clean_name
			_custom_decks[i]["desc"] = "Custom deck (%d units)" % clean_ids.size()
			_custom_decks[i]["unit_ids"] = clean_ids
			_save_decks()
			deck_changed.emit(_active_deck_id)
			return true
	return false


func duplicate_deck(deck_id: String) -> String:
	for d in get_all_decks():
		if String(d.get("id", "")) == deck_id:
			var base_name: String = String(d.get("name", "Deck"))
			var copy_name: String = "%s Copy" % base_name
			return create_custom_deck(copy_name, d.get("unit_ids", []))
	return ""


func delete_custom_deck(deck_id: String) -> bool:
	for i in range(_custom_decks.size()):
		if String(_custom_decks[i].get("id", "")) == deck_id:
			_custom_decks.remove_at(i)
			if _active_deck_id == deck_id:
				_active_deck_id = DEFAULT_DECK_ID
			_save_decks()
			deck_changed.emit(_active_deck_id)
			return true
	return false


func validate_deck(unit_ids: Array) -> Dictionary:
	var clean_ids: Array[String] = _sanitize_unit_ids(unit_ids)
	var cost_counts: Dictionary = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
	var trait_counts: Dictionary = {}
	var warnings: Array[String] = []

	for uid in clean_ids:
		var udata: Dictionary = GameData.get_unit(uid)
		var cost: int = clampi(int(udata.get("cost", 1)), 1, 5)
		cost_counts[cost] = int(cost_counts.get(cost, 0)) + 1
		for t in udata.get("traits", []):
			var tid: String = String(t)
			trait_counts[tid] = int(trait_counts.get(tid, 0)) + 1

	var valid: bool = clean_ids.size() >= MIN_DECK_SIZE
	if not valid:
		warnings.append("Select at least %d heroes or villains (%d/%d)." % [MIN_DECK_SIZE, clean_ids.size(), MIN_DECK_SIZE])
	if int(cost_counts.get(1, 0)) == 0:
		warnings.append("No 1g units included — early shop rolls will borrow higher-cost units.")

	return {
		"valid": valid,
		"warnings": warnings,
		"cost_counts": cost_counts,
		"trait_counts": trait_counts,
	}


# ==================== CUSTOMIZATION ====================

func get_arena_theme() -> Dictionary:
	return GameData.get_arena_theme(arena_theme_id)


func get_aura_color() -> Color:
	var style: Dictionary = GameData.get_aura_style(aura_style_id)
	return style.get("color", Color("#00E5FF"))


func save_customization() -> void:
	_sanitize_customization_fields()
	var cfg := ConfigFile.new()
	cfg.set_value("style", "arena_theme_id", arena_theme_id)
	cfg.set_value("style", "aura_style_id", aura_style_id)
	cfg.set_value("profile", "commander_name", commander_name)
	cfg.set_value("profile", "commander_emblem", commander_emblem)
	cfg.set_value("preferences", "default_speed", default_speed)
	cfg.set_value("preferences", "camera_shake", camera_shake)
	cfg.set_value("preferences", "speech_bubbles", speech_bubbles)
	cfg.save(CUSTOMIZATION_PATH)
	customization_changed.emit()


func load_customization() -> void:
	var cfg := ConfigFile.new()
	var err: int = cfg.load(CUSTOMIZATION_PATH)
	if err == OK:
		arena_theme_id = String(cfg.get_value("style", "arena_theme_id", arena_theme_id))
		aura_style_id = String(cfg.get_value("style", "aura_style_id", aura_style_id))
		commander_name = String(cfg.get_value("profile", "commander_name", commander_name))
		commander_emblem = String(cfg.get_value("profile", "commander_emblem", commander_emblem))
		default_speed = float(cfg.get_value("preferences", "default_speed", default_speed))
		camera_shake = bool(cfg.get_value("preferences", "camera_shake", camera_shake))
		speech_bubbles = bool(cfg.get_value("preferences", "speech_bubbles", speech_bubbles))
	_sanitize_customization_fields()


func _sanitize_customization_fields() -> void:
	var theme: Dictionary = GameData.get_arena_theme(arena_theme_id)
	arena_theme_id = String(theme.get("id", "skyforge_titanium"))

	var aura: Dictionary = GameData.get_aura_style(aura_style_id)
	aura_style_id = String(aura.get("id", "cyan_holo"))

	commander_name = commander_name.strip_edges()
	if commander_name.is_empty():
		commander_name = "Commander"

	var valid_emblem: bool = false
	for entry in GameData.COMMANDER_EMBLEMS:
		if String(entry.get("id", "")) == commander_emblem:
			valid_emblem = true
			break
	if not valid_emblem:
		commander_emblem = "trait_avengers"

	default_speed = clampf(default_speed, 1.0, 2.0)


# ==================== PERSISTENCE HELPERS ====================

func load_decks() -> void:
	_custom_decks.clear()
	_active_deck_id = DEFAULT_DECK_ID
	if not FileAccess.file_exists(DECKS_PATH):
		return

	var file := FileAccess.open(DECKS_PATH, FileAccess.READ)
	if file == null:
		return
	var raw_text: String = file.get_as_text()
	file.close()

	var parsed = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return

	var saved_active: String = String(parsed.get("active_deck_id", DEFAULT_DECK_ID))
	var saved_customs = parsed.get("custom_decks", [])
	if saved_customs is Array:
		for item in saved_customs:
			if not (item is Dictionary):
				continue
			var did: String = String(item.get("id", "")).strip_edges()
			if did.is_empty() or _is_preset_id(did):
				continue
			var clean_ids: Array[String] = _sanitize_unit_ids(item.get("unit_ids", []))
			var dname: String = String(item.get("name", "Custom Deck")).strip_edges()
			if dname.is_empty():
				dname = "Custom Deck"
			_custom_decks.append({
				"id": did,
				"name": dname,
				"desc": "Custom deck (%d units)" % clean_ids.size(),
				"unit_ids": clean_ids,
				"is_preset": false,
			})
			_next_custom_seq += 1

	if _deck_exists(saved_active):
		_active_deck_id = saved_active
	else:
		_active_deck_id = DEFAULT_DECK_ID


func _save_decks() -> void:
	var payload: Dictionary = {
		"active_deck_id": _active_deck_id,
		"custom_decks": _custom_decks,
	}
	var file := FileAccess.open(DECKS_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()


func _deck_exists(deck_id: String) -> bool:
	if _is_preset_id(deck_id):
		return true
	for d in _custom_decks:
		if String(d.get("id", "")) == deck_id:
			return true
	return false


func _is_preset_id(deck_id: String) -> bool:
	for preset in GameData.PRESET_DECKS:
		if String(preset.get("id", "")) == deck_id:
			return true
	return false


func _sanitize_unit_ids(unit_ids: Array) -> Array[String]:
	var seen: Dictionary = {}
	var out: Array[String] = []
	for uid in unit_ids:
		var uid_str: String = String(uid).strip_edges()
		if uid_str.is_empty() or seen.has(uid_str):
			continue
		var udata: Dictionary = GameData.get_unit(uid_str)
		if udata.is_empty() or bool(udata.get("is_pve_only", false)):
			continue
		seen[uid_str] = true
		out.append(uid_str)
	return out


func _generate_custom_deck_id() -> String:
	var candidate: String = "custom_%d_%d" % [int(Time.get_unix_time_from_system()), _next_custom_seq]
	_next_custom_seq += 1
	while _deck_exists(candidate):
		candidate = "custom_%d_%d" % [int(Time.get_unix_time_from_system()), _next_custom_seq]
		_next_custom_seq += 1
	return candidate
