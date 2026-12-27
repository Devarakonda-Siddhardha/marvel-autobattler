class_name DeckBuilderUI
extends ColorRect

## Responsive full-screen "DECKS & CUSTOMIZE" modal for Skyforge Tactics.
## Supports both 1280x720 Landscape and 720x1280 Portrait without overflow.

signal closed()

const FILTER_OPTIONS := [
	{"id": "all", "label": "ALL"},
	{"id": "hero", "label": "HEROES"},
	{"id": "villain", "label": "VILLAINS"},
	{"id": "cost_1", "label": "1g"},
	{"id": "cost_2", "label": "2g"},
	{"id": "cost_3", "label": "3g"},
	{"id": "cost_4", "label": "4g"},
	{"id": "cost_5", "label": "5g"},
]

const SPEED_OPTIONS := [
	{"label": "1x", "value": 1.0},
	{"label": "1.5x", "value": 1.5},
	{"label": "2x", "value": 2.0},
]

const BG_NAVY := Color(0.055, 0.085, 0.155, 0.98)
const BG_SURFACE := Color(0.08, 0.115, 0.2, 0.96)
const BG_CARD := Color(0.075, 0.11, 0.19, 0.96)
const GOLD := Color(1.0, 0.84, 0.22)
const CYAN := Color(0.32, 0.84, 1.0)
const GREEN := Color(0.28, 0.92, 0.56)
const AMBER := Color(1.0, 0.72, 0.24)
const RED := Color(1.0, 0.36, 0.36)

var _current_tab: int = 0
var _selected_deck_id: String = ""
var _current_filter: String = "all"
var _updating_controls: bool = false
var _notice_text: String = ""
var _notice_timer: float = 0.0

# Chrome
var _panel: PanelContainer
var _tab_decks_btn: Button
var _tab_style_btn: Button
var _decks_tab: VBoxContainer
var _style_tab: ScrollContainer

# Tab 0 — Hero Decks
var _deck_pills_row: HBoxContainer
var _deck_name_edit: LineEdit
var _deck_preset_tag: Label
var _new_deck_btn: Button
var _clone_deck_btn: Button
var _delete_deck_btn: Button
var _use_deck_btn: Button
var _validation_label: Label
var _cost_curve_row: HBoxContainer
var _trait_summary_row: HBoxContainer
var _filter_buttons: Dictionary = {}
var _hero_grid_scroll: ScrollContainer
var _hero_grid: GridContainer
var _unit_card_refs: Dictionary = {}

# Tab 1 — Arena & Style
var _theme_grid: GridContainer
var _aura_grid: GridContainer
var _commander_box: BoxContainer
var _commander_name_edit: LineEdit
var _emblem_row: HBoxContainer
var _theme_card_refs: Dictionary = {}
var _aura_btn_refs: Dictionary = {}
var _emblem_btn_refs: Dictionary = {}
var _speed_btn_refs: Dictionary = {}
var _shake_btn: Button
var _bubbles_btn: Button
var _sound_btn: Button
var _haptics_btn: Button
var _emblem_preview: TextureRect
var _commander_saved_label: Label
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
	visible = false
	color = Color(0.02, 0.04, 0.09, 0.90)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	_connect_signals()
	_sync_from_managers()
	_update_responsive_layout()


func _process(delta: float) -> void:
	if _notice_timer > 0.0:
		_notice_timer -= delta
		if _notice_timer <= 0.0:
			_notice_text = ""
			_refresh_summary_bar()


func open_tab(tab_idx: int = 0) -> void:
	visible = true
	_current_tab = clampi(tab_idx, 0, 1)
	_notice_text = ""
	_notice_timer = 0.0
	_sync_from_managers()
	_show_tab(_current_tab)
	_update_responsive_layout()


func close() -> void:
	visible = false
	closed.emit()


# ------------------------------------------------------------------------------
# Helpers
# ------------------------------------------------------------------------------

func _dm() -> Node:
	return get_node_or_null("/root/DeckManager")


func _gd() -> Node:
	return get_node_or_null("/root/GameData")


func _am() -> Node:
	return get_node_or_null("/root/AudioManager")


func _play_sfx(sfx_name: String) -> void:
	var am := _am()
	if am and am.has_method("play_sfx"):
		am.play_sfx(sfx_name)


func _make_style(bg: Color, border: Color, border_w: int = 2, radius: int = 10, pad_h: int = 10, pad_v: int = 6) -> StyleBoxFlat:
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


func _style_btn(btn: Button, bg: Color, border: Color, font_size: int = 16, border_w: int = 2, radius: int = 8, pad_h: int = 10, pad_v: int = 5) -> void:
	btn.add_theme_font_size_override("font_size", maxi(16, font_size))
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.96, 0.82))
	btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.6, 0.72, 0.8))
	btn.add_theme_stylebox_override("normal", _make_style(bg, border, border_w, radius, pad_h, pad_v))
	btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.14), border.lightened(0.16), border_w, radius, pad_h, pad_v))
	btn.add_theme_stylebox_override("pressed", _make_style(bg.darkened(0.14), border, border_w, radius, pad_h, pad_v))
	btn.add_theme_stylebox_override("disabled", _make_style(Color(0.11, 0.13, 0.2, 0.75), Color(0.24, 0.28, 0.38, 0.6), 1, radius, pad_h, pad_v))


func _load_icon(icon_name: String) -> Texture2D:
	if icon_name.is_empty():
		return null
	var path := icon_name
	if not path.begins_with("res://"):
		path = "res://assets/ui/icons/%s.png" % icon_name
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _load_portrait(path: String) -> Texture2D:
	if not path.is_empty() and ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _as_color(value, fallback: Color = Color.WHITE) -> Color:
	if value is Color:
		return value
	if value is String and not String(value).is_empty():
		return Color.from_string(String(value), fallback)
	return fallback


func _initials(display_name: String) -> String:
	var parts := display_name.strip_edges().split(" ", false)
	if parts.is_empty():
		return "?"
	if parts.size() == 1:
		return parts[0].substr(0, 2).to_upper()
	return (parts[0].substr(0, 1) + parts[1].substr(0, 1)).to_upper()


func _trait_icon_key(trait_id: String) -> String:
	return "trait_" + trait_id.to_lower().replace("-", "").replace(" ", "")


func _get_entries_array(raw) -> Array:
	var out: Array = []
	if raw is Array:
		return raw
	if raw is Dictionary:
		for k in raw.keys():
			out.append(raw[k])
	return out


func _connect_signals() -> void:
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_update_responsive_layout):
		get_viewport().size_changed.connect(_update_responsive_layout)
	var dm := _dm()
	if dm != null:
		if dm.has_signal("deck_changed") and not dm.deck_changed.is_connected(_on_dm_deck_changed):
			dm.deck_changed.connect(_on_dm_deck_changed)
		if dm.has_signal("customization_changed") and not dm.customization_changed.is_connected(_on_dm_customization_changed):
			dm.customization_changed.connect(_on_dm_customization_changed)
	var am := _am()
	if am != null and am.has_signal("mute_changed") and not am.mute_changed.is_connected(_on_am_mute_changed):
		am.mute_changed.connect(_on_am_mute_changed)


func _on_dm_deck_changed(_deck_id: String) -> void:
	if not visible:
		return
	_refresh_deck_pills()
	_refresh_deck_controls()
	_refresh_summary_bar()
	_refresh_all_unit_cards()


func _on_dm_customization_changed() -> void:
	if not visible:
		return
	_refresh_style_tab()


func _on_am_mute_changed(_muted: bool) -> void:
	_sync_sound_button()


