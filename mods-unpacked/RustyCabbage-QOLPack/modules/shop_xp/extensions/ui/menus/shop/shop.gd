extends "res://ui/menus/shop/shop.gd"

# shop_xp: the XP line makes the solo shop's stats panel taller. In the shop
# before wave 20 the game adds an Endless button above Go, and the right column
# then ran past the bottom of the screen. While Endless shows, Endless and Go
# share one row (saves one button height plus a gap); when it hides or the
# switch is off, they go back to the column as the game placed them (a switch
# flipped in the shop applies by the next frame: the shop listens for switch
# changes, shared/switches.gd, and updates the button again).

const SXP_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const SXP_MOVE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/move_node.gd")

const SXP_COLUMN_WIDTH := 400.0

var sxp_button_row: HBoxContainer = null


func _ready() -> void:
	SXP_SWITCHES.qsw_listen(self)


func sxp_qsw_changed() -> void:
	if _sxp_buttons_valid():
		_update_endless_button()


func _update_endless_button() -> void:
	._update_endless_button()
	if sxp_fit_buttons():
		# The game's focus links name the buttons by path: set them again.
		._update_endless_button()
	sxp_link_row()


# Puts Endless and Go in one row or back in the column. True when it moved them.
func sxp_fit_buttons() -> bool:
	if not _sxp_buttons_valid():
		return false
	var want: bool = SXP_SWITCHES.qsw_on("shop_xp") and _endless_button.visible
	var in_row: bool = sxp_row_on()
	if want == in_row:
		return false
	var focus = get_focus_owner()
	var links := _sxp_links_to_buttons()
	if want:
		var column = _go_button.get_parent()
		if not column is VBoxContainer or _endless_button.get_parent() != column:
			return false
		if sxp_button_row == null or not is_instance_valid(sxp_button_row):
			sxp_button_row = HBoxContainer.new()
			sxp_button_row.name = "QolEndlessGoRow"
			sxp_button_row.add_constant_override("separation", column.get_constant("separation"))
			sxp_button_row.size_flags_horizontal = SIZE_EXPAND_FILL
			sxp_button_row.size_flags_vertical = SIZE_SHRINK_END
			column.add_child_below_node(_endless_button, sxp_button_row)
		sxp_button_row.show()
		SXP_MOVE.qmn_move(_endless_button, sxp_button_row, -1)
		SXP_MOVE.qmn_move(_go_button, sxp_button_row, -1)
		# Text may not widen the row past the column (sxp_link_row splits it).
		for button in [_endless_button, _go_button]:
			button.clip_text = true
	else:
		var back = sxp_button_row.get_parent()
		SXP_MOVE.qmn_move(_endless_button, back, sxp_button_row.get_index())
		SXP_MOVE.qmn_move(_go_button, back, sxp_button_row.get_index())
		sxp_button_row.hide()
		for button in [_endless_button, _go_button]:
			button.clip_text = false
			button.size_flags_stretch_ratio = 1.0
			button.add_font_override("font", null)
		_endless_button.focus_neighbour_right = NodePath()
		_go_button.focus_neighbour_left = NodePath()
		_endless_button.focus_neighbour_bottom = _go_button.get_path()
	for link in links:
		if is_instance_valid(link[0]):
			link[0].set_focus_neighbour(link[1], link[0].get_path_to(link[2]))
	if focus != null and is_instance_valid(focus) and (focus == _endless_button or focus == _go_button):
		focus.grab_focus()
	return true


func sxp_row_on() -> bool:
	return (
		sxp_button_row != null
		and is_instance_valid(sxp_button_row)
		and _sxp_buttons_valid()
		and _go_button.get_parent() == sxp_button_row
	)


# In the row: left and right between the two; up finds the nearest control
# above, as it does from Endless in vanilla (the game sends Go up to Endless,
# which is now beside it).
func sxp_link_row() -> void:
	if not sxp_row_on():
		return
	_endless_button.focus_neighbour_right = _go_button.get_path()
	_go_button.focus_neighbour_left = _endless_button.get_path()
	_go_button.focus_neighbour_top = NodePath()
	_endless_button.focus_neighbour_bottom = NodePath(".")
	# "ENDLESS" and "Go (Wave 20)" need 467 px even without the boss icons:
	# the row drops the icons (Go already names the wave), steps the font down
	# until both texts fit, and gives each button room in proportion to its
	# text.
	var buttons := [_endless_button, _go_button]
	for button in buttons:
		button.icon = null
		button.add_font_override("font", null)
	var room: float = sxp_button_row.rect_size.x
	var column = sxp_button_row.get_parent()
	if column is Control:
		room = column.rect_size.x
	if room < SXP_COLUMN_WIDTH:
		# Not laid out yet: the scene's column is 400 px wide.
		room = SXP_COLUMN_WIDTH
	room -= float(sxp_button_row.get_constant("separation"))
	var font: Font = _go_button.get_font("font")
	var size_now: int = font.size if font is DynamicFont else 0
	var widths := _sxp_text_widths(buttons, font)
	if font is DynamicFont and _sxp_sum(widths) > room:
		var smaller: DynamicFont = font.duplicate()
		var floor_size: int = int(size_now * 0.6)
		while smaller.size > floor_size and _sxp_sum(widths) > room:
			smaller.size -= 1
			widths = _sxp_text_widths(buttons, smaller)
		for button in buttons:
			button.add_font_override("font", smaller)
	for i in buttons.size():
		buttons[i].size_flags_stretch_ratio = max(1.0, widths[i])


# Each button's text width plus its style's side margins, in the given font.
func _sxp_text_widths(buttons: Array, font: Font) -> Array:
	var widths := []
	for button in buttons:
		var margins: float = button.get_stylebox("normal").get_minimum_size().x
		var text_width: float = font.get_string_size(button.text).x if font != null else 100.0
		widths.append(text_width + margins)
	return widths


func _sxp_sum(values: Array) -> float:
	var total := 0.0
	for value in values:
		total += value
	return total


func _sxp_buttons_valid() -> bool:
	return (
		_endless_button != null
		and is_instance_valid(_endless_button)
		and _go_button != null
		and is_instance_valid(_go_button)
	)


# Every focus link in the shop that names Endless or Go by a path, as
# [control, margin, button]: the scene's relative paths ("../GoButton") stop
# resolving once the buttons move, so they are set again after the move.
func _sxp_links_to_buttons() -> Array:
	var found := []
	_sxp_collect_links(self, found)
	return found


func _sxp_collect_links(node: Node, found: Array) -> void:
	if node is Control:
		for margin in [MARGIN_LEFT, MARGIN_TOP, MARGIN_RIGHT, MARGIN_BOTTOM]:
			var path: NodePath = node.get_focus_neighbour(margin)
			if path.is_empty():
				continue
			var target = node.get_node_or_null(path)
			if target != null and (target == _endless_button or target == _go_button):
				found.append([node, margin, target])
	for child in node.get_children():
		_sxp_collect_links(child, found)
