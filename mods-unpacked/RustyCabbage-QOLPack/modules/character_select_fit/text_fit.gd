extends Node

# Shrinks a description's text until it fits the scroll view around it, so it
# shows without scrolling. A child of each ItemDescription (character panels,
# weapon and difficulty panels, shop cards, pop-ups, item boxes, codex).
#
# The view is the nearest ScrollContainer above the description's effect
# lines, reached through containers only: the description's own scroll box,
# or one around the whole description (the character panel, the solo item
# box). A description with no such view (a pop-up that grows with its text)
# is left alone.
#
# Each frame while the description shows, the text height is compared with
# the view's height once both have stayed the same for TF_SETTLE_FRAMES
# frames (text wraps on draw, containers sort deferred, and tooltip_fit grows
# the view one step per frame first). While the text is taller, every
# RichTextLabel of the description gets a smaller copy of its own font, all by
# the same ratio, stepped down from an estimate (height grows with the square
# of the size). Below the "Smallest text" option's share of the game's size
# (shared/text_floor.gd, 70% by default) the scrolling stays.
# The size found is remembered per item and view size, so showing the same
# item again does not resize visibly. A new item starts from that remembered
# size, else the game's size. Sizes are counted against the game's smallest
# text font, which follows the game's font size setting.

const TF_REF_FONT_PATH := "res://resources/fonts/actual/base/font_smallest_text.tres"
const TF_MAX_STEPS := 8
const TF_SETTLE_FRAMES := 2
const TF_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
const TF_META_BASE := TF_CONTRACTS.QCT_TEXT_FIT_BASE_META
const TF_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const TF_SCROLL_GUARD := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/scroll_guard.gd")
const TF_FLOOR := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text_floor.gd")
const TF_REWRAP := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/rewrap.gd")

var _desc: Control = null
var _ref: DynamicFont = null
# Size of the reference font the text is drawn at; 0 before the first fit.
var _size := 0
var _active := false
var _ref_size := 0
var _steps := 0
var _wait := 0
var _last_h := -1.0
var _last_need := -1.0
var _item_key := ""
var _sizes := {}
# "<base font id>:<size>" -> smaller copy of that font.
var _fonts := {}


func setup(description: Control) -> void:
	_desc = description
	watch_visibility(description)
	_ref = load(TF_REF_FONT_PATH)
	if _ref != null:
		_size = _ref.size
		_ref_size = _ref.size
		_active = true


# While the description is hidden, _process stops (a wave keeps many of these hidden);
# its next visibility change, or its entering the tree, starts it again.
func watch_visibility(control: Control) -> void:
	for signal_name in ["visibility_changed", "tree_entered"]:
		if not control.is_connected(signal_name, self, "on_visibility"):
			control.connect(signal_name, self, "on_visibility", [control])


func on_visibility(control: Control) -> void:
	set_process(is_instance_valid(control) and control.is_visible_in_tree())


# Called after the description shows a new item (or custom data).
func refit(item_key: String) -> void:
	if _ref == null:
		return
	_item_key = item_key
	_ref_size = _ref.size
	if not TF_SWITCHES.qsw_on("character_select_fit"):
		# Off: no fit starts; _process puts the game's size back.
		_active = false
		_wait = 0
		return
	_size = int(max(min_size(), _sizes.get(_key_for(get_scroll()), _ref.size)))
	_active = true
	_steps = 0
	_wait = TF_SETTLE_FRAMES
	apply_size()
	fit_now()


# True while the text may still change size (a fit is running or waiting for
# the layout to settle).
func is_fitting() -> bool:
	return _active or _wait > 0


func get_size() -> int:
	return _size if _size > 0 else (_ref.size if _ref != null else 0)


func min_size() -> int:
	return int(max(1, ceil(_ref.size * TF_FLOOR.tfl_ratio())))


# The view whose height limits the text, or null.
func get_scroll() -> ScrollContainer:
	if _desc == null or not _desc.has_method("get_effects"):
		return null
	var node: Node = _desc.get_effects()
	while node != null:
		var parent: Node = node.get_parent()
		if parent is ScrollContainer:
			return parent as ScrollContainer
		if not parent is Container:
			return null
		node = parent
	return null


func _content_of(scroll: ScrollContainer) -> Control:
	if scroll == null:
		return null
	# The scroll bars are children of the box too.
	for child in scroll.get_children():
		if child is Control and not child is ScrollBar and child.visible:
			return child
	return null


# By width only: tooltip_fit changes the view's height as it grows it, and
# each description has its own TextFit, so one place is not confused with
# another.
func _key_for(scroll: ScrollContainer) -> String:
	var w := 0
	if scroll != null:
		w = int(scroll.rect_size.x)
	return "%s:%d:%d:%s" % [_item_key, w, _ref.size if _ref != null else 0, TF_FLOOR.tfl_value()]


