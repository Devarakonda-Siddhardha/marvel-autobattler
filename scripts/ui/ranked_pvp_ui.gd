class_name RankedPvPUI
extends ColorRect

## Responsive Live Ranked Cross-Platform PvP Lobby (PC vs MOBILE) & Global Leaderboard modal.

signal closed()
signal request_open_profile()

const BG_NAVY := Color(0.055, 0.085, 0.155, 0.98)
const BG_CARD := Color(0.085, 0.125, 0.22, 0.96)
const GOLD := Color(1.0, 0.84, 0.22)
const CYAN := Color(0.32, 0.84, 1.0)
const GREEN := Color(0.28, 0.92, 0.56)
const PURPLE := Color(0.76, 0.52, 1.0)
const RED := Color(0.95, 0.28, 0.30)

var _tab_match_btn: Button
var _tab_lb_btn: Button
var _match_view: VBoxContainer
var _lb_view: ScrollContainer
var _lb_list: VBoxContainer

var _my_rank_lbl: Label
var _queue_status_lbl: Label
var _find_btn: Button
var _cancel_btn: Button
var _vs_card: PanelContainer
var _vs_lbl: Label
var _launch_timer: float = 0.0
var _pending_match: Dictionary = {}
var _title_font: Font = null


func _get_title_font() -> Font:
	if _title_font != null:
		return _title_font
	if ResourceLoader.exists("res://assets/fonts/title_bold.ttf"):
		var fv := FontVariation.new()
		fv.base_font = load("res://assets/fonts/title_bold.ttf") as Font
		if ResourceLoader.exists("res://assets/fonts/ui_body.ttf"):
			fv.fallbacks = [load("res://assets/fonts/ui_body.ttf") as Font]
		_title_font = fv
	return _title_font


func _apply_title(ctrl: Control) -> void:
	var tf := _get_title_font()
	if tf != null:
		ctrl.add_theme_font_override("font", tf)


