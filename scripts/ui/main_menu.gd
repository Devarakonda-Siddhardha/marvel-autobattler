extends Control

## Bold Main Menu with title_bg.png, Play, Decks & Customize modal,
## Roster/Synergy Codex modal, How to Play overlay, and Sound toggle.

var _sound_btn: Button
var _haptics_btn: Button
var _status_pill_btn: Button
var _profile_bar_btn: Button
var _collection_btn: Button
var _subtitle_lbl: Label
var _deck_builder_ui: DeckBuilderUI
var _profile_ui: ProfileUI
var _collection_ui: CollectionUI
var _ranked_ui: RankedPvPUI
var _codex_overlay: ColorRect
var _codex_panel: PanelContainer
var _codex_roster_grid: GridContainer
var _how_to_overlay: ColorRect
var _how_to_panel: PanelContainer
var _codex_roster_scroll: ScrollContainer
var _codex_synergy_scroll: ScrollContainer
var _tab_roster_btn: Button
var _tab_synergy_btn: Button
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


func _apply_title_font(ctrl: Control) -> void:
	var tf := _get_title_font()
	if tf != null:
		ctrl.add_theme_font_override("font", tf)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_connect_signals()
	_sync_status_pill()
	_sync_sound_button()
	_update_responsive_layout()
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_music"):
		am.play_music("menu")


func _connect_signals() -> void:
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_update_responsive_layout):
		get_viewport().size_changed.connect(_update_responsive_layout)
	var dm := get_node_or_null("/root/DeckManager")
	if dm != null:
		if dm.has_signal("deck_changed") and not dm.deck_changed.is_connected(_on_deck_or_style_changed):
			dm.deck_changed.connect(_on_deck_or_style_changed)
		if dm.has_signal("customization_changed") and not dm.customization_changed.is_connected(_sync_status_pill):
			dm.customization_changed.connect(_sync_status_pill)
	var cc := get_node_or_null("/root/CloudClient")
	if cc != null:
		if cc.has_signal("profile_updated") and not cc.profile_updated.is_connected(_on_cloud_updated):
			cc.profile_updated.connect(_on_cloud_updated)
		if cc.has_signal("auth_changed") and not cc.auth_changed.is_connected(_on_auth_changed):
			cc.auth_changed.connect(_on_auth_changed)


func _on_cloud_updated(_profile: Dictionary = {}) -> void:
	_sync_status_pill()


func _on_auth_changed(_signed_in: bool, _profile: Dictionary = {}) -> void:
	_sync_status_pill()


func _on_deck_or_style_changed(_deck_id: String = "") -> void:
	_sync_status_pill()


func _make_style(bg: Color, border: Color, border_w: int = 2, radius: int = 10, pad_h: int = 14, pad_v: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


func _style_btn(btn: Button, bg: Color, border: Color, font_size: int = 20, pad_h: int = 14, pad_v: int = 8) -> void:
	btn.add_theme_font_size_override("font_size", maxi(16, font_size))
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_stylebox_override("normal", _make_style(bg, border, 2, 10, pad_h, pad_v))
	btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.14), border.lightened(0.15), 2, 10, pad_h, pad_v))
	btn.add_theme_stylebox_override("pressed", _make_style(bg.darkened(0.15), border, 2, 10, pad_h, pad_v))


