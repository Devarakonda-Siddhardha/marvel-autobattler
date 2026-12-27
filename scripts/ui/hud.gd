extends CanvasLayer

## Responsive TFT-style HUD for Marvel Autobattler.
## Works cleanly at 1280x720 Desktop AND Android phone aspect ratios.

const PREP_DURATION := 35.0

var _arena: Node3D = null
var _prep_time_left: float = PREP_DURATION
var _combat_elapsed: float = 0.0
var _combat_shop_peek: bool = false
var _synergies_collapsed: bool = false
var _selected_unit_info: Dictionary = {}

# Top Bar
var _top_panel: PanelContainer
var _commander_emblem_rect: TextureRect
var _round_label: Label
var _wave_label: Label
var _phase_badge: Label
var _timer_label: Label
var _squad_label: Label
var _hp_bar: ProgressBar
var _hp_label: Label
var _streak_label: Label
var _speed_btn: Button
var _fight_btn: Button
var _mute_btn: Button
var _menu_btn: Button

# Horizontal Synergy Strip (under Top Bar)
var _synergy_panel: PanelContainer
var _synergy_list: HBoxContainer
var _trait_tooltip: PanelContainer
var _trait_tooltip_title: Label
var _trait_tooltip_body: Label

# Bottom Shop Dock (PREP) & Compact Combat Bar (COMBAT)
var _shop_dock: PanelContainer
var _combat_bar: PanelContainer
var _combat_timer_label: Label
var _combat_heroes_label: Label
var _combat_enemies_label: Label
var _combat_speed_btn: Button
var _combat_shop_btn: Button
var _level_label: Label
var _xp_bar: ProgressBar
var _buy_xp_btn: Button
var _reroll_btn: Button
var _lock_btn: Button
var _gold_label: Label
var _shop_cards: Array[Dictionary] = []
var _sell_overlay: PanelContainer
var _sell_overlay_label: Label

# Unit Inspector
var _inspector_panel: PanelContainer
var _insp_portrait: TextureRect
var _insp_name: Label
var _insp_stars: Label
var _insp_traits: Label
var _insp_stats: Label
var _insp_ability_title: Label
var _insp_ability_desc: Label
var _insp_sell_btn: Button

# Notifications / Round Banner / End Screen
var _toast_label: Label
var _toast_tween: Tween = null
var _round_banner: PanelContainer
var _round_banner_title: Label
var _round_banner_sub: Label
var _end_overlay: ColorRect
var _end_title: Label
var _end_sub: Label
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
	layer = 10
	_build_ui()
	_connect_game_manager()
	_sync_all_from_state()
	_sync_commander_badge()
	_update_responsive_margins()
	var dm := get_node_or_null("/root/DeckManager")
	if dm != null and dm.has_signal("customization_changed") and not dm.customization_changed.is_connected(_sync_commander_badge):
		dm.customization_changed.connect(_sync_commander_badge)
	if get_viewport() != null:
		get_viewport().size_changed.connect(_update_responsive_margins)


func _update_responsive_margins() -> void:
	if get_viewport() == null:
		return
	var vp_size := get_viewport().get_visible_rect().size
	var is_portrait := vp_size.y > vp_size.x
	var side_margin := 10.0 if is_portrait else maxf(10.0, (vp_size.x - 960.0) * 0.5)
	for panel in [_top_panel, _synergy_panel, _shop_dock, _combat_bar, _sell_overlay]:
		if panel != null:
			panel.offset_left = side_margin
			panel.offset_right = -side_margin


func bind_arena(arena: Node3D) -> void:
	_arena = arena
	if _arena.has_signal("unit_selected"):
		_arena.unit_selected.connect(_on_arena_unit_selected)
	if _arena.has_signal("selection_cleared"):
		_arena.selection_cleared.connect(_on_arena_selection_cleared)
	if _arena.has_signal("sell_drag_state_changed"):
		_arena.sell_drag_state_changed.connect(_on_sell_drag_state_changed)
	if _arena.has_signal("combat_counts_changed"):
		_arena.combat_counts_changed.connect(_on_combat_counts_changed)


func _process(delta: float) -> void:
	if GameManager == null:
		return
	if GameManager.phase == GameManager.Phase.PREP:
		if _prep_time_left > 0.0:
			_prep_time_left = maxf(0.0, _prep_time_left - delta)
			_timer_label.text = "%ds" % int(ceil(_prep_time_left))
			if _prep_time_left <= 0.0 and GameManager.get_deployed_count() > 0:
				GameManager.start_combat()
	elif GameManager.phase == GameManager.Phase.COMBAT:
		_combat_elapsed += delta
		if _combat_timer_label:
			_combat_timer_label.text = "⏱ %ds" % int(_combat_elapsed)


func _connect_game_manager() -> void:
	if GameManager == null:
		return
	GameManager.phase_changed.connect(_on_phase_changed)
	GameManager.economy_changed.connect(_on_economy_changed)
	GameManager.round_changed.connect(_on_round_changed)
	GameManager.shop_updated.connect(_on_shop_updated)
	GameManager.board_updated.connect(_on_roster_changed)
	GameManager.bench_updated.connect(_on_roster_changed)
	GameManager.synergies_updated.connect(_on_synergies_updated)
	GameManager.round_ended.connect(_on_round_ended)
	GameManager.game_over.connect(_on_game_over)
	GameManager.combat_speed_changed.connect(_on_speed_changed)
	GameManager.notification_pushed.connect(_on_notification_pushed)


func _sync_all_from_state() -> void:
	if GameManager == null:
		return
	_on_phase_changed(int(GameManager.phase))
	_on_economy_changed(GameManager.gold, GameManager.level, GameManager.xp, GameData.get_xp_to_level(GameManager.level), GameManager.player_hp)
	_on_round_changed(GameManager.round_num, GameData.get_wave(GameManager.round_num))
	_on_shop_updated(GameManager.shop_slots, GameManager.shop_locked)
	_on_synergies_updated(GameManager.active_synergies)
	_on_speed_changed(GameManager.combat_speed)
	_update_squad_and_streak()


# ------------------------------------------------------------------------------
# UI Construction
# ------------------------------------------------------------------------------

func _make_panel_style(bg: Color, border: Color, border_w: int = 2, radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _style_button(btn: Button, bg: Color, border: Color, font_size: int = 16) -> void:
	btn.add_theme_font_size_override("font_size", maxi(16, font_size))
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_stylebox_override("normal", _make_panel_style(bg, border, 2, 7))
	btn.add_theme_stylebox_override("hover", _make_panel_style(bg.lightened(0.14), border.lightened(0.15), 2, 7))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(bg.darkened(0.15), border, 2, 7))
	btn.add_theme_stylebox_override("disabled", _make_panel_style(Color(0.14, 0.16, 0.2, 0.7), Color(0.28, 0.3, 0.36, 0.6), 1, 7))


func _build_ui() -> void:
	var root := Control.new()
	root.name = "HUDRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_top_bar(root)
	_build_synergy_sidebar(root)
	_build_unit_inspector(root)
	_build_shop_dock(root)
	_build_combat_bar(root)
	_build_toast_and_banners(root)
	_build_speech_bubble(root)
	_build_end_overlay(root)


