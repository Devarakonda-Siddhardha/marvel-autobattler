extends Control

## Bold Main Menu with title_bg.png, Play, Roster/Synergy Codex modal,
## How to Play overlay, and Sound toggle.

var _sound_btn: Button
var _haptics_btn: Button
var _codex_overlay: ColorRect
var _how_to_overlay: ColorRect
var _codex_roster_scroll: ScrollContainer
var _codex_synergy_scroll: ScrollContainer
var _tab_roster_btn: Button
var _tab_synergy_btn: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_sync_sound_button()
	var am := get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_music"):
		am.play_music("menu")


func _make_style(bg: Color, border: Color, border_w: int = 2, radius: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


func _style_btn(btn: Button, bg: Color, border: Color, font_size: int = 20) -> void:
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_stylebox_override("normal", _make_style(bg, border, 2, 10))
	btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.14), border.lightened(0.15), 2, 10))
	btn.add_theme_stylebox_override("pressed", _make_style(bg.darkened(0.15), border, 2, 10))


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

	# Center layout
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 18)
	center.add_child(vbox)

	# Comic-book header badge
	var badge_panel := PanelContainer.new()
	badge_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	badge_panel.add_theme_stylebox_override("panel", _make_style(Color(0.84, 0.1, 0.14, 0.96), Color(1.0, 0.85, 0.25), 3, 6))
	vbox.add_child(badge_panel)

	var badge_lbl := Label.new()
	badge_lbl.text = "  MARVEL  3D  TACTICAL  ARENA  "
	badge_lbl.add_theme_font_size_override("font_size", 16)
	badge_lbl.add_theme_color_override("font_color", Color.WHITE)
	badge_panel.add_child(badge_lbl)

	# Main Title
	var title := Label.new()
	title.text = "MARVEL\nAUTOBATTLER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
	title.add_theme_color_override("font_outline_color", Color(0.12, 0.04, 0.06))
	title.add_theme_constant_override("outline_size", 9)
	vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Draft 16 Iconic Heroes & Villains • Activate Synergies • Defeat Overlord Krath & the Hollow Court"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.custom_minimum_size = Vector2(620, 0)
	subtitle.add_theme_font_size_override("font_size", 18)
	subtitle.add_theme_color_override("font_color", Color(0.82, 0.92, 1.0))
	subtitle.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.09))
	subtitle.add_theme_constant_override("outline_size", 5)
	vbox.add_child(subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 18)
	vbox.add_child(spacer)

	# Primary PLAY button
	var play_btn := Button.new()
	play_btn.text = "⚔  PLAY BATTLE"
	play_btn.custom_minimum_size = Vector2(420, 72)
	play_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_style_btn(play_btn, Color(0.8, 0.13, 0.16, 0.96), Color(1.0, 0.84, 0.22), 28)
	play_btn.pressed.connect(_on_play_pressed)
	vbox.add_child(play_btn)

	# Secondary buttons stack (Portrait-friendly)
	var sec_col := VBoxContainer.new()
	sec_col.alignment = BoxContainer.ALIGNMENT_CENTER
	sec_col.add_theme_constant_override("separation", 12)
	vbox.add_child(sec_col)

	var codex_btn := Button.new()
	codex_btn.text = "HEROES & SYNERGIES"
	codex_btn.custom_minimum_size = Vector2(420, 56)
	codex_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_style_btn(codex_btn, Color(0.09, 0.2, 0.36, 0.94), Color(0.3, 0.78, 1.0), 18)
	codex_btn.pressed.connect(_on_open_codex)
	sec_col.add_child(codex_btn)

	var sub_row := HBoxContainer.new()
	sub_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_row.add_theme_constant_override("separation", 12)
	sec_col.add_child(sub_row)

	var how_btn := Button.new()
	how_btn.text = "HOW TO PLAY"
	how_btn.custom_minimum_size = Vector2(204, 54)
	_style_btn(how_btn, Color(0.14, 0.16, 0.28, 0.94), Color(0.65, 0.72, 0.95), 17)
	how_btn.pressed.connect(_on_open_how_to)
	sub_row.add_child(how_btn)

	_sound_btn = Button.new()
	_sound_btn.text = "SOUND: ON"
	_sound_btn.custom_minimum_size = Vector2(204, 54)
	_style_btn(_sound_btn, Color(0.12, 0.22, 0.24, 0.94), Color(0.3, 0.85, 0.65), 17)
	_sound_btn.pressed.connect(_on_toggle_sound)
	sub_row.add_child(_sound_btn)

	if Haptics.is_available():
		_haptics_btn = Button.new()
		_haptics_btn.custom_minimum_size = Vector2(204, 54)
		_style_btn(_haptics_btn, Color(0.2, 0.16, 0.26, 0.94), Color(0.75, 0.55, 1.0), 17)
		_haptics_btn.pressed.connect(_on_toggle_haptics)
		sub_row.add_child(_haptics_btn)
		_sync_haptics_button()

	# Build Modals
	_build_codex_modal()
	_build_how_to_modal()