func _build_ui() -> void:
	# Background key art
	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists("res://assets/ui/title_bg.png"):
		bg.texture = load("res://assets/ui/title_bg.png")
	add_child(bg)

	# Dark cinematic vignette overlay for crisp text legibility
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.05, 0.11, 0.56)
	add_child(shade)

	# Top Commander Profile & Cross-Device Sync Bar
	_profile_bar_btn = Button.new()
	_profile_bar_btn.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_profile_bar_btn.offset_left = 14
	_profile_bar_btn.offset_right = -14
	_profile_bar_btn.offset_top = 12
	_profile_bar_btn.offset_bottom = 54
	_profile_bar_btn.text = "Commander • Bronze 1000 • 250 Coins • 100 Gems  |  PROFILE"
	_apply_title_font(_profile_bar_btn)
	_style_btn(_profile_bar_btn, Color(0.06, 0.10, 0.20, 0.90), Color(0.32, 0.82, 1.0, 0.85), 16, 12, 4)
	_profile_bar_btn.pressed.connect(open_profile)
	add_child(_profile_bar_btn)

	# Center layout
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 56
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 8)
	center.add_child(vbox)

	# Comic-book header badge
	var badge_panel := PanelContainer.new()
	badge_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	badge_panel.add_theme_stylebox_override("panel", _make_style(Color(0.84, 0.1, 0.14, 0.96), Color(1.0, 0.85, 0.25), 3, 6, 12, 4))
	vbox.add_child(badge_panel)

	var badge_lbl := Label.new()
	badge_lbl.text = "  MARVEL  3D  TACTICAL  ARENA  "
	_apply_title_font(badge_lbl)
	badge_lbl.add_theme_font_size_override("font_size", 16)
	badge_lbl.add_theme_color_override("font_color", Color.WHITE)
	badge_panel.add_child(badge_lbl)

	# Main Title
	var title := Label.new()
	title.text = "MARVEL\nAUTOBATTLER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_title_font(title)
	title.add_theme_constant_override("line_spacing", -6)
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
	title.add_theme_color_override("font_outline_color", Color(0.12, 0.04, 0.06))
	title.add_theme_constant_override("outline_size", 7)
	vbox.add_child(title)

	var total_heroes := GameData.get_shop_unit_ids().size() if GameData else 30
	_subtitle_lbl = Label.new()
	_subtitle_lbl.text = "%d Marvel Heroes & Villains • Live Ranked PC vs Mobile • Chests" % total_heroes
	_subtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_lbl.custom_minimum_size = Vector2(680, 0)
	_subtitle_lbl.add_theme_font_size_override("font_size", 16)
	_subtitle_lbl.add_theme_color_override("font_color", Color(0.82, 0.92, 1.0))
	_subtitle_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.09))
	_subtitle_lbl.add_theme_constant_override("outline_size", 4)
	vbox.add_child(_subtitle_lbl)

	# Live Active Deck & Theme Status Pill (clickable to open Decks & Customize)
	_status_pill_btn = Button.new()
	_status_pill_btn.text = "Deck: All-Stars (%d)  •  Arena: Helicarrier Deck" % total_heroes
	_status_pill_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_status_pill_btn.custom_minimum_size = Vector2(0, 36)
	_status_pill_btn.tooltip_text = "Click to customize your deck, arena theme, and commander profile"
	_style_btn(_status_pill_btn, Color(0.07, 0.13, 0.24, 0.92), Color(1.0, 0.84, 0.26, 0.9), 16, 14, 4)
	_status_pill_btn.pressed.connect(func(): open_deck_builder(0))
	vbox.add_child(_status_pill_btn)

	# Row 1: Campaign + Live Ranked PvP
	var row_modes := HBoxContainer.new()
	row_modes.alignment = BoxContainer.ALIGNMENT_CENTER
	row_modes.add_theme_constant_override("separation", 12)
	vbox.add_child(row_modes)

	var play_btn := Button.new()
	play_btn.text = "⚔  CAMPAIGN"
	play_btn.custom_minimum_size = Vector2(240, 56)
	_apply_title_font(play_btn)
	_style_btn(play_btn, Color(0.8, 0.13, 0.16, 0.96), Color(1.0, 0.84, 0.22), 20, 14, 6)
	play_btn.pressed.connect(_on_play_pressed)
	row_modes.add_child(play_btn)

	var ranked_btn := Button.new()
	ranked_btn.text = "★  RANKED PvP"
	ranked_btn.custom_minimum_size = Vector2(240, 56)
	_apply_title_font(ranked_btn)
	_style_btn(ranked_btn, Color(0.42, 0.14, 0.62, 0.96), Color(1.0, 0.84, 0.24), 20, 14, 6)
	ranked_btn.pressed.connect(func(): open_ranked(0))
	row_modes.add_child(ranked_btn)

	# Row 2: Collection & Chests + Decks & Customize
	var row_meta := HBoxContainer.new()
	row_meta.alignment = BoxContainer.ALIGNMENT_CENTER
	row_meta.add_theme_constant_override("separation", 12)
	vbox.add_child(row_meta)

	_collection_btn = Button.new()
	_collection_btn.text = "CHESTS & HEROES"
	_collection_btn.custom_minimum_size = Vector2(240, 48)
	_apply_title_font(_collection_btn)
	_style_btn(_collection_btn, Color(0.10, 0.40, 0.24, 0.96), Color(0.32, 0.95, 0.60), 17, 12, 4)
	_collection_btn.pressed.connect(open_collection)
	row_meta.add_child(_collection_btn)

	var decks_btn := Button.new()
	decks_btn.text = "DECKS & STYLE"
	decks_btn.custom_minimum_size = Vector2(240, 48)
	_apply_title_font(decks_btn)
	_style_btn(decks_btn, Color(0.54, 0.34, 0.06, 0.96), Color(1.0, 0.84, 0.24), 17, 12, 4)
	decks_btn.pressed.connect(func(): open_deck_builder(0))
	row_meta.add_child(decks_btn)

	# Row 3: Codex, How To, Sound (+ Vibration on mobile)
	var sub_row := HBoxContainer.new()
	sub_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_row.add_theme_constant_override("separation", 10)
	vbox.add_child(sub_row)

	var codex_btn := Button.new()
	codex_btn.text = "CODEX"
	codex_btn.custom_minimum_size = Vector2(150, 44)
	_apply_title_font(codex_btn)
	_style_btn(codex_btn, Color(0.09, 0.2, 0.36, 0.94), Color(0.3, 0.78, 1.0), 16, 10, 4)
	codex_btn.pressed.connect(_on_open_codex)
	sub_row.add_child(codex_btn)

	var how_btn := Button.new()
	how_btn.text = "HOW TO PLAY"
	how_btn.custom_minimum_size = Vector2(166, 44)
	_apply_title_font(how_btn)
	_style_btn(how_btn, Color(0.14, 0.16, 0.28, 0.94), Color(0.65, 0.72, 0.95), 16, 10, 4)
	how_btn.pressed.connect(_on_open_how_to)
	sub_row.add_child(how_btn)

	_sound_btn = Button.new()
	_sound_btn.text = "SOUND: ON"
	_sound_btn.custom_minimum_size = Vector2(156, 44)
	_apply_title_font(_sound_btn)
	_style_btn(_sound_btn, Color(0.12, 0.22, 0.24, 0.94), Color(0.3, 0.85, 0.65), 16, 10, 4)
	_sound_btn.pressed.connect(_on_toggle_sound)
	sub_row.add_child(_sound_btn)

	if Haptics.is_available():
		_haptics_btn = Button.new()
		_haptics_btn.custom_minimum_size = Vector2(160, 44)
		_apply_title_font(_haptics_btn)
		_style_btn(_haptics_btn, Color(0.2, 0.16, 0.26, 0.94), Color(0.75, 0.55, 1.0), 16, 8, 4)
		_haptics_btn.pressed.connect(_on_toggle_haptics)
		sub_row.add_child(_haptics_btn)
		_sync_haptics_button()

	# Build Modals
	_build_codex_modal()
	_build_how_to_modal()
	_deck_builder_ui = DeckBuilderUI.new()
	add_child(_deck_builder_ui)
	_profile_ui = ProfileUI.new()
	add_child(_profile_ui)
	_collection_ui = CollectionUI.new()
	add_child(_collection_ui)
	_ranked_ui = RankedPvPUI.new()
	_ranked_ui.request_open_profile.connect(open_profile)
	add_child(_ranked_ui)


