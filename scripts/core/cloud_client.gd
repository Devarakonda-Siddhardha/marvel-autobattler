extends Node

## Cloud Sync, Firebase Auth (Google Sign-In Device Link), Collection, Chests,
## Leaderboard & Live Cross-Platform Ranked PvP Client.
## Autoloaded as `CloudClient`.

signal auth_changed(signed_in: bool, profile: Dictionary)
signal profile_updated(profile: Dictionary)
signal device_link_started(code: String, link_url: String)
signal device_link_finished(success: bool, message: String)
signal leaderboard_loaded(entries: Array)
signal ranked_queue_status(status: String, waited_sec: int, match_data: Dictionary)
signal ranked_match_updated(match_data: Dictionary)
signal chest_reward_received(rewards: Dictionary)
signal status_message(text: String, is_error: bool)

const BACKEND_URL := "https://marvel-autobattler-api-186459271338.asia-south1.run.app"
const SESSION_PATH := "user://cloud_session.cfg"
const CACHE_PATH := "user://profile_cache.json"

var id_token: String = ""
var refresh_token: String = ""
var api_key: String = ""
var uid: String = ""
var expires_at_ms: int = 0
var is_signed_in: bool = false
var is_syncing: bool = false
var last_sync_label: String = "Offline Guest"

var profile: Dictionary = {}
var leaderboard: Array = []
var active_ranked_match: Dictionary = {}
var pending_link_code: String = ""
var pending_link_url: String = ""

var _http: HTTPRequest
var _req_queue: Array[Dictionary] = []
var _req_busy: bool = false
var _active_req: Dictionary = {}

var _link_poll_timer: float = 0.0
var _link_polling: bool = false
var _queue_poll_timer: float = 0.0
var _queue_polling: bool = false
var _queue_started_ms: int = 0
var _push_debounce: float = 0.0
var _push_dirty: bool = false
var _applying_remote: bool = false

const CHEST_META := {
	"supply": {"name": "Supply Chest", "duration_sec": 60, "instant_gems": 15, "color": "#4FC3F7"},
	"ranked": {"name": "Ranked Chest", "duration_sec": 120, "instant_gems": 25, "color": "#B388FF"},
	"heroic": {"name": "Heroic Chest", "duration_sec": 180, "instant_gems": 30, "color": "#FFD166"},
	"cosmic": {"name": "Cosmic Chest", "duration_sec": 300, "instant_gems": 40, "color": "#FF6E40"},
}


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 18.0
	add_child(_http)
	_http.request_completed.connect(_on_http_completed)

	_load_cache_or_default()
	_load_session()

	var dm := get_node_or_null("/root/DeckManager")
	if dm != null:
		if dm.has_signal("deck_changed") and not dm.deck_changed.is_connected(_on_local_changed):
			dm.deck_changed.connect(_on_local_changed)
		if dm.has_signal("customization_changed") and not dm.customization_changed.is_connected(_on_local_changed):
			dm.customization_changed.connect(_on_local_changed)

	if is_signed_in:
		call_deferred("refresh_and_sync_profile")


func _process(delta: float) -> void:
	if _link_polling:
		_link_poll_timer -= delta
		if _link_poll_timer <= 0.0:
			_link_poll_timer = 2.0
			_poll_device_link()

	if _queue_polling:
		_queue_poll_timer -= delta
		if _queue_poll_timer <= 0.0:
			_queue_poll_timer = 1.6
			_poll_ranked_queue()

	if _push_dirty and is_signed_in:
		_push_debounce -= delta
		if _push_debounce <= 0.0:
			_push_dirty = false
			push_local_profile_to_cloud()


func get_platform_name() -> String:
	var os_name := OS.get_name().to_lower()
	if os_name in ["android", "ios"]:
		return "mobile"
	return "desktop"


func get_platform_badge() -> String:
	return "MOBILE" if get_platform_name() == "mobile" else "PC"


func get_server_now_ms() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)


# ==================== PROFILE, COLLECTION & CHEST HELPERS ====================

