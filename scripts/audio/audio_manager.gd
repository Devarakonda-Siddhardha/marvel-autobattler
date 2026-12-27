extends Node
## Autoload AudioManager for Marvel Autobattler.
## Manages looping BGM crossfades (prep vs combat), pooled SFX with pitch variation,
## mute/volume controls, and an ElevenLabs-ready voice-over hook (`play_voice`).

signal mute_changed(muted: bool)
signal voice_line(unit_id: String, text: String)

const AUDIO_DIR := "res://assets/audio/"
const VO_DIR := "res://assets/audio/vo/"
const SFX_POOL_SIZE := 12

const BGM_TRACKS := {
	"menu": "bgm_prep.wav",
	"prep": "bgm_prep.wav",
	"bgm_prep": "bgm_prep.wav",
	"combat": "bgm_combat.wav",
	"bgm_combat": "bgm_combat.wav",
}

const SFX_FILES := [
	"ui_click",
	"shop_buy",
	"shop_reroll",
	"unit_sell",
	"unit_place",
	"unit_merge",
	"level_up",
	"round_start",
	"victory",
	"defeat",
	"hit_melee",
	"hit_energy",
	"ability_beam",
	"ability_thunder",
	"ability_slam",
	"ability_mystic",
	"ability_snap",
	"unit_ko",
]

const ABILITY_SFX_MAP := {
	"aoe_blast": "ability_beam",
	"doom_beam": "ability_beam",
	"drone_barrage": "hit_energy",
	"chain_lightning": "ability_thunder",
	"stun_slam": "ability_slam",
	"kinetic_burst": "ability_slam",
	"shield_taunt": "unit_place",
	"heal_portal": "ability_mystic",
	"chaos_hex": "ability_mystic",
	"illusion_strike": "ability_mystic",
	"magnetic_pull": "ability_mystic",
	"infinity_snap": "ability_snap",
	"web_snare": "hit_energy",
	"berserk_slash": "hit_melee",
	"symbiote_bite": "hit_melee",
	"speed_blitz": "hit_energy",
	"arrow_volley": "hit_energy",
	"frost_nova": "ability_mystic",
	"solar_nova": "ability_beam",
	"psion_blink": "hit_melee",
	"starfall_aegis": "ability_slam",
	"soul_siphon": "ability_mystic",
	"orbital_strike": "ability_snap",
	"katana_frenzy": "hit_melee",
	"radar_strike": "hit_melee",
	"penance_chain": "ability_thunder",
	"power_cosmic_wave": "ability_beam",
	"pumpkin_barrage": "ability_snap",
	"unstoppable_charge": "ability_slam",
}

var _bgm_streams: Dictionary = {}
var _sfx_streams: Dictionary = {}
var _vo_cache: Dictionary = {}

var _bgm_players: Array[AudioStreamPlayer] = []
var _active_bgm_idx: int = 0
var _current_bgm_key: String = ""
var _bgm_tween: Tween = null

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _vo_player: AudioStreamPlayer = null

var _muted: bool = false
var _music_volume: float = 0.55
var _sfx_volume: float = 0.85
var _voice_volume: float = 0.95


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_players()
	_preload_audio()


func _setup_players() -> void:
	for i in range(2):
		var p := AudioStreamPlayer.new()
		p.name = "BGMPlayer_%d" % i
		p.volume_db = -80.0
		add_child(p)
		_bgm_players.append(p)

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SFXPlayer_%d" % i
		add_child(p)
		_sfx_pool.append(p)

	_vo_player = AudioStreamPlayer.new()
	_vo_player.name = "VoicePlayer"
	add_child(_vo_player)


func _preload_audio() -> void:
	var loaded_files: Dictionary = {}
	for key in BGM_TRACKS.keys():
		var fname: String = BGM_TRACKS[key]
		if loaded_files.has(fname):
			_bgm_streams[key] = loaded_files[fname]
			continue
		var path := AUDIO_DIR + fname
		var stream := _load_stream(path)
		if stream is AudioStreamWAV:
			_configure_wav_loop(stream)
		if stream != null:
			loaded_files[fname] = stream
			_bgm_streams[key] = stream

	for sfx_name: String in SFX_FILES:
		var path: String = AUDIO_DIR + sfx_name + ".wav"
		var stream := _load_stream(path)
		if stream != null:
			_sfx_streams[sfx_name] = stream