func _build_codex_modal() -> void:
	_codex_overlay = ColorRect.new()
	_codex_overlay.visible = false
	_codex_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_codex_overlay.color = Color(0.02, 0.04, 0.09, 0.88)
	add_child(_codex_overlay)

	_codex_panel = PanelContainer.new()
	_codex_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_codex_panel.offset_left = 18
	_codex_panel.offset_right = -18
	_codex_panel.offset_top = 24
	_codex_panel.offset_bottom = -24
	_codex_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.09, 0.16, 0.98), Color(1.0, 0.82, 0.22), 3, 14))
	_codex_overlay.add_child(_codex_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_codex_panel.add_child(vbox)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	var title := Label.new()
	title.text = "MARVEL CODEX"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_title_font(title)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.24))
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "CLOSE ✕"
	close_btn.custom_minimum_size = Vector2(124, 42)
	_apply_title_font(close_btn)
	_style_btn(close_btn, Color(0.65, 0.14, 0.18), Color(1.0, 0.45, 0.4), 16)
	close_btn.pressed.connect(func():
		_play_sfx("ui_click")
		_codex_overlay.visible = false
	)
	header.add_child(close_btn)

	# Tabs row
	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 8)
	vbox.add_child(tabs_row)

	var shop_ids: Array[String] = GameData.get_shop_unit_ids() if GameData else []
	var trait_count: int = GameData.TRAITS.size() if GameData else 9

	_tab_roster_btn = Button.new()
	_tab_roster_btn.text = "%d HEROES & VILLAINS" % shop_ids.size()
	_tab_roster_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_roster_btn.custom_minimum_size = Vector2(0, 44)
	_apply_title_font(_tab_roster_btn)
	_tab_roster_btn.pressed.connect(_show_codex_tab.bind(0))
	tabs_row.add_child(_tab_roster_btn)

	_tab_synergy_btn = Button.new()
	_tab_synergy_btn.text = "%d SYNERGIES" % trait_count
	_tab_synergy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_synergy_btn.custom_minimum_size = Vector2(0, 44)
	_apply_title_font(_tab_synergy_btn)
	_tab_synergy_btn.pressed.connect(_show_codex_tab.bind(1))
	tabs_row.add_child(_tab_synergy_btn)

	# Roster Tab
	_codex_roster_scroll = ScrollContainer.new()
	_codex_roster_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_codex_roster_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(_codex_roster_scroll)

	_codex_roster_grid = GridContainer.new()
	_codex_roster_grid.columns = 1
	_codex_roster_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_codex_roster_grid.add_theme_constant_override("h_separation", 10)
	_codex_roster_grid.add_theme_constant_override("v_separation", 10)
	_codex_roster_scroll.add_child(_codex_roster_grid)

	if GameData:
		shop_ids.sort_custom(func(a, b):
			var ca := int(GameData.get_unit(a).get("cost", 1))
			var cb := int(GameData.get_unit(b).get("cost", 1))
			return ca < cb if ca != cb else a < b
		)
		for uid_str in shop_ids:
			var udata: Dictionary = GameData.get_unit(uid_str)
			_codex_roster_grid.add_child(_make_codex_unit_card(udata))

	# Synergy Tab
	_codex_synergy_scroll = ScrollContainer.new()
	_codex_synergy_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_codex_synergy_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_codex_synergy_scroll.visible = false
	vbox.add_child(_codex_synergy_scroll)

	var syn_list := VBoxContainer.new()
	syn_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	syn_list.add_theme_constant_override("separation", 10)
	_codex_synergy_scroll.add_child(syn_list)

	if GameData:
		for tid in GameData.TRAITS.keys():
			var tdata: Dictionary = GameData.TRAITS[tid]
			syn_list.add_child(_make_codex_trait_card(String(tid), tdata))

	_show_codex_tab(0)


