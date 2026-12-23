extends Node

# Stops a description's scroll box from switching its scroll bar on and off
# forever. Godot 3's ScrollContainer decides on its bar from the text height
# measured at the width of its previous layout. When the text fits at the
# full width but not at the width left beside the bar, every layout flips the
# bar, and every flip asks for another layout in the same frame, so the frame
# never ends and the game stops responding (seen in the co-op shop pop-up).
# This node counts the flips; past QSG_FLIP_LIMIT in one frame it holds the
# text's minimum height one pixel above the box, so the bar stays shown and
# the layout settles. The hold ends when the description shows another item
# (qsg_release_under) or when the box hides.
# Built in (modules/freeze_guard): every item description and level-up item
# box, whatever switches are on, and every scroll box the pack makes
# (qsg_guard). One per box.

const QSG_NAME := "QolScrollGuard"
const QSG_META_HOLD := "qol_scroll_hold"
const QSG_FLIP_LIMIT := 12

var qsg_scroll: ScrollContainer = null
# Flips in one frame before the hold (a smoke check raises it to watch the
# game's own flips).
var qsg_limit := QSG_FLIP_LIMIT
var qsg_fired := 0
var _qsg_frame := -1
var _qsg_flips := 0
# Tallest box seen in this frame's flips (the box can change height with the
# bar), and the text node held, if any.
var _qsg_tallest := 0.0
var _qsg_held: WeakRef = null


# Adds a guard under the description, once, watching its scroll box.
static func qsg_ensure(description: Control, scroll: ScrollContainer) -> Node:
	if description == null or scroll == null:
		return null
	var guard: Node = description.get_node_or_null(QSG_NAME)
	if guard == null:
		guard = load("res://mods-unpacked/RustyCabbage-QOLPack/shared/scroll_guard.gd").new()
		guard.name = QSG_NAME
		description.add_child(guard)
	guard.qsg_watch(scroll)
	return guard


# Guards a scroll box the pack made; the guard lives under the box itself.
static func qsg_guard(scroll: ScrollContainer) -> Node:
	return qsg_ensure(scroll, scroll)


# Ends a hold under the description (it shows another item now).
static func qsg_release_under(description: Control) -> void:
	if description == null:
		return
	var guard: Node = description.get_node_or_null(QSG_NAME)
	if guard != null:
		guard.qsg_release()


static func qsg_is_held(content: Control) -> bool:
	return content != null and content.has_meta(QSG_META_HOLD)


# The bar also reports the whole pop-up showing or hiding; those are a few a
# frame at most, far below the limit.
func qsg_watch(scroll: ScrollContainer) -> void:
	if scroll == qsg_scroll:
		return
	qsg_scroll = scroll
	var bar: ScrollBar = scroll.get_v_scrollbar()
	if bar != null and not bar.is_connected("visibility_changed", self, "_qsg_on_flip"):
		bar.connect("visibility_changed", self, "_qsg_on_flip")


func qsg_release() -> void:
	var content: Control = _qsg_held.get_ref() if _qsg_held != null else null
	_qsg_held = null
	if not is_instance_valid(content) or not content.has_meta(QSG_META_HOLD):
		return
	content.rect_min_size.y = content.get_meta(QSG_META_HOLD)
	content.remove_meta(QSG_META_HOLD)


func _qsg_on_flip() -> void:
	# A hidden box does not lay out; its next showing starts afresh.
	if not is_instance_valid(qsg_scroll) or not qsg_scroll.is_visible_in_tree():
		qsg_release()
		return
	var frame := Engine.get_idle_frames()
	if frame != _qsg_frame:
		_qsg_frame = frame
		_qsg_flips = 0
		_qsg_tallest = 0.0
	_qsg_flips += 1
	_qsg_tallest = max(_qsg_tallest, qsg_scroll.rect_size.y)
	# Past the limit, every further flip this frame raises the hold, so a box
	# that changes height with its bar is held above its taller height too.
	if _qsg_flips < qsg_limit:
		return
	var content := _qsg_content()
	if content == null:
		return
	if not content.has_meta(QSG_META_HOLD):
		content.set_meta(QSG_META_HOLD, content.rect_min_size.y)
		_qsg_held = weakref(content)
		qsg_fired += 1
		if Engine.has_meta("qol_dbg"):
			Engine.get_meta("qol_dbg").dbg_write("scroll guard: held %s" % qsg_scroll.get_path())
	# The box compares the text with its height inside its background margins.
	var inner: float = _qsg_tallest - qsg_scroll.get_stylebox("bg").get_minimum_size().y
	content.rect_min_size.y = max(content.rect_min_size.y, inner + 1.0)


# The text inside the box (the bars are children of the box too).
func _qsg_content() -> Control:
	if not is_instance_valid(qsg_scroll):
		return null
	for child in qsg_scroll.get_children():
		if child is Control and not child is ScrollBar and child.visible:
			return child
	return null
