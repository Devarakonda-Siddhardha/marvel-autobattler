class_name ProfileUI
extends ColorRect

## Responsive Commander Profile, Stats & Cross-Device Google Sign-In Link modal.

signal closed()

const BG_NAVY := Color(0.055, 0.085, 0.155, 0.98)
const BG_CARD := Color(0.085, 0.125, 0.22, 0.96)
const GOLD := Color(1.0, 0.84, 0.22)
const CYAN := Color(0.32, 0.84, 1.0)
const GREEN := Color(0.28, 0.92, 0.56)
const RED := Color(0.95, 0.30, 0.32)

var _name_edit: LineEdit
var _sync_status_lbl: Label
var _rank_lbl: Label
var _platform_lbl: Label
var _stats_grid: GridContainer
var _emblem_preview: TextureRect
var _link_card: PanelContainer
var _link_code_lbl: Label
var _link_btn: Button
var _open_browser_btn: Button
var _link_hint_lbl: Label
var _signed_in_row: HBoxContainer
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


func _style(bg: Color, border: Color, bw: int = 2, r: int = 10, ph: int = 12, pv: int = 8) -> StyleBoxFlat:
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
	_connect_signals()
	refresh()


func open_modal() -> void:
	visible = true
	refresh()


func _connect_signals() -> void:
	var cc := get_node_or_null("/root/CloudClient")
	if cc != null:
		cc.profile_updated.connect(func(_p): refresh())
		cc.auth_changed.connect(func(_s, _p): refresh())
		cc.device_link_started.connect(_on_link_started)
		cc.device_link_finished.connect(_on_link_finished)
	if get_viewport() != null:
		get_viewport().size_changed.connect(_update_layout)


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
	title.text = "COMMANDER PROFILE & SYNC"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_title(title)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", GOLD)
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "CLOSE ✕"
	close_btn.custom_minimum_size = Vector2(120, 42)
	_apply_title(close_btn)
	_style_btn(close_btn, Color(0.65, 0.14, 0.18), Color(1.0, 0.45, 0.4), 16)
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	header.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	scroll.add_child(body)

	# Commander Identity Card
	var id_card := PanelContainer.new()
	id_card.add_theme_stylebox_override("panel", _style(BG_CARD, CYAN, 2, 12, 14, 12))
	body.add_child(id_card)

	var id_row := HBoxContainer.new()
	id_row.add_theme_constant_override("separation", 14)
	id_card.add_child(id_row)

	_emblem_preview = TextureRect.new()
	_emblem_preview.custom_minimum_size = Vector2(68, 68)
	_emblem_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_emblem_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	id_row.add_child(_emblem_preview)

	var id_info := VBoxContainer.new()
	id_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_info.add_theme_constant_override("separation", 6)
	id_row.add_child(id_info)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	id_info.add_child(name_row)

	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Commander Name"
	_name_edit.max_length = 24
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.add_theme_font_size_override("font_size", 18)
	name_row.add_child(_name_edit)

	var save_name_btn := Button.new()
	save_name_btn.text = "SAVE"
	save_name_btn.custom_minimum_size = Vector2(88, 40)
	_apply_title(save_name_btn)
	_style_btn(save_name_btn, Color(0.14, 0.42, 0.24), GREEN, 16)
	save_name_btn.pressed.connect(_on_save_name)
	name_row.add_child(save_name_btn)

	var badges := HBoxContainer.new()
	badges.add_theme_constant_override("separation", 10)
	id_info.add_child(badges)

	_rank_lbl = Label.new()
	_apply_title(_rank_lbl)
	_rank_lbl.add_theme_font_size_override("font_size", 16)
	_rank_lbl.add_theme_color_override("font_color", GOLD)
	badges.add_child(_rank_lbl)

	_platform_lbl = Label.new()
	_platform_lbl.add_theme_font_size_override("font_size", 16)
	_platform_lbl.add_theme_color_override("font_color", CYAN)
	badges.add_child(_platform_lbl)

	_sync_status_lbl = Label.new()
	_sync_status_lbl.add_theme_font_size_override("font_size", 16)
	_sync_status_lbl.add_theme_color_override("font_color", GREEN)
	badges.add_child(_sync_status_lbl)

	# Google Sign-In Device Link Card
	_link_card = PanelContainer.new()
	_link_card.add_theme_stylebox_override("panel", _style(Color(0.08, 0.14, 0.28, 0.96), GOLD, 2, 12, 14, 12))
	body.add_child(_link_card)

	var link_box := VBoxContainer.new()
	link_box.add_theme_constant_override("separation", 8)
	_link_card.add_child(link_box)

	var link_title := Label.new()
	link_title.text = "SIGN IN WITH GOOGLE (SYNC PC & MOBILE)"
	_apply_title(link_title)
	link_title.add_theme_font_size_override("font_size", 18)
	link_title.add_theme_color_override("font_color", GOLD)
	link_box.add_child(link_title)

	_link_hint_lbl = Label.new()
	_link_hint_lbl.text = "Link your Google account to sync decks, heroes, chests, currencies, and live ranked matches across Desktop and Android."
	_link_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_link_hint_lbl.add_theme_font_size_override("font_size", 16)
	_link_hint_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 1.0))
	link_box.add_child(_link_hint_lbl)

	_link_code_lbl = Label.new()
	_link_code_lbl.visible = false
	_link_code_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_title(_link_code_lbl)
	_link_code_lbl.add_theme_font_size_override("font_size", 32)
	_link_code_lbl.add_theme_color_override("font_color", GOLD)
	link_box.add_child(_link_code_lbl)

	var link_btns := HBoxContainer.new()
	link_btns.add_theme_constant_override("separation", 10)
	link_box.add_child(link_btns)

	_link_btn = Button.new()
	_link_btn.text = "LINK GOOGLE ACCOUNT"
	_link_btn.custom_minimum_size = Vector2(220, 44)
	_apply_title(_link_btn)
	_style_btn(_link_btn, Color(0.76, 0.14, 0.18), GOLD, 16)
	_link_btn.pressed.connect(_on_start_link)
	link_btns.add_child(_link_btn)

	_open_browser_btn = Button.new()
	_open_browser_btn.visible = false
	_open_browser_btn.text = "OPEN BROWSER"
	_open_browser_btn.custom_minimum_size = Vector2(180, 44)
	_apply_title(_open_browser_btn)
	_style_btn(_open_browser_btn, Color(0.12, 0.34, 0.56), CYAN, 16)
	_open_browser_btn.pressed.connect(_on_open_link_browser)
	link_btns.add_child(_open_browser_btn)

	_signed_in_row = HBoxContainer.new()
	_signed_in_row.visible = false
	_signed_in_row.add_theme_constant_override("separation", 10)
	link_box.add_child(_signed_in_row)

	var sync_now_btn := Button.new()
	sync_now_btn.text = "SYNC NOW"
	sync_now_btn.custom_minimum_size = Vector2(140, 42)
	_apply_title(sync_now_btn)
	_style_btn(sync_now_btn, Color(0.12, 0.38, 0.56), CYAN, 16)
	sync_now_btn.pressed.connect(func():
		var cc := get_node_or_null("/root/CloudClient")
		if cc != null:
			cc.push_local_profile_to_cloud()
			cc.refresh_and_sync_profile()
	)
	_signed_in_row.add_child(sync_now_btn)

	var sign_out_btn := Button.new()
	sign_out_btn.text = "SIGN OUT"
	sign_out_btn.custom_minimum_size = Vector2(140, 42)
	_apply_title(sign_out_btn)
	_style_btn(sign_out_btn, Color(0.28, 0.14, 0.18), RED, 16)
	sign_out_btn.pressed.connect(func():
		var cc := get_node_or_null("/root/CloudClient")
		if cc != null:
			cc.sign_out()
	)
	_signed_in_row.add_child(sign_out_btn)

	# Career Stats Grid
	var stats_lbl := Label.new()
	stats_lbl.text = "CAREER STATS"
	_apply_title(stats_lbl)
	stats_lbl.add_theme_font_size_override("font_size", 18)
	stats_lbl.add_theme_color_override("font_color", GOLD)
	body.add_child(stats_lbl)

	_stats_grid = GridContainer.new()
	_stats_grid.columns = 4
	_stats_grid.add_theme_constant_override("h_separation", 10)
	_stats_grid.add_theme_constant_override("v_separation", 10)
	body.add_child(_stats_grid)
	_update_layout()