func _make_portrait_box(udata: Dictionary, sz: int) -> Control:
	var wrap := PanelContainer.new()
	wrap.custom_minimum_size = Vector2(sz, sz)
	var sb := StyleBoxFlat.new()
	sb.bg_color = udata.get("color_primary", Color(0.12, 0.16, 0.28))
	sb.border_color = GameData.get_cost_color(int(udata.get("cost", 1))) if GameData else Color.WHITE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	wrap.add_theme_stylebox_override("panel", sb)

	var p_path := String(udata.get("portrait_path", ""))
	if ResourceLoader.exists(p_path):
		var port := TextureRect.new()
		port.custom_minimum_size = Vector2(sz - 4, sz - 4)
		port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		port.texture = load(p_path)
		wrap.add_child(port)
	else:
		var lbl := Label.new()
		var parts := String(udata.get("name", "?")).strip_edges().split(" ", false)
		var init_txt := "?"
		if parts.size() >= 2:
			init_txt = (parts[0].substr(0, 1) + parts[1].substr(0, 1)).to_upper()
		elif not parts.is_empty():
			init_txt = parts[0].substr(0, 2).to_upper()
		lbl.text = init_txt
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_apply_title_font(lbl)
		lbl.add_theme_font_size_override("font_size", maxi(16, int(sz * 0.34)))
		lbl.add_theme_color_override("font_color", Color.WHITE)
		lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.1))
		lbl.add_theme_constant_override("outline_size", 3)
		wrap.add_child(lbl)
	return wrap