func _load_icon(icon_name: String) -> Texture2D:
	var path := "res://assets/ui/icons/%s.png" % icon_name
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _make_icon_rect(icon_name: String, sz: int = 24) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = _load_icon(icon_name)
	tr.custom_minimum_size = Vector2(sz, sz)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _apply_btn_icon(btn: Button, icon_name: String, sz: int = 24) -> void:
	var tex := _load_icon(icon_name)
	if tex != null:
		btn.icon = tex
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width", sz)
		btn.add_theme_constant_override("h_separation", 5)


func _build_top_bar(parent: Control) -> void:
	_top_panel = PanelContainer.new()
	_top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_panel.offset_left = 6
	_top_panel.offset_right = -6
	_top_panel.offset_top = 6
	_top_panel.offset_bottom = 68
	_top_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.15, 0.95), Color(0.96, 0.77, 0.26, 0.9), 2, 5))
	parent.add_child(_top_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	_top_panel.add_child(hbox)

	# Commander emblem icon (hidden cleanly if DeckManager absent or icon missing)
	_commander_emblem_rect = TextureRect.new()
	_commander_emblem_rect.custom_minimum_size = Vector2(26, 26)
	_commander_emblem_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_commander_emblem_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_commander_emblem_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_commander_emblem_rect.visible = false
	hbox.add_child(_commander_emblem_rect)

	# Wave & Round (compact left)
	var round_box := VBoxContainer.new()
	round_box.custom_minimum_size = Vector2(160, 0)
	round_box.add_theme_constant_override("separation", -2)
	_wave_label = Label.new()
	_wave_label.text = "A.I.M. Recon Patrol"
	_wave_label.clip_text = true
	_wave_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_wave_label.custom_minimum_size = Vector2(160, 0)
	_apply_title_font(_wave_label)
	_wave_label.add_theme_font_size_override("font_size", 16)
	_wave_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.85))
	round_box.add_child(_wave_label)
	_round_label = Label.new()
	_round_label.text = "R1/12"
	_round_label.add_theme_font_size_override("font_size", 16)
	_round_label.add_theme_color_override("font_color", Color(0.96, 0.77, 0.26))
	round_box.add_child(_round_label)
	hbox.add_child(round_box)

	# Phase + Timer + Streak
	var phase_col := VBoxContainer.new()
	phase_col.custom_minimum_size = Vector2(106, 0)
	phase_col.add_theme_constant_override("separation", -2)
	var phase_row := HBoxContainer.new()
	phase_row.add_theme_constant_override("separation", 4)
	_phase_badge = Label.new()
	_phase_badge.text = "PREP"
	_apply_title_font(_phase_badge)
	_phase_badge.add_theme_font_size_override("font_size", 16)
	_phase_badge.add_theme_color_override("font_color", Color(0.32, 0.92, 1.0))
	phase_row.add_child(_phase_badge)
	_timer_label = Label.new()
	_timer_label.text = "35s"
	_timer_label.add_theme_font_size_override("font_size", 16)
	_timer_label.add_theme_color_override("font_color", Color.WHITE)
	phase_row.add_child(_timer_label)
	phase_col.add_child(phase_row)

	_streak_label = Label.new()
	_streak_label.text = ""
	_streak_label.add_theme_font_size_override("font_size", 16)
	_streak_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.28))
	phase_col.add_child(_streak_label)
	hbox.add_child(phase_col)

	# Squad Icon + count (replaces "SQUAD 1/2" text)
	var squad_wrap := HBoxContainer.new()
	squad_wrap.add_theme_constant_override("separation", 4)
	squad_wrap.add_child(_make_icon_rect("squad", 24))
	_squad_label = Label.new()
	_squad_label.text = "1/2"
	_apply_title_font(_squad_label)
	_squad_label.add_theme_font_size_override("font_size", 16)
	_squad_label.add_theme_color_override("font_color", Color(0.45, 0.96, 0.72))
	squad_wrap.add_child(_squad_label)
	hbox.add_child(squad_wrap)

	# Player HP Icon + Bar + value
	var hp_wrap := HBoxContainer.new()
	hp_wrap.add_theme_constant_override("separation", 5)
	hp_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_wrap.add_child(_make_icon_rect("hp", 24))
	_hp_bar = ProgressBar.new()
	_hp_bar.min_value = 0
	_hp_bar.max_value = 100
	_hp_bar.value = 100
	_hp_bar.show_percentage = false
	_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_bar.custom_minimum_size = Vector2(32, 16)
	_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var hp_bg := StyleBoxFlat.new()
	hp_bg.bg_color = Color(0.16, 0.08, 0.12)
	hp_bg.set_corner_radius_all(4)
	var hp_fg := StyleBoxFlat.new()
	hp_fg.bg_color = Color(0.22, 0.86, 0.48)
	hp_fg.set_corner_radius_all(4)
	_hp_bar.add_theme_stylebox_override("background", hp_bg)
	_hp_bar.add_theme_stylebox_override("fill", hp_fg)
	hp_wrap.add_child(_hp_bar)

	_hp_label = Label.new()
	_hp_label.text = "100"
	_apply_title_font(_hp_label)
	_hp_label.add_theme_font_size_override("font_size", 16)
	_hp_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.82))
	hp_wrap.add_child(_hp_label)
	hbox.add_child(hp_wrap)

	# Icon-driven Speed, Sound, Menu buttons
	_speed_btn = Button.new()
	_speed_btn.text = "1x"
	_speed_btn.custom_minimum_size = Vector2(66, 40)
	_apply_title_font(_speed_btn)
	_style_button(_speed_btn, Color(0.12, 0.16, 0.28), Color(0.96, 0.77, 0.26), 16)
	_apply_btn_icon(_speed_btn, "speed", 20)
	_speed_btn.pressed.connect(_on_speed_pressed)
	hbox.add_child(_speed_btn)

	_mute_btn = Button.new()
	_mute_btn.text = ""
	_mute_btn.custom_minimum_size = Vector2(42, 40)
	_mute_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_button(_mute_btn, Color(0.12, 0.15, 0.25), Color(0.38, 0.78, 1.0), 16)
	_apply_btn_icon(_mute_btn, "sound", 22)
	_mute_btn.pressed.connect(_on_mute_pressed)
	hbox.add_child(_mute_btn)

	_menu_btn = Button.new()
	_menu_btn.text = "☰"
	_menu_btn.custom_minimum_size = Vector2(42, 40)
	_style_button(_menu_btn, Color(0.16, 0.13, 0.26), Color(0.96, 0.77, 0.26), 16)
	_menu_btn.pressed.connect(_on_menu_pressed)
	hbox.add_child(_menu_btn)