func _make_default_local_profile() -> Dictionary:
	var starters: Array = GameData.STARTER_UNLOCKED_UNITS.duplicate() if GameData else []
	var now_ms := get_server_now_ms()
	return {
		"uid": "local",
		"displayName": "Commander",
		"emblem": "trait_avengers",
		"platform": get_platform_name(),
		"elo": 1000,
		"rankTier": "Bronze",
		"wins": 0,
		"losses": 0,
		"pveWins": 0,
		"bestRound": 0,
		"winStreak": 0,
		"totalMatches": 0,
		"goldCoins": 250,
		"gems": 100,
		"unlockedUnits": starters,
		"unitShards": {},
		"chests": [
			{
				"id": "local_welcome_heroic",
				"type": "heroic",
				"name": "Heroic Chest",
				"unlockAtMs": now_ms - 1000,
				"durationMs": 180000,
				"instantGems": 30,
				"ready": true,
			},
			{
				"id": "local_starter_supply",
				"type": "supply",
				"name": "Supply Chest",
				"unlockAtMs": 0,
				"durationMs": 60000,
				"instantGems": 15,
				"ready": false,
			},
		],
		"decks": [],
		"activeDeckId": "all_stars",
		"customization": {},
		"favoriteHero": "spider_man",
	}


func get_unlocked_units() -> Array:
	var arr = profile.get("unlockedUnits", [])
	if arr is Array and not arr.is_empty():
		return arr
	return GameData.STARTER_UNLOCKED_UNITS.duplicate() if GameData else []


func is_unit_unlocked(unit_id: String) -> bool:
	return unit_id in get_unlocked_units()


func get_unit_shards(unit_id: String) -> int:
	var shards = profile.get("unitShards", {})
	if shards is Dictionary:
		return int(shards.get(unit_id, 0))
	return 0


func get_chests() -> Array:
	var arr = profile.get("chests", [])
	return arr if arr is Array else []


func get_ready_chest_count() -> int:
	var now_ms := get_server_now_ms()
	var count := 0
	for c in get_chests():
		if not (c is Dictionary):
			continue
		var unlock_at := int(c.get("unlockAtMs", 0))
		if bool(c.get("ready", false)) or (unlock_at > 0 and now_ms >= unlock_at):
			count += 1
	return count


func get_gold_coins() -> int:
	return int(profile.get("goldCoins", 0))


func get_gems() -> int:
	return int(profile.get("gems", 0))


func get_elo() -> int:
	return int(profile.get("elo", 1000))


func get_rank_tier() -> String:
	return String(profile.get("rankTier", "Bronze"))


func get_display_name() -> String:
	var dm := get_node_or_null("/root/DeckManager")
	if dm != null and not String(dm.commander_name).strip_edges().is_empty():
		return String(dm.commander_name)
	return String(profile.get("displayName", "Commander"))


# ==================== AUTH (GOOGLE SIGN-IN DEVICE LINK) ====================

func start_device_link() -> void:
	_link_polling = false
	pending_link_code = ""
	pending_link_url = ""
	_enqueue_request("POST", "/api/device/start", {"platform": get_platform_name()}, false, "device_start")


func cancel_device_link() -> void:
	_link_polling = false
	pending_link_code = ""
	pending_link_url = ""


func _poll_device_link() -> void:
	if pending_link_code.is_empty():
		_link_polling = false
		return
	_enqueue_request("GET", "/api/device/poll?code=" + pending_link_code.uri_encode(), {}, false, "device_poll")


func _exchange_custom_token(custom_token: String, key: String) -> void:
	api_key = key
	var url := "https://identitytoolkit.googleapis.com/v1/accounts:signInWithCustomToken?key=%s" % key.uri_encode()
	_enqueue_full_url("POST", url, {"token": custom_token, "returnSecureToken": true}, "token_exchange")


func refresh_auth_token(callback_action: String = "") -> void:
	if refresh_token.is_empty() or api_key.is_empty():
		return
	var url := "https://securetoken.googleapis.com/v1/token?key=%s" % api_key.uri_encode()
	var body := "grant_type=refresh_token&refresh_token=%s" % refresh_token.uri_encode()
	_enqueue_raw("POST", url, ["Content-Type: application/x-www-form-urlencoded"], body, "token_refresh", {"after": callback_action})