func _make_codex_unit_card(udata: Dictionary) -> PanelContainer:
	var cost := int(udata.get("cost", 1))
	var col: Color = GameData.get_cost_color(cost)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.12, 0.2, 0.96), col, 2, 10))

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	card.add_child(hbox)

	hbox.add_child(_make_portrait_box(udata, 82))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 3)
	hbox.add_child(info)

	var top := Label.new()
	var fac := String(udata.get("faction", "hero")).to_upper()
	top.text = "%s   [%dg • %s]" % [String(udata.get("name", "")), cost, fac]
	top.clip_text = true
	top.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_apply_title_font(top)
	top.add_theme_font_size_override("font_size", 17)
	top.add_theme_color_override("font_color", Color.WHITE)
	info.add_child(top)

	var traits := Label.new()
	traits.text = " · ".join(GameData.trait_names(udata.get("traits", []))) + ("   |   HP %d  ATK %d  RNG %d" % [
		int(udata.get("max_hp", 0)), int(udata.get("atk", 0)), int(udata.get("range", 1))
	])
	traits.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	traits.add_theme_font_size_override("font_size", 16)
	traits.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
	info.add_child(traits)

	var ab := Label.new()
	ab.text = "%s: %s" % [String(udata.get("ability_name", "")), String(udata.get("ability_desc", ""))]
	ab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ab.add_theme_font_size_override("font_size", 16)
	ab.add_theme_color_override("font_color", Color(0.92, 0.9, 0.78))
	info.add_child(ab)

	return card


func _make_codex_trait_card(trait_id: String, tdata: Dictionary) -> PanelContainer:
	var tcol: Color = tdata.get("color", Color(0.4, 0.8, 1.0))
	var tname := String(tdata.get("name", trait_id))
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.09, 0.17, 0.96), tcol, 2, 6))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	var th_strs: Array[String] = []
	for th in tdata.get("thresholds", []):
		th_strs.append(str(th))

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	var icon_key := "trait_" + trait_id.to_lower().replace("-", "")
	var icon_path := "res://assets/ui/icons/%s.png" % icon_key
	if ResourceLoader.exists(icon_path):
		var tr := TextureRect.new()
		tr.texture = load(icon_path)
		tr.custom_minimum_size = Vector2(36, 36)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		title_row.add_child(tr)

	var title := Label.new()
	title.text = "%s   (%s)" % [tname, " / ".join(th_strs)]
	_apply_title_font(title)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", tcol.lightened(0.2))
	title_row.add_child(title)
	vbox.add_child(title_row)

	# Team-Up hero portrait strip for this synergy (wraps cleanly on portrait!)
	if GameData:
		var roster_row := HFlowContainer.new()
		roster_row.add_theme_constant_override("h_separation", 6)
		roster_row.add_theme_constant_override("v_separation", 6)
		for uid_str in GameData.get_shop_unit_ids():
			var udata: Dictionary = GameData.get_unit(uid_str)
			var utraits: Array = udata.get("traits", [])
			if trait_id in utraits:
				var p_box := _make_portrait_box(udata, 46)
				p_box.tooltip_text = String(udata.get("name", uid_str))
				roster_row.add_child(p_box)
		vbox.add_child(roster_row)

	var desc := Label.new()
	desc.text = String(tdata.get("desc", ""))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 16)
	desc.add_theme_color_override("font_color", Color(0.9, 0.94, 1.0))
	vbox.add_child(desc)

	return card


func _show_codex_tab(idx: int) -> void:
	_codex_roster_scroll.visible = (idx == 0)
	_codex_synergy_scroll.visible = (idx == 1)
	if idx == 0:
		_style_btn(_tab_roster_btn, Color(0.16, 0.36, 0.62), Color(0.4, 0.88, 1.0), 16)
		_style_btn(_tab_synergy_btn, Color(0.1, 0.14, 0.22), Color(0.35, 0.45, 0.6), 16)
	else:
		_style_btn(_tab_roster_btn, Color(0.1, 0.14, 0.22), Color(0.35, 0.45, 0.6), 16)
		_style_btn(_tab_synergy_btn, Color(0.16, 0.36, 0.62), Color(0.4, 0.88, 1.0), 16)


