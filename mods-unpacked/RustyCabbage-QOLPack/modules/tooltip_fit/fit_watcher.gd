extends Node

# Sizes a description's scroll view to its text, within the room its layout
# has. Used for the scroll view inside an item description
# (ItemDescription._scroll_container) and for the one around the solo item
# box's description (UpgradesUIPlayerContainer._item_description_scroll).
#
# The game gives that view a fixed minimum height (265 px inside a
# description, less where a card also shows choice buttons; at most 400 px
# for the solo item box) and scrolls whatever does not fit. Each
# frame while the view shows, this compares the text's height with the view's
# and, when they differ:
# - grows the view by at most the room left in the "bound" (below),
# - shrinks it back when the text gets shorter, never below the height the
#   game set,
# - gives room back when the bound overflows (another card grew, a panel got
#   smaller).
# Changes go one step per frame against the layout as it is, so no frame
# depends on a minimum size that has not been recomputed yet; the layout
# settles in a frame or two. Text that still does not fit keeps the game's
# scrolling.
#
# The bound is the outermost container holding the view (the whole
# shop, a level-up page, a pop-up), stopped at the first ancestor that is not
# a container or is a ScrollContainer. The space it has is the screen area for
# a pop-up (BasePopup), the scroll view's height inside a ScrollContainer,
# otherwise its parent's height below it, never past the bottom of the screen.
# get_room passes that space down to the view, less the minimum height of
# whatever sits above or below the view in each container. Space the game
# reserves (such as the shop's inventory rows) is part of those minimum
# heights, so it is never taken.

const TTF_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const TTF_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
const TTF_SCROLL_GUARD := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/scroll_guard.gd")
const TTF_REWRAP := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/rewrap.gd")
const TOLERANCE := 1.0
# Growing stops within half a pixel of the text, the margin text_fit.gd
# (character_select_fit) counts as fitting: with TOLERANCE here a text 1 px
# taller than its box stayed 1 px over, and the text fit shrank its font a
# step a few frames after it was drawn.
const TTF_GROW_TOLERANCE := 0.5

var _scroll: ScrollContainer = null
var _content: Control = null
# The height the game asked for, and the last height this node set. A height
# that differs from the last one set was set by the game (or another module),
# and becomes the new floor.
var _base_height := 0.0
var _applied_height := -1.0
# The pop-up (BasePopup) bounding the view, looked up once: get_cap runs
# each frame for every shown description.
var _cap_popup: Control = null
var _cap_looked := false
# The text, widths and box last measured for a needless scroll bar.
var _bar_checked := []
# Frames in a row without the bar. A few of them end that measurement, so the
# same text shown again is measured again; one or two could be a bar flipping.
var _bar_gone := 0


# content: the node whose height the view should show; null means the view's
# own child.
func setup(scroll: ScrollContainer, content: Control = null) -> void:
	_scroll = scroll
	_content = content
	_base_height = scroll.rect_min_size.y
	watch_visibility(scroll)


func _process(_delta: float) -> void:
	if not is_instance_valid(_scroll) or not _scroll.is_visible_in_tree():
		set_process(false)
		return
	if not TTF_SWITCHES.qsw_on("tooltip_fit"):
		# Off (switched in pause > Options): the game's height comes back once.
		if abs(_scroll.rect_min_size.y - _applied_height) <= 0.5 and abs(_applied_height - _base_height) > 0.5:
			_scroll.rect_min_size.y = _base_height
			_applied_height = _base_height
		return
	var current: float = _scroll.rect_min_size.y
	if abs(current - _applied_height) > 0.5:
		_base_height = current
		_applied_height = current
	drop_needless_bar()
	var wanted: float = get_wanted_height()
	if wanted < 0.0:
		return
	var target: float = get_next_height(current, wanted)
	var cap: float = get_cap(current)
	if cap >= 0.0 and target > cap:
		target = cap
	if abs(target - current) > 0.5:
		_scroll.rect_min_size.y = target
		_applied_height = target


# Godot keeps a shown scroll bar while the text is too tall at the width left
# beside it, also when it would fit at the full width, without the bar. Then
# the bar is hidden and the text laid out again. Each state of the text and
# box is measured once. A box the scroll guard holds is left to the guard.
func drop_needless_bar() -> void:
	var bar: ScrollBar = _scroll.get_v_scrollbar()
	var content: Control = get_content()
	if not bar.visible:
		_bar_gone += 1
		if _bar_gone == 3:
			_bar_checked = []
		return
	_bar_gone = 0
	if content == null or TTF_SCROLL_GUARD.qsg_is_held(content):
		return
	var room: Vector2 = _scroll.rect_size - _scroll.get_stylebox("bg").get_minimum_size()
	# The height catches a font that changed size (character_select_fit).
	var height: float = content.get_combined_minimum_size().y
	var state := [content.get_instance_id(), _text_hash(content), content.rect_size.x, height, room]
	if state == _bar_checked:
		return
	_bar_checked = state
	content.rect_size.x = room.x
	TTF_REWRAP.qrw_sort(content)
	TTF_REWRAP.qrw_rewrap(content)
	if content.get_combined_minimum_size().y <= room.y:
		bar.hide()
	# With the bar still shown, this puts the narrower width back.
	_scroll.queue_sort()