func _build_synergy_sidebar(parent: Control) -> void:
	# horizontal Team-Up Synergy emblem strip directly beneath Top Bar
	_synergy_panel = PanelContainer.new()
	_synergy_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_synergy_panel.offset_left = 6
	_synergy_panel.offset_right = -6
	_synergy_panel.offset_top = 72
	_synergy_panel.offset_bottom = 116
	var strip_sb := _make_panel_style(Color(0.06, 0.08, 0.15, 0.90), Color(0.32, 0.52, 0.85, 0.65), 1, 5)
	strip_sb.content_margin_left = 6
	strip_sb.content_margin_right = 6
	strip_sb.content_margin_top = 3
	strip_sb.content_margin_bottom = 3
	_synergy_panel.add_theme_stylebox_override("panel", strip_sb)
	parent.add_child(_synergy_panel)

	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_synergy_panel.add_child(scroll)

	_synergy_list = HBoxContainer.new()
	_synergy_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_synergy_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_synergy_list)

	# gold-bordered Team-Up Tooltip
	_trait_tooltip = PanelContainer.new()
	_trait_tooltip.visible = false
	_trait_tooltip.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_trait_tooltip.offset_left = 12
	_trait_tooltip.offset_top = 122
	_trait_tooltip.offset_right = 368
	_trait_tooltip.offset_bottom = 296
	_trait_tooltip.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.09, 0.16, 0.97), Color(0.96, 0.77, 0.26), 2, 5))
	parent.add_child(_trait_tooltip)

	var tt_box := VBoxContainer.new()
	tt_box.add_theme_constant_override("separation", 4)
	_trait_tooltip.add_child(tt_box)

	_trait_tooltip_title = Label.new()
	_apply_title_font(_trait_tooltip_title)
	_trait_tooltip_title.add_theme_font_size_override("font_size", 18)
	_trait_tooltip_title.add_theme_color_override("font_color", Color(0.98, 0.82, 0.28))
	tt_box.add_child(_trait_tooltip_title)

	_trait_tooltip_body = Label.new()
	_trait_tooltip_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_trait_tooltip_body.add_theme_font_size_override("font_size", 16)
	_trait_tooltip_body.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	tt_box.add_child(_trait_tooltip_body)


func _build_unit_inspector(parent: Control) -> void:
	_inspector_panel = PanelContainer.new()
	_inspector_panel.visible = false
	_inspector_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_inspector_panel.offset_left = -340
	_inspector_panel.offset_right = -8
	_inspector_panel.offset_top = 122
	_inspector_panel.offset_bottom = 472
	_inspector_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.09, 0.17, 0.97), Color(0.96, 0.77, 0.26), 2, 6))
	parent.add_child(_inspector_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_inspector_panel.add_child(vbox)

	# Header row
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	_insp_portrait = TextureRect.new()
	_insp_portrait.custom_minimum_size = Vector2(64, 64)
	_insp_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_insp_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	header.add_child(_insp_portrait)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_insp_name = Label.new()
	_insp_name.clip_text = true
	_insp_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_apply_title_font(_insp_name)
	_insp_name.add_theme_font_size_override("font_size", 18)
	_insp_name.add_theme_color_override("font_color", Color.WHITE)
	title_col.add_child(_insp_name)

	_insp_stars = Label.new()
	_insp_stars.add_theme_font_size_override("font_size", 16)
	_insp_stars.add_theme_color_override("font_color", Color(1.0, 0.85, 0.22))
	title_col.add_child(_insp_stars)

	_insp_traits = Label.new()
	_insp_traits.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_insp_traits.add_theme_font_size_override("font_size", 16)
	_insp_traits.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
	title_col.add_child(_insp_traits)
	header.add_child(title_col)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(38, 38)
	_style_button(close_btn, Color(0.22, 0.14, 0.18), Color(0.85, 0.35, 0.4), 16)
	close_btn.pressed.connect(func(): _inspector_panel.visible = false)
	header.add_child(close_btn)

	_insp_stats = Label.new()
	_insp_stats.add_theme_font_size_override("font_size", 16)
	_insp_stats.add_theme_color_override("font_color", Color(0.88, 0.92, 0.98))
	vbox.add_child(_insp_stats)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	_insp_ability_title = Label.new()
	_apply_title_font(_insp_ability_title)
	_insp_ability_title.add_theme_font_size_override("font_size", 16)
	_insp_ability_title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.28))
	vbox.add_child(_insp_ability_title)

	_insp_ability_desc = Label.new()
	_insp_ability_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_insp_ability_desc.add_theme_font_size_override("font_size", 16)
	_insp_ability_desc.add_theme_color_override("font_color", Color(0.82, 0.88, 0.96))
	_insp_ability_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_insp_ability_desc)

	_insp_sell_btn = Button.new()
	_insp_sell_btn.text = "+1g"
	_insp_sell_btn.custom_minimum_size = Vector2(0, 42)
	_apply_title_font(_insp_sell_btn)
	_style_button(_insp_sell_btn, Color(0.68, 0.16, 0.2), Color(1.0, 0.55, 0.35), 16)
	_apply_btn_icon(_insp_sell_btn, "gold", 22)
	_insp_sell_btn.pressed.connect(_on_inspector_sell_pressed)
	vbox.add_child(_insp_sell_btn)