func _build_codex_modal() -> void:
	_codex_overlay = ColorRect.new()
	_codex_overlay.visible = false
	_codex_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_codex_overlay.color = Color(0.02, 0.04, 0.09, 0.88)
	add_child(_codex_overlay)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 18
	panel.offset_right = -18
	panel.offset_top = 32
	panel.offset_bottom = -32
	panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.09, 0.16, 0.98), Color(1.0, 0.82, 0.22), 3, 14))
	_codex_overlay.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	var title := Label.new()
	title.text = "MARVEL CODEX"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.24))
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "CLOSE ✕"
	close_btn.custom_minimum_size = Vector2(105, 40)
	_style_btn(close_btn, Color(0.65, 0.14, 0.18), Color(1.0, 0.45, 0.4), 15)
	close_btn.pressed.connect(func():
		_play_sfx("ui_click")
		_codex_overlay.visible = false
	)
	header.add_child(close_btn)

	# Tabs row
	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 8)
	vbox.add_child(tabs_row)

	_tab_roster_btn = Button.new()
	_tab_roster_btn.text = "16 HEROES & VILLAINS"
	_tab_roster_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_roster_btn.custom_minimum_size = Vector2(0, 42)
	_tab_roster_btn.pressed.connect(_show_codex_tab.bind(0))
	tabs_row.add_child(_tab_roster_btn)

	_tab_synergy_btn = Button.new()
	_tab_synergy_btn.text = "9 SYNERGIES"
	_tab_synergy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_synergy_btn.custom_minimum_size = Vector2(0, 42)
	_tab_synergy_btn.pressed.connect(_show_codex_tab.bind(1))
	tabs_row.add_child(_tab_synergy_btn)

	# Roster Tab
	_codex_roster_scroll = ScrollContainer.new()
	_codex_roster_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_codex_roster_scroll)

	var roster_grid := GridContainer.new()
	roster_grid.columns = 1
	roster_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_grid.add_theme_constant_override("h_separation", 10)
	roster_grid.add_theme_constant_override("v_separation", 10)
	_codex_roster_scroll.add_child(roster_grid)

	if GameData:
		var ids: Array[String] = GameData.get_shop_unit_ids()
		ids.sort_custom(func(a, b):
			var ca := int(GameData.get_unit(a).get("cost", 1))
			var cb := int(GameData.get_unit(b).get("cost", 1))
			return ca < cb if ca != cb else a < b
		)
		for uid_str in ids:
			var udata: Dictionary = GameData.get_unit(uid_str)
			roster_grid.add_child(_make_codex_unit_card(udata))

	# Synergy Tab
	_codex_synergy_scroll = ScrollContainer.new()
	_codex_synergy_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_codex_synergy_scroll.visible = false
	vbox.add_child(_codex_synergy_scroll)

	var syn_list := VBoxContainer.new()
	syn_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	syn_list.add_theme_constant_override("separation", 10)
	_codex_synergy_scroll.add_child(syn_list)

	if GameData:
		for tid in GameData.TRAITS.keys():
			var tdata: Dictionary = GameData.TRAITS[tid]
			syn_list.add_child(_make_codex_trait_card(tdata))

	_show_codex_tab(0)


func _make_codex_unit_card(udata: Dictionary) -> PanelContainer:
	var cost := int(udata.get("cost", 1))
	var col: Color = GameData.get_cost_color(cost)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.12, 0.2, 0.96), col, 2, 10))

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	card.add_child(hbox)

	var port := TextureRect.new()
	port.custom_minimum_size = Vector2(82, 82)
	port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var p_path := String(udata.get("portrait_path", ""))
	if ResourceLoader.exists(p_path):
		port.texture = load(p_path)
	hbox.add_child(port)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 3)
	hbox.add_child(info)

	var top := Label.new()
	var fac := String(udata.get("faction", "hero")).to_upper()
	top.text = "%s   [%dg • %s]" % [String(udata.get("name", "")), cost, fac]
	top.add_theme_font_size_override("font_size", 16)
	top.add_theme_color_override("font_color", Color.WHITE)
	info.add_child(top)

	var traits := Label.new()
	traits.text = " · ".join(GameData.trait_names(udata.get("traits", []))) + ("   |   HP %d  ATK %d  RNG %d" % [
		int(udata.get("max_hp", 0)), int(udata.get("atk", 0)), int(udata.get("range", 1))
	])
	traits.add_theme_font_size_override("font_size", 12)
	traits.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
	info.add_child(traits)

	var ab := Label.new()
	ab.text = "%s: %s" % [String(udata.get("ability_name", "")), String(udata.get("ability_desc", ""))]
	ab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ab.add_theme_font_size_override("font_size", 12)
	ab.add_theme_color_override("font_color", Color(0.92, 0.9, 0.78))
	info.add_child(ab)

	return card