# ------------------------------------------------------------------------------
# UI Construction
# ------------------------------------------------------------------------------

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_theme_stylebox_override("panel", _make_style(BG_NAVY, GOLD, 3, 14, 12, 10))
	add_child(_panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 7)
	_panel.add_child(root_vbox)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root_vbox.add_child(header)

	var title_icon := TextureRect.new()
	title_icon.texture = _load_icon("trait_avengers")
	title_icon.custom_minimum_size = Vector2(28, 28)
	title_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title_icon)

	var title := Label.new()
	title.text = "DECKS & CUSTOMIZE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_title_font(title)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", GOLD)
	title.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08))
	title.add_theme_constant_override("outline_size", 4)
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "CLOSE ✕"
	close_btn.custom_minimum_size = Vector2(124, 42)
	_apply_title_font(close_btn)
	_style_btn(close_btn, Color(0.68, 0.14, 0.18), Color(1.0, 0.48, 0.42), 16, 2, 8, 12, 4)
	close_btn.pressed.connect(func():
		_play_sfx("ui_click")
		close()
	)
	header.add_child(close_btn)

	# Tabs row
	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 8)
	root_vbox.add_child(tabs_row)

	_tab_decks_btn = Button.new()
	_tab_decks_btn.text = "HERO DECKS"
	_tab_decks_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_decks_btn.custom_minimum_size = Vector2(0, 42)
	_apply_title_font(_tab_decks_btn)
	_tab_decks_btn.pressed.connect(func():
		_play_sfx("ui_click")
		_show_tab(0)
	)
	tabs_row.add_child(_tab_decks_btn)

	_tab_style_btn = Button.new()
	_tab_style_btn.text = "ARENA & STYLE"
	_tab_style_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_style_btn.custom_minimum_size = Vector2(0, 42)
	_apply_title_font(_tab_style_btn)
	_tab_style_btn.pressed.connect(func():
		_play_sfx("ui_click")
		_show_tab(1)
	)
	tabs_row.add_child(_tab_style_btn)

	_build_decks_tab(root_vbox)
	_build_style_tab(root_vbox)
	_show_tab(0)


func _build_decks_tab(parent: Control) -> void:
	_decks_tab = VBoxContainer.new()
	_decks_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_decks_tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_decks_tab.add_theme_constant_override("separation", 6)
	parent.add_child(_decks_tab)

	# 1. Horizontally scrollable deck selector pills
	var pills_scroll := ScrollContainer.new()
	pills_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pills_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	pills_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pills_scroll.custom_minimum_size = Vector2(0, 44)
	_decks_tab.add_child(pills_scroll)

	_deck_pills_row = HBoxContainer.new()
	_deck_pills_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_deck_pills_row.add_theme_constant_override("separation", 6)
	pills_scroll.add_child(_deck_pills_row)

	# 2. Inline rename + CRUD + USE THIS DECK row (wraps cleanly on Portrait!)
	var ctrl_row := HFlowContainer.new()
	ctrl_row.add_theme_constant_override("h_separation", 6)
	ctrl_row.add_theme_constant_override("v_separation", 6)
	_decks_tab.add_child(ctrl_row)

	_deck_preset_tag = Label.new()
	_deck_preset_tag.text = "PRESET"
	_apply_title_font(_deck_preset_tag)
	_deck_preset_tag.add_theme_font_size_override("font_size", 16)
	_deck_preset_tag.add_theme_color_override("font_color", CYAN)
	_deck_preset_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ctrl_row.add_child(_deck_preset_tag)

	_deck_name_edit = LineEdit.new()
	_deck_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_name_edit.custom_minimum_size = Vector2(180, 40)
	_deck_name_edit.max_length = 28
	_deck_name_edit.placeholder_text = "Deck Name"
	_deck_name_edit.add_theme_font_size_override("font_size", 16)
	_deck_name_edit.add_theme_color_override("font_color", Color.WHITE)
	_deck_name_edit.add_theme_color_override("font_uneditable_color", Color(0.88, 0.92, 1.0))
	_deck_name_edit.add_theme_stylebox_override("normal", _make_style(Color(0.06, 0.09, 0.16), Color(0.35, 0.56, 0.85), 1, 7, 8, 4))
	_deck_name_edit.add_theme_stylebox_override("focus", _make_style(Color(0.08, 0.12, 0.22), GOLD, 2, 7, 8, 4))
	_deck_name_edit.add_theme_stylebox_override("read_only", _make_style(Color(0.065, 0.09, 0.15, 0.85), Color(0.24, 0.34, 0.5), 1, 7, 8, 4))
	_deck_name_edit.text_submitted.connect(_on_deck_name_committed)
	_deck_name_edit.focus_exited.connect(func(): _on_deck_name_committed(_deck_name_edit.text))
	ctrl_row.add_child(_deck_name_edit)

	_new_deck_btn = Button.new()
	_new_deck_btn.text = "+ NEW"
	_new_deck_btn.custom_minimum_size = Vector2(80, 40)
	_style_btn(_new_deck_btn, Color(0.11, 0.28, 0.42), CYAN, 16, 2, 7, 10, 4)
	_new_deck_btn.pressed.connect(_on_new_deck_pressed)
	ctrl_row.add_child(_new_deck_btn)

	_clone_deck_btn = Button.new()
	_clone_deck_btn.text = "CLONE"
	_clone_deck_btn.custom_minimum_size = Vector2(82, 40)
	_style_btn(_clone_deck_btn, Color(0.16, 0.2, 0.34), Color(0.55, 0.72, 1.0), 16, 2, 7, 10, 4)
	_clone_deck_btn.pressed.connect(_on_clone_deck_pressed)
	ctrl_row.add_child(_clone_deck_btn)

	_delete_deck_btn = Button.new()
	_delete_deck_btn.text = "DELETE"
	_delete_deck_btn.custom_minimum_size = Vector2(88, 40)
	_style_btn(_delete_deck_btn, Color(0.45, 0.12, 0.16), Color(1.0, 0.42, 0.42), 16, 2, 7, 10, 4)
	_delete_deck_btn.pressed.connect(_on_delete_deck_pressed)
	ctrl_row.add_child(_delete_deck_btn)

	_use_deck_btn = Button.new()
	_use_deck_btn.text = "USE THIS DECK"
	_use_deck_btn.custom_minimum_size = Vector2(158, 40)
	_apply_title_font(_use_deck_btn)
	_style_btn(_use_deck_btn, Color(0.12, 0.46, 0.24), GREEN, 16, 2, 7, 12, 4)
	_use_deck_btn.pressed.connect(_on_use_deck_pressed)
	ctrl_row.add_child(_use_deck_btn)

	# 3. Live Deck Summary Bar (Validation + Cost Curve + Trait Synergy icons)
	var summary_panel := PanelContainer.new()
	summary_panel.add_theme_stylebox_override("panel", _make_style(BG_SURFACE, Color(0.32, 0.52, 0.85, 0.8), 1, 8, 8, 5))
	_decks_tab.add_child(summary_panel)

	var summary_vbox := VBoxContainer.new()
	summary_vbox.add_theme_constant_override("separation", 4)
	summary_panel.add_child(summary_vbox)

	var top_sum := HBoxContainer.new()
	top_sum.add_theme_constant_override("separation", 8)
	summary_vbox.add_child(top_sum)

	_validation_label = Label.new()
	_validation_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_validation_label.clip_text = true
	_validation_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_validation_label.add_theme_font_size_override("font_size", 16)
	_validation_label.add_theme_color_override("font_color", GREEN)
	top_sum.add_child(_validation_label)

	var curve_scroll := ScrollContainer.new()
	curve_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	curve_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	curve_scroll.custom_minimum_size = Vector2(280, 32)
	top_sum.add_child(curve_scroll)

	_cost_curve_row = HBoxContainer.new()
	_cost_curve_row.add_theme_constant_override("separation", 5)
	_cost_curve_row.alignment = BoxContainer.ALIGNMENT_END
	curve_scroll.add_child(_cost_curve_row)

	var trait_scroll := ScrollContainer.new()
	trait_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	trait_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	trait_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trait_scroll.custom_minimum_size = Vector2(0, 34)
	summary_vbox.add_child(trait_scroll)

	_trait_summary_row = HBoxContainer.new()
	_trait_summary_row.add_theme_constant_override("separation", 6)
	trait_scroll.add_child(_trait_summary_row)

	# 4. Filter row
	var filter_scroll := ScrollContainer.new()
	filter_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	filter_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	filter_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_scroll.custom_minimum_size = Vector2(0, 42)
	_decks_tab.add_child(filter_scroll)

	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 6)
	filter_scroll.add_child(filter_row)

	_filter_buttons.clear()
	for fopt in FILTER_OPTIONS:
		var fid: String = String(fopt["id"])
		var btn := Button.new()
		btn.text = String(fopt["label"])
		btn.custom_minimum_size = Vector2(62 if fid.begins_with("cost_") else 86, 36)
		btn.pressed.connect(_on_filter_pressed.bind(fid))
		filter_row.add_child(btn)
		_filter_buttons[fid] = btn
	_refresh_filter_buttons()

	# 5. Scrollable responsive Hero Grid
	_hero_grid_scroll = ScrollContainer.new()
	_hero_grid_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_grid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hero_grid_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_decks_tab.add_child(_hero_grid_scroll)

	_hero_grid = GridContainer.new()
	_hero_grid.columns = 5
	_hero_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_grid.add_theme_constant_override("h_separation", 8)
	_hero_grid.add_theme_constant_override("v_separation", 8)
	_hero_grid_scroll.add_child(_hero_grid)

	_build_unit_cards()