func sign_out() -> void:
	is_signed_in = false
	id_token = ""
	refresh_token = ""
	uid = ""
	expires_at_ms = 0
	last_sync_label = "Offline Guest"
	_link_polling = false
	_queue_polling = false
	active_ranked_match = {}
	if FileAccess.file_exists(SESSION_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SESSION_PATH))
	auth_changed.emit(false, profile)
	status_message.emit("Signed out. Playing locally.", false)


# ==================== CLOUD PROFILE SYNC ====================

func refresh_and_sync_profile() -> void:
	if not is_signed_in:
		return
	if _is_token_expiring():
		refresh_auth_token("fetch_profile")
		return
	is_syncing = true
	_enqueue_request("GET", "/api/profile?platform=" + get_platform_name(), {}, true, "fetch_profile")


func push_local_profile_to_cloud() -> void:
	if not is_signed_in:
		return
	if _is_token_expiring():
		refresh_auth_token("push_profile")
		return
	var dm := get_node_or_null("/root/DeckManager")
	var payload: Dictionary = {"platform": get_platform_name()}
	if dm != null and dm.has_method("export_cloud_payload"):
		payload.merge(dm.export_cloud_payload(), true)
	is_syncing = true
	_enqueue_request("PUT", "/api/profile", payload, true, "push_profile")


func _on_local_changed(_arg = null) -> void:
	if _applying_remote:
		return
	var dm := get_node_or_null("/root/DeckManager")
	if dm != null:
		profile["displayName"] = String(dm.commander_name)
		profile["emblem"] = String(dm.commander_emblem)
		_save_cache()
	if is_signed_in:
		_push_dirty = true
		_push_debounce = 1.4


func _apply_remote_profile(remote: Dictionary) -> void:
	if remote.is_empty():
		return
	profile = remote.duplicate(true)
	_save_cache()
	_applying_remote = true
	var dm := get_node_or_null("/root/DeckManager")
	if dm != null and dm.has_method("apply_cloud_profile"):
		dm.apply_cloud_profile(profile)
	_applying_remote = false
	last_sync_label = "Synced"
	profile_updated.emit(profile)


# ==================== CHESTS & COLLECTION ====================

func start_chest_unlock(chest_id: String) -> void:
	if is_signed_in:
		if _is_token_expiring():
			refresh_auth_token("")
		_enqueue_request("POST", "/api/chests/start", {"chestId": chest_id}, true, "chest_start")
		return
	var chests: Array = get_chests().duplicate(true)
	var now_ms := get_server_now_ms()
	for c in chests:
		if not (c is Dictionary):
			continue
		if not bool(c.get("ready", false)) and int(c.get("unlockAtMs", 0)) > now_ms and String(c.get("id", "")) != chest_id:
			status_message.emit("Another chest is already unlocking!", true)
			return
	for c in chests:
		if c is Dictionary and String(c.get("id", "")) == chest_id:
			var dur_ms := int(c.get("durationMs", 60000))
			c["unlockAtMs"] = now_ms + dur_ms
			break
	profile["chests"] = chests
	_save_cache()
	profile_updated.emit(profile)