func _build_shop_dock(parent: Control) -> void:
	_shop_dock = PanelContainer.new()
	_shop_dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_shop_dock.offset_left = 6
	_shop_dock.offset_right = -6
	_shop_dock.offset_top = -254
	_shop_dock.offset_bottom = -8
	_shop_dock.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.15, 0.96), Color(0.96, 0.77, 0.26, 0.9), 2, 6))
	parent.add_child(_shop_dock)

	var dock_vbox := VBoxContainer.new()
	dock_vbox.add_theme_constant_override("separation", 6)
	_shop_dock.add_child(dock_vbox)

	# Icon-Driven Economy & Controls Row
	var econ_row := HBoxContainer.new()
	econ_row.add_theme_constant_override("separation", 6)
	dock_vbox.add_child(econ_row)

	var lv_col := VBoxContainer.new()
	lv_col.custom_minimum_size = Vector2(174, 0)
	lv_col.add_theme_constant_override("separation", 3)
	econ_row.add_child(lv_col)

	var lv_row := HBoxContainer.new()
	lv_row.add_theme_constant_override("separation", 4)
	_level_label = Label.new()
	_level_label.text = "LV 2"
	_apply_title_font(_level_label)
	_level_label.add_theme_font_size_override("font_size", 16)
	_level_label.add_theme_color_override("font_color", Color(0.4, 0.88, 1.0))
	lv_row.add_child(_level_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv_row.add_child(spacer)

	lv_row.add_child(_make_icon_rect("gold", 20))
	_gold_label = Label.new()
	_gold_label.text = "10 (+1)"
	_apply_title_font(_gold_label)
	_gold_label.add_theme_font_size_override("font_size", 16)
	_gold_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.22))
	lv_row.add_child(_gold_label)
	lv_col.add_child(lv_row)

	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(0, 10)
	_xp_bar.max_value = 4
	_xp_bar.value = 0
	_xp_bar.show_percentage = false
	var xp_bg := StyleBoxFlat.new()
	xp_bg.bg_color = Color(0.12, 0.14, 0.24)
	xp_bg.set_corner_radius_all(3)
	var xp_fg := StyleBoxFlat.new()
	xp_fg.bg_color = Color(0.28, 0.78, 1.0)
	xp_fg.set_corner_radius_all(3)
	_xp_bar.add_theme_stylebox_override("background", xp_bg)
	_xp_bar.add_theme_stylebox_override("fill", xp_fg)
	lv_col.add_child(_xp_bar)

	_buy_xp_btn = Button.new()
	_buy_xp_btn.text = "4g"
	_buy_xp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buy_xp_btn.custom_minimum_size = Vector2(0, 42)
	_apply_title_font(_buy_xp_btn)
	_style_button(_buy_xp_btn, Color(0.12, 0.30, 0.56), Color(0.35, 0.8, 1.0), 16)
	_apply_btn_icon(_buy_xp_btn, "xp", 24)
	_buy_xp_btn.pressed.connect(_on_buy_xp_pressed)
	econ_row.add_child(_buy_xp_btn)

	_reroll_btn = Button.new()
	_reroll_btn.text = "2g"
	_reroll_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reroll_btn.custom_minimum_size = Vector2(0, 42)
	_apply_title_font(_reroll_btn)
	_style_button(_reroll_btn, Color(0.52, 0.34, 0.08), Color(1.0, 0.82, 0.24), 16)
	_apply_btn_icon(_reroll_btn, "reroll", 24)
	_reroll_btn.pressed.connect(_on_reroll_pressed)
	econ_row.add_child(_reroll_btn)

	_lock_btn = Button.new()
	_lock_btn.text = ""
	_lock_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lock_btn.custom_minimum_size = Vector2(48, 42)
	_style_button(_lock_btn, Color(0.14, 0.16, 0.26), Color(0.5, 0.58, 0.74), 16)
	_apply_btn_icon(_lock_btn, "lock", 24)
	_lock_btn.pressed.connect(_on_lock_pressed)
	econ_row.add_child(_lock_btn)

	_fight_btn = Button.new()
	_fight_btn.text = "FIGHT"
	_fight_btn.custom_minimum_size = Vector2(126, 42)
	_apply_title_font(_fight_btn)
	_style_button(_fight_btn, Color(0.84, 0.14, 0.18), Color(1.0, 0.84, 0.24), 16)
	_apply_btn_icon(_fight_btn, "fight", 26)
	_fight_btn.pressed.connect(_on_fight_pressed)
	econ_row.add_child(_fight_btn)

	# 5 Hero Shop Cards
	var cards_row := HBoxContainer.new()
	cards_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_row.add_theme_constant_override("separation", 6)
	dock_vbox.add_child(cards_row)

	_shop_cards.clear()
	for i in range(5):
		var card := _create_shop_card(i)
		cards_row.add_child(card["root"])
		_shop_cards.append(card)

	# Sell Zone Overlay (shown while dragging a unit)
	_sell_overlay = PanelContainer.new()
	_sell_overlay.visible = false
	_sell_overlay.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_sell_overlay.offset_left = 6
	_sell_overlay.offset_right = -6
	_sell_overlay.offset_top = -254
	_sell_overlay.offset_bottom = -8
	_sell_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sell_overlay.add_theme_stylebox_override("panel", _make_panel_style(Color(0.68, 0.08, 0.14, 0.94), Color(1.0, 0.45, 0.35), 3, 6))
	parent.add_child(_sell_overlay)

	_sell_overlay_label = Label.new()
	_sell_overlay_label.text = "DROP TO SELL (+1g)"
	_sell_overlay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sell_overlay_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_apply_title_font(_sell_overlay_label)
	_sell_overlay_label.add_theme_font_size_override("font_size", 24)
	_sell_overlay_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
	_sell_overlay.add_child(_sell_overlay_label)


func _build_combat_bar(parent: Control) -> void:
	# Sleek icon-driven bottom status bar shown during COMBAT
	_combat_bar = PanelContainer.new()
	_combat_bar.visible = false
	_combat_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_combat_bar.offset_left = 6
	_combat_bar.offset_right = -6
	_combat_bar.offset_top = -72
	_combat_bar.offset_bottom = -8
	_combat_bar.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.15, 0.96), Color(0.96, 0.77, 0.26, 0.9), 2, 6))
	parent.add_child(_combat_bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	_combat_bar.add_child(hbox)

	_combat_timer_label = Label.new()
	_combat_timer_label.text = "0s"
	_apply_title_font(_combat_timer_label)
	_combat_timer_label.add_theme_font_size_override("font_size", 18)
	_combat_timer_label.add_theme_color_override("font_color", Color(0.98, 0.84, 0.32))
	hbox.add_child(_combat_timer_label)

	var h_wrap := HBoxContainer.new()
	h_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	h_wrap.add_theme_constant_override("separation", 6)
	h_wrap.add_child(_make_icon_rect("squad", 28))
	_combat_heroes_label = Label.new()
	_combat_heroes_label.text = "0"
	_apply_title_font(_combat_heroes_label)
	_combat_heroes_label.add_theme_font_size_override("font_size", 20)
	_combat_heroes_label.add_theme_color_override("font_color", Color(0.38, 0.92, 1.0))
	h_wrap.add_child(_combat_heroes_label)
	hbox.add_child(h_wrap)

	var e_wrap := HBoxContainer.new()
	e_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	e_wrap.add_theme_constant_override("separation", 6)
	e_wrap.add_child(_make_icon_rect("trait_cabal", 28))
	_combat_enemies_label = Label.new()
	_combat_enemies_label.text = "0"
	_apply_title_font(_combat_enemies_label)
	_combat_enemies_label.add_theme_font_size_override("font_size", 20)
	_combat_enemies_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.42))
	e_wrap.add_child(_combat_enemies_label)
	hbox.add_child(e_wrap)

	_combat_shop_btn = Button.new()
	_combat_shop_btn.text = ""
	_combat_shop_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combat_shop_btn.custom_minimum_size = Vector2(52, 42)
	_style_button(_combat_shop_btn, Color(0.14, 0.18, 0.32), Color(0.45, 0.78, 1.0), 16)
	_apply_btn_icon(_combat_shop_btn, "gold", 26)
	_combat_shop_btn.pressed.connect(_on_toggle_combat_shop)
	hbox.add_child(_combat_shop_btn)

	_combat_speed_btn = Button.new()
	_combat_speed_btn.text = "1x"
	_combat_speed_btn.custom_minimum_size = Vector2(78, 42)
	_apply_title_font(_combat_speed_btn)
	_style_button(_combat_speed_btn, Color(0.86, 0.68, 0.16), Color(1.0, 0.92, 0.55), 16)
	_combat_speed_btn.add_theme_color_override("font_color", Color(0.08, 0.08, 0.12))
	_apply_btn_icon(_combat_speed_btn, "speed", 24)
	_combat_speed_btn.pressed.connect(_on_speed_pressed)
	hbox.add_child(_combat_speed_btn)