func _update_layout() -> void:
	if _stats_grid == null or get_viewport() == null:
		return
	var w := get_viewport().get_visible_rect().size.x
	_stats_grid.columns = 4 if w >= 920.0 else 2


func _add_stat_box(label_txt: String, value_txt: String, col: Color = Color.WHITE) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _style(BG_CARD, Color(0.22, 0.30, 0.48), 1, 10, 12, 10))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	card.add_child(vb)

	var l1 := Label.new()
	l1.text = label_txt
	l1.add_theme_font_size_override("font_size", 16)
	l1.add_theme_color_override("font_color", Color(0.68, 0.78, 0.94))
	vb.add_child(l1)

	var l2 := Label.new()
	l2.text = value_txt
	_apply_title(l2)
	l2.add_theme_font_size_override("font_size", 22)
	l2.add_theme_color_override("font_color", col)
	vb.add_child(l2)
	_stats_grid.add_child(card)


func refresh() -> void:
	var dm := get_node_or_null("/root/DeckManager")
	var cc := get_node_or_null("/root/CloudClient")
	if _name_edit == null:
		return

	if dm != null:
		_name_edit.text = String(dm.commander_name)
		var em_path := "res://assets/ui/icons/%s.png" % String(dm.commander_emblem)
		if ResourceLoader.exists(em_path):
			_emblem_preview.texture = load(em_path)

	var elo := int(cc.get_elo()) if cc else 1000
	var tier := String(cc.get_rank_tier()) if cc else "Bronze"
	var tier_info: Dictionary = GameData.get_rank_tier_info(elo) if GameData else {"color": GOLD}
	_rank_lbl.text = "%s • %d ELO" % [tier, elo]
	_rank_lbl.add_theme_color_override("font_color", tier_info.get("color", GOLD))
	_platform_lbl.text = "[%s]" % (cc.get_platform_badge() if cc else "PC")

	var signed_in := bool(cc.is_signed_in) if cc else false
	_sync_status_lbl.text = "● SYNCED" if signed_in else "○ LOCAL"
	_sync_status_lbl.add_theme_color_override("font_color", GREEN if signed_in else Color(0.85, 0.72, 0.42))

	_link_btn.visible = not signed_in
	_signed_in_row.visible = signed_in
	if signed_in:
		_link_code_lbl.visible = false
		_open_browser_btn.visible = false
		_link_hint_lbl.text = "Signed in with Google! Your profile, decks, heroes, chests, and ranked MMR stay synced across PC & Android."

	for ch in _stats_grid.get_children():
		ch.queue_free()

	var p: Dictionary = cc.profile if cc else {}
	var wins := int(p.get("wins", 0))
	var losses := int(p.get("losses", 0))
	var wr := int(round((float(wins) / maxf(1.0, float(wins + losses))) * 100.0)) if (wins + losses) > 0 else 0
	var unlocked_cnt: int = int(cc.get_unlocked_units().size()) if cc else 18
	var total_heroes := GameData.get_shop_unit_ids().size() if GameData else 30

	_add_stat_box("RANKED ELO", str(elo), GOLD)
	_add_stat_box("RANKED W-L", "%d - %d" % [wins, losses], CYAN)
	_add_stat_box("WIN RATE", "%d%%" % wr, GREEN)
	_add_stat_box("BEST ROUND", "R%d" % int(p.get("bestRound", 0)), Color.WHITE)
	_add_stat_box("COINS", str(int(p.get("goldCoins", 0))), GOLD)
	_add_stat_box("GEMS", str(int(p.get("gems", 0))), Color(0.80, 0.56, 1.0))
	_add_stat_box("COLLECTION", "%d/%d" % [unlocked_cnt, total_heroes], CYAN)
	_add_stat_box("CAMPAIGN WINS", str(int(p.get("pveWins", 0))), GREEN)


