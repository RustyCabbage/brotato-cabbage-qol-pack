extends Reference

# run_history: one run's details on the history screen (run_history_screen.gd
# passes itself as screen, for its fonts, labels, tooltip and slot signals):
# the result and summary lines, a box per player with figures, weapon and
# item slots, stats and sources, and the tooltip body of a slot.

const RH_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const RH_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_store.gd")
const RH_QSV := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/saved_value.gd")
const RH_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const RH_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const RH_DETAIL_TEXT := preload(
	"res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_detail_text.gd"
)
const RH_STYLE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_style.gd")
const RH_HEAD_PORTRAIT := 80.0
const RH_STATS_WIDTH := 320.0
const RH_BREAKDOWN_VIEW := preload(
	"res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_breakdown_view.gd"
)


static func _rh_show_detail(screen: Control, run: Dictionary) -> void:
	screen._rh_clear_detail()
	screen.rh_detail.add_child(_rh_header(screen, run))

	var players: Array = run.get("players", [])
	var grid := GridContainer.new()
	grid.columns = 1 if players.size() <= 1 else 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_constant_override("hseparation", 16)
	grid.add_constant_override("vseparation", 16)
	screen.rh_detail.add_child(grid)
	var icon_columns := 13 if players.size() <= 1 else 9
	var team := _rh_team_damage(players)
	for i in players.size():
		if players[i] is Dictionary:
			grid.add_child(_rh_player_box(screen, players[i], i, players.size() > 1, icon_columns, team))


# The card across the top: the characters, the result (and the lost wave's
# hazards), and a chip per fact about the run.
static func _rh_header(screen: Control, run: Dictionary) -> Control:
	var panel := RH_STYLE.rhs_panel()
	panel.name = "QolRunHistoryHeader"
	var across := RH_STYLE.rhs_row(16)
	panel.add_child(across)
	across.add_child(RH_STYLE.rhs_portraits(run, RH_HEAD_PORTRAIT))
	var lines := RH_STYLE.rhs_column(8)
	lines.alignment = BoxContainer.ALIGN_CENTER
	across.add_child(lines)
	var result: Label = screen._rh_label(
		RH_STORE.rh_result_text(run), screen.RH_WON if RH_STORE.rh_run_won(run) else screen.RH_LOST
	)
	if screen._rh_big_font != null:
		result.add_font_override("font", screen._rh_big_font)
	var hazards := []
	for key in RH_DETAIL_TEXT.rh_hazard_keys(run):
		hazards.append([key, -1])
	lines.add_child(RH_DETAIL_TEXT.rh_hazard_row(result, hazards))
	var chips := HFlowContainer.new()
	chips.add_constant_override("hseparation", 8)
	chips.add_constant_override("vseparation", 6)
	for part in RH_DETAIL_TEXT.rh_summary_parts(run):
		chips.add_child(RH_STYLE.rhs_chip(screen, part))
	lines.add_child(chips)
	return panel


# The players' damage added up, or 0 when there is one player or a player's
# figure was not kept.
static func _rh_team_damage(players: Array) -> int:
	if players.size() < 2:
		return 0
	var total := 0
	for player in players:
		if not (player is Dictionary and RH_QSV.qsv_is_num(player.get("damage"))):
			return 0
		total += int(player.damage)
	return total


