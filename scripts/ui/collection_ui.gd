class_name CollectionUI
extends ColorRect

## Responsive Marvel Hero & Villain Collection (30 Champions) + 4 Chest Slots & Reward Reveal modal.

signal closed()

const BG_NAVY := Color(0.055, 0.085, 0.155, 0.98)
const BG_CARD := Color(0.08, 0.12, 0.21, 0.96)
const GOLD := Color(1.0, 0.84, 0.22)
const CYAN := Color(0.32, 0.84, 1.0)
const GREEN := Color(0.28, 0.92, 0.56)
const PURPLE := Color(0.76, 0.52, 1.0)

var _currency_lbl: Label
var _chests_row: GridContainer
var _roster_grid: GridContainer
var _filter_mode: String = "all"
var _filter_btns: Dictionary = {}
var _reward_overlay: ColorRect
var _reward_title: Label
var _reward_list: VBoxContainer
var _tick_accum: float = 0.0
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
	btn.add_theme_stylebox_override("normal", _style(bg, border, 2, 8, 10, 6))
	btn.add_theme_stylebox_override("hover", _style(bg.lightened(0.12), border.lightened(0.12), 2, 8, 10, 6))
	btn.add_theme_stylebox_override("pressed", _style(bg.darkened(0.15), border, 2, 8, 10, 6))


func _ready() -> void:
	visible = false
	color = Color(0.02, 0.04, 0.09, 0.90)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	var cc := get_node_or_null("/root/CloudClient")
	if cc != null:
		cc.profile_updated.connect(func(_p): if visible: refresh())
		cc.chest_reward_received.connect(_show_rewards)
	if get_viewport() != null:
		get_viewport().size_changed.connect(_update_layout)


func _process(delta: float) -> void:
	if not visible:
		return
	_tick_accum += delta
	if _tick_accum >= 1.0:
		_tick_accum = 0.0
		_render_chests()


func open_modal() -> void:
	visible = true
	refresh()