func _load_stream(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var res := ResourceLoader.load(path)
	if res is AudioStream:
		return res
	return null


func _configure_wav_loop(wav: AudioStreamWAV) -> void:
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	if wav.data.size() > 0:
		var bytes_per_sample := 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
		var channels := 2 if wav.stereo else 1
		var frame_size := bytes_per_sample * channels
		if frame_size > 0:
			wav.loop_end = int(wav.data.size() / frame_size)


func _linear_to_safe_db(linear: float) -> float:
	if _muted or linear <= 0.0001:
		return -80.0
	return linear_to_db(clampf(linear, 0.0001, 1.5))


func play_music(track_name: String, fade_time: float = 0.8) -> void:
	var key := track_name.to_lower()
	if not _bgm_streams.has(key):
		return
	var target_stream: AudioStream = _bgm_streams[key]
	var current_player := _bgm_players[_active_bgm_idx]
	if _current_bgm_key == key and current_player.playing:
		return
	# If both menu and prep share the same stream, keep playing smoothly without restarting
	if current_player.playing and current_player.stream == target_stream:
		_current_bgm_key = key
		return

	_current_bgm_key = key
	var next_idx := 1 - _active_bgm_idx
	var next_player := _bgm_players[next_idx]
	next_player.stream = target_stream
	var target_db := _linear_to_safe_db(_music_volume)

	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()

	if fade_time <= 0.05:
		current_player.stop()
		next_player.volume_db = target_db
		next_player.play()
		_active_bgm_idx = next_idx
		return

	next_player.volume_db = -80.0
	next_player.play()
	_bgm_tween = create_tween().set_parallel(true)
	_bgm_tween.tween_property(next_player, "volume_db", target_db, fade_time)
	if current_player.playing:
		_bgm_tween.tween_property(current_player, "volume_db", -80.0, fade_time)
		_bgm_tween.chain().tween_callback(current_player.stop)
	_active_bgm_idx = next_idx


func stop_music(fade_time: float = 0.5) -> void:
	_current_bgm_key = ""
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	if fade_time <= 0.05:
		for p in _bgm_players:
			p.stop()
		return
	_bgm_tween = create_tween().set_parallel(true)
	for p in _bgm_players:
		if p.playing:
			_bgm_tween.tween_property(p, "volume_db", -80.0, fade_time)
	_bgm_tween.chain().tween_callback(func():
		for p in _bgm_players:
			p.stop()
	)


func play_sfx(sfx_name: String, pitch_variance: float = 0.06, volume_db: float = 0.0) -> void:
	Haptics.for_sfx(sfx_name)
	if _muted:
		return
	if not _sfx_streams.has(sfx_name):
		return
	var player := _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	player.stream = _sfx_streams[sfx_name]
	player.volume_db = _linear_to_safe_db(_sfx_volume) + volume_db
	if pitch_variance > 0.0:
		player.pitch_scale = randf_range(1.0 - pitch_variance, 1.0 + pitch_variance)
	else:
		player.pitch_scale = 1.0
	player.play()


func play_ability_sfx(ability_type: String) -> void:
	var sfx_name: String = ABILITY_SFX_MAP.get(ability_type, "ability_mystic")
	play_sfx(sfx_name, 0.08)


func _vo_file_exists(key: String) -> bool:
	for ext: String in [".mp3", ".wav", ".ogg"]:
		if ResourceLoader.exists(VO_DIR + key + ext):
			return true
	return false


func play_voice(unit_id: String, cue: String) -> bool:
	## Optional ElevenLabs voice-over hook.
	## Drop files at res://assets/audio/vo/<unit_id>_<cue>.mp3 (or .wav) to enable automatically.
	if unit_id.is_empty() or cue.is_empty():
		return false
	var line_idx: int = VoiceLines.pick_index(unit_id, cue)
	var line: String = VoiceLines.get_line(unit_id, cue, line_idx)
	if line != "":
		voice_line.emit(unit_id, line)
	if _muted:
		return false
	# Files are named <unit>_<cue>_<index>.mp3 (matches the subtitle line); falls back to <unit>_<cue>.mp3
	var key := "%s_%s_%d" % [unit_id, cue, max(line_idx, 0)]
	if line_idx < 0 or not _vo_file_exists(key):
		key = "%s_%s" % [unit_id, cue]
	var stream: AudioStream = null
	if _vo_cache.has(key):
		stream = _vo_cache[key]
	else:
		for ext: String in [".mp3", ".wav", ".ogg"]:
			var path: String = VO_DIR + key + ext
			if ResourceLoader.exists(path):
				stream = _load_stream(path)
				break
		_vo_cache[key] = stream
	if stream == null:
		return false
	_vo_player.stream = stream
	_vo_player.volume_db = _linear_to_safe_db(_voice_volume)
	_vo_player.pitch_scale = 1.0
	_vo_player.play()
	return true


func set_muted(muted: bool) -> void:
	if _muted == muted:
		return
	_muted = muted
	var active_bgm := _bgm_players[_active_bgm_idx]
	if active_bgm.playing:
		active_bgm.volume_db = _linear_to_safe_db(_music_volume)
	if _muted and _vo_player.playing:
		_vo_player.stop()
	mute_changed.emit(_muted)


func toggle_mute() -> bool:
	set_muted(not _muted)
	return _muted


func is_muted() -> bool:
	return _muted


func set_music_volume(linear: float) -> void:
	_music_volume = clampf(linear, 0.0, 1.0)
	var active_bgm := _bgm_players[_active_bgm_idx]
	if active_bgm.playing:
		active_bgm.volume_db = _linear_to_safe_db(_music_volume)


func set_sfx_volume(linear: float) -> void:
	_sfx_volume = clampf(linear, 0.0, 1.0)


func set_voice_volume(linear: float) -> void:
	_voice_volume = clampf(linear, 0.0, 1.0)


func get_loaded_sfx_names() -> Array:
	return _sfx_streams.keys()