func open_chest(chest_id: String, instant: bool = false) -> void:
	if is_signed_in:
		_enqueue_request("POST", "/api/chests/open", {"chestId": chest_id, "instant": instant}, true, "chest_open")
		return
	# Local offline chest roll matching server economy
	var chests: Array = get_chests().duplicate(true)
	var idx := -1
	for i in range(chests.size()):
		if chests[i] is Dictionary and String(chests[i].get("id", "")) == chest_id:
			idx = i
			break
	if idx == -1:
		return
	var chest: Dictionary = chests[idx]
	var now_ms := get_server_now_ms()
	var ctype := String(chest.get("type", "supply"))
	var ready := bool(chest.get("ready", false)) or (int(chest.get("unlockAtMs", 0)) > 0 and now_ms >= int(chest.get("unlockAtMs", 0)))
	var meta: Dictionary = CHEST_META.get(ctype, CHEST_META["supply"])
	if not ready:
		if not instant:
			status_message.emit("Chest is still unlocking.", true)
			return
		var gcost := int(meta.get("instant_gems", 15))
		if get_gems() < gcost:
			status_message.emit("Need %d Gems to instant-open." % gcost, true)
			return
		profile["gems"] = get_gems() - gcost

	var mult := 1
	if ctype == "ranked":
		mult = 2
	elif ctype == "heroic":
		mult = 2
	elif ctype == "cosmic":
		mult = 3
	var coins := randi_range(45 * mult, 90 * mult)
	var gems := randi_range(5 * mult, 12 * mult)
	profile["goldCoins"] = get_gold_coins() + coins
	profile["gems"] = get_gems() + gems

	var unlocked: Array = get_unlocked_units().duplicate()
	var shards: Dictionary = (profile.get("unitShards", {}) as Dictionary).duplicate()
	var locked_pool: Array[String] = []
	var all_ids: Array[String] = GameData.get_shop_unit_ids()
	for uid_str in all_ids:
		if not (uid_str in unlocked):
			locked_pool.append(uid_str)

	var shard_awards: Dictionary = {}
	var newly_unlocked: Array = []
	for _r in range(2 if ctype == "supply" else 3):
		var pick_pool: Array = locked_pool if (not locked_pool.is_empty() and randf() < 0.8) else all_ids
		var pick_id := String(pick_pool[randi() % pick_pool.size()])
		var amt := randi_range(6 * mult, 12 * mult)
		shards[pick_id] = int(shards.get(pick_id, 0)) + amt
		shard_awards[pick_id] = int(shard_awards.get(pick_id, 0)) + amt
		if not (pick_id in unlocked) and int(shards[pick_id]) >= GameData.get_unlock_shard_cost(pick_id):
			unlocked.append(pick_id)
			newly_unlocked.append(pick_id)

	chests.remove_at(idx)
	profile["chests"] = chests
	profile["unlockedUnits"] = unlocked
	profile["unitShards"] = shards
	_save_cache()
	profile_updated.emit(profile)
	chest_reward_received.emit({
		"chestType": ctype,
		"chestName": String(meta.get("name", "Chest")),
		"coins": coins,
		"gems": gems,
		"shards": shard_awards,
		"newlyUnlocked": newly_unlocked,
	})


func unlock_unit(unit_id: String, use_gems: bool = false) -> void:
	if is_unit_unlocked(unit_id):
		return
	if is_signed_in:
		_enqueue_request("POST", "/api/collection/unlock", {"unitId": unit_id, "useGems": use_gems}, true, "unit_unlock")
		return
	var unlocked: Array = get_unlocked_units().duplicate()
	var shards: Dictionary = (profile.get("unitShards", {}) as Dictionary).duplicate()
	if use_gems:
		var gcost := GameData.get_unlock_gem_cost(unit_id)
		if get_gems() < gcost:
			status_message.emit("Need %d Gems to unlock!" % gcost, true)
			return
		profile["gems"] = get_gems() - gcost
	else:
		var need := GameData.get_unlock_shard_cost(unit_id)
		var have := int(shards.get(unit_id, 0))
		if have < need:
			status_message.emit("Need %d shards (%d/%d)." % [need, have, need], true)
			return
		shards[unit_id] = have - need
	unlocked.append(unit_id)
	profile["unlockedUnits"] = unlocked
	profile["unitShards"] = shards
	_save_cache()
	profile_updated.emit(profile)
	status_message.emit("Unlocked %s!" % String(GameData.get_unit(unit_id).get("name", unit_id)), false)