func _build_unit_cards() -> void:
	for child in _hero_grid.get_children():
		child.queue_free()
	_unit_card_refs.clear()

	var gd := _gd()
	if gd == null:
		return

	var ids: Array[String] = gd.get_shop_unit_ids()
	ids.sort_custom(func(a, b):
		var ua: Dictionary = gd.get_unit(a)
		var ub: Dictionary = gd.get_unit(b)
		var ca := int(ua.get("cost", 1))
		var cb := int(ub.get("cost", 1))
		if ca != cb:
			return ca < cb
		return String(ua.get("name", a)) < String(ub.get("name", b))
	)

	for uid in ids:
		var udata: Dictionary = gd.get_unit(uid)
		var card_info := _create_unit_card(uid, udata)
		_hero_grid.add_child(card_info["btn"])
		_unit_card_refs[uid] = card_info


func _create_unit_card(uid: String, udata: Dictionary) -> Dictionary:
	var gd := _gd()
	var cost := int(udata.get("cost", 1))
	var cost_col: Color = gd.get_cost_color(cost) if gd else Color(0.7, 0.75, 0.85)
	var u_name := String(udata.get("name", uid))
	var faction := String(udata.get("faction", "hero"))
	var traits: Array = udata.get("traits", [])
	var trait_display := " · ".join(gd.trait_names(traits)) if gd else " · ".join(traits)

	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 184)
	btn.clip_contents = true
	btn.tooltip_text = "%s (%dg • %s)\n%s\n%s: %s" % [
		u_name, cost, faction.to_upper(), trait_display,
		String(udata.get("ability_name", "")),
		String(udata.get("ability_desc", "")),
	]
	btn.pressed.connect(_on_unit_card_pressed.bind(uid))

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(root)

	# Portrait frame area
	var port_wrap := Control.new()
	port_wrap.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	port_wrap.offset_left = 4
	port_wrap.offset_right = -4
	port_wrap.offset_top = 4
	port_wrap.offset_bottom = 104
	port_wrap.clip_contents = true
	port_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(port_wrap)

	var portrait_backdrop := ColorRect.new()
	portrait_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait_backdrop.color = Color(0.035, 0.055, 0.105, 0.98)
	portrait_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	port_wrap.add_child(portrait_backdrop)

	var fallback_bg := ColorRect.new()
	fallback_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fallback_bg.color = _as_color(udata.get("color_primary"), cost_col.darkened(0.45))
	fallback_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	port_wrap.add_child(fallback_bg)

	var fallback_lbl := Label.new()
	fallback_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fallback_lbl.text = _initials(u_name)
	fallback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fallback_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_apply_title_font(fallback_lbl)
	fallback_lbl.add_theme_font_size_override("font_size", 28)
	fallback_lbl.add_theme_color_override("font_color", _as_color(udata.get("color_accent"), Color.WHITE).lightened(0.25))
	fallback_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08))
	fallback_lbl.add_theme_constant_override("outline_size", 5)
	fallback_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	port_wrap.add_child(fallback_lbl)

	var portrait := TextureRect.new()
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := _load_portrait(String(udata.get("portrait_path", "res://assets/portraits/%s.png" % uid)))
	if tex != null:
		portrait.texture = tex
		fallback_bg.visible = false
		fallback_lbl.visible = false
	port_wrap.add_child(portrait)

	# Cost orb (top-left)
	var cost_badge := PanelContainer.new()
	cost_badge.set_anchors_preset(Control.PRESET_TOP_LEFT)
	cost_badge.offset_left = 7
	cost_badge.offset_top = 7
	cost_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_badge.add_theme_stylebox_override("panel", _make_style(cost_col.darkened(0.35), cost_col.lightened(0.2), 2, 10, 6, 1))
	root.add_child(cost_badge)

	var cost_lbl := Label.new()
	cost_lbl.text = "%dg" % cost
	_apply_title_font(cost_lbl)
	cost_lbl.add_theme_font_size_override("font_size", 16)
	cost_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.8))
	cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_badge.add_child(cost_lbl)

	# In-deck badge (top-right)
	var status_badge := PanelContainer.new()
	status_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	status_badge.offset_right = -7
	status_badge.offset_top = 7
	status_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	status_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_badge.add_theme_stylebox_override("panel", _make_style(Color(0.14, 0.42, 0.2, 0.96), GOLD, 1, 8, 6, 1))
	root.add_child(status_badge)

	var status_lbl := Label.new()
	status_lbl.text = "IN DECK ✓"
	_apply_title_font(status_lbl)
	status_lbl.add_theme_font_size_override("font_size", 16)
	status_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72))
	status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_badge.add_child(status_lbl)

	# Bottom info block
	var info := VBoxContainer.new()
	info.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	info.offset_left = 7
	info.offset_right = -7
	info.offset_top = -76
	info.offset_bottom = -5
	info.add_theme_constant_override("separation", 1)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(info)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 4)
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(name_row)

	var name_lbl := Label.new()
	name_lbl.text = u_name
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_apply_title_font(name_lbl)
	name_lbl.add_theme_font_size_override("font_size", 16)
	name_lbl.add_theme_color_override("font_color", Color.WHITE)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_child(name_lbl)

	var fac_lbl := Label.new()
	fac_lbl.text = "H" if faction == "hero" else "V"
	fac_lbl.tooltip_text = faction.capitalize()
	_apply_title_font(fac_lbl)
	fac_lbl.add_theme_font_size_override("font_size", 16)
	fac_lbl.add_theme_color_override("font_color", CYAN if faction == "hero" else Color(1.0, 0.48, 0.62))
	fac_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_child(fac_lbl)

	var trait_lbl := Label.new()
	trait_lbl.text = trait_display
	trait_lbl.clip_text = true
	trait_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	trait_lbl.add_theme_font_size_override("font_size", 16)
	trait_lbl.add_theme_color_override("font_color", Color(0.68, 0.86, 1.0))
	trait_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(trait_lbl)

	var ab_lbl := Label.new()
	ab_lbl.text = "Ult: %s" % String(udata.get("ability_name", ""))
	ab_lbl.clip_text = true
	ab_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ab_lbl.add_theme_font_size_override("font_size", 16)
	ab_lbl.add_theme_color_override("font_color", Color(0.95, 0.86, 0.6))
	ab_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(ab_lbl)

	return {
		"btn": btn,
		"port_wrap": port_wrap,
		"status_badge": status_badge,
		"status_lbl": status_lbl,
		"cost": cost,
		"faction": faction,
		"cost_col": cost_col,
	}


