extends "res://ui/menus/shop/coop_shop_player_container.gd"

# coop_shop_stats: in a 2 or 3 player co-op shop a slim copy of each player's
# primary stats stands beside their shop page: icons and numbers only, or
# short names (coop_shop_stats_style), with no heading and zero rows dimmed.
# The side margins shrink from 75 to CSS_SIDE_MARGIN to make room. The game's
# carousel pages are untouched, so the full Stats page is still the next one.
# Built once, after every _ready of the panel (deferred); the switch follows
# at the next shop. 3 players get the icons only; 4 stay vanilla.

const CSS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CSS_MOVE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/move_node.gd")
const CSS_STATS_SCENE := "res://ui/menus/shop/stats_container.tscn"
const CSS_OPTIONS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/options.gd")
const CSS_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const CSS_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
const CSS_NAMES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/stat_names.gd")
const CSS_PLAYERS := 2
# With 3 players a column is 640 px and the shop column needs 449, so only the
# icons fit, in the game's own 15 px margins with this gap. 4 players (480 px) have no room.
const CSS_MAX_PLAYERS := 3
const CSS_NARROW_GAP := 10
# The stats panel's least width and side padding, per style.
const CSS_STATS_WIDTHS := {"icons": 140, "short_names": 290}
const CSS_STATS_PADDING := 10
const CSS_ZERO_ALPHA := 0.45
const CSS_SIDE_MARGIN := 30
const CSS_GAP := 20
# The vertical links are searched again when the focus moves, and this many
# frames later at the latest (a reroll or a buy moves the targets).
const CSS_WIRE_FRAMES := 10
var css_row: HBoxContainer = null
# The style the row was built with.
var css_style := ""
# The slim panel beside the shop.
var css_stats: StatsContainer = null
# The control css_wire_vertical last wired, and the sides it set on it.
var _css_wired: Control = null
var _css_wired_sides := []
var _css_wired_frame := 0


func _ready() -> void:
	if not CSS_SWITCHES.qsw_on("coop_shop_stats"):
		return
	call_deferred("css_build")


# The game's update writes each row's name, so this follows every update of
# the slim panel. The name is emptied, not hidden: the label is what the
# mouse hovers.
func css_slim_rows() -> void:
	var box: Node = css_stats.get_node_or_null("MarginContainer/VBoxContainer2")
	if box == null:
		return
	var rows: Array = [css_stats.general_stats[0]]
	rows.append_array(css_stats.primary_stats)
	for stat in rows:
		var line: Control = stat.get_node("VBoxContainer/HBoxContainer")
		var label = line.get_node("Label")
		var text := ""
		if css_style == "short_names":
			# A row the map lacks keeps the game's name.
			text = (CSS_TXT.t(CSS_NAMES.QSN_SHORT[stat.key]) if CSS_NAMES.QSN_SHORT.has(stat.key) else label.text)
		if label.text != text:
			label.text = text
		var value: String = line.get_node("Value").text
		# 3 players: 1 px to spare, so no over-cap second figure.
		var cap: Node = line.get_node("Value").get_parent().get_node_or_null(CSS_CONTRACTS.QCT_GUS_CAP_LABEL)
		if cap != null and css_narrow():
			cap.visible = false
		var zero: bool = value == "0" or value.begins_with("0 |")
		line.modulate.a = CSS_ZERO_ALPHA if zero and stat.key != "STAT_CURSE" else 1.0


func css_new_stats() -> StatsContainer:
	css_style = str(CSS_OPTIONS.qop_get("coop_shop_stats_style"))
	if css_narrow():
		css_style = "icons"
	var stats: StatsContainer = load(CSS_STATS_SCENE).instance()
	stats.name = "CssStats"
	stats.theme = primary_stats_container.theme
	stats.show_buttons = false
	stats.show_title = false
	stats.min_height = 0
	stats.rect_min_size = Vector2(CSS_STATS_WIDTHS[css_style], 0)
	var padding: Control = stats.get_node("MarginContainer")
	for side in ["margin_left", "margin_right"]:
		padding.add_constant_override(side, CSS_STATS_PADDING)
	stats.size_flags_horizontal = Control.SIZE_SHRINK_END
	stats.size_flags_vertical = 0
	return stats


# The game's own update, and the slim panel with it.
func update_stats() -> void:
	.update_stats()
	if css_stats != null and is_instance_valid(css_stats):
		css_stats.update_player_stats(player_index)
		css_slim_rows()


# The shop's offers point their right focus at themselves; with the stats
# beside them, right goes to the stat row level with the control instead.
# Re-applied each frame while the first page shows (a reroll or lock can
# rewire them); four offers, a few rows each. Follows the built row, not the
# switch: switched off mid-shop, the layout stays until the next shop, and so
# must the way to its stats.
func _process(_delta: float) -> void:
	if css_row == null or not is_instance_valid(css_row):
		return
	css_place_stat_popup()
	if carousel.index != 0:
		css_unwire_vertical()
		return
	if not is_visible_in_tree():
		return
	css_wire_right()
	css_wire_vertical()


func css_wire_right() -> void:
	for shop_item in shop_items_container.get_children():
		if not shop_item.has_method("get_focus_rows") or not shop_item.visible:
			continue
		for row in shop_item.get_focus_rows():
			if not row is Array or row.empty():
				continue
			var last = row[row.size() - 1]
			if not last is Control or not is_instance_valid(last) or not last.is_visible_in_tree():
				continue
			var stat = css_stat_level_with(last)
			if stat == null:
				continue
			var path: NodePath = last.get_path_to(stat)
			if last.focus_neighbour_right != path:
				last.focus_neighbour_right = path