func report_pve_result(victory: bool, final_round: int, board_snapshot: Array = [], favorite_hero: String = "spider_man") -> void:
	if is_signed_in:
		_enqueue_request("POST", "/api/match/pve-result", {
			"victory": victory,
			"finalRound": final_round,
			"platform": get_platform_name(),
			"boardSnapshot": board_snapshot,
			"favoriteHero": favorite_hero,
		}, true, "pve_result")
		return
	profile["totalMatches"] = int(profile.get("totalMatches", 0)) + 1
	profile["bestRound"] = maxi(int(profile.get("bestRound", 0)), final_round)
	if victory:
		profile["pveWins"] = int(profile.get("pveWins", 0)) + 1
	var coins := 110 if victory else maxi(20, final_round * 8)
	var gems := 18 if victory else (6 if final_round >= 6 else 2)
	profile["goldCoins"] = get_gold_coins() + coins
	profile["gems"] = get_gems() + gems
	var chests: Array = get_chests().duplicate(true)
	if chests.size() < 4 and (victory or final_round >= 3):
		var ctype := "heroic" if victory else ("ranked" if final_round >= 8 else "supply")
		var meta: Dictionary = CHEST_META[ctype]
		chests.append({
			"id": "local_%d_%d" % [get_server_now_ms(), randi() % 999],
			"type": ctype,
			"name": String(meta["name"]),
			"unlockAtMs": 0,
			"durationMs": int(meta["duration_sec"]) * 1000,
			"instantGems": int(meta["instant_gems"]),
			"ready": false,
		})
	profile["chests"] = chests
	_save_cache()
	profile_updated.emit(profile)


# ==================== LEADERBOARD & LIVE RANKED PvP ====================

func fetch_leaderboard() -> void:
	_enqueue_request("GET", "/api/leaderboard", {}, false, "leaderboard")


func join_ranked_queue(board_snapshot: Array = []) -> void:
	if not is_signed_in:
		status_message.emit("Sign in with Google to enter Live Ranked PvP!", true)
		ranked_queue_status.emit("auth_required", 0, {})
		return
	_queue_started_ms = get_server_now_ms()
	_queue_polling = true
	_queue_poll_timer = 1.6
	ranked_queue_status.emit("searching", 0, {})
	_enqueue_request("POST", "/api/ranked/queue", {
		"platform": get_platform_name(),
		"boardSnapshot": board_snapshot,
	}, true, "ranked_queue_join")


func leave_ranked_queue() -> void:
	_queue_polling = false
	if is_signed_in:
		_enqueue_request("DELETE", "/api/ranked/queue", {}, true, "ranked_queue_leave")
	ranked_queue_status.emit("idle", 0, {})


func _poll_ranked_queue() -> void:
	_enqueue_request("GET", "/api/ranked/queue/status", {}, true, "ranked_queue_poll")


func submit_ranked_board(match_id: String, round_num: int, board_snapshot: Array) -> void:
	_enqueue_request("POST", "/api/ranked/match/%s/board" % match_id, {
		"round": round_num,
		"board": board_snapshot,
	}, true, "ranked_board")


func poll_ranked_match(match_id: String) -> void:
	_enqueue_request("GET", "/api/ranked/match/%s" % match_id, {}, true, "ranked_match_poll")


func submit_ranked_round_result(match_id: String, round_num: int, won: bool, surviving_enemies: int) -> void:
	_enqueue_request("POST", "/api/ranked/match/%s/round-result" % match_id, {
		"round": round_num,
		"won": won,
		"survivingEnemies": surviving_enemies,
	}, true, "ranked_round_result")


# ==================== HTTP QUEUE & TOKEN STORAGE ====================

func _enqueue_request(method: String, path: String, body_dict: Dictionary, needs_auth: bool, tag: String) -> void:
	var headers: Array[String] = ["Content-Type: application/json"]
	if needs_auth and not id_token.is_empty():
		headers.append("Authorization: Bearer " + id_token)
	var body_str := JSON.stringify(body_dict) if method != "GET" and method != "DELETE" else ""
	_req_queue.append({
		"method": method,
		"url": BACKEND_URL + path,
		"headers": headers,
		"body": body_str,
		"tag": tag,
		"meta": {},
	})
	_pump_queue()


func _enqueue_full_url(method: String, url: String, body_dict: Dictionary, tag: String) -> void:
	_req_queue.append({
		"method": method,
		"url": url,
		"headers": ["Content-Type: application/json"],
		"body": JSON.stringify(body_dict),
		"tag": tag,
		"meta": {},
	})
	_pump_queue()