func _build_style_tab(parent: Control) -> void:
	_style_tab = ScrollContainer.new()
	_style_tab.visible = false
	_style_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_tab.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(_style_tab)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	_style_tab.add_child(vbox)

	# 1. Arena Theme Selector
	var theme_panel := PanelContainer.new()
	theme_panel.add_theme_stylebox_override("panel", _make_style(BG_SURFACE, Color(0.32, 0.56, 0.86, 0.75), 1, 10, 12, 9))
	vbox.add_child(theme_panel)

	var theme_vbox := VBoxContainer.new()
	theme_vbox.add_theme_constant_override("separation", 7)
	theme_panel.add_child(theme_vbox)

	theme_vbox.add_child(_make_section_header("ARENA THEME", "Live-updates the 3D battle deck tiles, hull & sky"))

	_theme_grid = GridContainer.new()
	_theme_grid.columns = 4
	_theme_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_theme_grid.add_theme_constant_override("h_separation", 8)
	_theme_grid.add_theme_constant_override("v_separation", 8)
	theme_vbox.add_child(_theme_grid)

	_build_theme_cards()

	# 2. Squad Aura Ring Color
	var aura_panel := PanelContainer.new()
	aura_panel.add_theme_stylebox_override("panel", _make_style(BG_SURFACE, Color(0.32, 0.56, 0.86, 0.75), 1, 10, 12, 9))
	vbox.add_child(aura_panel)

	var aura_vbox := VBoxContainer.new()
	aura_vbox.add_theme_constant_override("separation", 7)
	aura_panel.add_child(aura_vbox)

	aura_vbox.add_child(_make_section_header("SQUAD AURA RING", "Player hero base ring color (enemies stay crimson)"))

	_aura_grid = GridContainer.new()
	_aura_grid.columns = 5
	_aura_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_aura_grid.add_theme_constant_override("h_separation", 8)
	_aura_grid.add_theme_constant_override("v_separation", 8)
	aura_vbox.add_child(_aura_grid)

	_build_aura_buttons()

	# 3. Commander Profile
	var cmd_panel := PanelContainer.new()
	cmd_panel.add_theme_stylebox_override("panel", _make_style(BG_SURFACE, Color(0.32, 0.56, 0.86, 0.75), 1, 10, 12, 9))
	vbox.add_child(cmd_panel)

	var cmd_outer := VBoxContainer.new()
	cmd_outer.add_theme_constant_override("separation", 7)
	cmd_panel.add_child(cmd_outer)

	cmd_outer.add_child(_make_section_header("COMMANDER PROFILE", "Displayed in the battle HUD top bar"))

	_commander_box = BoxContainer.new()
	_commander_box.vertical = false
	_commander_box.add_theme_constant_override("separation", 14)
	cmd_outer.add_child(_commander_box)

	var name_group := HBoxContainer.new()
	name_group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_group.add_theme_constant_override("separation", 8)
	_commander_box.add_child(name_group)

	var emb_frame := PanelContainer.new()
	emb_frame.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.08, 0.14), GOLD, 2, 8, 5, 5))
	name_group.add_child(emb_frame)

	_emblem_preview = TextureRect.new()
	_emblem_preview.custom_minimum_size = Vector2(36, 36)
	_emblem_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_emblem_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emb_frame.add_child(_emblem_preview)

	var name_col := VBoxContainer.new()
	name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_col.add_theme_constant_override("separation", 2)
	name_group.add_child(name_col)

	_commander_name_edit = LineEdit.new()
	_commander_name_edit.custom_minimum_size = Vector2(180, 40)
	_commander_name_edit.max_length = 22
	_commander_name_edit.placeholder_text = "Commander Name"
	_commander_name_edit.add_theme_font_size_override("font_size", 16)
	_commander_name_edit.add_theme_color_override("font_color", Color.WHITE)
	_commander_name_edit.add_theme_stylebox_override("normal", _make_style(Color(0.06, 0.09, 0.16), Color(0.35, 0.56, 0.85), 1, 7, 10, 4))
	_commander_name_edit.add_theme_stylebox_override("focus", _make_style(Color(0.08, 0.12, 0.22), GOLD, 2, 7, 10, 4))
	_commander_name_edit.text_submitted.connect(_on_commander_name_committed)
	_commander_name_edit.focus_exited.connect(func(): _on_commander_name_committed(_commander_name_edit.text))
	name_col.add_child(_commander_name_edit)

	_commander_saved_label = Label.new()
	_commander_saved_label.text = "Changes save automatically"
	_commander_saved_label.add_theme_font_size_override("font_size", 16)
	_commander_saved_label.add_theme_color_override("font_color", Color(0.66, 0.78, 0.94))
	name_col.add_child(_commander_saved_label)

	_emblem_row = HBoxContainer.new()
	_emblem_row.add_theme_constant_override("separation", 8)
	_emblem_row.size_flags_horizontal = Control.SIZE_SHRINK_END
	_emblem_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_commander_box.add_child(_emblem_row)

	_build_emblem_buttons()

	# 4. Battle Preferences
	var pref_panel := PanelContainer.new()
	pref_panel.add_theme_stylebox_override("panel", _make_style(BG_SURFACE, Color(0.32, 0.56, 0.86, 0.75), 1, 10, 12, 9))
	vbox.add_child(pref_panel)

	var pref_vbox := VBoxContainer.new()
	pref_vbox.add_theme_constant_override("separation", 8)
	pref_panel.add_child(pref_vbox)

	pref_vbox.add_child(_make_section_header("BATTLE PREFERENCES", "Defaults applied when starting new runs"))

	var pref_flow := HFlowContainer.new()
	pref_flow.add_theme_constant_override("h_separation", 10)
	pref_flow.add_theme_constant_override("v_separation", 8)
	pref_vbox.add_child(pref_flow)

	# Speed pill group
	var speed_wrap := HBoxContainer.new()
	speed_wrap.add_theme_constant_override("separation", 6)
	pref_flow.add_child(speed_wrap)

	var speed_lbl := Label.new()
	speed_lbl.text = "DEFAULT SPEED:"
	speed_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_apply_title_font(speed_lbl)
	speed_lbl.add_theme_font_size_override("font_size", 16)
	speed_lbl.add_theme_color_override("font_color", Color(0.84, 0.92, 1.0))
	speed_wrap.add_child(speed_lbl)

	_speed_btn_refs.clear()
	for sopt in SPEED_OPTIONS:
		var val: float = float(sopt["value"])
		var btn := Button.new()
		btn.text = String(sopt["label"])
		btn.custom_minimum_size = Vector2(64, 40)
		btn.pressed.connect(_on_speed_selected.bind(val))
		speed_wrap.add_child(btn)
		_speed_btn_refs[str(val)] = btn

	_shake_btn = Button.new()
	_shake_btn.custom_minimum_size = Vector2(160, 40)
	_shake_btn.pressed.connect(_on_toggle_shake)
	pref_flow.add_child(_shake_btn)

	_bubbles_btn = Button.new()
	_bubbles_btn.custom_minimum_size = Vector2(214, 40)
	_bubbles_btn.pressed.connect(_on_toggle_bubbles)
	pref_flow.add_child(_bubbles_btn)

	_sound_btn = Button.new()
	_sound_btn.custom_minimum_size = Vector2(156, 40)
	_sound_btn.pressed.connect(_on_toggle_sound)
	pref_flow.add_child(_sound_btn)

	_haptics_btn = Button.new()
	_haptics_btn.custom_minimum_size = Vector2(174, 40)
	_haptics_btn.pressed.connect(_on_toggle_haptics)
	pref_flow.add_child(_haptics_btn)


func _make_section_header(title_text: String, sub_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var lbl := Label.new()
	lbl.text = title_text
	_apply_title_font(lbl)
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", GOLD)
	row.add_child(lbl)

	var sub := Label.new()
	sub.text = sub_text
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(0.68, 0.8, 0.96))
	row.add_child(sub)
	return row