func _create_shop_card(slot_idx: int) -> Dictionary:
	# hero card: full-bleed portrait, top-left cost orb, bottom dark scrim for crisp name & traits
	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(108, 168)
	btn.clip_contents = true
	btn.pressed.connect(_on_shop_card_pressed.bind(slot_idx))
	_style_button(btn, Color(0.08, 0.11, 0.2), Color(0.45, 0.55, 0.7), 16)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 4)
	margin.add_theme_constant_override("margin_right", 4)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	btn.add_child(margin)

	var card_root := Control.new()
	card_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(card_root)

	var portrait := TextureRect.new()
	portrait.set_anchors_preset(Control.PRESET_FULL_RECT)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_root.add_child(portrait)

	var fallback_bg := ColorRect.new()
	fallback_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	fallback_bg.color = Color(0.14, 0.2, 0.34, 0.9)
	fallback_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fallback_bg.visible = false
	card_root.add_child(fallback_bg)

	# Top-left Cost Badge Pill
	var cost_badge := PanelContainer.new()
	cost_badge.set_anchors_preset(Control.PRESET_TOP_LEFT)
	cost_badge.offset_left = 3
	cost_badge.offset_top = 3
	cost_badge.offset_right = 44
	cost_badge.offset_bottom = 30
	cost_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cb_style := StyleBoxFlat.new()
	cb_style.bg_color = Color(0.08, 0.38, 0.85, 0.95)
	cb_style.border_color = Color(0.62, 0.9, 1.0)
	cb_style.set_border_width_all(2)
	cb_style.set_corner_radius_all(10)
	cb_style.content_margin_left = 4
	cb_style.content_margin_right = 4
	cb_style.content_margin_top = 1
	cb_style.content_margin_bottom = 1
	cost_badge.add_theme_stylebox_override("panel", cb_style)
	card_root.add_child(cost_badge)

	var cost_lbl := Label.new()
	cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_title_font(cost_lbl)
	cost_lbl.add_theme_font_size_override("font_size", 16)
	cost_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.72))
	cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_badge.add_child(cost_lbl)

	# Golden UPGRADE! banner
	var upgrade_badge := Label.new()
	upgrade_badge.text = "★ MERGE"
	upgrade_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	upgrade_badge.offset_left = -94
	upgrade_badge.offset_right = -2
	upgrade_badge.offset_top = 4
	upgrade_badge.offset_bottom = 28
	upgrade_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_apply_title_font(upgrade_badge)
	upgrade_badge.add_theme_font_size_override("font_size", 16)
	upgrade_badge.add_theme_color_override("font_color", Color(1.0, 0.94, 0.22))
	upgrade_badge.add_theme_color_override("font_outline_color", Color(0.25, 0.06, 0.0))
	upgrade_badge.add_theme_constant_override("outline_size", 4)
	upgrade_badge.visible = false
	upgrade_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_root.add_child(upgrade_badge)

	# Bottom dark scrim for ultra-crisp hero name & trait tags
	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	scrim.offset_top = -58
	scrim.offset_bottom = 0
	scrim.color = Color(0.03, 0.05, 0.11, 0.88)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_root.add_child(scrim)

	var text_box := VBoxContainer.new()
	text_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	text_box.offset_left = 4
	text_box.offset_right = -4
	text_box.offset_top = 2
	text_box.offset_bottom = -2
	text_box.add_theme_constant_override("separation", 0)
	text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.add_child(text_box)

	var name_lbl := Label.new()
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_title_font(name_lbl)
	name_lbl.add_theme_font_size_override("font_size", 16)
	name_lbl.add_theme_color_override("font_color", Color.WHITE)
	name_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.08))
	name_lbl.add_theme_constant_override("outline_size", 3)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.add_child(name_lbl)

	var traits_lbl := Label.new()
	traits_lbl.max_lines_visible = 1
	traits_lbl.clip_text = true
	traits_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	traits_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	traits_lbl.add_theme_font_size_override("font_size", 16)
	traits_lbl.add_theme_color_override("font_color", Color(0.62, 0.88, 1.0))
	traits_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.add_child(traits_lbl)

	return {
		"root": btn,
		"portrait": portrait,
		"fallback_bg": fallback_bg,
		"cost_badge": cost_badge,
		"upgrade_badge": upgrade_badge,
		"name_lbl": name_lbl,
		"cost_lbl": cost_lbl,
		"traits_lbl": traits_lbl,
	}


func _build_toast_and_banners(parent: Control) -> void:
	_toast_label = Label.new()
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_label.offset_left = -320
	_toast_label.offset_right = 320
	_toast_label.offset_top = 130
	_toast_label.offset_bottom = 166
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_title_font(_toast_label)
	_toast_label.add_theme_font_size_override("font_size", 18)
	_toast_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08))
	_toast_label.add_theme_constant_override("outline_size", 5)
	_toast_label.modulate.a = 0.0
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(_toast_label)

	_round_banner = PanelContainer.new()
	_round_banner.visible = false
	_round_banner.set_anchors_preset(Control.PRESET_CENTER)
	_round_banner.offset_left = -260
	_round_banner.offset_right = 260
	_round_banner.offset_top = -90
	_round_banner.offset_bottom = 26
	_round_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_round_banner.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.09, 0.16, 0.94), Color(1.0, 0.84, 0.22), 3, 12))
	parent.add_child(_round_banner)

	var rb_box := VBoxContainer.new()
	rb_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_round_banner.add_child(rb_box)

	_round_banner_title = Label.new()
	_round_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_title_font(_round_banner_title)
	_round_banner_title.add_theme_font_size_override("font_size", 28)
	rb_box.add_child(_round_banner_title)

	_round_banner_sub = Label.new()
	_round_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round_banner_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_round_banner_sub.add_theme_font_size_override("font_size", 16)
	_round_banner_sub.add_theme_color_override("font_color", Color(0.9, 0.94, 1.0))
	rb_box.add_child(_round_banner_sub)


func _build_end_overlay(parent: Control) -> void:
	_end_overlay = ColorRect.new()
	_end_overlay.visible = false
	_end_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_overlay.color = Color(0.02, 0.04, 0.08, 0.84)
	parent.add_child(_end_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(460, 280)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.1, 0.18, 0.98), Color(1.0, 0.82, 0.22), 3, 14))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	card.add_child(vbox)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_title_font(_end_title)
	_end_title.add_theme_font_size_override("font_size", 36)
	vbox.add_child(_end_title)

	_end_sub = Label.new()
	_end_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_sub.add_theme_font_size_override("font_size", 18)
	_end_sub.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	vbox.add_child(_end_sub)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vbox.add_child(btn_row)

	var play_again := Button.new()
	play_again.text = "PLAY AGAIN"
	play_again.custom_minimum_size = Vector2(180, 50)
	_apply_title_font(play_again)
	_style_button(play_again, Color(0.76, 0.14, 0.18), Color(1.0, 0.84, 0.25), 18)
	play_again.pressed.connect(func():
		_play_sfx("ui_click")
		_end_overlay.visible = false
		if GameManager:
			GameManager.start_new_game()
	)
	btn_row.add_child(play_again)

	var main_menu := Button.new()
	main_menu.text = "MAIN MENU"
	main_menu.custom_minimum_size = Vector2(180, 50)
	_apply_title_font(main_menu)
	_style_button(main_menu, Color(0.14, 0.24, 0.4), Color(0.35, 0.78, 1.0), 18)
	main_menu.pressed.connect(_on_menu_pressed)
	btn_row.add_child(main_menu)


# ------------------------------------------------------------------------------
# Signal Handlers
# ------------------------------------------------------------------------------