func _style(bg: Color, border: Color, bw: int = 2, r: int = 10, ph: int = 14, pv: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(r)
	sb.content_margin_left = ph
	sb.content_margin_right = ph
	sb.content_margin_top = pv
	sb.content_margin_bottom = pv
	return sb


func _style_btn(btn: Button, bg: Color, border: Color, fs: int = 16) -> void:
	btn.add_theme_font_size_override("font_size", maxi(16, fs))
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_stylebox_override("normal", _style(bg, border, 2, 10, 14, 8))
	btn.add_theme_stylebox_override("hover", _style(bg.lightened(0.12), border.lightened(0.12), 2, 10, 14, 8))
	btn.add_theme_stylebox_override("pressed", _style(bg.darkened(0.15), border, 2, 10, 14, 8))


func _ready() -> void:
	visible = false
	color = Color(0.02, 0.04, 0.09, 0.90)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	var cc := get_node_or_null("/root/CloudClient")
	if cc != null:
		cc.leaderboard_loaded.connect(_render_leaderboard)
		cc.ranked_queue_status.connect(_on_queue_status)
		cc.profile_updated.connect(func(_p): if visible: _refresh_rank_card())


func _process(delta: float) -> void:
	if _launch_timer > 0.0:
		_launch_timer -= delta
		if _launch_timer <= 0.0 and not _pending_match.is_empty():
			var m := _pending_match
			_pending_match = {}
			visible = false
			if GameManager != null and GameManager.has_method("start_ranked_match"):
				GameManager.start_ranked_match(m)
			get_tree().change_scene_to_file("res://scenes/battle_arena.tscn")


func open_modal(tab_idx: int = 0) -> void:
	visible = true
	_vs_card.visible = false
	_pending_match = {}
	_launch_timer = 0.0
	_refresh_rank_card()
	_show_tab(tab_idx)
	var cc := get_node_or_null("/root/CloudClient")
	if cc != null:
		cc.fetch_leaderboard()


func _build_ui() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 18
	panel.offset_right = -18
	panel.offset_top = 20
	panel.offset_bottom = -20
	panel.add_theme_stylebox_override("panel", _style(BG_NAVY, GOLD, 3, 14, 16, 14))
	add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	panel.add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root.add_child(header)

	var title := Label.new()
	title.text = "RANKED PvP ARENA (PC vs MOBILE)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_title(title)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", GOLD)
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "CLOSE ✕"
	close_btn.custom_minimum_size = Vector2(118, 42)
	_apply_title(close_btn)
	_style_btn(close_btn, Color(0.65, 0.14, 0.18), Color(1.0, 0.45, 0.4), 16)
	close_btn.pressed.connect(func():
		var cc := get_node_or_null("/root/CloudClient")
		if cc != null:
			cc.leave_ranked_queue()
		visible = false
		closed.emit()
	)
	header.add_child(close_btn)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	root.add_child(tabs)

	_tab_match_btn = Button.new()
	_tab_match_btn.text = "RANKED MATCH"
	_tab_match_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_match_btn.custom_minimum_size = Vector2(0, 44)
	_apply_title(_tab_match_btn)
	_tab_match_btn.pressed.connect(_show_tab.bind(0))
	tabs.add_child(_tab_match_btn)

	_tab_lb_btn = Button.new()
	_tab_lb_btn.text = "GLOBAL LEADERBOARD"
	_tab_lb_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_lb_btn.custom_minimum_size = Vector2(0, 44)
	_apply_title(_tab_lb_btn)
	_tab_lb_btn.pressed.connect(_show_tab.bind(1))
	tabs.add_child(_tab_lb_btn)

	# Tab 0: Ranked Matchmaking
	_match_view = VBoxContainer.new()
	_match_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_match_view.alignment = BoxContainer.ALIGNMENT_CENTER
	_match_view.add_theme_constant_override("separation", 14)
	root.add_child(_match_view)

	var rank_card := PanelContainer.new()
	rank_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rank_card.custom_minimum_size = Vector2(460, 120)
	rank_card.add_theme_stylebox_override("panel", _style(BG_CARD, CYAN, 2, 12, 18, 14))
	_match_view.add_child(rank_card)

	var rvb := VBoxContainer.new()
	rvb.alignment = BoxContainer.ALIGNMENT_CENTER
	rvb.add_theme_constant_override("separation", 6)
	rank_card.add_child(rvb)

	_my_rank_lbl = Label.new()
	_my_rank_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_title(_my_rank_lbl)
	_my_rank_lbl.add_theme_font_size_override("font_size", 24)
	_my_rank_lbl.add_theme_color_override("font_color", GOLD)
	rvb.add_child(_my_rank_lbl)

	var rule_lbl := Label.new()
	rule_lbl.text = "5-Round Cross-Platform Duel • First to 3 Wins • Ranked Chest & ELO!"
	rule_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rule_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule_lbl.add_theme_font_size_override("font_size", 16)
	rule_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 1.0))
	rvb.add_child(rule_lbl)

	_queue_status_lbl = Label.new()
	_queue_status_lbl.text = "Ready to battle players on Desktop & Android."
	_queue_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_queue_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_queue_status_lbl.add_theme_font_size_override("font_size", 18)
	_queue_status_lbl.add_theme_color_override("font_color", CYAN)
	_match_view.add_child(_queue_status_lbl)

	var qrow := HBoxContainer.new()
	qrow.alignment = BoxContainer.ALIGNMENT_CENTER
	qrow.add_theme_constant_override("separation", 14)
	_match_view.add_child(qrow)

	_find_btn = Button.new()
	_find_btn.text = "⚔  FIND RANKED MATCH"
	_find_btn.custom_minimum_size = Vector2(310, 56)
	_apply_title(_find_btn)
	_style_btn(_find_btn, Color(0.78, 0.14, 0.18), GOLD, 20)
	_find_btn.pressed.connect(_on_find_pressed)
	qrow.add_child(_find_btn)

	_cancel_btn = Button.new()
	_cancel_btn.visible = false
	_cancel_btn.text = "CANCEL"
	_cancel_btn.custom_minimum_size = Vector2(150, 56)
	_apply_title(_cancel_btn)
	_style_btn(_cancel_btn, Color(0.24, 0.16, 0.22), RED, 18)
	_cancel_btn.pressed.connect(func():
		var cc := get_node_or_null("/root/CloudClient")
		if cc != null:
			cc.leave_ranked_queue()
	)
	qrow.add_child(_cancel_btn)

	_vs_card = PanelContainer.new()
	_vs_card.visible = false
	_vs_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_vs_card.custom_minimum_size = Vector2(460, 100)
	_vs_card.add_theme_stylebox_override("panel", _style(Color(0.14, 0.10, 0.26, 0.98), GOLD, 3, 14, 18, 14))
	_match_view.add_child(_vs_card)

	_vs_lbl = Label.new()
	_vs_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vs_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_vs_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_title(_vs_lbl)
	_vs_lbl.add_theme_font_size_override("font_size", 22)
	_vs_lbl.add_theme_color_override("font_color", GREEN)
	_vs_card.add_child(_vs_lbl)

	# Tab 1: Global Leaderboard
	_lb_view = ScrollContainer.new()
	_lb_view.visible = false
	_lb_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lb_view.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(_lb_view)

	_lb_list = VBoxContainer.new()
	_lb_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lb_list.add_theme_constant_override("separation", 8)
	_lb_view.add_child(_lb_list)


func _show_tab(idx: int) -> void:
	_match_view.visible = (idx == 0)
	_lb_view.visible = (idx == 1)
	if idx == 0:
		_style_btn(_tab_match_btn, Color(0.16, 0.36, 0.62), CYAN, 16)
		_style_btn(_tab_lb_btn, Color(0.10, 0.14, 0.24), Color(0.35, 0.45, 0.62), 16)
	else:
		_style_btn(_tab_match_btn, Color(0.10, 0.14, 0.24), Color(0.35, 0.45, 0.62), 16)
		_style_btn(_tab_lb_btn, Color(0.16, 0.36, 0.62), CYAN, 16)
		var cc := get_node_or_null("/root/CloudClient")
		if cc != null:
			cc.fetch_leaderboard()