func _build_theme_cards() -> void:
	for child in _theme_grid.get_children():
		child.queue_free()
	_theme_card_refs.clear()

	var gd := _gd()
	if gd == null:
		return
	var themes := _get_entries_array(gd.ARENA_THEMES)
	for tdata_raw in themes:
		if not (tdata_raw is Dictionary):
			continue
		var tdata: Dictionary = tdata_raw
		var tid := String(tdata.get("id", ""))
		if tid.is_empty():
			continue

		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 138)
		btn.pressed.connect(_on_theme_selected.bind(tid))
		_theme_grid.add_child(btn)

		var vb := VBoxContainer.new()
		vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 10
		vb.offset_right = -10
		vb.offset_top = 8
		vb.offset_bottom = -8
		vb.add_theme_constant_override("separation", 5)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(vb)

		# 4-color swatch bar
		var swatch_row := HBoxContainer.new()
		swatch_row.add_theme_constant_override("separation", 4)
		swatch_row.custom_minimum_size = Vector2(0, 26)
		swatch_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(swatch_row)

		var swatches := [
			_as_color(tdata.get("player_tile"), Color(0.18, 0.34, 0.56)),
			_as_color(tdata.get("hull_color"), Color(0.14, 0.17, 0.24)),
			_as_color(tdata.get("enemy_tile"), Color(0.42, 0.18, 0.24)),
			_as_color(tdata.get("accent_glow"), CYAN),
		]
		for sc in swatches:
			var sp := Panel.new()
			sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
			sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sp.add_theme_stylebox_override("panel", _make_style(sc, Color(1, 1, 1, 0.28), 1, 5, 0, 0))
			swatch_row.add_child(sp)

		var name_row := HBoxContainer.new()
		name_row.add_theme_constant_override("separation", 4)
		name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(name_row)

		var n_lbl := Label.new()
		n_lbl.text = String(tdata.get("name", tid))
		n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n_lbl.clip_text = true
		n_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_apply_title_font(n_lbl)
		n_lbl.add_theme_font_size_override("font_size", 16)
		n_lbl.add_theme_color_override("font_color", Color.WHITE)
		n_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_row.add_child(n_lbl)

		var check_lbl := Label.new()
		check_lbl.text = "✓"
		_apply_title_font(check_lbl)
		check_lbl.add_theme_font_size_override("font_size", 16)
		check_lbl.add_theme_color_override("font_color", GOLD)
		check_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_row.add_child(check_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = String(tdata.get("desc", ""))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.clip_text = true
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc_lbl.add_theme_font_size_override("font_size", 16)
		desc_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.98))
		desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(desc_lbl)

		_theme_card_refs[tid] = {"btn": btn, "check": check_lbl, "accent": swatches[3]}


func _build_aura_buttons() -> void:
	for child in _aura_grid.get_children():
		child.queue_free()
	_aura_btn_refs.clear()

	var gd := _gd()
	if gd == null:
		return
	var styles := _get_entries_array(gd.AURA_STYLES)
	for sdata_raw in styles:
		if not (sdata_raw is Dictionary):
			continue
		var sdata: Dictionary = sdata_raw
		var sid := String(sdata.get("id", ""))
		var scol: Color = _as_color(sdata.get("color"), CYAN)
		if sid.is_empty():
			continue

		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 60)
		btn.pressed.connect(_on_aura_selected.bind(sid))
		_aura_grid.add_child(btn)

		var hb := HBoxContainer.new()
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 10
		hb.offset_right = -10
		hb.offset_top = 6
		hb.offset_bottom = -6
		hb.add_theme_constant_override("separation", 8)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(hb)

		# Glowing concentric aura ring swatch
		var ring_outer := Panel.new()
		ring_outer.custom_minimum_size = Vector2(32, 32)
		ring_outer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ring_outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring_outer.add_theme_stylebox_override("panel", _make_style(scol.darkened(0.65), scol, 4, 16, 0, 0))
		hb.add_child(ring_outer)

		var ring_core := Panel.new()
		ring_core.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		ring_core.offset_left = -7
		ring_core.offset_right = 7
		ring_core.offset_top = -7
		ring_core.offset_bottom = 7
		ring_core.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring_core.add_theme_stylebox_override("panel", _make_style(scol.lightened(0.28), Color.WHITE, 1, 7, 0, 0))
		ring_outer.add_child(ring_core)

		var lbl := Label.new()
		lbl.text = String(sdata.get("name", sid))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 16)
		lbl.add_theme_color_override("font_color", Color.WHITE)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(lbl)

		var chk := Label.new()
		chk.text = "✓"
		chk.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chk.add_theme_font_size_override("font_size", 16)
		chk.add_theme_color_override("font_color", GOLD)
		chk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(chk)

		_aura_btn_refs[sid] = {"btn": btn, "check": chk, "color": scol}


func _build_emblem_buttons() -> void:
	for child in _emblem_row.get_children():
		child.queue_free()
	_emblem_btn_refs.clear()

	var gd := _gd()
	if gd == null:
		return
	var emblems := _get_entries_array(gd.COMMANDER_EMBLEMS)
	for entry in emblems:
		var eid := ""
		var icon_name := ""
		var tip := ""
		if entry is Dictionary:
			eid = String(entry.get("id", entry.get("icon", "")))
			icon_name = String(entry.get("icon", eid))
			tip = String(entry.get("name", eid))
		else:
			eid = String(entry)
			icon_name = eid
			tip = eid.replace("trait_", "").capitalize()
		if eid.is_empty():
			continue

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(46, 46)
		btn.tooltip_text = tip
		var tex := _load_icon(icon_name)
		if tex != null:
			btn.icon = tex
			btn.expand_icon = true
			btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			btn.add_theme_constant_override("icon_max_width", 30)
		else:
			btn.text = _initials(tip)
		btn.pressed.connect(_on_emblem_selected.bind(eid))
		_emblem_row.add_child(btn)
		_emblem_btn_refs[eid] = {"btn": btn, "icon": icon_name}


# ------------------------------------------------------------------------------
# State Sync & Refresh
# ------------------------------------------------------------------------------

func _sync_from_managers() -> void:
	var dm := _dm()
	if dm == null:
		return
	var decks: Array = dm.get_all_decks()
	var valid_ids: Array[String] = []
	for d in decks:
		valid_ids.append(String(d.get("id", "")))
	if _selected_deck_id.is_empty() or not (_selected_deck_id in valid_ids):
		_selected_deck_id = dm.get_active_deck_id()
		if _selected_deck_id.is_empty() and not valid_ids.is_empty():
			_selected_deck_id = valid_ids[0]

	_refresh_deck_pills()
	_refresh_deck_controls()
	_refresh_summary_bar()
	_refresh_all_unit_cards()
	_refresh_style_tab()


func _get_deck_by_id(deck_id: String) -> Dictionary:
	var dm := _dm()
	if dm == null:
		return {}
	for d in dm.get_all_decks():
		if String(d.get("id", "")) == deck_id:
			return d
	return dm.get_active_deck()


func _get_selected_deck() -> Dictionary:
	return _get_deck_by_id(_selected_deck_id)


func _show_tab(idx: int) -> void:
	_current_tab = clampi(idx, 0, 1)
	_decks_tab.visible = (_current_tab == 0)
	_style_tab.visible = (_current_tab == 1)
	if _current_tab == 0:
		_style_btn(_tab_decks_btn, Color(0.14, 0.34, 0.58), GOLD, 16, 2, 8)
		_style_btn(_tab_style_btn, Color(0.09, 0.13, 0.22), Color(0.32, 0.44, 0.62), 16, 1, 8)
	else:
		_style_btn(_tab_decks_btn, Color(0.09, 0.13, 0.22), Color(0.32, 0.44, 0.62), 16, 1, 8)
		_style_btn(_tab_style_btn, Color(0.14, 0.34, 0.58), GOLD, 16, 2, 8)
		_refresh_style_tab()