func _on_phase_changed(new_phase: int) -> void:
	_end_overlay.visible = (new_phase == GameManager.Phase.VICTORY or new_phase == GameManager.Phase.GAME_OVER)
	_round_banner.visible = false
	_combat_shop_peek = false
	match new_phase:
		GameManager.Phase.PREP:
			_prep_time_left = PREP_DURATION
			_phase_badge.text = "PREP"
			_phase_badge.add_theme_color_override("font_color", Color(0.32, 0.92, 1.0))
			_timer_label.visible = true
			_fight_btn.visible = true
			_fight_btn.disabled = false
			_shop_dock.offset_top = -254
			_shop_dock.offset_bottom = -8
			_shop_dock.visible = true
			_combat_bar.visible = false
			_trait_tooltip.visible = false
		GameManager.Phase.COMBAT:
			_combat_elapsed = 0.0
			_phase_badge.text = "COMBAT"
			_phase_badge.add_theme_color_override("font_color", Color(1.0, 0.38, 0.34))
			_timer_label.visible = false
			_fight_btn.visible = false
			_shop_dock.visible = false
			_combat_bar.visible = true
			_combat_shop_btn.text = ""
			_combat_shop_btn.tooltip_text = "Toggle Shop"
			_trait_tooltip.visible = false
			if _arena and _arena.has_method("get_combat_counts"):
				var c: Vector2i = _arena.get_combat_counts()
				_on_combat_counts_changed(c.x, c.y)
		GameManager.Phase.ROUND_END:
			_phase_badge.text = "RESULT"
			_phase_badge.add_theme_color_override("font_color", Color(1.0, 0.84, 0.25))
			_timer_label.visible = false
			_fight_btn.visible = false
			_shop_dock.visible = false
			_combat_bar.visible = true
	_update_squad_and_streak()


func _on_combat_counts_changed(heroes_alive: int, enemies_alive: int) -> void:
	if _combat_heroes_label:
		_combat_heroes_label.text = "%d" % heroes_alive
	if _combat_enemies_label:
		_combat_enemies_label.text = "%d" % enemies_alive


func _on_toggle_combat_shop() -> void:
	_combat_shop_peek = not _combat_shop_peek
	_shop_dock.visible = _combat_shop_peek
	if _combat_shop_peek:
		_shop_dock.offset_top = -330
		_shop_dock.offset_bottom = -78
		_style_button(_combat_shop_btn, Color(0.62, 0.45, 0.08), Color(1.0, 0.86, 0.25), 16)
	else:
		_shop_dock.offset_top = -254
		_shop_dock.offset_bottom = -8
		_style_button(_combat_shop_btn, Color(0.14, 0.18, 0.32), Color(0.45, 0.78, 1.0), 16)
	_play_sfx("ui_click")


func _on_economy_changed(gold: int, level: int, xp: int, xp_needed: int, player_hp: int) -> void:
	var interest := mini(int(gold / 10), 5)
	_gold_label.text = "%d (+%d)" % [gold, interest]
	_level_label.text = "LV %d" % level
	if xp_needed > 0:
		_xp_bar.max_value = xp_needed
		_xp_bar.value = xp
		_buy_xp_btn.text = "4g"
		_buy_xp_btn.disabled = gold < GameManager.XP_COST
	else:
		_xp_bar.max_value = 1
		_xp_bar.value = 1
		_buy_xp_btn.text = "MAX"
		_buy_xp_btn.disabled = true

	_reroll_btn.disabled = gold < GameManager.REROLL_COST
	_hp_bar.max_value = GameManager.max_player_hp
	_hp_bar.value = player_hp
	_hp_label.text = "%d" % player_hp
	_update_squad_and_streak()
	_refresh_shop_cards()


func _on_round_changed(round_num: int, wave_data: Dictionary) -> void:
	var max_r: int = 5 if (GameManager and GameManager.is_ranked_mode) else GameManager.MAX_ROUNDS
	_round_label.text = "R%d/%d" % [round_num, max_r]
	var wname := String(wave_data.get("name", "Battle"))
	if GameManager and GameManager.is_ranked_mode:
		_wave_label.text = "★ %s (%d-%d)" % [wname, GameManager.ranked_round_wins, GameManager.ranked_opp_wins]
		_wave_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.25))
	elif wave_data.get("is_boss", false):
		_wave_label.text = "★ %s" % wname
		_wave_label.add_theme_color_override("font_color", Color(1.0, 0.4, 0.35))
	else:
		_wave_label.text = wname
		_wave_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.85))


func _on_shop_updated(_slots: Array, locked: bool) -> void:
	if locked:
		_style_button(_lock_btn, Color(0.62, 0.45, 0.08), Color(1.0, 0.86, 0.25), 16)
	else:
		_style_button(_lock_btn, Color(0.14, 0.16, 0.26), Color(0.5, 0.58, 0.74), 16)
	_refresh_shop_cards()


func _on_roster_changed(_arg = null) -> void:
	_update_squad_and_streak()
	_refresh_shop_cards()


func _update_squad_and_streak() -> void:
	if GameManager == null:
		return
	var dep := GameManager.get_deployed_count()
	var max_dep := GameManager.get_max_deployed()
	_squad_label.text = "%d/%d" % [dep, max_dep]
	if dep < max_dep:
		_squad_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.28))
	else:
		_squad_label.add_theme_color_override("font_color", Color(0.4, 0.96, 0.62))

	if GameManager.win_streak >= 2:
		_streak_label.text = "W×%d" % GameManager.win_streak
		_streak_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.2))
	elif GameManager.loss_streak >= 2:
		_streak_label.text = "L×%d" % GameManager.loss_streak
		_streak_label.add_theme_color_override("font_color", Color(0.55, 0.78, 1.0))
	else:
		_streak_label.text = ""


func _refresh_shop_cards() -> void:
	if GameManager == null or GameData == null:
		return
	for i in range(mini(5, GameManager.shop_slots.size())):
		var card := _shop_cards[i]
		var btn: Button = card["root"]
		var uid_str := String(GameManager.shop_slots[i])
		if uid_str == "":
			btn.disabled = true
			btn.modulate = Color(1, 1, 1, 0.28)
			card["name_lbl"].text = "SOLD"
			card["cost_lbl"].text = ""
			card["cost_badge"].visible = false
			card["traits_lbl"].text = ""
			card["portrait"].texture = null
			card["fallback_bg"].visible = false
			card["upgrade_badge"].visible = false
			continue

		card["cost_badge"].visible = true

		var udata: Dictionary = GameData.get_unit(uid_str)
		var cost := int(udata.get("cost", 1))
		var cost_col: Color = GameData.get_cost_color(cost)
		var can_afford := GameManager.gold >= cost

		btn.disabled = not can_afford
		btn.modulate = Color.WHITE if can_afford else Color(0.75, 0.75, 0.8, 0.85)
		_style_button(btn, Color(0.08, 0.12, 0.2, 0.96), cost_col, 16)

		card["name_lbl"].text = String(udata.get("name", uid_str))
		card["cost_lbl"].text = "%dg" % cost
		var traits: Array = udata.get("traits", [])
		card["traits_lbl"].text = " · ".join(GameData.trait_names(traits))

		var p_path := String(udata.get("portrait_path", "res://assets/portraits/%s.png" % uid_str))
		if ResourceLoader.exists(p_path):
			card["portrait"].texture = load(p_path)
			card["fallback_bg"].visible = false
		else:
			card["portrait"].texture = null
			card["fallback_bg"].visible = true
			card["fallback_bg"].color = cost_col.darkened(0.55)

		# Show UPGRADE! badge if player owns 2+ copies of 1-star of this hero
		var copies := _count_player_one_star_copies(uid_str)
		card["upgrade_badge"].visible = copies >= 2