func _enqueue_raw(method: String, url: String, headers: Array, body_str: String, tag: String, meta: Dictionary) -> void:
	_req_queue.append({
		"method": method,
		"url": url,
		"headers": headers,
		"body": body_str,
		"tag": tag,
		"meta": meta,
	})
	_pump_queue()


func _pump_queue() -> void:
	if _req_busy or _req_queue.is_empty():
		return
	_active_req = _req_queue.pop_front()
	_req_busy = true
	var m_str := String(_active_req["method"])
	var method_enum := HTTPClient.METHOD_GET
	if m_str == "POST":
		method_enum = HTTPClient.METHOD_POST
	elif m_str == "PUT":
		method_enum = HTTPClient.METHOD_PUT
	elif m_str == "DELETE":
		method_enum = HTTPClient.METHOD_DELETE
	var hdrs := PackedStringArray(_active_req["headers"])
	var err := _http.request(String(_active_req["url"]), hdrs, method_enum, String(_active_req["body"]))
	if err != OK:
		_req_busy = false
		_active_req = {}
		_pump_queue()


func _on_http_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var req := _active_req
	_req_busy = false
	_active_req = {}
	var tag := String(req.get("tag", ""))
	var raw_text := body.get_string_from_utf8()
	var parsed = JSON.parse_string(raw_text)
	var data: Dictionary = parsed if parsed is Dictionary else {}

	is_syncing = false

	if result != HTTPRequest.RESULT_SUCCESS:
		if tag == "fetch_profile" or tag == "push_profile":
			last_sync_label = "Offline"
		elif tag == "device_start":
			status_message.emit("Unable to reach server. Check connection.", true)
		_pump_queue()
		return

	if response_code == 401 and is_signed_in and tag != "token_refresh":
		refresh_auth_token(tag)
		_pump_queue()
		return

	if response_code >= 400:
		var err_msg := String(data.get("error", "Request failed (%d)" % response_code))
		if tag in ["chest_open", "chest_start", "unit_unlock", "ranked_queue_join", "device_start"]:
			status_message.emit(err_msg, true)
		if tag == "ranked_queue_join":
			_queue_polling = false
			ranked_queue_status.emit("error", 0, {})
		_pump_queue()
		return

	match tag:
		"device_start":
			pending_link_code = String(data.get("code", ""))
			pending_link_url = String(data.get("linkUrl", ""))
			_link_polling = not pending_link_code.is_empty()
			_link_poll_timer = 2.0
			device_link_started.emit(pending_link_code, pending_link_url)

		"device_poll":
			var st := String(data.get("status", "pending"))
			if st == "approved":
				_link_polling = false
				var ctok := String(data.get("customToken", ""))
				var key := String(data.get("apiKey", ""))
				uid = String(data.get("uid", ""))
				if not ctok.is_empty() and not key.is_empty():
					_exchange_custom_token(ctok, key)
			elif st == "expired":
				_link_polling = false
				device_link_finished.emit(false, "Code expired. Try again.")

		"token_exchange":
			id_token = String(data.get("idToken", ""))
			refresh_token = String(data.get("refreshToken", ""))
			uid = String(data.get("localId", uid))
			var exp_sec := int(String(data.get("expiresIn", "3600")))
			expires_at_ms = get_server_now_ms() + exp_sec * 1000
			is_signed_in = not id_token.is_empty()
			_save_session()
			auth_changed.emit(is_signed_in, profile)
			device_link_finished.emit(is_signed_in, "Connected & Syncing!")
			refresh_and_sync_profile()

		"token_refresh":
			var new_tok := String(data.get("id_token", ""))
			if not new_tok.is_empty():
				id_token = new_tok
				refresh_token = String(data.get("refresh_token", refresh_token))
				var exp_s := int(String(data.get("expires_in", "3600")))
				expires_at_ms = get_server_now_ms() + exp_s * 1000
				_save_session()
				var after := String(req.get("meta", {}).get("after", ""))
				if after == "fetch_profile":
					refresh_and_sync_profile()
				elif after == "push_profile":
					push_local_profile_to_cloud()

		"fetch_profile", "push_profile", "chest_start", "unit_unlock":
			if data.has("profile") and data["profile"] is Dictionary:
				_apply_remote_profile(data["profile"])
			if tag == "unit_unlock" and data.has("unlockedUnitId"):
				var uname := String(GameData.get_unit(String(data["unlockedUnitId"])).get("name", ""))
				status_message.emit("Unlocked %s!" % uname, false)

		"chest_open":
			if data.has("profile") and data["profile"] is Dictionary:
				_apply_remote_profile(data["profile"])
			if data.has("rewards") and data["rewards"] is Dictionary:
				chest_reward_received.emit(data["rewards"])

		"pve_result":
			if data.has("profile") and data["profile"] is Dictionary:
				_apply_remote_profile(data["profile"])
			if data.has("rewards") and data["rewards"] is Dictionary:
				var r: Dictionary = data["rewards"]
				var chest_note := ""
				if r.get("chest") is Dictionary:
					chest_note = " + %s!" % String(r["chest"].get("name", "Chest"))
				status_message.emit("Campaign Rewards: +%d Coins, +%d Gems%s" % [int(r.get("coins", 0)), int(r.get("gems", 0)), chest_note], false)

		"leaderboard":
			var entries = data.get("entries", [])
			if entries is Array:
				leaderboard = entries
				leaderboard_loaded.emit(leaderboard)

		"ranked_queue_join", "ranked_queue_poll":
			var qst := String(data.get("status", "waiting"))
			var waited_sec := int((get_server_now_ms() - _queue_started_ms) / 1000.0)
			if qst == "matched" and data.get("match") is Dictionary:
				_queue_polling = false
				active_ranked_match = data["match"]
				ranked_queue_status.emit("matched", waited_sec, active_ranked_match)
			else:
				ranked_queue_status.emit("searching", waited_sec, {})

		"ranked_board", "ranked_match_poll":
			if data.get("match") is Dictionary:
				active_ranked_match = data["match"]
				ranked_match_updated.emit(active_ranked_match)

		"ranked_round_result":
			if data.get("match") is Dictionary:
				active_ranked_match = data["match"]
			if data.has("profile") and data["profile"] is Dictionary:
				_apply_remote_profile(data["profile"])
			ranked_match_updated.emit(active_ranked_match)
			if data.has("rewards") and data["rewards"] is Dictionary:
				var rr: Dictionary = data["rewards"]
				var ed := int(rr.get("eloDelta", 0))
				var ed_str := ("+%d" % ed) if ed >= 0 else str(ed)
				status_message.emit("Ranked Reward: %s ELO, +%d Coins, +%d Gems" % [ed_str, int(rr.get("coins", 0)), int(rr.get("gems", 0))], false)

	_pump_queue()