func _on_save_name() -> void:
	var dm := get_node_or_null("/root/DeckManager")
	if dm == null:
		return
	var clean := _name_edit.text.strip_edges()
	if clean.is_empty():
		return
	dm.commander_name = clean
	dm.save_customization()
	refresh()


func _on_start_link() -> void:
	var cc := get_node_or_null("/root/CloudClient")
	if cc == null:
		return
	_link_btn.disabled = true
	_link_hint_lbl.text = "Generating sign-in code..."
	cc.start_device_link()


func _on_link_started(code: String, link_url: String) -> void:
	_link_btn.disabled = false
	_link_code_lbl.text = code
	_link_code_lbl.visible = true
	_open_browser_btn.visible = true
	_link_hint_lbl.text = "Open the link below, sign in with Google, and approve code %s:" % code
	OS.shell_open(link_url)


func _on_open_link_browser() -> void:
	var cc := get_node_or_null("/root/CloudClient")
	if cc != null and not String(cc.pending_link_url).is_empty():
		OS.shell_open(String(cc.pending_link_url))


func _on_link_finished(success: bool, msg: String) -> void:
	_link_btn.disabled = false
	_link_hint_lbl.text = msg
	if success:
		_link_code_lbl.visible = false
		_open_browser_btn.visible = false
	refresh()