func _count_player_one_star_copies(unit_id: String) -> int:
	if GameManager == null:
		return 0
	var count := 0
	for b in GameManager.bench:
		if b is Dictionary and String(b.get("id", "")) == unit_id and int(b.get("star", 1)) == 1:
			count += 1
	for gp in GameManager.board.keys():
		var inst = GameManager.board[gp]
		if inst is Dictionary and String(inst.get("id", "")) == unit_id and int(inst.get("star", 1)) == 1:
			count += 1
	return count


func _on_synergies_updated(active_synergies: Dictionary) -> void:
	for child in _synergy_list.get_children():
		child.queue_free()

	if active_synergies.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Deploy heroes for Team-Up Synergies"
		empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_font_size_override("font_size", 16)
		empty_lbl.add_theme_color_override("font_color", Color(0.76, 0.72, 0.84))
		_synergy_list.add_child(empty_lbl)
		return

	# Sort by active tier descending, then count descending
	var keys := active_synergies.keys()
	keys.sort_custom(func(a, b):
		var da: Dictionary = active_synergies[a]
		var db: Dictionary = active_synergies[b]
		if int(da["tier"]) != int(db["tier"]):
			return int(da["tier"]) > int(db["tier"])
		return int(da["count"]) > int(db["count"])
	)

	for trait_id in keys:
		var sdata: Dictionary = active_synergies[trait_id]
		var tdata: Dictionary = GameData.get_trait(String(trait_id))
		var tier := int(sdata.get("tier", 0))
		var count := int(sdata.get("count", 0))
		var thresholds: Array = tdata.get("thresholds", [])
		var tcol: Color = tdata.get("color", Color(0.4, 0.75, 1.0))

		var next_th := int(thresholds[thresholds.size() - 1]) if not thresholds.is_empty() else count
		for th in thresholds:
			if count < int(th):
				next_th = int(th)
				break

		# Compact icon-first synergy emblem pill (e.g. [Crest Icon] 2/4) — tap for full tooltip!
		var pill_btn := Button.new()
		pill_btn.custom_minimum_size = Vector2(78, 36)
		pill_btn.text = "%d/%d" % [count, next_th]
		var icon_key := "trait_" + String(trait_id).to_lower().replace("-", "")
		_apply_btn_icon(pill_btn, icon_key, 24)

		if tier > 0:
			_apply_title_font(pill_btn)
			_style_button(pill_btn, tcol.darkened(0.42), tcol, 16)
		else:
			_style_button(pill_btn, Color(0.12, 0.13, 0.21, 0.92), Color(0.40, 0.44, 0.56), 16)

		pill_btn.mouse_entered.connect(_show_trait_tooltip.bind(String(trait_id), sdata))
		pill_btn.mouse_exited.connect(func(): _trait_tooltip.visible = false)
		pill_btn.pressed.connect(_toggle_trait_tooltip.bind(String(trait_id), sdata))
		_synergy_list.add_child(pill_btn)


func _show_trait_tooltip(trait_id: String, sdata: Dictionary) -> void:
	var tdata: Dictionary = GameData.get_trait(trait_id)
	_trait_tooltip_title.text = "%s (%d active)" % [trait_id, int(sdata.get("count", 0))]
	var lines: Array[String] = [String(tdata.get("desc", ""))]
	var thresholds: Array = tdata.get("thresholds", [])
	var bonuses: Array = tdata.get("bonuses", [])
	for i in range(thresholds.size()):
		var marker := "★ " if int(sdata.get("tier", 0)) == i + 1 else "• "
		var b_parts: Array[String] = []
		if i < bonuses.size():
			for k in bonuses[i].keys():
				var v := float(bonuses[i][k])
				if k.ends_with("_pct") or k in ["lifesteal", "crit_chance"]:
					b_parts.append("+%d%% %s" % [int(round(v * 100.0)), k.replace("_pct", "").replace("_", " ").capitalize()])
				else:
					b_parts.append("+%d %s" % [int(round(v)), k.replace("_", " ").capitalize()])
		lines.append("%s(%d): %s" % [marker, int(thresholds[i]), ", ".join(b_parts)])
	_trait_tooltip_body.text = "\n".join(lines)
	_inspector_panel.visible = false
	_trait_tooltip.visible = true


func _toggle_trait_tooltip(trait_id: String, sdata: Dictionary) -> void:
	if _trait_tooltip.visible and _trait_tooltip_title.text.begins_with(trait_id):
		_trait_tooltip.visible = false
	else:
		_show_trait_tooltip(trait_id, sdata)


func _on_arena_unit_selected(info: Dictionary) -> void:
	_trait_tooltip.visible = false
	_selected_unit_info = info
	var udata: Dictionary = info.get("data", {})
	if udata.is_empty():
		_inspector_panel.visible = false
		return

	var star := int(info.get("star", 1))
	var mult := GameData.get_star_multiplier(star)
	_insp_name.text = String(udata.get("name", info.get("id", "Hero")))
	_insp_stars.text = "★".repeat(star) + ("  (Cost %dg)" % int(udata.get("cost", 1)))
	var traits: Array = udata.get("traits", [])
	_insp_traits.text = " · ".join(GameData.trait_names(traits))

	var p_path := String(udata.get("portrait_path", ""))
	if ResourceLoader.exists(p_path):
		_insp_portrait.texture = load(p_path)
	else:
		_insp_portrait.texture = null

	var max_hp := int(round(float(udata.get("max_hp", 600)) * mult))
	var atk := int(round(float(udata.get("atk", 50)) * mult))
	var armor := int(udata.get("armor", 20))
	var aspd := float(udata.get("atk_speed", 0.8))
	var rng := int(udata.get("range", 1))
	var mana := int(udata.get("max_mana", 80))
	_insp_stats.text = "HP: %d   ATK: %d   ARM: %d\nASPD: %.2f   RNG: %d   MANA: %d" % [max_hp, atk, armor, aspd, rng, mana]

	_insp_ability_title.text = "ULTIMATE: %s" % String(udata.get("ability_name", "Special"))
	_insp_ability_desc.text = String(udata.get("ability_desc", ""))

	var can_sell := bool(info.get("can_sell", false)) and bool(info.get("is_player", false))
	_insp_sell_btn.visible = can_sell
	if can_sell:
		_insp_sell_btn.text = "SELL HERO (+%dg)" % int(info.get("sell_value", 1))

	_inspector_panel.visible = true


func _on_arena_selection_cleared() -> void:
	_selected_unit_info = {}
	_inspector_panel.visible = false


func _on_sell_drag_state_changed(active: bool, sell_value: int) -> void:
	_sell_overlay.visible = active
	if active:
		_sell_overlay_label.text = "DROP HERE TO SELL (+%dg)" % sell_value