func _is_token_expiring() -> bool:
	return get_server_now_ms() >= (expires_at_ms - 60000)


func _save_session() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("auth", "id_token", id_token)
	cfg.set_value("auth", "refresh_token", refresh_token)
	cfg.set_value("auth", "api_key", api_key)
	cfg.set_value("auth", "uid", uid)
	cfg.set_value("auth", "expires_at_ms", expires_at_ms)
	cfg.save(SESSION_PATH)


func _load_session() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SESSION_PATH) != OK:
		return
	id_token = String(cfg.get_value("auth", "id_token", ""))
	refresh_token = String(cfg.get_value("auth", "refresh_token", ""))
	api_key = String(cfg.get_value("auth", "api_key", ""))
	uid = String(cfg.get_value("auth", "uid", ""))
	expires_at_ms = int(cfg.get_value("auth", "expires_at_ms", 0))
	is_signed_in = not refresh_token.is_empty() and not api_key.is_empty()
	if is_signed_in:
		last_sync_label = "Connecting..."


func _save_cache() -> void:
	var f := FileAccess.open(CACHE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(profile, "\t"))
	f.close()


func _load_cache_or_default() -> void:
	if FileAccess.file_exists(CACHE_PATH):
		var f := FileAccess.open(CACHE_PATH, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary and parsed.has("unlockedUnits"):
				profile = parsed
				return
	profile = _make_default_local_profile()