func _build_ui() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 16
	panel.offset_right = -16
	panel.offset_top = 18
	panel.offset_bottom = -18
	panel.add_theme_stylebox_override("panel", _style(BG_NAVY, GOLD, 3, 14, 14, 12))
	add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	panel.add_child(root)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root.add_child(header)

	var title := Label.new()
	title.text = "COLLECTION & CHESTS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_title(title)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", GOLD)
	header.add_child(title)

	_currency_lbl = Label.new()
	_apply_title(_currency_lbl)
	_currency_lbl.add_theme_font_size_override("font_size", 16)
	_currency_lbl.add_theme_color_override("font_color", CYAN)
	header.add_child(_currency_lbl)

	var close_btn := Button.new()
	close_btn.text = "CLOSE ✕"
	close_btn.custom_minimum_size = Vector2(118, 40)
	_apply_title(close_btn)
	_style_btn(close_btn, Color(0.65, 0.14, 0.18), Color(1.0, 0.45, 0.4), 16)
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	header.add_child(close_btn)

	# Chest Slots Section
	var chest_hdr := Label.new()
	chest_hdr.text = "REWARD CHEST SLOTS (4 MAX)"
	_apply_title(chest_hdr)
	chest_hdr.add_theme_font_size_override("font_size", 16)
	chest_hdr.add_theme_color_override("font_color", GOLD)
	root.add_child(chest_hdr)

	_chests_row = GridContainer.new()
	_chests_row.columns = 4
	_chests_row.add_theme_constant_override("h_separation", 8)
	_chests_row.add_theme_constant_override("v_separation", 8)
	root.add_child(_chests_row)

	# Filter Row
	var frow := HFlowContainer.new()
	frow.add_theme_constant_override("h_separation", 8)
	frow.add_theme_constant_override("v_separation", 6)
	root.add_child(frow)
	for f in [["all", "ALL (30)"], ["unlocked", "UNLOCKED"], ["locked", "LOCKED"], ["hero", "HEROES"], ["villain", "VILLAINS"]]:
		var btn := Button.new()
		btn.text = f[1]
		btn.custom_minimum_size = Vector2(112, 36)
		_apply_title(btn)
		btn.pressed.connect(_set_filter.bind(f[0]))
		_filter_btns[f[0]] = btn
		frow.add_child(btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	_roster_grid = GridContainer.new()
	_roster_grid.columns = 3
	_roster_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roster_grid.add_theme_constant_override("h_separation", 10)
	_roster_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_roster_grid)

	# Reward Modal Popup
	_reward_overlay = ColorRect.new()
	_reward_overlay.visible = false
	_reward_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reward_overlay.color = Color(0.01, 0.02, 0.06, 0.85)
	add_child(_reward_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reward_overlay.add_child(center)

	var rcard := PanelContainer.new()
	rcard.custom_minimum_size = Vector2(420, 300)
	rcard.add_theme_stylebox_override("panel", _style(BG_NAVY, GOLD, 3, 14, 20, 18))
	center.add_child(rcard)

	var rbox := VBoxContainer.new()
	rbox.alignment = BoxContainer.ALIGNMENT_CENTER
	rbox.add_theme_constant_override("separation", 12)
	rcard.add_child(rbox)

	_reward_title = Label.new()
	_reward_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_title(_reward_title)
	_reward_title.add_theme_font_size_override("font_size", 24)
	_reward_title.add_theme_color_override("font_color", GOLD)
	rbox.add_child(_reward_title)

	_reward_list = VBoxContainer.new()
	_reward_list.add_theme_constant_override("separation", 8)
	rbox.add_child(_reward_list)

	var claim_btn := Button.new()
	claim_btn.text = "AWESOME!"
	claim_btn.custom_minimum_size = Vector2(180, 44)
	claim_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_apply_title(claim_btn)
	_style_btn(claim_btn, Color(0.76, 0.14, 0.18), GOLD, 18)
	claim_btn.pressed.connect(func(): _reward_overlay.visible = false)
	rbox.add_child(claim_btn)

	_update_layout()


func _update_layout() -> void:
	if get_viewport() == null:
		return
	var w := get_viewport().get_visible_rect().size.x
	if _chests_row != null:
		_chests_row.columns = 4 if w >= 920.0 else 2
	if _roster_grid != null:
		_roster_grid.columns = 3 if w >= 1020.0 else (2 if w >= 640.0 else 1)


func _set_filter(f: String) -> void:
	_filter_mode = f
	refresh()


func refresh() -> void:
	var cc := get_node_or_null("/root/CloudClient")
	if cc == null:
		return
	var total := GameData.get_shop_unit_ids().size()
	var owned: int = int(cc.get_unlocked_units().size())
	_currency_lbl.text = "%d Coins  •  %d Gems  •  %d/%d" % [cc.get_gold_coins(), cc.get_gems(), owned, total]

	for k in _filter_btns.keys():
		var b: Button = _filter_btns[k]
		if k == _filter_mode:
			_style_btn(b, Color(0.16, 0.38, 0.64), CYAN, 16)
		else:
			_style_btn(b, Color(0.10, 0.14, 0.24), Color(0.32, 0.42, 0.62), 16)

	_render_chests()
	_render_roster()


func _render_chests() -> void:
	var cc := get_node_or_null("/root/CloudClient")
	if _chests_row == null or cc == null:
		return
	for ch in _chests_row.get_children():
		ch.queue_free()

	var chests: Array = cc.get_chests()
	var now_ms: int = cc.get_server_now_ms()
	for i in range(4):
		var slot := PanelContainer.new()
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.custom_minimum_size = Vector2(0, 108)
		if i >= chests.size():
			slot.add_theme_stylebox_override("panel", _style(Color(0.05, 0.08, 0.14, 0.8), Color(0.24, 0.30, 0.44), 1, 10, 10, 8))
			var empty := Label.new()
			empty.text = "EMPTY SLOT\nWin matches\nfor chests!"
			empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			empty.add_theme_font_size_override("font_size", 16)
			empty.add_theme_color_override("font_color", Color(0.55, 0.64, 0.78))
			slot.add_child(empty)
			_chests_row.add_child(slot)
			continue

		var c: Dictionary = chests[i]
		var cid := String(c.get("id", ""))
		var ctype := String(c.get("type", "supply"))
		var cname := String(c.get("name", "Chest"))
		var unlock_at := int(c.get("unlockAtMs", 0))
		var dur_s := int(round(float(c.get("durationMs", 60000)) / 1000.0))
		var inst_gems := int(c.get("instantGems", 15))
		var is_ready := bool(c.get("ready", false)) or (unlock_at > 0 and now_ms >= unlock_at)
		var border_col := GREEN if is_ready else (GOLD if ctype == "heroic" else (PURPLE if ctype == "ranked" else CYAN))
		slot.add_theme_stylebox_override("panel", _style(BG_CARD, border_col, 2, 10, 10, 8))

		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 5)
		slot.add_child(vb)

		var l_name := Label.new()
		l_name.text = cname
		l_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_apply_title(l_name)
		l_name.add_theme_font_size_override("font_size", 16)
		l_name.add_theme_color_override("font_color", border_col)
		vb.add_child(l_name)

		var l_state := Label.new()
		l_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l_state.add_theme_font_size_override("font_size", 16)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 36)
		_apply_title(btn)

		if is_ready:
			l_state.text = "READY!"
			l_state.add_theme_color_override("font_color", GREEN)
			btn.text = "OPEN FREE"
			_style_btn(btn, Color(0.14, 0.48, 0.24), GREEN, 16)
			btn.pressed.connect(func(): cc.open_chest(cid, false))
		elif unlock_at > 0:
			var rem := maxi(0, int(ceil(float(unlock_at - now_ms) / 1000.0)))
			l_state.text = "%ds left" % rem
			l_state.add_theme_color_override("font_color", GOLD)
			btn.text = "OPEN (%d Gems)" % inst_gems
			_style_btn(btn, Color(0.36, 0.18, 0.52), PURPLE, 16)
			btn.pressed.connect(func(): cc.open_chest(cid, true))
		else:
			l_state.text = "%ds timer" % dur_s
			l_state.add_theme_color_override("font_color", Color(0.80, 0.88, 1.0))
			btn.text = "UNLOCK"
			_style_btn(btn, Color(0.14, 0.34, 0.58), CYAN, 16)
			btn.pressed.connect(func(): cc.start_chest_unlock(cid))

		vb.add_child(l_state)
		vb.add_child(btn)
		_chests_row.add_child(slot)