static func _rh_player_box(
	screen: Control, player: Dictionary, index: int, coop: bool, icon_columns: int, team := 0
) -> Control:
	var panel := RH_STYLE.rhs_panel()
	panel.name = "Player%d" % (index + 1)
	var box := RH_STYLE.rhs_column(10)
	panel.add_child(box)

	var character := str(player.get("character", ""))
	var heading: String = (
		RH_TXT.t("run_history.lv")
		% [RH_STORE.rh_name_of(character), RH_QSV.qsv_int(player.get("level", 0))]
	)
	if coop:
		heading = RH_TXT.t("run_history.player_heading") % [index + 1, heading]
	var top := RH_STYLE.rhs_row(10)
	top.add_child(RH_STYLE.rhs_portrait(character, 44))
	var name_label: Label = screen._rh_label(heading, Color.white)
	if screen._rh_font != null:
		name_label.add_font_override("font", screen._rh_font)
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(name_label)
	box.add_child(top)
	var tiles := _rh_tiles(screen, player, team)
	if tiles != null:
		box.add_child(tiles)

	# Solo: the stats stand beside the rest; co-op: under the items.
	var main := box
	var across: HBoxContainer = null
	if not coop:
		across = RH_STYLE.rhs_row(16)
		box.add_child(across)
		main = RH_STYLE.rhs_column(8)
		across.add_child(main)
	var weapons := []
	for weapon in RH_QSV.qsv_array(player.get("weapons")):
		if weapon is Array and weapon.size() >= 2:
			weapons.append(
				[
					str(weapon[0]),
					1,
					weapon[1] is bool and weapon[1],
					weapon[2] if weapon.size() >= 3 else null,
					weapon[3] if weapon.size() >= 4 else null
				]
			)
	main.add_child(RH_STYLE.rhs_title(screen, RH_TXT.t("run_history.weapons")))
	main.add_child(_rh_icon_grid(screen, weapons, icon_columns))
	var items := []
	for item in RH_QSV.qsv_array(player.get("items")):
		if item is Array and item.size() >= 3:
			items.append(
				[
					str(item[0]),
					RH_QSV.qsv_int(item[1], 1),
					item[2] is bool and item[2],
					item[3] if item.size() >= 4 else null,
					item[4] if item.size() >= 5 else null
				]
			)
	main.add_child(RH_STYLE.rhs_title(screen, RH_TXT.t("run_history.items")))
	main.add_child(_rh_icon_grid(screen, RH_STORE.rh_sorted_items(items, coop), icon_columns))

	var stats := _rh_stats(screen, RH_QSV.qsv_dict(player.get("stats")), 2 if coop else 1)
	if stats != null:
		if across != null:
			stats.size_flags_horizontal = Control.SIZE_FILL
			stats.rect_min_size = Vector2(RH_STATS_WIDTH, 0)
			across.add_child(stats)
		else:
			box.add_child(stats)
	# The run's sources by kind, or the top damage line of older runs.
	var breakdown: Control = RH_BREAKDOWN_VIEW.rh_breakdown(player, screen._rh_font)
	if breakdown != null:
		var holder := RH_STYLE.rhs_panel(true)
		holder.name = "QolRunHistorySources"
		RH_STYLE.rhs_focusable(holder, true)
		holder.add_child(breakdown)
		main.add_child(holder)
	elif RH_BREAKDOWN_VIEW.rh_top_damage_text(player) != "":
		main.add_child(screen._rh_label(RH_BREAKDOWN_VIEW.rh_top_damage_text(player), screen.RH_GRAY))
	return panel


# Damage, healed, materials and reroll spending as figure tiles; null when the
# run kept none of them.
static func _rh_tiles(screen: Control, player: Dictionary, team: int) -> Control:
	var row := RH_STYLE.rhs_row(8)
	row.name = "QolRunHistoryFigures"
	for figure in [
		["damage", "run_history.damage_heading", Color.white],
		["healing", "run_history.healed_heading", RH_PALETTE.QPL_GOOD],
		["materials", "run_history.materials_heading", RH_PALETTE.QPL_GOLD],
	]:
		var value = player.get(figure[0])
		if not RH_QSV.qsv_is_num(value):
			continue
		var note := ""
		if figure[0] == "damage" and team > 0:
			note = RH_TXT.t("run_history.pct_of_team") % int(round(100.0 * value / team))
		row.add_child(RH_STYLE.rhs_tile(screen, RH_FIGURES.qfg_int(value), RH_TXT.t(figure[1]), note, figure[2]))
	var spent: Array = RH_DETAIL_TEXT.rh_spent_figures(player)
	if not spent.empty():
		row.add_child(RH_STYLE.rhs_tile(screen, spent[0], RH_TXT.t("run_history.rerolls"), spent[1]))
	if row.get_child_count() == 0:
		row.free()
		return null
	return row


