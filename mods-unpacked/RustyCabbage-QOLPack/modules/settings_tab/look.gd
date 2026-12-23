extends Reference

# settings_tab: how the QOL Pack page looks: the
# sidebar layout's panels, row highlight, On/Off pills, indent guides, key
# caps and part buttons. Drawing only; settings_page.gd holds the behaviour.

const QLK_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const QLK_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const QLK_ROW_SIZE := 30
const QLK_HEADING_SIZE := 36
const QLK_PILL := Vector2(96, 34)
# The pill's word and the lines under a description.
const QLK_SMALL_SIZE := 22
const QLK_ROW_HEIGHT := 50.0
const QLK_ROW_GAP := 12
const QLK_INDENT := 40.0
# Styles a CheckButton draws behind its title: the row draws the highlight
# instead, so switch, picker and key rows light up alike.
const QLK_SWITCH_STYLES := ["normal", "hover", "pressed", "disabled", "hover_pressed"]
const QLK_TEXT_COLOURS := [
	"font_color", "font_color_hover", "font_color_pressed", "font_color_focus", "font_color_hover_pressed"
]


# The On/Off pill at the end of a switch row. It shows its CheckButton's
# state and a click on it presses that button.
class QlkPill:
	extends Control

	var qlk_button: CheckButton = null
	var qlk_font: Font = null

	func qlk_bind(button: CheckButton, font: Font) -> void:
		qlk_button = button
		qlk_font = font
		rect_min_size = QLK_PILL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_STOP
		if button.connect("draw", self, "update") != OK:
			push_warning("settings_tab: connect failed")

	func _gui_input(event: InputEvent) -> void:
		if not event is InputEventMouseButton or event.button_index != BUTTON_LEFT or not event.pressed:
			return
		accept_event()
		if not qlk_button.disabled:
			# Focus moves too, so an armed Defaults or Reset keys disarms.
			qlk_button.grab_focus()
			qlk_button.pressed = not qlk_button.pressed

	func _draw() -> void:
		if qlk_button == null:
			return
		var on: bool = qlk_button.pressed
		var dim := 0.4 if qlk_button.disabled else 1.0
		var radius := rect_size.y / 2.0
		var box := StyleBoxFlat.new()
		box.bg_color = QLK_PALETTE.QPL_ON if on else QLK_PALETTE.QPL_OFF
		box.bg_color.a *= dim
		box.set_corner_radius_all(int(radius))
		draw_style_box(box, Rect2(Vector2.ZERO, rect_size))
		var knob: Color = Color.white if on else QLK_PALETTE.QPL_OFF_INK
		knob.a *= dim
		var x := rect_size.x - radius if on else radius
		draw_circle(Vector2(x, radius), radius - 4.0, knob)
		if qlk_font == null:
			return
		var word: String = QLK_TXT.t("settings_tab.on" if on else "settings_tab.off")
		var width := qlk_font.get_string_size(word).x
		var at := 14.0 if on else rect_size.x - width - 12.0
		var base := radius - qlk_font.get_height() / 2.0 + qlk_font.get_ascent()
		draw_string(qlk_font, Vector2(at, base), word, knob)


# A row's indent: a vertical line per nesting level, joined across rows.
class QlkGuide:
	extends Control

	var qlk_level := 0

	func _draw() -> void:
		for i in qlk_level:
			var x: float = 10.0 + i * QLK_INDENT
			draw_line(Vector2(x, -4), Vector2(x, rect_size.y + 4), QLK_PALETTE.QPL_LINE, 3.0)


static func qlk_font(base: Font, size: int) -> Font:
	if not base is DynamicFont:
		return base
	var font: DynamicFont = base.duplicate()
	font.size = size
	return font


static func qlk_box(colour: Color, radius: int, margin: float, edge := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	box.set_corner_radius_all(radius)
	if edge > 0:
		box.set_border_width_all(edge)
		box.border_color = QLK_PALETTE.QPL_BOX_EDGE
	box.content_margin_left = margin
	box.content_margin_right = margin
	box.content_margin_top = margin / 2.0
	box.content_margin_bottom = margin / 2.0
	return box


# A panel of the page (the list, the description).
static func qlk_panel(margin: float) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_stylebox_override("panel", qlk_box(QLK_PALETTE.QPL_SIDE_BACK, 14, margin))
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return panel


# A switch without the theme's row boxes and toggle pictures.
static func qlk_plain_switch(button: CheckButton, theme_of: Control) -> void:
	var normal: StyleBox = theme_of.get_stylebox("normal", "CheckButton")
	var empty := StyleBoxEmpty.new()
	if normal != null:
		empty.content_margin_left = normal.get_margin(MARGIN_LEFT)
		empty.content_margin_right = normal.get_margin(MARGIN_RIGHT)
	for style in QLK_SWITCH_STYLES:
		button.add_stylebox_override(style, empty)
	# The focused switch keeps its own mark: the mouse can light another row.
	var mark := qlk_box(Color.transparent, 9, 0, 3)
	mark.border_color = QLK_PALETTE.QPL_ON
	mark.content_margin_left = empty.content_margin_left
	mark.content_margin_right = empty.content_margin_right
	button.add_stylebox_override("focus", mark)
	var blank := ImageTexture.new()
	for icon in ["on", "off", "on_disabled", "off_disabled"]:
		button.add_icon_override(icon, blank)
	qlk_ink(button, Color.white)


# The title colour of a row's label or switch.
static func qlk_ink(control: Control, colour: Color) -> void:
	for colour_name in QLK_TEXT_COLOURS:
		control.add_color_override(colour_name, colour)


# The chosen category: the theme's pale box with a green bar, so it reads
# apart from a category that only has focus.
static func qlk_chosen(button: Button) -> void:
	var box := qlk_box(QLK_PALETTE.QPL_ROW_HOT, 9, 12)
	box.border_width_left = 10
	box.border_color = QLK_PALETTE.QPL_ON
	button.add_stylebox_override("pressed", box)
	button.add_color_override("font_color_pressed", QLK_PALETTE.QPL_ROW_HOT_INK)


# A key button or a part button: a bordered dark cap; a pressed part is green.
static func qlk_cap(button: Button) -> void:
	button.add_stylebox_override("normal", qlk_box(QLK_PALETTE.QPL_BOX, 8, 8, 2))
	button.add_stylebox_override("disabled", qlk_box(QLK_PALETTE.QPL_BOX, 8, 8, 2))
	if button.toggle_mode:
		button.add_stylebox_override("pressed", qlk_box(QLK_PALETTE.QPL_ON, 8, 8, 2))
