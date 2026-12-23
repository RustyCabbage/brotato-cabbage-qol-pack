extends Node

# settings_tab: the page's three columns and its rows: categories down the left, the chosen one's rows, and the
# described row's title, text and default on the right. A child of the page
# (settings_page.gd), which holds the settings; look.gd holds the drawing.

const QLY_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const QLY_LOOK := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/settings_tab/look.gd")
const QLY_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const QLY_GUARD := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/scroll_guard.gd")
const QLY_HOTKEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/hotkeys.gd")
const QLY_SIDE_WIDTH := 262.0
const QLY_BUTTON_HEIGHT := 56.0
const QLY_LIST_WIDTH := 900.0
const QLY_DESC_WIDTH := 330.0
const QLY_KEYS_WIDTH := 194.0
const QLY_BIND_SUFFIX := "_bind"
const QLY_DEFAULT_TEXT := "settings_tab.default"
const QLY_LEVEL_META := "qly_level"

# The page (settings_page.gd).
var qly_page = null
var qly_heading_font: Font = null
# Key of a binding or picker: the switch whose row holds it.
var qly_host := {}
var _qly_hot: Control = null


# Builds the columns under the page and returns the category column, which
# Reset keys joins.
func qly_build() -> VBoxContainer:
	var p = qly_page
	var body := HBoxContainer.new()
	body.name = "QOLBody"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_constant_override("separation", 20)
	p.add_child(body)
	var sidebar := _qly_add_sidebar(body)

	var middle := QLY_LOOK.qlk_panel(12)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(middle)
	var list := ScrollContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.rect_min_size = Vector2(QLY_LIST_WIDTH, 0)
	list.scroll_horizontal_enabled = false
	list.follow_focus = true
	middle.add_child(list)
	p.qst_list = list
	# One VBox of rows per tab; only the chosen tab's is shown.
	var holder := VBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(holder)
	for i in p.QST_TABS.size():
		var rows := VBoxContainer.new()
		rows.name = "Rows%d" % i
		rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rows.add_constant_override("separation", 4)
		holder.add_child(rows)
		p.qst_tab_pages.append(rows)
	# Wrapped lines: the guard stops a bar that shows and hides forever.
	QLY_GUARD.qsg_guard(list)
	_qly_add_side(body)

	# Wider than the game's 1000 px pages: a TabContainer sizes itself to the
	# shown page (no use_hidden_tabs_for_min_size), so game tabs keep width.
	return sidebar


func _qly_add_sidebar(body: Container) -> VBoxContainer:
	var p = qly_page
	qly_heading_font = QLY_LOOK.qlk_font(p._qst_font, QLY_LOOK.QLK_HEADING_SIZE)
	var sidebar := VBoxContainer.new()
	sidebar.name = "QOLSide"
	sidebar.rect_min_size = Vector2(QLY_SIDE_WIDTH, 0)
	sidebar.add_constant_override("separation", 6)
	body.add_child(sidebar)
	var column := VBoxContainer.new()
	column.name = "QOLTabs"
	column.add_constant_override("separation", 6)
	sidebar.add_child(column)
	var group := ButtonGroup.new()
	for i in p.QST_TABS.size():
		var tab := _qly_side_button("Tab%d" % i, QLY_TXT.t(p.QST_TAB_KEYS[i]))
		tab.toggle_mode = true
		QLY_LOOK.qlk_chosen(tab)
		tab.group = group
		if tab.connect("pressed", p, "qst_select_tab", [i]) != OK:
			push_warning("settings_tab: connect failed")
		column.add_child(tab)
		p.qst_tab_buttons.append(tab)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar.add_child(spacer)
	var defaults := _qly_side_button("Defaults", QLY_TXT.t(p.QST_DEFAULTS))
	defaults.add_color_override("font_color", QLY_PALETTE.QPL_NOTICE)
	if defaults.connect("pressed", p, "_qst_on_defaults") != OK:
		push_warning("settings_tab: connect failed")
	if defaults.connect("focus_exited", p, "qst_disarm_defaults") != OK:
		push_warning("settings_tab: connect failed")
	sidebar.add_child(defaults)
	p.qst_defaults = defaults
	return sidebar