# The primary stats, each with the game's icon, in `columns` columns; null
# when the run kept none.
static func _rh_stats(screen: Control, stats: Dictionary, columns: int) -> Control:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_constant_override("hseparation", 24)
	grid.add_constant_override("vseparation", 2)
	for key in RH_STORE.RH_STATS:
		var stored = stats.get(key.to_upper())
		if not RH_QSV.qsv_is_num(stored):
			continue
		var line := RH_STYLE.rhs_row(8)
		var icon := TextureRect.new()
		icon.texture = ItemService.get_stat_small_icon(Keys.generate_hash(key))
		icon.expand = true
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.rect_min_size = Vector2(24, 24)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(icon)
		var label: Label = screen._rh_label(TranslationServer.translate(key.to_upper()), screen.RH_GRAY, false)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(label)
		var value: Label = screen._rh_label(RH_FIGURES.qfg_int(stored), Color.white, false)
		value.align = Label.ALIGN_RIGHT
		line.add_child(value)
		grid.add_child(line)
	if grid.get_child_count() == 0:
		grid.free()
		return null
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var panel := RH_STYLE.rhs_panel(true)
	panel.name = "QolRunHistoryStatList"
	panel.size_flags_vertical = 0
	panel.add_child(grid)
	RH_STYLE.rhs_focusable(panel, true)
	return panel


# Focus links of the details beside the list: left from their left edge is the
# picked run's row (the nearest row would show another run), up from the top
# slots is Delete.
static func rhd_link(screen: Control, row: Control) -> void:
	for index in 4:
		var panel = screen.rh_detail.find_node("Player%d" % (index + 1), true, false)
		if panel == null:
			continue
		var grids := []
		_rhd_slot_grids(panel, grids)
		for g in grids.size():
			var grid: GridContainer = grids[g]
			for k in grid.get_child_count():
				var slot: Control = grid.get_child(k)
				if index % 2 == 0 and k % grid.columns == 0:
					slot.focus_neighbour_left = row.get_path()
				if g == 0 and index < 2 and k < grid.columns:
					slot.focus_neighbour_top = screen.rh_delete_button.get_path()
		if index % 2 == 0:
			for node_name in ["QolRunHistorySources", "QolRunHistoryStatList"]:
				var block = panel.find_node(node_name, true, false)
				# Solo's stats stand on the right: the slots are left of them.
				var solo: bool = screen.rh_detail.find_node("Player2", true, false) == null
				# (With nothing left of them, they lead to the row too.)
				var left_of: bool = not grids.empty() or panel.find_node("QolRunHistorySources", true, false) != null
				var beside: bool = solo and left_of and node_name == "QolRunHistoryStatList"
				if block != null and not beside:
					block.focus_neighbour_left = row.get_path()


static func _rhd_slot_grids(node: Node, out: Array) -> void:
	if node is GridContainer and node.get_child_count() > 0 and node.get_child(0).has_meta("rh_tip"):
		out.append(node)
		return
	for child in node.get_children():
		_rhd_slot_grids(child, out)


# entries: [[id, count, cursed, meca, tip]] (see run_history_store.gd)
static func _rh_icon_grid(screen: Control, entries: Array, columns: int) -> Control:
	if entries.empty():
		return screen._rh_label(RH_TXT.t("run_history.none"), screen.RH_GRAY, false)
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_constant_override("hseparation", 4)
	grid.add_constant_override("vseparation", 4)
	for entry in entries:
		grid.add_child(_rh_icon(screen, entry[0], entry[1], entry[2], entry[3], entry[4]))
	return grid