func _process(_delta: float) -> void:
	if _desc != null and not _desc.is_visible_in_tree():
		set_process(false)
		return
	if _ref == null or _desc == null or _size <= 0:
		return
	if not TF_SWITCHES.qsw_on("character_select_fit"):
		# Off (switched in pause > Options): the game's size comes back once;
		# on again, the next frame starts a new fit.
		_active = false
		_wait = 0
		if _size != _ref.size:
			_size = _ref.size
			apply_size()
			_last_need = -1.0
		return
	if _ref.size != _ref_size:
		# The game's font size setting changed: start again from its size.
		refit(_item_key)
		return
	if _size < min_size():
		# "Smallest text" was raised in the Options tab: start again.
		refit(_item_key)
		return
	var scroll := get_scroll()
	var content := _content_of(scroll)
	if content == null or not scroll.is_visible_in_tree():
		return
	# The scroll guard holds this text taller than the box (scroll_guard.gd);
	# shrinking would not end the hold.
	if TF_SCROLL_GUARD.qsg_is_held(content):
		return
	var h: float = scroll.rect_size.y
	var need: float = content.get_combined_minimum_size().y
	if abs(h - _last_h) > 0.5 or abs(need - _last_need) > 0.5:
		# Lines added after the fit (later modules, a regenerated list) get
		# the current size too; then wait for the layout to settle.
		# A change this fit did not make (new lines, a new height) starts a
		# new fit; its own steps happen only while active.
		_wait = TF_SETTLE_FRAMES
		if not _active:
			_active = true
			_steps = 0
		apply_size()
		fit_now()
		# Measured after the fit, so its own change does not count as a new
		# one next frame.
		_last_h = scroll.rect_size.y
		_last_need = content.get_combined_minimum_size().y
		return
	if _wait > 0:
		_wait -= 1
		return
	if not _active:
		return
	# The height the box may still grow to (tooltip_fit's watcher), not only
	# its height now: a box held short on purpose (solo_shop_layout's Details
	# pop-up, already scaled down) scrolls instead of shrinking the font.
	h = _room_height(scroll)
	var over := need - h
	if over <= 0.5 or _size <= min_size() or _steps >= TF_MAX_STEPS:
		_sizes[_key_for(scroll)] = _size
		_active = false
		return
	_steps += 1
	var guess := int(floor(_size * sqrt(h / max(1.0, need))))
	_size = int(clamp(guess, min_size(), _size - 1))
	apply_size()


# Finds the size in this frame, before anything is drawn: RichTextLabel
# re-wraps its text when asked for its height, so each candidate size is
# measured at once instead of drawn for a few frames (switching weapons
# quickly showed every step). The height the text may use is the box's, or,
# with tooltip_fit, the height its watcher will grow the box to. Only shrinks;
# the frame-by-frame fit in _process still checks the result once the layout
# settles.
func fit_now() -> void:
	if _desc == null or _ref == null or _size <= 0:
		return
	var scroll := get_scroll()
	var content := _content_of(scroll)
	# A hidden or not yet laid out description has no size to fit against;
	# the frame-by-frame fit takes over once it shows.
	if content == null or not _desc.is_visible_in_tree() or not scroll.is_visible_in_tree():
		return
	if TF_SCROLL_GUARD.qsg_is_held(content):
		return
	if scroll.rect_size.x <= 0.0:
		return
	var h := _room_height(scroll)
	if h <= 0.0:
		return
	for _i in range(TF_MAX_STEPS):
		# A new item's lines are new nodes with no width until the deferred
		# container sort; lay them out now so they wrap as they will show.
		TF_REWRAP.qrw_sort(scroll)
		_rewrap(content)
		var need: float = content.get_combined_minimum_size().y
		if need - h <= 0.5 or _size <= min_size():
			return
		var guess := int(floor(_size * sqrt(h / max(1.0, need))))
		_size = int(clamp(guess, min_size(), _size - 1))
		apply_size()


# The height the box will have for this text: tooltip_fit's watcher grows it
# by the room its layout has and never below the game's height. The solo
# item box's view follows its text up to the box's max height (the game sets
# it a frame later, so the view can still have the last item's height);
# text up to that height fits without shrinking.
func _room_height(scroll: ScrollContainer) -> float:
	var h: float = scroll.rect_size.y
	var watcher = null
	var box := _box_of(scroll)
	if box != null:
		h = max(h, float(box.get("max_item_description_height")))
		if box.has_method(TF_CONTRACTS.QCT_TTF_BOX_WATCHER) and TF_SWITCHES.qsw_on("tooltip_fit"):
			watcher = box.call(TF_CONTRACTS.QCT_TTF_BOX_WATCHER)
	elif _desc.has_method(TF_CONTRACTS.QCT_TTF_WATCHER) and TF_SWITCHES.qsw_on("tooltip_fit"):
		watcher = _desc.call(TF_CONTRACTS.QCT_TTF_WATCHER)
	if watcher == null or not is_instance_valid(watcher) or watcher.get("_scroll") != scroll:
		return h
	var reach: float = scroll.get_combined_minimum_size().y + watcher.get_room()
	return max(h, max(watcher.get_base_height(), reach))


# The solo item box (UpgradesUIPlayerContainer) whose description view is
# this scroll, or null.
func _box_of(scroll: ScrollContainer) -> Node:
	var node: Node = scroll.get_parent()
	for _i in range(6):
		if node == null:
			return null
		if node.get("_item_description_scroll") == scroll and node.get("max_item_description_height") != null:
			return node
		node = node.get_parent()
	return null


func _rewrap(node: Node) -> void:
	TF_REWRAP.qrw_rewrap(node)


func apply_size() -> void:
	if _desc == null or _ref == null or _size <= 0:
		return
	_apply_under(_desc)


func _apply_under(node: Node) -> void:
	for child in node.get_children():
		if child is RichTextLabel:
			_apply_label(child)
		if child.get_child_count() > 0 and child != self:
			_apply_under(child)


func _apply_label(label: RichTextLabel) -> void:
	var current: Font = label.get_font("normal_font")
	if not current is DynamicFont:
		return
	var base: DynamicFont = current
	if current.has_meta(TF_META_BASE):
		base = current.get_meta(TF_META_BASE)
	var wanted := int(max(1, round(base.size * float(_size) / _ref.size)))
	var font: DynamicFont = base
	if wanted < base.size:
		var key := "%d:%d" % [base.get_instance_id(), wanted]
		font = _fonts.get(key)
		if font == null:
			font = base.duplicate()
			font.size = wanted
			font.set_meta(TF_META_BASE, base)
			_fonts[key] = font
	if font != current:
		label.add_font_override("normal_font", font)