func _on_round_ended(player_won: bool, damage_taken: int, gold_earned: Dictionary) -> void:
	_round_banner.visible = true
	if player_won:
		_round_banner_title.text = "ROUND VICTORY!"
		_round_banner_title.add_theme_color_override("font_color", Color(0.35, 1.0, 0.55))
		_round_banner_sub.text = "Earned +%dg (Base %d + Int %d + Bonus %d)" % [
			int(gold_earned.get("total", 0)),
			int(gold_earned.get("base", 0)),
			int(gold_earned.get("interest", 0)),
			int(gold_earned.get("win_bonus", 0)) + int(gold_earned.get("streak", 0)),
		]
	else:
		_round_banner_title.text = "ROUND DEFEAT"
		_round_banner_title.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
		_round_banner_sub.text = "-%d Player HP  |  +%dg Gold" % [damage_taken, int(gold_earned.get("total", 0))]


func _on_game_over(victory: bool, final_round: int) -> void:
	_round_banner.visible = false
	_end_overlay.visible = true
	if GameManager and GameManager.is_ranked_mode:
		var opp_name := String(GameManager.ranked_opponent_info.get("name", "Opponent"))
		if victory:
			_end_title.text = "RANKED VICTORY!"
			_end_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.22))
			_end_sub.text = "Defeated %s (%d-%d)! Earned ELO, Coins, Gems & a Ranked Chest!" % [opp_name, GameManager.ranked_round_wins, GameManager.ranked_opp_wins]
		else:
			_end_title.text = "RANKED DEFEAT"
			_end_title.add_theme_color_override("font_color", Color(1.0, 0.32, 0.32))
			_end_sub.text = "Fell to %s (%d-%d). Earned Coins, Gems & progress!" % [opp_name, GameManager.ranked_round_wins, GameManager.ranked_opp_wins]
	elif victory:
		_end_title.text = "UNIVERSE SAVED!"
		_end_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.22))
		_end_sub.text = "You defeated Thanos & the Cabal across all %d Rounds!\nRewards & Heroic Chest awarded!" % final_round
	else:
		_end_title.text = "DEFEATED"
		_end_title.add_theme_color_override("font_color", Color(1.0, 0.32, 0.32))
		_end_sub.text = "Your squad fell on Round %d. Rewards saved — check Collection & Chests!" % final_round


func _on_speed_changed(speed: float) -> void:
	_speed_btn.text = "2x" if speed >= 1.5 else "1x"
	if _combat_speed_btn:
		_combat_speed_btn.text = "2x" if speed >= 1.5 else "1x"


func _on_notification_pushed(text: String, color: Color) -> void:
	_toast_label.text = text
	_toast_label.add_theme_color_override("font_color", color)
	_toast_label.modulate.a = 1.0
	if _toast_tween and _toast_tween.is_running():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.65).set_delay(1.8)


# ------------------------------------------------------------------------------
# Button Callbacks
# ------------------------------------------------------------------------------

func _on_shop_card_pressed(slot_idx: int) -> void:
	if GameManager == null:
		return
	var uid_str := String(GameManager.shop_slots[slot_idx]) if slot_idx < GameManager.shop_slots.size() else ""
	if GameManager.buy_shop_slot(slot_idx):
		_play_sfx("shop_buy")
		if uid_str != "":
			_play_voice(uid_str, "buy")


func _on_reroll_pressed() -> void:
	if GameManager and GameManager.reroll_shop():
		_play_sfx("shop_reroll")


func _on_buy_xp_pressed() -> void:
	if GameManager:
		var prev_lv := GameManager.level
		if GameManager.buy_xp():
			_play_sfx("level_up" if GameManager.level > prev_lv else "ui_click")


func _on_lock_pressed() -> void:
	if GameManager:
		GameManager.toggle_shop_lock()
		_play_sfx("ui_click")


func _on_fight_pressed() -> void:
	if GameManager:
		if GameManager.start_combat():
			_play_sfx("ui_click")


func _on_speed_pressed() -> void:
	if GameManager:
		GameManager.toggle_combat_speed()
		_play_sfx("ui_click")


func _on_mute_pressed() -> void:
	var am := get_node_or_null("/root/AudioManager")
	var muted := false
	if am and am.has_method("toggle_mute"):
		muted = bool(am.toggle_mute())
	else:
		muted = _mute_btn.modulate.a > 0.7
	_mute_btn.modulate = Color(0.45, 0.45, 0.55, 0.65) if muted else Color.WHITE


func _on_menu_pressed() -> void:
	_play_sfx("ui_click")
	if GameManager:
		GameManager.phase = GameManager.Phase.MENU
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_inspector_sell_pressed() -> void:
	if _arena and _arena.has_method("sell_selected_unit"):
		_arena.sell_selected_unit()


func _play_sfx(sfx_name: String) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx"):
		am.play_sfx(sfx_name)


func _play_voice(unit_id: String, cue: String) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_voice"):
		am.play_voice(unit_id, cue)


var _bubble: PanelContainer
var _bubble_name: Label
var _bubble_text: Label
var _bubble_tween: Tween


func _build_speech_bubble(parent: Control) -> void:
	_bubble = PanelContainer.new()
	_bubble.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_bubble.offset_left = -200
	_bubble.offset_right = 200
	_bubble.offset_top = 178
	_bubble.offset_bottom = 252
	_bubble.modulate.a = 0.0
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.add_theme_stylebox_override("panel", _make_panel_style(Color(0.98, 0.97, 0.92, 0.96), Color(0.1, 0.1, 0.14), 3, 16))
	parent.add_child(_bubble)
	var box := VBoxContainer.new()
	_bubble.add_child(box)
	_bubble_name = Label.new()
	_apply_title_font(_bubble_name)
	_bubble_name.add_theme_font_size_override("font_size", 16)
	_bubble_name.add_theme_color_override("font_color", Color(0.8, 0.1, 0.12))
	box.add_child(_bubble_name)
	_bubble_text = Label.new()
	_bubble_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble_text.add_theme_font_size_override("font_size", 17)
	_bubble_text.add_theme_color_override("font_color", Color(0.08, 0.08, 0.12))
	box.add_child(_bubble_text)
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_signal("voice_line"):
		am.voice_line.connect(_on_voice_line)


func _sync_commander_badge() -> void:
	if _commander_emblem_rect == null:
		return
	var dm := get_node_or_null("/root/DeckManager")
	if dm == null:
		_commander_emblem_rect.visible = false
		return
	var emblem_name := String(dm.commander_emblem)
	var tex := _load_icon(emblem_name)
	if tex != null:
		_commander_emblem_rect.texture = tex
		_commander_emblem_rect.tooltip_text = String(dm.commander_name)
		_commander_emblem_rect.visible = true
	else:
		_commander_emblem_rect.visible = false


func _on_voice_line(unit_id: String, text: String) -> void:
	if _bubble == null:
		return
	var dm := get_node_or_null("/root/DeckManager")
	if dm != null and not bool(dm.speech_bubbles):
		return
	var data: Dictionary = GameData.get_unit(unit_id)
	_bubble_name.text = String(data.get("name", unit_id)).to_upper()
	_bubble_text.text = text
	if _bubble_tween:
		_bubble_tween.kill()
	_bubble.modulate.a = 1.0
	_bubble_tween = create_tween()
	_bubble_tween.tween_interval(1.9)
	_bubble_tween.tween_property(_bubble, "modulate:a", 0.0, 0.4)