func _render_roster() -> void:
	var cc := get_node_or_null("/root/CloudClient")
	if _roster_grid == null or cc == null:
		return
	for ch in _roster_grid.get_children():
		ch.queue_free()

	var ids: Array[String] = GameData.get_shop_unit_ids()
	ids.sort_custom(func(a, b):
		var ua: bool = bool(cc.is_unit_unlocked(a))
		var ub: bool = bool(cc.is_unit_unlocked(b))
		if ua != ub:
			return not ua # Show locked unlock targets first or owned? Let's show unlocked or locked clearly
		var ca := int(GameData.get_unit(a).get("cost", 1))
		var cb := int(GameData.get_unit(b).get("cost", 1))
		return ca < cb if ca != cb else a < b
	)

	for uid in ids:
		var udata: Dictionary = GameData.get_unit(uid)
		var unlocked: bool = cc.is_unit_unlocked(uid)
		var fac := String(udata.get("faction", "hero"))
		if _filter_mode == "unlocked" and not unlocked:
			continue
		if _filter_mode == "locked" and unlocked:
			continue
		if _filter_mode == "hero" and fac != "hero":
			continue
		if _filter_mode == "villain" and fac != "villain":
			continue

		var cost := int(udata.get("cost", 1))
		var ccol := GameData.get_cost_color(cost)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _style(BG_CARD if unlocked else Color(0.06, 0.08, 0.14, 0.96), ccol if unlocked else Color(0.45, 0.48, 0.58), 2, 10, 10, 8))

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		card.add_child(hb)

		var port := TextureRect.new()
		port.custom_minimum_size = Vector2(68, 68)
		port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var pp := String(udata.get("portrait_path", ""))
		if ResourceLoader.exists(pp):
			port.texture = load(pp)
		if not unlocked:
			port.modulate = Color(0.55, 0.55, 0.65)
		hb.add_child(port)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 3)
		hb.add_child(info)

		var nm := Label.new()
		nm.text = "%s (%dg • RNG %d)" % [String(udata.get("name", uid)), cost, int(udata.get("range", 1))]
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_apply_title(nm)
		nm.add_theme_font_size_override("font_size", 16)
		nm.add_theme_color_override("font_color", Color.WHITE if unlocked else Color(0.78, 0.82, 0.90))
		info.add_child(nm)

		var tr := Label.new()
		tr.text = " · ".join(GameData.trait_names(udata.get("traits", [])))
		tr.clip_text = true
		tr.add_theme_font_size_override("font_size", 16)
		tr.add_theme_color_override("font_color", CYAN)
		info.add_child(tr)

		if unlocked:
			var badge := Label.new()
			badge.text = "✓ UNLOCKED"
			badge.add_theme_font_size_override("font_size", 16)
			badge.add_theme_color_override("font_color", GREEN)
			info.add_child(badge)
		else:
			var have: int = cc.get_unit_shards(uid)
			var need: int = GameData.get_unlock_shard_cost(uid)
			var gcost: int = GameData.get_unlock_gem_cost(uid)

			var pb := ProgressBar.new()
			pb.max_value = need
			pb.value = mini(have, need)
			pb.custom_minimum_size = Vector2(0, 12)
			pb.show_percentage = false
			info.add_child(pb)

			var act_row := HBoxContainer.new()
			act_row.add_theme_constant_override("separation", 6)
			info.add_child(act_row)

			if have >= need:
				var sbtn := Button.new()
				sbtn.text = "UNLOCK (%d)" % need
				sbtn.custom_minimum_size = Vector2(0, 34)
				sbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				_apply_title(sbtn)
				_style_btn(sbtn, Color(0.14, 0.48, 0.24), GREEN, 16)
				sbtn.pressed.connect(func(): cc.unlock_unit(uid, false))
				act_row.add_child(sbtn)
			else:
				var sh_lbl := Label.new()
				sh_lbl.text = "%d/%d" % [have, need]
				sh_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				sh_lbl.add_theme_font_size_override("font_size", 16)
				sh_lbl.add_theme_color_override("font_color", GOLD)
				act_row.add_child(sh_lbl)

				var gbtn := Button.new()
				gbtn.text = "%d Gems" % gcost
				gbtn.custom_minimum_size = Vector2(96, 34)
				_apply_title(gbtn)
				_style_btn(gbtn, Color(0.36, 0.18, 0.54), PURPLE, 16)
				gbtn.pressed.connect(func(): cc.unlock_unit(uid, true))
				act_row.add_child(gbtn)

		_roster_grid.add_child(card)


func _show_rewards(r: Dictionary) -> void:
	if not visible:
		return
	for ch in _reward_list.get_children():
		ch.queue_free()
	_reward_title.text = "%s OPENED!" % String(r.get("chestName", "Chest")).to_upper()
	var lines: Array[String] = [
		"+%d Coins" % int(r.get("coins", 0)),
		"+%d Gems" % int(r.get("gems", 0)),
	]
	var shards = r.get("shards", {})
	if shards is Dictionary:
		for uid in shards.keys():
			var uname := String(GameData.get_unit(String(uid)).get("name", uid))
			lines.append("+%d %s Shards" % [int(shards[uid]), uname])
	var unlocked = r.get("newlyUnlocked", [])
	if unlocked is Array:
		for uid in unlocked:
			var uname := String(GameData.get_unit(String(uid)).get("name", uid))
			lines.append("★ NEW HERO UNLOCKED: %s!" % uname.to_upper())
	for l in lines:
		var lbl := Label.new()
		lbl.text = l
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_apply_title(lbl)
		lbl.add_theme_font_size_override("font_size", 18)
		lbl.add_theme_color_override("font_color", GREEN if l.begins_with("★") else Color.WHITE)
		_reward_list.add_child(lbl)
	_reward_overlay.visible = true