func _refresh_deck_pills() -> void:
	for child in _deck_pills_row.get_children():
		child.queue_free()

	var dm := _dm()
	if dm == null:
		return
	var active_id: String = dm.get_active_deck_id()
	for d in dm.get_all_decks():
		var did := String(d.get("id", ""))
		var dname := String(d.get("name", did))
		var units: Array = d.get("unit_ids", [])
		var is_active := (did == active_id)
		var is_selected := (did == _selected_deck_id)

		var btn := Button.new()
		btn.text = "%s%s (%d)" % ["★ " if is_active else "", dname, units.size()]
		btn.custom_minimum_size = Vector2(0, 38)
		btn.tooltip_text = String(d.get("desc", "Custom deck"))

		if is_selected and is_active:
			_style_btn(btn, Color(0.24, 0.38, 0.14), GOLD, 16, 2, 14, 12, 4)
		elif is_selected:
			_style_btn(btn, Color(0.14, 0.36, 0.62), CYAN, 16, 2, 14, 12, 4)
		elif is_active:
			_style_btn(btn, Color(0.12, 0.22, 0.18), GOLD, 16, 2, 14, 12, 4)
		else:
			_style_btn(btn, Color(0.09, 0.12, 0.21), Color(0.32, 0.42, 0.58), 16, 1, 14, 12, 4)

		btn.pressed.connect(_on_deck_pill_pressed.bind(did))
		_deck_pills_row.add_child(btn)


func _refresh_deck_controls() -> void:
	var dm := _dm()
	var deck := _get_selected_deck()
	if dm == null or deck.is_empty():
		return
	var did := String(deck.get("id", ""))
	var is_preset := bool(deck.get("is_preset", false))
	var is_active: bool = (did == String(dm.get_active_deck_id()))

	_updating_controls = true
	_deck_name_edit.text = String(deck.get("name", ""))
	_deck_name_edit.editable = not is_preset
	_deck_preset_tag.text = "PRESET" if is_preset else "CUSTOM"
	_deck_preset_tag.add_theme_color_override("font_color", CYAN if is_preset else GOLD)
	_updating_controls = false

	_delete_deck_btn.disabled = is_preset

	var val: Dictionary = dm.validate_deck(deck.get("unit_ids", []))
	var is_valid := bool(val.get("valid", false))
	if is_active:
		_use_deck_btn.text = "ACTIVE ✓"
		_use_deck_btn.disabled = true
		_style_btn(_use_deck_btn, Color(0.18, 0.36, 0.18), GOLD, 16, 2, 7, 12, 4)
	elif is_valid:
		_use_deck_btn.text = "USE THIS DECK"
		_use_deck_btn.disabled = false
		_style_btn(_use_deck_btn, Color(0.1, 0.5, 0.26), GREEN, 16, 2, 7, 12, 4)
	else:
		_use_deck_btn.text = "INVALID DECK"
		_use_deck_btn.disabled = true
		_style_btn(_use_deck_btn, Color(0.32, 0.12, 0.14), RED, 16, 1, 7, 12, 4)


func _refresh_summary_bar() -> void:
	var dm := _dm()
	var gd := _gd()
	var deck := _get_selected_deck()
	if dm == null or deck.is_empty():
		return

	var unit_ids: Array = deck.get("unit_ids", [])
	var val: Dictionary = dm.validate_deck(unit_ids)
	var is_valid := bool(val.get("valid", false))
	var warnings: Array = val.get("warnings", [])
	var cost_counts: Dictionary = val.get("cost_counts", {})
	var trait_counts: Dictionary = val.get("trait_counts", {})

	if not _notice_text.is_empty():
		_validation_label.text = _notice_text
		_validation_label.add_theme_color_override("font_color", CYAN)
	elif is_valid and warnings.is_empty():
		_validation_label.text = "✓ Ready! %d heroes selected" % unit_ids.size()
		_validation_label.add_theme_color_override("font_color", GREEN)
	elif is_valid:
		_validation_label.text = "⚠ %d heroes • %s" % [unit_ids.size(), String(warnings[0])]
		_validation_label.add_theme_color_override("font_color", AMBER)
	else:
		var msg := String(warnings[0]) if not warnings.is_empty() else "Need at least 8 heroes"
		_validation_label.text = "✕ %d selected • %s" % [unit_ids.size(), msg]
		_validation_label.add_theme_color_override("font_color", RED)

	# Cost curve badges
	for child in _cost_curve_row.get_children():
		child.queue_free()
	for c in range(1, 6):
		var count := int(cost_counts.get(c, cost_counts.get(str(c), 0)))
		var c_col: Color = gd.get_cost_color(c) if gd else Color(0.7, 0.78, 0.9)
		var pill := PanelContainer.new()
		var bg := c_col.darkened(0.72) if count > 0 else Color(0.08, 0.1, 0.16, 0.7)
		var bdr := c_col if count > 0 else Color(0.24, 0.28, 0.36)
		pill.add_theme_stylebox_override("panel", _make_style(bg, bdr, 1, 6, 6, 1))
		var lbl := Label.new()
		lbl.text = "%dg:%d" % [c, count]
		lbl.add_theme_font_size_override("font_size", 16)
		lbl.add_theme_color_override("font_color", c_col.lightened(0.3) if count > 0 else Color(0.5, 0.56, 0.68))
		pill.add_child(lbl)
		_cost_curve_row.add_child(pill)

	# Trait synergy chips
	for child in _trait_summary_row.get_children():
		child.queue_free()
	if gd == null:
		return

	var trait_keys: Array = gd.TRAITS.keys()
	trait_keys.sort_custom(func(a, b):
		var ca := int(trait_counts.get(String(a), 0))
		var cb := int(trait_counts.get(String(b), 0))
		if ca != cb:
			return ca > cb
		return String(a) < String(b)
	)

	for tk in trait_keys:
		var tid := String(tk)
		var tdata: Dictionary = gd.TRAITS[tk]
		var count := int(trait_counts.get(tid, 0))
		var thresholds: Array = tdata.get("thresholds", [2])
		var min_th := int(thresholds[0]) if not thresholds.is_empty() else 2
		var tcol: Color = _as_color(tdata.get("color"), CYAN)
		var reachable := count >= min_th

		var chip := PanelContainer.new()
		chip.tooltip_text = "%s: %d in deck (threshold: %d)" % [String(tdata.get("name", tid)), count, min_th]
		var bg := tcol.darkened(0.62) if reachable else Color(0.08, 0.1, 0.17, 0.8)
		var bdr := tcol if reachable else Color(0.24, 0.3, 0.42, 0.65)
		chip.add_theme_stylebox_override("panel", _make_style(bg, bdr, 1, 6, 6, 2))
		_trait_summary_row.add_child(chip)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 4)
		chip.add_child(hb)

		var tex := _load_icon(_trait_icon_key(tid))
		if tex != null:
			var icon := TextureRect.new()
			icon.texture = tex
			icon.custom_minimum_size = Vector2(20, 20)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.modulate = Color.WHITE if count > 0 else Color(0.6, 0.65, 0.75, 0.45)
			hb.add_child(icon)

		var clbl := Label.new()
		clbl.text = str(count)
		clbl.add_theme_font_size_override("font_size", 16)
		clbl.add_theme_color_override("font_color", tcol.lightened(0.35) if reachable else Color(0.62, 0.68, 0.8))
		hb.add_child(clbl)


func _refresh_filter_buttons() -> void:
	for fid in _filter_buttons.keys():
		var btn: Button = _filter_buttons[fid]
		if String(fid) == _current_filter:
			_style_btn(btn, Color(0.16, 0.38, 0.66), GOLD, 16, 2, 12, 8, 3)
		else:
			_style_btn(btn, Color(0.09, 0.12, 0.2), Color(0.3, 0.4, 0.56), 16, 1, 12, 8, 3)