# The game's own inventory slot (inventory_element.tscn), so the tier
# background and the curse, Meca and mutation marks look as in the shop; the
# copy count is a small badge in the corner (the game's own label covers a
# slot this small). The slot is given a copy of the item marked as saved.
# An id the game no longer has gets a plain box with "?" and the count.
static func _rh_icon(screen: Control, id: String, count: int, cursed: bool, meca, tip = null) -> Control:
	var data = RH_STORE.rh_data_of(id)
	var slot: Control = null
	if data is ItemParentData and ResourceLoader.exists(screen.RH_ELEMENT_SCENE):
		var copy: ItemParentData = data.duplicate()
		copy.is_cursed = cursed
		copy.is_meca = meca is Dictionary
		if tip is Dictionary and copy.get("is_mutant") != null:
			copy.is_mutant = tip.get("mutant", false) == true
		var element = load(screen.RH_ELEMENT_SCENE).instance()
		element.rect_min_size = Vector2(screen.RH_ICON, screen.RH_ICON)
		# Its nodes are found in _ready, once it is in the tree.
		element.connect("ready", screen, "_rh_fill_element", [element, copy, count], Object.CONNECT_ONESHOT)
		slot = element
	else:
		slot = _rh_plain_slot(screen, data, cursed, count)
	slot.focus_mode = Control.FOCUS_ALL
	slot.set_meta("rh_tip", [id, cursed, meca, tip])
	slot.connect("mouse_entered", screen, "_rh_on_slot_hover", [slot, true])
	slot.connect("mouse_exited", screen, "_rh_on_slot_hover", [slot, false])
	slot.connect("focus_entered", screen, "_rh_update_tip")
	slot.connect("focus_exited", screen, "_rh_update_tip")
	return slot


# A box in the tier colour, the icon or "?", the count.
static func _rh_plain_slot(screen: Control, data, cursed: bool, count: int) -> Control:
	var cell := Panel.new()
	cell.rect_min_size = Vector2(screen.RH_ICON, screen.RH_ICON)
	var tier := int(data.tier) if data != null and data.get("tier") != null else 0
	var style := StyleBoxFlat.new()
	ItemService.change_inventory_element_stylebox_from_tier(style, tier)
	if cursed:
		style.border_color = screen.RH_CURSED
		style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	cell.add_stylebox_override("panel", style)
	# A Panel draws only "panel": focus swaps in a white border.
	var focused: StyleBoxFlat = style.duplicate()
	focused.border_color = Color.white
	focused.set_border_width_all(2)
	cell.connect("focus_entered", cell, "add_stylebox_override", ["panel", focused])
	cell.connect("focus_exited", cell, "add_stylebox_override", ["panel", style])
	if data != null and data.get("icon") != null:
		var icon := TextureRect.new()
		icon.texture = data.icon
		icon.expand = true
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.anchor_right = 1.0
		icon.anchor_bottom = 1.0
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(icon)
	else:
		var missing: Label = screen._rh_label("?", Color.white, false)
		missing.anchor_right = 1.0
		missing.anchor_bottom = 1.0
		missing.align = Label.ALIGN_CENTER
		missing.valign = Label.VALIGN_CENTER
		cell.add_child(missing)
	if count > 1:
		var label: Label = screen._rh_label("x%d" % count, Color.white, false)
		screen._rh_badge(label)
		cell.add_child(label)
	return cell