func _refresh_rank_card() -> void:
	var cc := get_node_or_null("/root/CloudClient")
	if cc == null:
		return
	var elo: int = cc.get_elo()
	var tier: String = cc.get_rank_tier()
	_my_rank_lbl.text = "%s • %d ELO [%s]" % [tier, elo, cc.get_platform_badge()]


func _on_find_pressed() -> void:
	var cc := get_node_or_null("/root/CloudClient")
	if cc == null:
		return
	if not cc.is_signed_in:
		visible = false
		request_open_profile.emit()
		return
	cc.join_ranked_queue()


func _on_queue_status(st: String, waited_sec: int, match_data: Dictionary) -> void:
	if not visible:
		return
	match st:
		"searching":
			_find_btn.disabled = true
			_cancel_btn.visible = true
			_vs_card.visible = false
			_queue_status_lbl.text = "Searching cross-platform ranked opponents... (%ds)" % waited_sec
			_queue_status_lbl.add_theme_color_override("font_color", GOLD)
		"matched":
			_find_btn.disabled = true
			_cancel_btn.visible = false
			_pending_match = match_data
			var cc := get_node_or_null("/root/CloudClient")
			var my_uid := String(cc.uid) if cc else ""
			var pa: Dictionary = match_data.get("playerA", {})
			var pb: Dictionary = match_data.get("playerB", {})
			var opp := pb if String(pa.get("uid", "")) == my_uid else pa
			var me := pa if String(pa.get("uid", "")) == my_uid else pb
			var me_plat := "MOBILE" if String(me.get("platform", "")) == "mobile" else "PC"
			var opp_plat := "MOBILE" if String(opp.get("platform", "")) == "mobile" else "PC"
			_queue_status_lbl.text = "MATCH FOUND! Launching Arena..."
			_queue_status_lbl.add_theme_color_override("font_color", GREEN)
			_vs_lbl.text = "%s [%s]  VS  %s [%s]\n(%d ELO • %s)" % [
				String(me.get("name", "You")), me_plat,
				String(opp.get("name", "Opponent")), opp_plat,
				int(opp.get("elo", 1000)), String(opp.get("rankTier", "Bronze")),
			]
			_vs_card.visible = true
			_launch_timer = 1.6
		"auth_required":
			_find_btn.disabled = false
			_cancel_btn.visible = false
			_queue_status_lbl.text = "Sign in with Google in Profile to play Ranked PvP."
			_queue_status_lbl.add_theme_color_override("font_color", RED)
		_:
			_find_btn.disabled = false
			_cancel_btn.visible = false
			_queue_status_lbl.text = "Ready to battle players on Desktop & Android."
			_queue_status_lbl.add_theme_color_override("font_color", CYAN)


func _render_leaderboard(entries: Array) -> void:
	if _lb_list == null:
		return
	for ch in _lb_list.get_children():
		ch.queue_free()
	if entries.is_empty():
		var e_lbl := Label.new()
		e_lbl.text = "No ranked players yet — play a match to claim #1!"
		e_lbl.add_theme_font_size_override("font_size", 18)
		_lb_list.add_child(e_lbl)
		return

	for i in range(entries.size()):
		var entry = entries[i]
		if not (entry is Dictionary):
			continue
		var row := PanelContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var border := GOLD if i == 0 else (CYAN if i < 3 else Color(0.24, 0.34, 0.52))
		row.add_theme_stylebox_override("panel", _style(BG_CARD, border, 2 if i < 3 else 1, 10, 14, 10))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row.add_child(hb)

		var rk := Label.new()
		rk.text = "#%d" % (i + 1)
		rk.custom_minimum_size = Vector2(46, 0)
		_apply_title(rk)
		rk.add_theme_font_size_override("font_size", 18)
		rk.add_theme_color_override("font_color", GOLD if i == 0 else Color.WHITE)
		hb.add_child(rk)

		var nm := Label.new()
		nm.text = String(entry.get("displayName", "Commander"))
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		_apply_title(nm)
		nm.add_theme_font_size_override("font_size", 17)
		hb.add_child(nm)

		var plat_str := "MOBILE" if String(entry.get("platform", "")) == "mobile" else "PC"
		var pl := Label.new()
		pl.text = "[%s]" % plat_str
		pl.add_theme_font_size_override("font_size", 16)
		pl.add_theme_color_override("font_color", PURPLE if plat_str == "MOBILE" else CYAN)
		hb.add_child(pl)

		var elo_lbl := Label.new()
		elo_lbl.text = "%s • %d" % [String(entry.get("rankTier", "Bronze")), int(entry.get("elo", 1000))]
		_apply_title(elo_lbl)
		elo_lbl.add_theme_font_size_override("font_size", 16)
		elo_lbl.add_theme_color_override("font_color", GOLD)
		hb.add_child(elo_lbl)

		var wl := Label.new()
		wl.text = "%dW-%dL" % [int(entry.get("wins", 0)), int(entry.get("losses", 0))]
		wl.add_theme_font_size_override("font_size", 16)
		wl.add_theme_color_override("font_color", Color(0.82, 0.90, 1.0))
		hb.add_child(wl)

		_lb_list.add_child(row)