func _refresh_all_unit_cards() -> void:
	var deck := _get_selected_deck()
	var unit_ids: Array = deck.get("unit_ids", [])
	var included_set: Dictionary = {}
	for u in unit_ids:
		included_set[String(u)] = true

	for uid in _unit_card_refs.keys():
		_refresh_single_unit_card(String(uid), included_set.has(String(uid)))


func _refresh_single_unit_card(uid: String, is_included: bool) -> void:
	if not _unit_card_refs.has(uid):
		return
	var ref: Dictionary = _unit_card_refs[uid]
	var btn: Button = ref["btn"]
	var cost := int(ref["cost"])
	var faction := String(ref["faction"])
	var cost_col: Color = ref["cost_col"]

	var match_filter := true
	match _current_filter:
		"hero":
			match_filter = (faction == "hero")
		"villain":
			match_filter = (faction == "villain")
		"cost_1", "cost_2", "cost_3", "cost_4", "cost_5":
			var target_cost := int(_current_filter.trim_prefix("cost_"))
			match_filter = (cost == target_cost)
		_:
			match_filter = true
	btn.visible = match_filter

	var cc := get_node_or_null("/root/CloudClient")
	var unlocked: bool = true if cc == null else bool(cc.is_unit_unlocked(uid))
	var port_wrap: Control = ref["port_wrap"]
	var status_badge: PanelContainer = ref["status_badge"]
	if not unlocked:
		_style_btn(btn, Color(0.05, 0.06, 0.10, 0.90), Color(0.38, 0.36, 0.44), 16, 1, 9, 0, 0)
		port_wrap.modulate = Color(0.45, 0.45, 0.55, 0.65)
		status_badge.visible = false
	elif is_included:
		_style_btn(btn, Color(0.1, 0.16, 0.26, 0.98), GOLD, 16, 3, 9, 0, 0)
		port_wrap.modulate = Color.WHITE
		status_badge.visible = true
	else:
		_style_btn(btn, Color(0.06, 0.08, 0.14, 0.88), cost_col.darkened(0.5), 16, 1, 9, 0, 0)
		port_wrap.modulate = Color(0.66, 0.72, 0.84, 0.72)
		status_badge.visible = false


func _refresh_style_tab() -> void:
	var dm := _dm()
	if dm == null:
		return

	# Arena themes
	var cur_theme := String(dm.arena_theme_id)
	for tid in _theme_card_refs.keys():
		var ref: Dictionary = _theme_card_refs[tid]
		var btn: Button = ref["btn"]
		var chk: Label = ref["check"]
		var accent: Color = ref["accent"]
		var active := (String(tid) == cur_theme)
		chk.visible = active
		if active:
			_style_btn(btn, Color(0.12, 0.2, 0.34, 0.98), GOLD, 16, 3, 10, 0, 0)
		else:
			_style_btn(btn, BG_CARD, accent.darkened(0.42), 16, 1, 10, 0, 0)

	# Aura styles
	var cur_aura := String(dm.aura_style_id)
	for sid in _aura_btn_refs.keys():
		var ref: Dictionary = _aura_btn_refs[sid]
		var btn: Button = ref["btn"]
		var chk: Label = ref["check"]
		var col: Color = ref["color"]
		var active := (String(sid) == cur_aura)
		chk.visible = active
		if active:
			_style_btn(btn, col.darkened(0.62), GOLD, 16, 3, 10, 0, 0)
		else:
			_style_btn(btn, BG_CARD, col.darkened(0.35), 16, 1, 10, 0, 0)

	# Commander profile
	_updating_controls = true
	if not _commander_name_edit.has_focus():
		_commander_name_edit.text = String(dm.commander_name)
	_updating_controls = false

	var cur_emblem := String(dm.commander_emblem)
	_emblem_preview.texture = _load_icon(cur_emblem)
	for eid in _emblem_btn_refs.keys():
		var ref: Dictionary = _emblem_btn_refs[eid]
		var btn: Button = ref["btn"]
		if String(eid) == cur_emblem:
			_style_btn(btn, Color(0.18, 0.3, 0.48), GOLD, 16, 3, 10, 4, 4)
		else:
			_style_btn(btn, Color(0.07, 0.1, 0.18), Color(0.3, 0.4, 0.56), 16, 1, 10, 4, 4)

	# Battle preferences
	var cur_speed := float(dm.default_speed)
	for s_key in _speed_btn_refs.keys():
		var val := float(s_key)
		var btn: Button = _speed_btn_refs[s_key]
		if is_equal_approx(cur_speed, val):
			_style_btn(btn, Color(0.76, 0.58, 0.12), Color(1.0, 0.94, 0.52), 16, 2, 8, 10, 4)
		else:
			_style_btn(btn, Color(0.09, 0.13, 0.22), Color(0.34, 0.44, 0.6), 16, 1, 8, 10, 4)

	var shake_on := bool(dm.camera_shake)
	_shake_btn.text = "SHAKE: ON" if shake_on else "SHAKE: OFF"
	_style_btn(_shake_btn, Color(0.12, 0.36, 0.28) if shake_on else Color(0.16, 0.14, 0.2), GREEN if shake_on else Color(0.45, 0.45, 0.58), 16, 2, 8, 12, 4)

	var bub_on := bool(dm.speech_bubbles)
	_bubbles_btn.text = "SPEECH BUBBLES: ON" if bub_on else "SPEECH BUBBLES: OFF"
	_style_btn(_bubbles_btn, Color(0.12, 0.32, 0.44) if bub_on else Color(0.16, 0.14, 0.2), CYAN if bub_on else Color(0.45, 0.45, 0.58), 16, 2, 8, 12, 4)

	_sync_sound_button()
	_sync_haptics_button()


func _sync_sound_button() -> void:
	if _sound_btn == null:
		return
	var am := _am()
	var muted := bool(am.is_muted()) if (am and am.has_method("is_muted")) else false
	_sound_btn.text = "SOUND: MUTED" if muted else "SOUND: ON"
	_style_btn(_sound_btn, Color(0.34, 0.16, 0.18) if muted else Color(0.12, 0.34, 0.28), Color(0.95, 0.45, 0.45) if muted else GREEN, 16, 2, 8, 12, 4)


func _sync_haptics_button() -> void:
	if _haptics_btn == null:
		return
	Haptics._ensure_loaded()
	var on := Haptics.enabled
	_haptics_btn.text = "VIBRATION: ON" if on else "VIBRATION: OFF"
	_style_btn(_haptics_btn, Color(0.24, 0.16, 0.38) if on else Color(0.16, 0.14, 0.2), Color(0.76, 0.55, 1.0) if on else Color(0.45, 0.45, 0.58), 16, 2, 8, 12, 4)


func _update_responsive_layout() -> void:
	if get_viewport() == null or _panel == null:
		return
	var vp_w := get_viewport().get_visible_rect().size.x
	var is_wide := vp_w >= 960.0

	if is_wide:
		_panel.offset_left = 18
		_panel.offset_right = -18
		_panel.offset_top = 14
		_panel.offset_bottom = -14
	else:
		_panel.offset_left = 10
		_panel.offset_right = -10
		_panel.offset_top = 14
		_panel.offset_bottom = -14

	if _hero_grid != null:
		if vp_w >= 1080.0:
			_hero_grid.columns = 5
		elif vp_w >= 860.0:
			_hero_grid.columns = 4
		elif vp_w >= 640.0:
			_hero_grid.columns = 3
		else:
			_hero_grid.columns = 2

	if _theme_grid != null:
		_theme_grid.columns = 4 if is_wide else 2

	if _aura_grid != null:
		_aura_grid.columns = 5 if is_wide else 2

	if _commander_box != null:
		_commander_box.vertical = not is_wide
	if _emblem_row != null:
		_emblem_row.size_flags_horizontal = Control.SIZE_SHRINK_END if is_wide else Control.SIZE_SHRINK_CENTER


func _show_notice(text: String) -> void:
	_notice_text = text
	_notice_timer = 2.6
	_refresh_summary_bar()