func _make_codex_trait_card(tdata: Dictionary) -> PanelContainer:
	var tcol: Color = tdata.get("color", Color(0.4, 0.8, 1.0))
	var tname := String(tdata.get("name", ""))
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
	var icon_key := "trait_" + tname.to_lower().replace("-", "")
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
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", tcol.lightened(0.2))
	title_row.add_child(title)
	vbox.add_child(title_row)

	# Team-Up hero portrait strip for this synergy
	if GameData:
		var roster_row := HBoxContainer.new()
		roster_row.add_theme_constant_override("separation", 6)
		for uid_str in GameData.get_shop_unit_ids():
			var udata: Dictionary = GameData.get_unit(uid_str)
			var utraits: Array = udata.get("traits", [])
			if tname in utraits:
				var p_frame := PanelContainer.new()
				var p_sb := StyleBoxFlat.new()
				p_sb.bg_color = Color(0.05, 0.07, 0.12)
				p_sb.border_color = GameData.get_cost_color(int(udata.get("cost", 1)))
				p_sb.set_border_width_all(2)
				p_sb.set_corner_radius_all(4)
				p_frame.add_theme_stylebox_override("panel", p_sb)
				var port := TextureRect.new()
				port.custom_minimum_size = Vector2(46, 46)
				port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
				var p_path := String(udata.get("portrait_path", ""))
				if ResourceLoader.exists(p_path):
					port.texture = load(p_path)
				p_frame.add_child(port)
				roster_row.add_child(p_frame)
		vbox.add_child(roster_row)

	var desc := Label.new()
	desc.text = String(tdata.get("desc", ""))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 13)
	desc.add_theme_color_override("font_color", Color(0.9, 0.94, 1.0))
	vbox.add_child(desc)

	return card


func _show_codex_tab(idx: int) -> void:
	_codex_roster_scroll.visible = (idx == 0)
	_codex_synergy_scroll.visible = (idx == 1)
	if idx == 0:
		_style_btn(_tab_roster_btn, Color(0.16, 0.36, 0.62), Color(0.4, 0.88, 1.0), 14)
		_style_btn(_tab_synergy_btn, Color(0.1, 0.14, 0.22), Color(0.35, 0.45, 0.6), 14)
	else:
		_style_btn(_tab_roster_btn, Color(0.1, 0.14, 0.22), Color(0.35, 0.45, 0.6), 14)
		_style_btn(_tab_synergy_btn, Color(0.16, 0.36, 0.62), Color(0.4, 0.88, 1.0), 14)


func _build_how_to_modal() -> void:
	_how_to_overlay = ColorRect.new()
	_how_to_overlay.visible = false
	_how_to_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_how_to_overlay.color = Color(0.02, 0.04, 0.09, 0.86)
	add_child(_how_to_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_how_to_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 440)
	panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.09, 0.16, 0.98), Color(0.35, 0.8, 1.0), 3, 14))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "HOW TO PLAY MARVEL AUTOBATTLER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.24))
	vbox.add_child(title)

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("font_size", 16)
	body.add_theme_color_override("font_color", Color(0.9, 0.94, 1.0))
	body.text = (
		"1. DRAFT & AUTO-MERGE:\n"
		+ "   Buy Heroes & Villains from the 5-card shop dock. Collecting 3 copies of the same unit automatically merges them into a stronger 2★ (1.8x stats) or 3★ (3.2x stats) titan!\n\n"
		+ "2. POSITION YOUR SQUAD (DESKTOP & MOBILE):\n"
		+ "   Drag units between your 8 Bench pads and the 3 front Player Board rows — OR tap a unit to select it, then tap any highlighted tile to move/swap. Drag to the bottom dock or tap Sell in the Inspector to refund gold.\n\n"
		+ "3. ACTIVATE SYNERGIES:\n"
		+ "   Field unique units sharing traits (Aegis Order, Wildborn, Hollow Court, Mystic, Tech, Cosmic, Vanguard, Striker, Arcanist) to unlock powerful team-wide combat bonuses.\n\n"
		+ "4. ECONOMY & VICTORY:\n"
		+ "   Save gold for +1 Interest per 10g (up to +5g/round), buy XP to raise your max squad size, and survive all 12 escalating waves to defeat Overlord Krath & the Hollow Court!"
	)
	vbox.add_child(body)

	var close_btn := Button.new()
	close_btn.text = "GOT IT!"
	close_btn.custom_minimum_size = Vector2(180, 48)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_style_btn(close_btn, Color(0.76, 0.14, 0.18), Color(1.0, 0.84, 0.22), 18)
	close_btn.pressed.connect(func():
		_play_sfx("ui_click")
		_how_to_overlay.visible = false
	)
	vbox.add_child(close_btn)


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
