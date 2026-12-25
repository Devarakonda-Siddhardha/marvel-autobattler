class_name Haptics
extends RefCounted
## Centralized phone vibration (Android/iOS). No-op on desktop. User toggle persists in user://settings.cfg.

static var enabled: bool = true
static var _loaded: bool = false

static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		enabled = bool(cfg.get_value("game", "haptics", true))


static func set_enabled(value: bool) -> void:
	_ensure_loaded()
	enabled = value
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("game", "haptics", value)
	cfg.save("user://settings.cfg")
	if value:
		pulse(30)


static func is_available() -> bool:
	return OS.has_feature("mobile")


static func pulse(ms: int, amplitude: float = -1.0) -> void:
	_ensure_loaded()
	if not enabled or not is_available():
		return
	Input.vibrate_handheld(ms, amplitude)


static func for_sfx(sfx_name: String) -> void:
	match sfx_name:
		"ui_click": pulse(10, 0.3)
		"shop_buy", "unit_place": pulse(20, 0.5)
		"shop_reroll": pulse(14, 0.4)
		"unit_sell": pulse(25, 0.5)
		"unit_merge": pulse(70, 0.8)
		"level_up": pulse(60, 0.7)
		"round_start": pulse(40, 0.6)
		"victory": pulse(160, 1.0)
		"defeat": pulse(220, 0.9)
		"ability_beam", "ability_thunder", "ability_slam", "ability_mystic", "ability_snap": pulse(38, 0.7)
		"unit_ko": pulse(24, 0.6)