# ------------------------------------------------------------------------------
# Callbacks — Tab 0 (Hero Decks)
# ------------------------------------------------------------------------------

func _on_deck_pill_pressed(deck_id: String) -> void:
	_play_sfx("ui_click")
	_selected_deck_id = deck_id
	_notice_text = ""
	_notice_timer = 0.0
	_refresh_deck_pills()
	_refresh_deck_controls()
	_refresh_summary_bar()
	_refresh_all_unit_cards()


func _on_filter_pressed(filter_id: String) -> void:
	_play_sfx("ui_click")
	_current_filter = filter_id
	_refresh_filter_buttons()
	_refresh_all_unit_cards()


func _build_starter_custom_ids() -> Array[String]:
	var gd := _gd()
	if gd == null:
		return []
	var all_ids: Array[String] = gd.get_shop_unit_ids()
	all_ids.sort_custom(func(a, b):
		var ca := int(gd.get_unit(a).get("cost", 1))
		var cb := int(gd.get_unit(b).get("cost", 1))
		return ca < cb if ca != cb else a < b
	)
	var pick: Array[String] = []
	for uid in all_ids:
		if pick.size() >= 10:
			break
		pick.append(uid)
	return pick


func _on_new_deck_pressed() -> void:
	var dm := _dm()
	if dm == null:
		return
	_play_sfx("ui_click")
	var starter := _build_starter_custom_ids()
	var custom_num: int = int(dm.get_all_decks().size()) + 1
	var new_id: String = dm.create_custom_deck("Custom Squad %d" % custom_num, starter)
	if not new_id.is_empty():
		_selected_deck_id = new_id
		_refresh_deck_pills()
		_refresh_deck_controls()
		_refresh_summary_bar()
		_refresh_all_unit_cards()
		_show_notice("Created new custom deck! Click cards to customize.")


func _on_clone_deck_pressed() -> void:
	var dm := _dm()
	if dm == null or _selected_deck_id.is_empty():
		return
	_play_sfx("ui_click")
	var new_id: String = dm.duplicate_deck(_selected_deck_id)
	if not new_id.is_empty():
		_selected_deck_id = new_id
		_refresh_deck_pills()
		_refresh_deck_controls()
		_refresh_summary_bar()
		_refresh_all_unit_cards()
		_show_notice("Cloned deck! Edit heroes or rename above.")


func _on_delete_deck_pressed() -> void:
	var dm := _dm()
	if dm == null or _selected_deck_id.is_empty():
		return
	var deck := _get_selected_deck()
	if bool(deck.get("is_preset", false)):
		return
	_play_sfx("ui_click")
	if dm.delete_custom_deck(_selected_deck_id):
		_selected_deck_id = dm.get_active_deck_id()
		_refresh_deck_pills()
		_refresh_deck_controls()
		_refresh_summary_bar()
		_refresh_all_unit_cards()
		_show_notice("Deleted custom deck.")


func _on_use_deck_pressed() -> void:
	var dm := _dm()
	if dm == null or _selected_deck_id.is_empty():
		return
	if dm.set_active_deck(_selected_deck_id):
		_play_sfx("unit_place")
		_refresh_deck_pills()
		_refresh_deck_controls()
		_show_notice("Active deck updated for next battle!")
	else:
		_play_sfx("ui_click")
		_show_notice("Deck needs at least 8 valid heroes to activate.")


func _on_deck_name_committed(new_text: String) -> void:
	if _updating_controls:
		return
	var dm := _dm()
	if dm == null:
		return
	var deck := _get_selected_deck()
	if deck.is_empty() or bool(deck.get("is_preset", false)):
		return
	var trimmed := new_text.strip_edges()
	if trimmed.is_empty():
		trimmed = String(deck.get("name", "Custom Deck"))
		_updating_controls = true
		_deck_name_edit.text = trimmed
		_updating_controls = false
		return
	if trimmed == String(deck.get("name", "")):
		return
	var did := String(deck.get("id", ""))
	if dm.update_custom_deck(did, trimmed, deck.get("unit_ids", [])):
		_refresh_deck_pills()
		_refresh_deck_controls()


func _on_unit_card_pressed(uid: String) -> void:
	var cc := get_node_or_null("/root/CloudClient")
	if cc != null and not bool(cc.is_unit_unlocked(uid)):
		_show_notice("Locked! Unlock this hero in Collection & Chests.")
		return
	var dm := _dm()
	if dm == null:
		return
	var deck := _get_selected_deck()
	if deck.is_empty():
		return

	var target_id := String(deck.get("id", ""))
	var cloned_from_preset := false
	if bool(deck.get("is_preset", false)):
		var clone_id: String = dm.duplicate_deck(target_id)
		if clone_id.is_empty():
			return
		target_id = clone_id
		_selected_deck_id = clone_id
		deck = _get_deck_by_id(clone_id)
		cloned_from_preset = true

	var next_ids: Array[String] = []
	var found := false
	for u in deck.get("unit_ids", []):
		var s := String(u)
		if s == uid:
			found = true
		else:
			next_ids.append(s)
	if not found:
		next_ids.append(uid)

	var dname := String(deck.get("name", "Custom Deck"))
	if not dm.update_custom_deck(target_id, dname, next_ids):
		_show_notice("Couldn't update deck.")
		return

	_play_sfx("ui_click")
	_refresh_deck_pills()
	_refresh_deck_controls()
	if cloned_from_preset:
		_refresh_all_unit_cards()
		_show_notice("Cloned preset to \"%s\" — editing live!" % dname)
	else:
		_refresh_single_unit_card(uid, not found)
		_refresh_summary_bar()


# ------------------------------------------------------------------------------
# Callbacks — Tab 1 (Arena & Style)
# ------------------------------------------------------------------------------

func _on_theme_selected(theme_id: String) -> void:
	var dm := _dm()
	if dm == null:
		return
	_play_sfx("ui_click")
	dm.arena_theme_id = theme_id
	dm.save_customization()
	_refresh_style_tab()


func _on_aura_selected(aura_id: String) -> void:
	var dm := _dm()
	if dm == null:
		return
	_play_sfx("ui_click")
	dm.aura_style_id = aura_id
	dm.save_customization()
	_refresh_style_tab()


func _on_commander_name_committed(new_text: String) -> void:
	if _updating_controls:
		return
	var dm := _dm()
	if dm == null:
		return
	var clean := new_text.strip_edges()
	if clean.is_empty():
		clean = "Commander"
		_updating_controls = true
		_commander_name_edit.text = clean
		_updating_controls = false
	if clean != String(dm.commander_name):
		dm.commander_name = clean
		dm.save_customization()
		if _commander_saved_label:
			_commander_saved_label.text = "Saved as \"%s\"" % clean


func _on_emblem_selected(emblem_id: String) -> void:
	var dm := _dm()
	if dm == null:
		return
	_play_sfx("ui_click")
	dm.commander_emblem = emblem_id
	dm.save_customization()
	_refresh_style_tab()


func _on_speed_selected(speed_val: float) -> void:
	var dm := _dm()
	if dm == null:
		return
	_play_sfx("ui_click")
	dm.default_speed = speed_val
	dm.save_customization()
	_refresh_style_tab()


func _on_toggle_shake() -> void:
	var dm := _dm()
	if dm == null:
		return
	_play_sfx("ui_click")
	dm.camera_shake = not bool(dm.camera_shake)
	dm.save_customization()
	_refresh_style_tab()


func _on_toggle_bubbles() -> void:
	var dm := _dm()
	if dm == null:
		return
	_play_sfx("ui_click")
	dm.speech_bubbles = not bool(dm.speech_bubbles)
	dm.save_customization()
	_refresh_style_tab()


func _on_toggle_sound() -> void:
	var am := _am()
	if am and am.has_method("toggle_mute"):
		am.toggle_mute()
	_sync_sound_button()


func _on_toggle_haptics() -> void:
	Haptics.set_enabled(not Haptics.enabled)
	_sync_haptics_button()
