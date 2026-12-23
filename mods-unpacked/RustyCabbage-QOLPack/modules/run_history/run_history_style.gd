extends Reference

# run_history: the look of the history screen: cards, flat buttons, figure
# tiles, chips, section titles and character portraits.

const RH_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const RH_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_store.gd")


static func rhs_box(bg: Color, edge := RH_PALETTE.QPL_PANEL_EDGE, radius := 10, pad := 16, pad_y := 12) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = pad
	style.content_margin_right = pad
	style.content_margin_top = pad_y
	style.content_margin_bottom = pad_y
	return style


static func rhs_card(inner := false) -> StyleBoxFlat:
	if inner:
		return rhs_box(RH_PALETTE.QPL_PANEL_INNER, RH_PALETTE.QPL_PANEL_EDGE, 8, 12, 8)
	return rhs_box(RH_PALETTE.QPL_PANEL)


static func rhs_panel(inner := false) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_stylebox_override("panel", rhs_card(inner))
	return panel


# A flat button: a card, lit with a white edge under the pointer or focus,
# with an accent edge while pressed (the picked row, the shown view).
static func rhs_button(button: Button, font: Font, pad := 14, pad_y := 8) -> void:
	var normal := rhs_box(RH_PALETTE.QPL_PANEL, RH_PALETTE.QPL_PANEL_EDGE, 8, pad, pad_y)
	var lit := rhs_box(RH_PALETTE.QPL_HIGHLIGHT, Color.white, 8, pad, pad_y)
	var picked := rhs_box(RH_PALETTE.QPL_PANEL_PICKED, RH_PALETTE.QPL_ACCENT, 8, pad, pad_y)
	lit.set_border_width_all(2)
	picked.set_border_width_all(2)
	button.add_stylebox_override("normal", normal)
	button.add_stylebox_override("disabled", normal)
	button.add_stylebox_override("hover", lit)
	button.add_stylebox_override("focus", lit)
	button.add_stylebox_override("pressed", picked)
	for state in ["font_color", "font_color_hover", "font_color_focus", "font_color_pressed"]:
		button.add_color_override(state, Color.white)
	if font != null:
		button.add_font_override("font", font)


# A panel that takes focus (a white edge), so keys and a controller reach it
# and its scroll box follows: text below the last button stays readable.
static func rhs_focusable(panel: PanelContainer, inner := false) -> void:
	var lit := rhs_card(inner)
	lit.border_color = Color.white
	lit.set_border_width_all(2)
	panel.focus_mode = Control.FOCUS_ALL
	panel.connect("focus_entered", panel, "add_stylebox_override", ["panel", lit])
	panel.connect("focus_exited", panel, "add_stylebox_override", ["panel", rhs_card(inner)])


# A table's name cell takes focus, so keys walk a long table row by row and
# its scroll box follows.
static func rhs_focusable_row(label: Label) -> void:
	var lit := StyleBoxFlat.new()
	lit.bg_color = RH_PALETTE.QPL_HIGHLIGHT
	lit.set_corner_radius_all(4)
	label.focus_mode = Control.FOCUS_ALL
	label.connect("focus_entered", label, "add_stylebox_override", ["normal", lit])
	label.connect("focus_exited", label, "add_stylebox_override", ["normal", StyleBoxEmpty.new()])


static func rhs_title(screen: Control, text: String, font: Font = null) -> Label:
	var label: Label = screen._rh_label(text, RH_PALETTE.QPL_ACCENT)
	if font != null:
		label.add_font_override("font", font)
	return label


# A figure in large type over its caption, and a smaller note under that.
static func rhs_tile(screen: Control, value: String, caption: String, note := "", colour := Color.white) -> Control:
	var panel := rhs_panel(true)
	var box := VBoxContainer.new()
	box.add_constant_override("separation", 0)
	panel.add_child(box)
	var number: Label = screen._rh_label(value, colour, false)
	number.align = Label.ALIGN_CENTER
	if screen._rh_big_font != null:
		number.add_font_override("font", screen._rh_big_font)
	box.add_child(number)
	for line in [[caption, screen._rh_small_font], [note, screen._rh_tiny_font]]:
		if line[0] == "":
			continue
		var label: Label = screen._rh_label(line[0], screen.RH_GRAY)
		label.align = Label.ALIGN_CENTER
		if line[1] != null:
			label.add_font_override("font", line[1])
		box.add_child(label)
	return panel


static func rhs_chip(screen: Control, text: String) -> Control:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_stylebox_override("panel", rhs_box(RH_PALETTE.QPL_PANEL_INNER, RH_PALETTE.QPL_PANEL_EDGE, 14, 12, 3))
	panel.add_child(screen._rh_label(text, Color.white, false))
	return panel


static func rhs_row(separation := 12) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_constant_override("separation", separation)
	return row


static func rhs_column(separation := 8) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_constant_override("separation", separation)
	return column


# The character's picture, size px square; empty when the game has no such id.
static func rhs_portrait(id: String, size: float) -> Control:
	var picture := TextureRect.new()
	picture.rect_min_size = Vector2(size, size)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.expand = true
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var data = RH_STORE.rh_data_of(id)
	if data != null and data.get("icon") is Texture:
		picture.texture = data.icon
	return picture


# The run's characters in a size px square: one picture, or a 2x2 grid of
# small ones in co-op.
static func rhs_portraits(run: Dictionary, size: float) -> Control:
	var ids := []
	var players = run.get("players")
	for player in players if players is Array else []:
		if player is Dictionary:
			ids.append(str(player.get("character", "")))
	if ids.size() == 1:
		return rhs_portrait(ids[0], size)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.rect_min_size = Vector2(size, size)
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_constant_override("hseparation", 0)
	grid.add_constant_override("vseparation", 0)
	for id in ids:
		grid.add_child(rhs_portrait(id, floor(size / 2.0)))
	return grid
