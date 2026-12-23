extends Reference

# The pack's info panel: a small dark panel in the game's theme that explains
# a control the player hovers or selects with keyboard or controller (reroll
# odds, the shop's reminder strips, the harder-wave icon). One look and one
# placement rule for all of them, in place of Godot's default tooltip, which
# only the mouse can open.
#
# qip_build makes the panel in a CanvasLayer of its own, added beside the
# control (a sibling, not a child: ButtonWithIcon recolours every Label under
# a focused button), so it draws over the shop and never takes the mouse.
# qip_fill writes its rows, qip_place puts it next to the control and keeps it
# on screen, qip_hide hides it and qip_free frees the layer.
#
# A control that explains itself through the panel carries its text in meta
# QIP_TEXT_META (qip_set_text); shared/info_spot.gd shows that text for the
# entry under the mouse or holding the player's focus.

# qip_place: line the panel's right edge up with the control's, its left edge,
# or pick by the half of the screen the control sits in.
enum QipAlign { RIGHT, LEFT, AUTO }

const QIP_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const QIP_FONT := "res://resources/fonts/actual/base/font_22.tres"
const QIP_LAYER := 50
const QIP_GAP := 6.0
const QIP_EDGE := 8.0
const QIP_TEXT_META := "qip_text"
# Names of the panel's nodes (smoke checks find them).
const QIP_LAYER_NAME := "QolInfoLayer"
const QIP_PANEL_NAME := "QolInfoPanel"

# Space between a row's name and its right-aligned value.
const QIP_VALUE_GAP := 16.0


static func qip_set_text(control: Control, text: String) -> void:
	control.set_meta(QIP_TEXT_META, text)


static func qip_text(control: Node) -> String:
	if control == null or not is_instance_valid(control) or not control.has_meta(QIP_TEXT_META):
		return ""
	return str(control.get_meta(QIP_TEXT_META))


# Rows for a text: the first line as a title (white), the rest as quiet notes.
static func qip_lines(text: String) -> Array:
	var lines := []
	for line in text.split("\n"):
		var colour: Color = Color.white if lines.empty() else QIP_PALETTE.QPL_INFO_COLOR
		lines.append([line, colour])
	return lines


# A new panel beside host (in host's parent), hidden. theme_from: a control
# whose theme (or nearest ancestor's) the panel takes.
static func qip_build(host: Node, theme_from: Control) -> PanelContainer:
	var layer := CanvasLayer.new()
	layer.name = QIP_LAYER_NAME
	layer.layer = QIP_LAYER
	var parent: Node = host.get_parent() if host.get_parent() != null else host
	parent.add_child(layer)
	var panel := PanelContainer.new()
	panel.name = QIP_PANEL_NAME
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.theme = qip_theme_of(theme_from)
	var style := StyleBoxFlat.new()
	style.bg_color = QIP_PALETTE.QPL_POPUP_BACK
	style.border_color = QIP_PALETTE.QPL_POPUP_BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.name = "Rows"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	layer.add_child(panel)
	panel.hide()
	return panel


static func qip_theme_of(control: Node) -> Theme:
	var node = control
	while node != null:
		if node is Control and node.theme != null:
			return node.theme
		node = node.get_parent()
	return null


# rows: [text, Color] pairs, one Label each in the game's 22 px font. A row
# may carry two more entries, [text, Color, name, value]: the name is drawn on
# the left and the value at the panel's right edge, so a column of values
# lines up.
static func qip_fill(panel: PanelContainer, rows: Array) -> void:
	if not qip_valid(panel):
		return
	var box: Node = panel.get_child(0)
	for child in box.get_children():
		box.remove_child(child)  # qol-own-node
		child.queue_free()
	var font = load(QIP_FONT) if ResourceLoader.exists(QIP_FONT) else null
	for row in rows:
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.text = row[0]
		label.add_color_override("font_color", row[1])
		if font != null:
			label.add_font_override("font", font)
		box.add_child(label)
		if row.size() >= 4:
			label.text = row[2]
			var value := Label.new()
			value.name = "Value"
			value.mouse_filter = Control.MOUSE_FILTER_IGNORE
			value.text = row[3]
			value.align = Label.ALIGN_RIGHT
			value.add_color_override("font_color", row[1])
			if font != null:
				value.add_font_override("font", font)
			label.add_child(value)
			value.set_anchors_and_margins_preset(Control.PRESET_WIDE)
			var gap: float = QIP_VALUE_GAP
			label.rect_min_size.x = label.get_minimum_size().x + gap + value.get_minimum_size().x


# Shows the panel below the control (above it when there is no room below),
# kept on screen.
static func qip_place(panel: PanelContainer, control: Control, align: int = QipAlign.AUTO) -> void:
	if not qip_valid(panel) or control == null or not is_instance_valid(control):
		return
	panel.show()
	panel.rect_size = Vector2.ZERO
	var size: Vector2 = panel.get_combined_minimum_size()
	panel.rect_size = size
	var screen: Vector2 = control.get_viewport_rect().size
	# Viewport coordinates, which the panel's own layer uses too.
	var xform: Transform2D = control.get_global_transform_with_canvas()
	var rect := Rect2(xform.origin, control.rect_size * xform.get_scale())
	var right: bool = (
		align == QipAlign.RIGHT
		or (align == QipAlign.AUTO and rect.position.x + rect.size.x / 2.0 > screen.x / 2.0)
	)
	var pos := Vector2(rect.end.x - size.x if right else rect.position.x, rect.end.y + QIP_GAP)
	if pos.y + size.y > screen.y - QIP_EDGE:
		pos.y = rect.position.y - QIP_GAP - size.y
	pos.x = clamp(pos.x, QIP_EDGE, max(QIP_EDGE, screen.x - size.x - QIP_EDGE))
	pos.y = max(QIP_EDGE, pos.y)
	panel.rect_position = pos


static func qip_hide(panel: PanelContainer) -> void:
	if qip_valid(panel):
		panel.hide()


static func qip_free(panel: PanelContainer) -> void:
	if qip_valid(panel) and is_instance_valid(panel.get_parent()):
		panel.get_parent().queue_free()


static func qip_valid(panel) -> bool:
	return panel != null and is_instance_valid(panel) and panel.get_child_count() > 0