func _text_hash(node: Node) -> int:
	var sum := 0
	for child in node.get_children():
		if child is RichTextLabel and child.visible:
			sum = (sum * 31 + child.bbcode_text.hash() + child.text.hash()) % 1000000007
		if child.get_child_count() > 0:
			sum = (sum * 31 + _text_hash(child)) % 1000000007
	return sum


# While the scroll view is hidden, _process stops (a wave keeps many of these hidden);
# its next visibility change, or its entering the tree, starts it again.
func watch_visibility(control: Control) -> void:
	for signal_name in ["visibility_changed", "tree_entered"]:
		if not control.is_connected(signal_name, self, "on_visibility"):
			control.connect(signal_name, self, "on_visibility", [control])


func on_visibility(control: Control) -> void:
	_bar_checked = []
	set_process(is_instance_valid(control) and control.is_visible_in_tree())


# The height the scroll view's content needs, or -1 if it has none.
func get_wanted_height() -> float:
	var content: Control = get_content()
	if content == null:
		return -1.0
	return content.get_combined_minimum_size().y


func get_next_height(current: float, wanted: float) -> float:
	var floor_height: float = _base_height
	var desired: float = max(floor_height, wanted)
	var room: float = get_room()
	if room < -TOLERANCE and current > floor_height:
		return max(floor_height, min(desired, current + room))
	if desired > current + TTF_GROW_TOLERANCE:
		if room <= TTF_GROW_TOLERANCE:
			return current
		return min(desired, current + room)
	if desired < current - TOLERANCE:
		return desired
	return current


# The tallest the view may be inside a pop-up that has a height limit
# (solo_shop_layout's Details panel, meta QCT_SSL_MAX_HEIGHT_META), or -1.
# Past it the view keeps the game's scrolling (mouse wheel, right stick).
# Kept out of get_room, which character_select_fit reads: the pop-up is
# already scaled down to fit, so its font is not shrunk again.
func get_cap(current: float) -> float:
	if not _cap_looked:
		_cap_looked = true
		var bound: Array = get_bound()
		if not bound.empty() and bound[0] is BasePopup:
			_cap_popup = bound[0]
	var popup: Control = _cap_popup
	if not is_instance_valid(popup) or not popup.has_meta(TTF_CONTRACTS.QCT_SSL_MAX_HEIGHT_META):
		return -1.0
	var limit = popup.get_meta(TTF_CONTRACTS.QCT_SSL_MAX_HEIGHT_META)
	if not (limit is float or limit is int) or limit <= 0.0:
		return -1.0
	var over: float = popup.get_combined_minimum_size().y - float(limit)
	return max(_base_height, floor(current - over))


# The node that holds the text: the one given to setup, else the scroll view's
# child (the scrollbars are children too).
func get_content() -> Control:
	if _content != null:
		return _content if is_instance_valid(_content) else null
	for child in _scroll.get_children():
		if child is Control and not (child is ScrollBar) and child.visible:
			return child
	return null


func get_base_height() -> float:
	return _base_height


# Room left for the view: positive when it can grow, negative when its
# column already overflows. 0 when no bound is found.
#
# Worked down from the bound: each container passes its own height on to the
# child holding the view, less what it needs for everything else. In a row
# (HBoxContainer) the other children stand beside the view, not above or
# below it, so only the row's own padding is taken off; a tall neighbour,
# such as the shop's stats column, leaves the view's column its full height.
func get_room() -> float:
	var bound: Array = get_bound()
	if bound.empty():
		return 0.0
	var chain := [_scroll]
	while chain[0] != bound[0]:
		chain.push_front(chain[0].get_parent())
	var available: float = bound[1]
	for i in range(chain.size() - 1):
		var parent: Control = chain[i]
		var child: Control = chain[i + 1]
		var parent_min: float = parent.get_combined_minimum_size().y
		if parent is HBoxContainer:
			available -= parent_min - _tallest_child(parent)
		else:
			available -= parent_min - child.get_combined_minimum_size().y
	return available - _scroll.get_combined_minimum_size().y


func _tallest_child(row: Control) -> float:
	var tallest := 0.0
	for child in row.get_children():
		if child is Control and child.visible and not child.is_set_as_toplevel():
			tallest = max(tallest, child.get_combined_minimum_size().y)
	return tallest


# [outermost container, height it may use], or [] when none is found.
func get_bound() -> Array:
	var node: Control = _scroll
	while node != null:
		if node is BasePopup:
			return [node, node._get_parent_rect().size.y]
		var parent = node.get_parent()
		if parent is ScrollContainer:
			return [node, parent.rect_size.y]
		if parent is Container:
			node = parent
			continue
		var screen: Rect2 = node.get_viewport_rect()
		var limit: float = screen.end.y - node.rect_global_position.y
		if parent is Control:
			limit = min(limit, parent.rect_size.y - node.rect_position.y)
		return [node, limit]
	return []