# Up and down from the shop column (and up from Go and Endless) never cross to the stats beside
# it: the focus emulator's own search runs over the whole panel, which took
# down from the last offer, and up from Go, to a stat row. The focused
# control gets the same search's answer over the shop column alone.
func css_wire_vertical() -> void:
	var emulator = Utils.get_focus_emulator(player_index)
	if emulator == null:
		return
	var focused = emulator.focused_control
	if focused == null or not is_instance_valid(focused):
		css_unwire_vertical()
		return
	var frame: int = Engine.get_idle_frames()
	if focused == _css_wired and frame - _css_wired_frame < CSS_WIRE_FRAMES:
		return
	css_unwire_vertical()
	_css_wired = focused
	_css_wired_frame = frame
	var column: Node = css_row.get_child(0)
	var sides := [MARGIN_TOP]
	if column.is_a_parent_of(focused):
		sides.append(MARGIN_BOTTOM)
	elif focused != go_button and focused != _endless_button:
		return
	for side in sides:
		# A link the game set itself stays.
		if not focused.get_focus_neighbour(side).is_empty():
			continue
		var bases := [column, elite_info_panel, elite_container]
		if focused != _endless_button:
			bases.append(_endless_button)
		if side == MARGIN_BOTTOM:
			bases.append(go_button)
		elif column.is_a_parent_of(focused):
			bases.append_array([carousel.arrow_left, carousel.arrow_right])
		var target = emulator._get_focus_neighbour_for_control(focused, bases, side)
		if target == null:
			continue
		focused.set_focus_neighbour(side, focused.get_path_to(target))
		_css_wired_sides.append(side)


func css_unwire_vertical() -> void:
	if _css_wired != null and is_instance_valid(_css_wired):
		for side in _css_wired_sides:
			_css_wired.set_focus_neighbour(side, NodePath(""))
	_css_wired = null
	_css_wired_sides = []


# The shown primary stat whose middle is nearest the control's middle.
func css_stat_level_with(control: Control):
	var y: float = control.rect_global_position.y + control.rect_size.y / 2
	var best = null
	var best_d := INF
	for stat in css_stats.primary_stats:
		if not is_instance_valid(stat) or not stat.is_visible_in_tree():
			continue
		var d: float = abs(stat.rect_global_position.y + stat.rect_size.y / 2 - y)
		if d < best_d:
			best_d = d
			best = stat
	return best


# The game places a player's stat pop-up inside the whole carousel, which
# put it over the slim panel's rows: on the shop page it goes inside the shop
# column instead, beside them; the other pages keep the game's place.
func css_place_stat_popup() -> void:
	var node: Node = css_shop()
	if node == null:
		return
	var popup = node._get_stat_popup(player_index)
	if popup == null or not is_instance_valid(popup):
		return
	var area: Node = css_row.get_child(0) if carousel.index == 0 else carousel
	var path: NodePath = area.get_path()
	if popup.parent_node_path != path:
		popup.parent_node_path = path


# The shop screen this panel is in, or null.
func css_shop() -> Node:
	var node: Node = get_parent()
	while node != null and not node.has_method("_get_stat_popup"):
		node = node.get_parent()
	return node


# More than CSS_PLAYERS: the columns are too narrow for names.
static func css_narrow() -> bool:
	return RunData.get_player_count() > CSS_PLAYERS


# True when this panel should get the layout: a co-op run of 2 or 3 players.
static func css_applies() -> bool:
	var count: int = RunData.get_player_count()
	return RunData.is_coop_run and count >= CSS_PLAYERS and count <= CSS_MAX_PLAYERS


func css_build() -> void:
	if css_row != null or not is_inside_tree() or not css_applies():
		return
	if player_index < 0 or player_index >= RunData.get_player_count():
		return
	if not CSS_SWITCHES.qsw_on("coop_shop_stats"):
		return
	var content = carousel.get("_content")
	if not content is Node:
		return
	var shop_page: Control = carousel.get_content_element(0)

	if not css_narrow():
		margin_container.add_constant_override("margin_left", CSS_SIDE_MARGIN)
		margin_container.add_constant_override("margin_right", CSS_SIDE_MARGIN)

	var row := HBoxContainer.new()
	row.name = "CssRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_constant_override("separation", CSS_NARROW_GAP if css_narrow() else CSS_GAP)
	for margin in [MARGIN_LEFT, MARGIN_TOP, MARGIN_RIGHT, MARGIN_BOTTOM]:
		row.set_anchor(margin, shop_page.get_anchor(margin))
		row.set_margin(margin, shop_page.get_margin(margin))
	row.size_flags_horizontal = shop_page.size_flags_horizontal
	row.size_flags_vertical = shop_page.size_flags_vertical
	content.add_child(row)
	content.move_child(row, 0)
	CSS_MOVE.qmn_move(shop_page, row)
	shop_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	css_stats = css_new_stats()
	row.add_child(css_stats)
	css_row = row

	# Focus and hover on a row of the slim panel open the game's stat pop-up.
	var shop: Node = css_shop()
	if shop != null:
		shop._popup_manager.connect_stats_container(css_stats)
	css_stats.update_player_stats(player_index)
	css_stats.set_focus_neighbours()
	css_slim_rows()
	# Shows only the current page again (the first one, its stats included),
	# then wires the panel again: the shop page moved one level down.
	carousel.index = carousel.index
	_set_focus_neighbours()