# Name, kind, effect lines and weapon stats as saved; for runs saved before
# tooltips were kept, the name, the curse and Mechanize lines and a note.
static func _rh_tip_body(screen: Control, id: String, cursed: bool, meca, tip) -> Control:
	var data = RH_STORE.rh_data_of(id)
	var saved: Dictionary = tip if tip is Dictionary else {}
	var tier := RH_QSV.qsv_int(saved.get("tier"), int(data.tier) if data != null and data.get("tier") != null else 0)
	var style := StyleBoxFlat.new()
	style.bg_color = RH_PALETTE.QPL_POPUP_BACK
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	for side in [MARGIN_LEFT, MARGIN_RIGHT, MARGIN_TOP, MARGIN_BOTTOM]:
		style.set_default_margin(side, 14)
	ItemService.change_panel_stylebox_from_tier(style, tier, true)
	style.bg_color.a = 0.97
	screen.rh_tip.add_stylebox_override("panel", style)

	var box := VBoxContainer.new()
	box.rect_min_size = Vector2(screen.RH_TIP_WIDTH, 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_constant_override("separation", 6)
	var tip_name := str(saved.get("name", RH_STORE.rh_name_of(id)))
	var name_colour: Color = ItemService.get_color_from_tier(tier)
	var name_label: Label = screen._rh_label(tip_name, name_colour)
	if screen._rh_font != null:
		name_label.add_font_override("font", screen._rh_font)
	box.add_child(name_label)
	var category := str(saved.get("category", ""))
	if category != "":
		box.add_child(screen._rh_label(category, screen.RH_GRAY))
	if tip is Dictionary:
		for line in RH_QSV.qsv_array(saved.get("lines")):
			if line is Array and line.size() >= 3:
				var indent: int = RH_QSV.qsv_int(line[3], 0) if line.size() >= 4 else 0
				var tint: String = str(line[4]) if line.size() >= 5 and line[4] is String else ""
				var text := str(line[0]).strip_edges()
				if text != "":
					box.add_child(_rh_tip_line(screen, text, str(line[1]), line[2] == true, indent, tint))
		var stats := str(saved.get("stats", "")).strip_edges()
		if stats != "":
			box.add_child(_rh_rich(screen, stats))
	if cursed:
		box.add_child(screen._rh_label(RH_TXT.t("run_history.cursed"), screen.RH_CURSED))
	var meca_text: String = _rh_meca_text(meca).strip_edges()
	if meca_text != "":
		box.add_child(screen._rh_label(meca_text, screen.RH_GRAY))
	if not tip is Dictionary:
		box.add_child(screen._rh_label(RH_TXT.t(screen.RH_NOT_KEPT_TEXT), screen.RH_GRAY))
	return box


# One effect line: its indent (synergy lines), its icon (tinted as saved,
# e.g. dimmed on a grayed line), then its text (struck through when a mutation
# removed it).
static func _rh_tip_line(screen: Control, line_text: String, path: String, removed: bool, indent := 0, tint := ""):
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_constant_override("separation", 8)
	if indent > 0:
		var space := Control.new()
		space.rect_min_size = Vector2(indent, 0)
		space.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(space)
	if path != "" and ResourceLoader.exists(path):
		var texture = load(path)
		if texture is Texture:
			var icon := TextureRect.new()
			icon.texture = texture
			icon.expand = true
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.rect_min_size = Vector2(22, 22)
			icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if tint != "" and tint.is_valid_html_color():
				icon.modulate = Color(tint)
			line.add_child(icon)
	line.add_child(_rh_rich(screen, "[s]%s[/s]" % line_text if removed else line_text))
	return line


static func _rh_rich(screen: Control, bbcode: String) -> RichTextLabel:
	var rich := RichTextLabel.new()
	rich.bbcode_enabled = true
	rich.fit_content_height = true
	rich.scroll_active = false
	rich.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rich.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if screen._rh_small_font != null:
		rich.add_font_override("normal_font", screen._rh_small_font)
	rich.bbcode_text = bbcode
	return rich


# The tooltip line for a mechanized item or weapon: "Mechanized 2x: Max HP +3,
# % Damage +5" ("Mechanized: ..." for an item, which has no rank), or "" when
# it is not mechanized.
static func _rh_meca_text(meca) -> String:
	if not (meca is Dictionary):
		return ""
	var rank := RH_QSV.qsv_int(meca.get("rank"), 0)
	var text: String = RH_TXT.t("run_history.mechanized") + (" %dx" % rank if rank > 0 else "")
	var mods := []
	for mod in RH_QSV.qsv_array(meca.get("mods")):
		if mod is Array and mod.size() >= 2 and RH_QSV.qsv_is_num(mod[1]):
			var value := int(round(mod[1]))
			mods.append(
				"%s %s%d" % [TranslationServer.translate(str(mod[0]).to_upper()), "+" if value >= 0 else "", value]
			)
	if not mods.empty():
		text += ": " + PoolStringArray(mods).join(", ")
	return text