func _qly_side_button(node_name: String, text: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.rect_min_size = Vector2(QLY_SIDE_WIDTH, QLY_BUTTON_HEIGHT)
	if qly_page._qst_font != null:
		button.add_font_override("font", qly_page._qst_font)
	return button


# The right column: the described row's title, text and default, and the note.
func _qly_add_side(body: Container) -> void:
	var p = qly_page
	var panel := QLY_LOOK.qlk_panel(20)
	body.add_child(panel)
	var column := VBoxContainer.new()
	column.add_constant_override("separation", 16)
	panel.add_child(column)
	p.qst_desc_title = _qly_side_label("", QLY_PALETTE.QPL_NOTICE)
	if p._qst_font != null:
		p.qst_desc_title.add_font_override("font", p._qst_font)
	column.add_child(p.qst_desc_title)
	var side := ScrollContainer.new()
	side.rect_min_size = Vector2(QLY_DESC_WIDTH, 0)
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.scroll_horizontal_enabled = false
	column.add_child(side)
	p.qst_description = _qly_side_label(QLY_TXT.t(p.QST_DESC_EMPTY), p.QST_DESC_COLOUR)
	side.add_child(p.qst_description)
	QLY_GUARD.qsg_guard(side)
	p.qst_default_label = _qly_side_label("", QLY_PALETTE.QPL_INFO_COLOR)
	var small: Font = QLY_LOOK.qlk_font(p._qst_small_font, QLY_LOOK.QLK_SMALL_SIZE)
	column.add_child(p.qst_default_label)
	p.qst_notice = _qly_side_label(QLY_TXT.t(p.QST_HINT), QLY_PALETTE.QPL_INFO_COLOR)
	if small != null:
		p.qst_default_label.add_font_override("font", small)
		p.qst_notice.add_font_override("font", small)
	column.add_child(p.qst_notice)


func _qly_side_label(text: String, colour: Color) -> Label:
	var label: Label = qly_page._qst_label(text, colour)
	label.rect_min_size = Vector2(QLY_DESC_WIDTH - 16, 0)
	return label


# Nesting shown on the tab: switches above the row on the same tab, not
# counting a section that heads it.
func qly_level(key: String) -> int:
	var anchor: String = qly_page._qst_tab_anchor(key)
	var level: int = qly_page.qst_depth(key) - qly_page.qst_depth(anchor)
	if key != anchor and qly_is_heading(anchor):
		level -= 1
	return int(max(0, level))


# A section switch with rows under it on its own tab.
func qly_is_heading(key: String) -> bool:
	var props: Dictionary = qly_page._qst_properties
	var prop = props.get(key, {})
	if prop.get("type") != "boolean" or prop.has("x-group") or qly_page.qst_depth(key) != 0:
		return false
	for other in props:
		if other != key and qly_page._qst_tab_anchor(other) == key and props[other].get("x-hidden") != true:
			return true
	return false


# Which switch rows hold a binding (and its mode picker) themselves: those
# whose only rows are that one binding.
func qly_plan_rows() -> void:
	qly_host = {}
	var props: Dictionary = qly_page._qst_properties
	for key in props:
		if props[key].get("type") != "boolean" or props[key].get("x-hidden") == true or props[key].has("x-choices"):
			continue
		var under := _qly_rows_under(key)
		if under.empty() or under.size() > 2:
			continue
		var bind: String = under.back()
		if props[bind].get("x-keys") != true:
			continue
		if under.size() == 2 and str(under[0]) + QLY_BIND_SUFFIX != bind:
			continue
		for other in under:
			qly_host[other] = key


# The shown rows under a switch, however deep, in manifest order.
func _qly_rows_under(key: String) -> Array:
	var props: Dictionary = qly_page._qst_properties
	var under := []
	for other in props:
		if props[other].get("x-hidden") == true:
			continue
		var above: String = qly_page._qst_owner_of(other)
		for _i in props.size():
			if above == "" or above == key:
				break
			above = qly_page._qst_owner_of(above)
		if above == key:
			under.append(other)
	return under


# A new row on the shown tab: its indent guide first.
func qly_new_row(key: String, node_name: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = node_name
	row.rect_min_size = Vector2(0, QLY_LOOK.QLK_ROW_HEIGHT)
	row.add_constant_override("separation", QLY_LOOK.QLK_ROW_GAP)
	row.set_meta(QLY_LEVEL_META, -1 if qly_is_heading(key) else qly_level(key))
	var indent := QLY_LOOK.QlkGuide.new()
	indent.qlk_level = qly_level(key)
	indent.rect_min_size = Vector2(qly_page._qst_indent_of(key), 0)
	row.add_child(indent)
	if row.connect("draw", self, "_qly_draw_row", [row]) != OK:
		push_warning("settings_tab: connect failed")
	qly_page._qst_rows.add_child(row)
	return row


# Space at a row's right end, so values line up with the switch pills.
func qly_gap() -> Control:
	var gap := Control.new()
	gap.rect_min_size = Vector2(QLY_LOOK.QLK_PILL.x, 0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


# The room a mode picker leaves for its keys.
func qly_key_room() -> HBoxContainer:
	var room := HBoxContainer.new()
	room.name = "KeyRoom"
	room.rect_min_size = Vector2(QLY_KEYS_WIDTH, 0)
	return room


# Lines under a section's heading row and after the last row of a group.
func qly_add_lines(rows: Container) -> void:
	var last := -2
	for child in rows.get_children():
		if not child.has_meta(QLY_LEVEL_META):
			# A preview row belongs to the picker above it.
			if not str(child.name).ends_with("_preview"):
				last = -2
			continue
		var level: int = child.get_meta(QLY_LEVEL_META)
		if last != -2 and (last == -1 or last > level):
			var line := HSeparator.new()
			var style := StyleBoxLine.new()
			style.color = QLY_PALETTE.QPL_LINE
			style.thickness = 2
			line.add_stylebox_override("separator", style)
			rows.add_child(line)
			rows.move_child(line, child.get_index())
		last = level


# A binding's buttons: on its mode picker's row, on its switch's row, or on a
# row of their own.
func qly_place_keys(key: String, prop: Dictionary, box: Control) -> void:
	var p = qly_page
	var picker_key := key.trim_suffix(QLY_BIND_SUFFIX)
	var row: Control = null
	if picker_key != key and p.qst_pickers.has(picker_key):
		row = p.qst_row_of[picker_key]
		var room: Node = row.get_node_or_null("KeyRoom")
		if room != null:
			room.add_child(box)
		else:
			row.add_child(box)
			row.move_child(box, row.get_node("Picker").get_index() + 1)
	elif qly_host.has(key):
		row = p.qst_row_of[qly_host[key]]
		row.add_child(box)
		row.move_child(box, row.get_child_count() - 2)
	else:
		row = qly_new_row(key, key + "_row")
		row.add_child(p.qst_title_pad())
		var label := Label.new()
		label.text = str(prop.get("title", key))
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var font: Font = p.qst_title_font(label.text)
		if font != null:
			label.add_font_override("font", font)
		row.add_child(label)
		box.rect_min_size = Vector2(QLY_KEYS_WIDTH, 0)
		row.add_child(box)
		row.add_child(qly_gap())
	p.qst_row_of[key] = row


# The default as the row shows it: "On", a picker's label, the lit parts, or
# the keys.
func qly_default_text(key: String) -> String:
	var props: Dictionary = qly_page._qst_properties
	var prop: Dictionary = props.get(key, {})
	var value = prop.get("default")
	var switch_key := str(prop.get("x-switch", ""))
	if switch_key != "" and props.get(switch_key, {}).get("default") != true:
		return QLY_TXT.t("settings_tab.off")
	if prop.get("x-keys") == true:
		var names := []
		for name_of_key in str(value).split(","):
			names.append(QLY_HOTKEYS.qhk_shown(name_of_key))
		return " ".join(PoolStringArray(names))
	if prop.get("x-buttons") is Array:
		return str(value).replace("+", ", ").capitalize()
	var choices: Dictionary = prop.get("x-choices", {})
	if choices.has(str(value).to_lower()):
		return str(choices[str(value).to_lower()])
	if prop.get("type") == "boolean":
		return QLY_TXT.t("settings_tab.on" if value else "settings_tab.off")
	return str(value).capitalize()


# Lights the row of the described key: a pale box with dark titles.
func qly_light(row) -> void:
	var before := _qly_hot
	_qly_hot = row if row is Control else null
	for one in [before, _qly_hot]:
		if one == null or not is_instance_valid(one):
			continue
		var hot: bool = one == _qly_hot
		for child in one.get_children():
			if not (child is CheckButton or child is Label):
				continue
			var plain: Color = QLY_PALETTE.QPL_NOTICE if child.has_meta("qst_heading") else Color.white
			QLY_LOOK.qlk_ink(child, QLY_PALETTE.QPL_ROW_HOT_INK if hot else plain)
			# A grayed-out title stays readable on the pale box.
			var theme_ink: Color = qly_page.get_color("font_color_disabled", "CheckButton")
			child.add_color_override("font_color_disabled", QLY_PALETTE.QPL_OFF if hot else theme_ink)
		one.update()


func _qly_draw_row(row: Control) -> void:
	if row == _qly_hot:
		row.draw_style_box(QLY_LOOK.qlk_box(QLY_PALETTE.QPL_ROW_HOT, 9, 0), Rect2(Vector2.ZERO, row.rect_size))


# Arrow and controller links, again whenever rows show, hide or move: up and
# down between the shown tab's rows (the nearest control across), left and
# right along a row, left from a row to its category and right back. Without
# them the game picks the nearest control on screen, and the menu's Back
# button is nearer than a row still scrolled out of view. The first row's up
# and the last row's down stay with the game (the tab bar, Back).
func qly_link() -> void:
	var p = qly_page
	if not p.is_visible_in_tree():
		return
	var lines := []
	for row in p.qst_tab_pages[p.qst_current_tab].get_children():
		var controls := _qly_focusables(row)
		if not controls.empty():
			lines.append(controls)
	var tab: Control = p.qst_tab_buttons[p.qst_current_tab]
	for i in lines.size():
		var line: Array = lines[i]
		for j in line.size():
			var control: Control = line[j]
			var above: Array = lines[i - 1] if i > 0 else []
			var below: Array = lines[i + 1] if i + 1 < lines.size() else []
			control.focus_neighbour_top = _qly_path(control, _qly_nearest(control, above))
			control.focus_neighbour_bottom = _qly_path(control, _qly_nearest(control, below))
			control.focus_neighbour_left = control.get_path_to(line[j - 1] if j > 0 else tab)
			control.focus_neighbour_right = control.get_path_to(line[j + 1] if j + 1 < line.size() else control)
	var side: Array = p.qst_tab_buttons + [p.qst_defaults, p.qst_reset_keys.qrk_button]
	for button in side:
		button.focus_neighbour_right = NodePath() if lines.empty() else button.get_path_to(lines[0][0])


# The row's controls that take focus, left to right.
func _qly_focusables(node: Node) -> Array:
	var out := []
	if node is Control:
		if not node.visible:
			return out
		if node.focus_mode == Control.FOCUS_ALL:
			out.append(node)
	for child in node.get_children():
		out += _qly_focusables(child)
	return out


static func _qly_nearest(from: Control, line: Array) -> Control:
	var best: Control = null
	var x := from.get_global_rect().get_center().x
	for control in line:
		var gap := abs(control.get_global_rect().get_center().x - x)
		if best == null or gap < abs(best.get_global_rect().get_center().x - x):
			best = control
	return best


static func _qly_path(from: Control, to: Control) -> NodePath:
	return NodePath() if to == null else from.get_path_to(to)