func _build_how_to_modal() -> void:
	_how_to_overlay = ColorRect.new()
	_how_to_overlay.visible = false
	_how_to_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_how_to_overlay.color = Color(0.02, 0.04, 0.09, 0.86)
	add_child(_how_to_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_how_to_overlay.add_child(center)

	_how_to_panel = PanelContainer.new()
	_how_to_panel.custom_minimum_size = Vector2(660, 500)
	_how_to_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.09, 0.16, 0.98), Color(0.35, 0.8, 1.0), 3, 14, 18, 14))
	center.add_child(_how_to_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	_how_to_panel.add_child(vbox)

	var title := Label.new()
	title.text = "HOW TO PLAY MARVEL AUTOBATTLER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_title_font(title)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.24))
	vbox.add_child(title)

	var body_scroll := ScrollContainer.new()
	body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(body_scroll)

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("font_size", 16)
	body.add_theme_color_override("font_color", Color(0.9, 0.94, 1.0))
	var total_u := GameData.get_shop_unit_ids().size() if GameData else 30
	body.text = (
		"1. DRAFT, CUSTOMIZE & AUTO-MERGE:\n"
		+ "   Pick from 5 presets or build your own Custom Deck from %d Marvel Heroes & Villains (18 unlocked at start, 12 unlock via Chests, Shards, or Gems). Collecting 3 copies auto-merges into a 2★ (1.8x stats) or 3★ (3.2x stats) titan!\n\n" % total_u
		+ "2. POSITION YOUR SQUAD (DESKTOP & MOBILE):\n"
		+ "   Drag units between your 8 Bench pads and 3 front Player Board rows — OR tap to select, then tap any highlighted tile to move/swap. Drag to the bottom dock or tap Sell to refund gold.\n\n"
		+ "3. ACTIVATE SYNERGIES:\n"
		+ "   Field unique units sharing traits (Avengers, X-Men, Cabal, Mystic, Tech, Cosmic, Vanguard, Striker, Arcanist) to unlock powerful team-wide combat bonuses.\n\n"
		+ "4. ECONOMY, RANKED PvP & CHESTS:\n"
		+ "   Save gold for +1 Interest per 10g (up to +5g/round), buy XP to expand squad size, conquer 12 Campaign waves, or queue into 5-round cross-platform Ranked PvP (PC vs Mobile) to earn ELO and unlocking Chests!"
	)
	body_scroll.add_child(body)

	var close_btn := Button.new()
	close_btn.text = "GOT IT!"
	close_btn.custom_minimum_size = Vector2(180, 48)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_apply_title_font(close_btn)
	_style_btn(close_btn, Color(0.76, 0.14, 0.18), Color(1.0, 0.84, 0.22), 18)
	close_btn.pressed.connect(func():
		_play_sfx("ui_click")
		_how_to_overlay.visible = false
	)
	vbox.add_child(close_btn)


# ------------------------------------------------------------------------------
# Public Helpers & Responsive Layout
# ------------------------------------------------------------------------------

func open_deck_builder(tab_idx: int = 0) -> void:
	_play_sfx("ui_click")
	if _deck_builder_ui != null:
		_deck_builder_ui.open_tab(tab_idx)


func open_profile() -> void:
	_play_sfx("ui_click")
	if _profile_ui != null:
		_profile_ui.open_modal()


func open_collection() -> void:
	_play_sfx("ui_click")
	if _collection_ui != null:
		_collection_ui.open_modal()


func open_ranked(tab_idx: int = 0) -> void:
	_play_sfx("ui_click")
	if _ranked_ui != null:
		_ranked_ui.open_modal(tab_idx)


func _sync_status_pill() -> void:
	var dm := get_node_or_null("/root/DeckManager")
	var total_u := GameData.get_shop_unit_ids().size() if GameData else 30
	var deck_label := "All-Stars (%d)" % total_u
	var arena_label := "Helicarrier Deck"
	if dm != null:
		var adeck: Dictionary = dm.get_active_deck()
		if not adeck.is_empty():
			var dname := String(adeck.get("name", "Deck"))
			var dcount: int = (adeck.get("unit_ids", []) as Array).size()
			deck_label = "%s (%d)" % [dname, dcount]
		var atheme: Dictionary = dm.get_arena_theme()
		if not atheme.is_empty():
			arena_label = String(atheme.get("name", arena_label))
	if _status_pill_btn != null:
		_status_pill_btn.text = "Deck: %s  |  Arena: %s" % [deck_label, arena_label]

	var cc := get_node_or_null("/root/CloudClient")
	if _profile_bar_btn != null and cc != null:
		var pname: String = String(cc.get_display_name())
		if pname.length() > 16:
			pname = pname.substr(0, 15) + "..."
		var tier: String = String(cc.get_rank_tier())
		var elo: int = int(cc.get_elo())
		var coins: int = int(cc.get_gold_coins())
		var gems: int = int(cc.get_gems())
		var tag := "SYNCED" if bool(cc.get("is_signed_in")) else "SIGN IN"
		var vp_w := get_viewport().get_visible_rect().size.x if get_viewport() != null else 1280.0
		if vp_w < 820.0:
			_profile_bar_btn.text = "%s | %s %d | %dC %dG [%s]" % [pname, tier, elo, coins, gems, tag]
		else:
			_profile_bar_btn.text = "%s  |  %s (%d ELO)  |  %d Coins  |  %d Gems  [%s]" % [pname, tier, elo, coins, gems, tag]
		if bool(cc.get("is_signed_in")):
			_style_btn(_profile_bar_btn, Color(0.06, 0.14, 0.22, 0.92), Color(0.32, 0.94, 0.62, 0.90), 16, 12, 4)
		else:
			_style_btn(_profile_bar_btn, Color(0.06, 0.10, 0.20, 0.92), Color(0.32, 0.82, 1.0, 0.85), 16, 12, 4)

	if _collection_btn != null and cc != null:
		var ready_cnt: int = int(cc.get_ready_chest_count())
		if ready_cnt > 0:
			_collection_btn.text = "CHESTS & HEROES (%d!)" % ready_cnt
			_style_btn(_collection_btn, Color(0.14, 0.48, 0.24, 0.98), Color(1.0, 0.88, 0.24), 17, 12, 4)
		else:
			_collection_btn.text = "CHESTS & HEROES"
			_style_btn(_collection_btn, Color(0.10, 0.40, 0.24, 0.96), Color(0.32, 0.95, 0.60), 17, 12, 4)


func _update_responsive_layout() -> void:
	if get_viewport() == null:
		return
	var vp_size := get_viewport().get_visible_rect().size
	var vp_w := vp_size.x
	var vp_h := vp_size.y
	var is_wide := vp_w >= 960.0
	if _subtitle_lbl != null:
		_subtitle_lbl.custom_minimum_size = Vector2(minf(680.0, maxf(300.0, vp_w - 48.0)), 0)
	if _codex_roster_grid != null:
		_codex_roster_grid.columns = 2 if is_wide else 1
	if _how_to_panel != null:
		_how_to_panel.custom_minimum_size = Vector2(minf(680.0, maxf(340.0, vp_w - 36.0)), minf(560.0, maxf(380.0, vp_h - 48.0)))
	_sync_status_pill()


# ------------------------------------------------------------------------------
# Callbacks
# ------------------------------------------------------------------------------

func _on_play_pressed() -> void:
	_play_sfx("ui_click")
	if GameManager:
		GameManager.start_new_game()
	get_tree().change_scene_to_file("res://scenes/battle_arena.tscn")


func _on_open_codex() -> void:
	_play_sfx("ui_click")
	_codex_overlay.visible = true


func _on_open_how_to() -> void:
	_play_sfx("ui_click")
	_how_to_overlay.visible = true


func _on_toggle_sound() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("toggle_mute"):
		am.toggle_mute()
	_sync_sound_button()


func _on_toggle_haptics() -> void:
	Haptics.set_enabled(not Haptics.enabled)
	_sync_haptics_button()


func _sync_haptics_button() -> void:
	if _haptics_btn:
		Haptics._ensure_loaded()
		_haptics_btn.text = "VIBRATION: ON" if Haptics.enabled else "VIBRATION: OFF"


func _sync_sound_button() -> void:
	var am := get_node_or_null("/root/AudioManager")
	var muted := false
	if am and am.has_method("is_muted"):
		muted = bool(am.is_muted())
	_sound_btn.text = "SOUND: MUTED" if muted else "SOUND: ON"


func _play_sfx(sfx_name: String) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx"):
		am.play_sfx(sfx_name)
