extends Node

# Makes a group of small pack controls (the shop's reminder strips, the
# harder-wave icon) explain themselves with the info panel
# (shared/info_panel.gd) on hover and on keyboard or controller focus.
#
# One spot per root control (a materials row holding the reminder strips, the
# upcoming-wave row), added as its child by qis_for. Its entries are the
# visible controls under the root that carry info text (qip_set_text). Each
# frame it:
# - shows the panel for the entry that holds this player's focus (Godot's
#   focus solo, the player's FocusEmulator in co-op), else for the entry
#   under the mouse, and hides it otherwise; so in co-op a panel opens only
#   for the player whose focus is on the entry;
# - makes the entries focusable (FOCUS_ALL; they ignore the mouse, so a click
#   never leaves the focus on them) and links them: left and right move
#   between them, and every way out returns to the control the player came
#   from (the last control outside the entries that held their focus);
# - gives one game control next to the entries (the "anchor", the nearest
#   focusable control in the player's panel whose link facing the entries
#   points at itself, a dead end the game set on purpose) a link to the
#   nearest entry, so keyboard and controller reach them; a control whose
#   link is empty reaches them by Godot's own search. The game's own value is
#   put back when no entry shows. No game link that leads somewhere is
#   replaced;
# - with cap on, keeps the root inside its room (qis_limit: the screen, a
#   parent that is not a container, and in co-op the player's share of the
#   screen): labels first give way to icons alone, then the last entries to
#   one "+N" entry whose panel lists them.
# A focused entry that draws no focus look of its own gets the pack's light
# bar behind it (QPL_HIGHLIGHT). When the entry holding the focus goes away,
# the focus goes back to where it came from.
#
# When no shown pack entry is left under the root (every switch that adds
# one is off, or none has anything to say), the spot frees itself and its
# panel's layer (shared/switches.gd: nothing of the pack stays while off).
# Whoever shows an entry calls qis_for each time it shows one, which makes
# the spot again.

const QIS_PANEL := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/info_panel.gd")
const QIS_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const QIS_SELF := "res://mods-unpacked/RustyCabbage-QOLPack/shared/info_spot.gd"
const QIS_NAME := "QolInfoSpot"
const QIS_MORE_NAME := "QolInfoMore"
# Meta on the "+N" entry, which the spot makes and owns.
const QIS_MORE_META := "qis_more"
const QIS_RETRY_FRAMES := 30
const QIS_SIDES := [MARGIN_LEFT, MARGIN_TOP, MARGIN_RIGHT, MARGIN_BOTTOM]

var qis_player_index := 0
var qis_root: Control = null
var qis_cap := false
var _qis_panel = null
var _qis_shown_for = null
var _qis_shown_text := ""
var _qis_origin = null
var _qis_focus_entry = null
var _qis_focus_name := ""
# Frames until the next search for an anchor after one found none.
var _qis_retry := 0
var _qis_anchor = null
var _qis_anchor_side := -1
var _qis_anchor_old := NodePath()
var _qis_anchor_path := NodePath()
var _qis_sig := ""
var _qis_framed := []


# The spot of root, made on first use (or again after it freed itself).
static func qis_for(root: Control, player_index: int, cap := false) -> Node:
	var spot = root.get_node_or_null(QIS_NAME)
	if spot == null:
		spot = load(QIS_SELF).new()
		spot.name = QIS_NAME
		root.add_child(spot)
		var err: int = root.connect("visibility_changed", spot, "_qis_root_visibility")
		if err != OK:
			push_warning("info_spot: could not connect visibility_changed")
	spot.qis_player_index = player_index
	spot.qis_root = root
	spot.qis_cap = spot.qis_cap or cap
	return spot


# A hidden root (the pause menu hides the shop) takes the panel with it at
# once: the panel has its own layer, and a paused tree stops _process.
func _qis_root_visibility() -> void:
	if qis_root != null and is_instance_valid(qis_root) and not qis_root.is_visible_in_tree():
		qis_release()


func _exit_tree() -> void:
	qis_release()
	QIS_PANEL.qip_free(_qis_panel)
	_qis_panel = null


func _process(_delta: float) -> void:
	if qis_root == null or not is_instance_valid(qis_root):
		return
	if not qis_has_entry():
		qis_drop()
		return
	if qis_cap:
		var sig := _qis_signature()
		if sig != _qis_sig:
			_qis_sig = sig
			qis_fit()
	var entries := qis_entries()
	var focused = qis_focus_owner()
	if focused != null and not focused in entries and _qis_usable(focused):
		_qis_origin = focused
	_qis_follow_lost_focus(entries, focused)
	if entries.empty():
		qis_release()
	else:
		_qis_link(entries)
	var active = focused if focused in entries else null
	_qis_set_frame(active)
	if active == null:
		active = _qis_hovered(entries)
	qis_show(active)


# True while a pack entry under the root is shown (its own flag and its
# holders' up to the root; the root's own showing is the game's). The "+N"
# entry is the spot's and does not count.
func qis_has_entry() -> bool:
	var out := []
	_qis_collect(qis_root, out, true)
	for entry in out:
		if not entry.has_meta(QIS_MORE_META):
			return true
	return false


# Frees the spot (its _exit_tree puts the anchor's link back and frees the
# panel's layer). Renamed first, so a qis_for this frame makes a new one.
func qis_drop() -> void:
	name = QIS_NAME + "Gone"
	qis_root = null
	queue_free()


# The visible entries, left to right (then top to bottom).
func qis_entries() -> Array:
	var out := []
	if qis_root != null and is_instance_valid(qis_root) and qis_root.is_visible_in_tree():
		_qis_collect(qis_root, out, true)
	out.sort_custom(self, "_qis_before")
	return out


func _qis_collect(node: Node, out: Array, visible_only: bool) -> void:
	for child in node.get_children():
		if not child is Control:
			continue
		if visible_only and not child.visible:
			continue
		if child.has_meta(QIS_PANEL.QIP_TEXT_META):
			out.append(child)
		else:
			_qis_collect(child, out, visible_only)


func _qis_before(a: Control, b: Control) -> bool:
	var pa: Vector2 = a.rect_global_position
	var pb: Vector2 = b.rect_global_position
	if not is_equal_approx(pa.x, pb.x):
		return pa.x < pb.x
	return pa.y < pb.y


func _qis_usable(control) -> bool:
	return is_instance_valid(control) and control is Control and control.is_visible_in_tree()


# This player's focused control: Godot's solo, the player's FocusEmulator in
# co-op.
func qis_focus_owner():
	if qis_root == null or not is_instance_valid(qis_root) or not qis_root.is_inside_tree():
		return null
	if RunData.is_coop_run:
		var emulator = Utils.get_focus_emulator(qis_player_index)
		if emulator == null or not is_instance_valid(emulator):
			return null
		var held = emulator.get("focused_control")
		return held if is_instance_valid(held) and held is Control else null
	return qis_root.get_focus_owner()


func qis_focus(control: Control) -> void:
	if not _qis_usable(control):
		return
	if RunData.is_coop_run:
		var emulator = Utils.get_focus_emulator(qis_player_index)
		if emulator != null and is_instance_valid(emulator):
			emulator.focused_control = control
	else:
		control.grab_focus()


# The entry that held the focus went away (strip redrawn or hidden): the
# focus goes back to where it came from, or to the same entry redrawn.
func _qis_follow_lost_focus(entries: Array, focused) -> void:
	var had = _qis_focus_entry
	var had_name := _qis_focus_name
	_qis_focus_entry = focused if focused in entries else null
	if _qis_focus_entry != null:
		_qis_focus_name = str(_qis_focus_entry.name)
	if had == null or _qis_focus_entry != null or focused != null:
		return
	# Released on purpose while the entry still shows: leave it so.
	if is_instance_valid(had) and had in entries:
		return
	var back = null
	for entry in entries:
		if str(entry.name) == had_name:
			back = entry
			break
	if back == null:
		back = _qis_origin if _qis_usable(_qis_origin) else _qis_anchor
	if not _qis_usable(back):
		return
	qis_focus(back)
	_qis_focus_entry = back if back in entries else null


func _qis_hovered(entries: Array):
	# A hidden cursor (after a key press) stays where it was: it hovers nothing.
	if InputService.using_gamepad or Input.get_mouse_mode() == Input.MOUSE_MODE_HIDDEN:
		return null
	for entry in entries:
		if entry.get_global_rect().has_point(entry.get_global_mouse_position()):
			return entry
	return null


# Shows the panel for control, or hides it for null.
func qis_show(control) -> void:
	if control == null:
		QIS_PANEL.qip_hide(_qis_panel)
		_qis_shown_for = null
		return
	var text := QIS_PANEL.qip_text(control)
	if not QIS_PANEL.qip_valid(_qis_panel):
		_qis_panel = QIS_PANEL.qip_build(qis_root, qis_root)
		_qis_shown_for = null
	if control != _qis_shown_for or text != _qis_shown_text:
		QIS_PANEL.qip_fill(_qis_panel, QIS_PANEL.qip_lines(text))
		_qis_shown_for = control
		_qis_shown_text = text
	QIS_PANEL.qip_place(_qis_panel, control)


func qis_get_panel():
	return _qis_panel


func qis_get_anchor():
	return _qis_anchor


# --- Focus links ---


func _qis_link(entries: Array) -> void:
	if not _qis_anchor_holds():
		_qis_drop_anchor()
		if _qis_retry > 0:
			_qis_retry -= 1
		else:
			_qis_pick_anchor(entries)
			if _qis_anchor == null:
				_qis_retry = QIS_RETRY_FRAMES
	var back = _qis_origin if _qis_usable(_qis_origin) else _qis_anchor
	for i in entries.size():
		var entry: Control = entries[i]
		if entry.focus_mode != Control.FOCUS_ALL:
			entry.focus_mode = Control.FOCUS_ALL
		if entry.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var out_path := NodePath("")
		if _qis_usable(back):
			out_path = entry.get_path_to(back)
		var left: NodePath = entry.get_path_to(entries[i - 1]) if i > 0 else out_path
		var right: NodePath = entry.get_path_to(entries[i + 1]) if i < entries.size() - 1 else out_path
		_qis_set(entry, MARGIN_LEFT, left)
		_qis_set(entry, MARGIN_RIGHT, right)
		_qis_set(entry, MARGIN_TOP, out_path)
		_qis_set(entry, MARGIN_BOTTOM, out_path)
	if _qis_usable(_qis_anchor):
		var target: Control = _qis_nearest_entry(entries, _qis_anchor)
		_qis_anchor_path = _qis_anchor.get_path_to(target)
		_qis_set(_qis_anchor, _qis_anchor_side, _qis_anchor_path)


func _qis_set(control: Control, side: int, path: NodePath) -> void:
	if control.get_focus_neighbour(side) != path:
		control.set_focus_neighbour(side, path)


# The anchor is still shown and its link is ours or a dead end again (the
# game set its links again).
func _qis_anchor_holds() -> bool:
	if not _qis_usable(_qis_anchor) or _qis_anchor_side < 0:
		return false
	var path: NodePath = _qis_anchor.get_focus_neighbour(_qis_anchor_side)
	if path == _qis_anchor_path:
		return true
	if _qis_dead_end(_qis_anchor, _qis_anchor_side):
		_qis_anchor_old = path
		return true
	return false


func _qis_drop_anchor() -> void:
	if _qis_anchor != null and is_instance_valid(_qis_anchor) and _qis_anchor_side >= 0:
		if _qis_anchor.get_focus_neighbour(_qis_anchor_side) == _qis_anchor_path:
			_qis_anchor.set_focus_neighbour(_qis_anchor_side, _qis_anchor_old)
	_qis_anchor = null
	_qis_anchor_side = -1
	_qis_anchor_path = NodePath()


# Puts the anchor's link back and leaves the entries unlinked.
func qis_release() -> void:
	_qis_drop_anchor()
	_qis_set_frame(null)
	QIS_PANEL.qip_hide(_qis_panel)
	_qis_shown_for = null


# A link the game set to the control itself: a dead end on purpose. An empty
# link is left alone: Godot's own search (and the co-op FocusEmulator's)
# follows it to the nearest focusable control that way, the entries
# included.
func _qis_dead_end(control: Control, side: int) -> bool:
	var path: NodePath = control.get_focus_neighbour(side)
	if path.is_empty():
		return false
	return control.get_node_or_null(path) == control


# The player's panel: in co-op the ancestor that holds the player's shop
# (it has player_index and sets its focus links), else the outermost Control
# above the root (the shop scene).
func _qis_scope() -> Node:
	var node: Node = qis_root
	var outer: Node = qis_root
	while node != null:
		if RunData.is_coop_run and node.get("player_index") is int and node.has_method("_set_focus_neighbours"):
			return node
		if node is Control:
			outer = node
		node = node.get_parent()
	return outer


func _qis_pick_anchor(entries: Array) -> void:
	var scope := _qis_scope()
	if scope == null or entries.empty():
		return
	var span: Rect2 = entries[0].get_global_rect()
	for entry in entries:
		span = span.merge(entry.get_global_rect())
	var candidates := []
	_qis_candidates(scope, entries, candidates)
	var best = null
	var best_side := -1
	var best_score := INF
	for control in candidates:
		var rect: Rect2 = control.get_global_rect()
		var side := -1
		if rect.position.y >= span.end.y - 1.0:
			side = MARGIN_TOP
		elif rect.end.y <= span.position.y + 1.0:
			side = MARGIN_BOTTOM
		elif rect.position.x >= span.end.x - 1.0:
			side = MARGIN_LEFT
		elif rect.end.x <= span.position.x + 1.0:
			side = MARGIN_RIGHT
		if side < 0 or not _qis_dead_end(control, side):
			continue
		var score: float = (rect.position + rect.size / 2.0).distance_to(span.position + span.size / 2.0)
		if score < best_score:
			best_score = score
			best = control
			best_side = side
	if best == null:
		return
	_qis_anchor = best
	_qis_anchor_side = best_side
	_qis_anchor_old = best.get_focus_neighbour(best_side)


func _qis_candidates(node: Node, entries: Array, out: Array) -> void:
	for child in node.get_children():
		if not child is Control or not child.visible:
			continue
		if child in entries or child.has_meta(QIS_PANEL.QIP_TEXT_META):
			continue
		if child.focus_mode == Control.FOCUS_ALL and child.is_visible_in_tree():
			out.append(child)
		_qis_candidates(child, entries, out)


func _qis_nearest_entry(entries: Array, control: Control) -> Control:
	var centre: Vector2 = control.rect_global_position + control.rect_size / 2.0
	var best: Control = entries[0]
	var best_d := INF
	for entry in entries:
		var d: float = (entry.rect_global_position + entry.rect_size / 2.0).distance_to(centre)
		if d < best_d:
			best_d = d
			best = entry
	return best


# --- Focus look (entries that draw none of their own): the light bar the
# pack draws behind a focused choice ---


func _qis_set_frame(entry) -> void:
	for old in _qis_framed:
		if is_instance_valid(old) and old != entry:
			if old.is_connected("draw", self, "_qis_draw_frame"):
				old.disconnect("draw", self, "_qis_draw_frame")
			old.update()
	_qis_framed.clear()
	if entry == null or entry is BaseButton or not is_instance_valid(entry):
		return
	if not entry.is_connected("draw", self, "_qis_draw_frame"):
		var err: int = entry.connect("draw", self, "_qis_draw_frame", [entry])
		if err != OK:
			return
		entry.update()
	_qis_framed.append(entry)


func _qis_draw_frame(entry: Control) -> void:
	entry.draw_rect(Rect2(Vector2.ZERO, entry.rect_size), QIS_PALETTE.QPL_HIGHLIGHT)


# --- Room (cap) ---


# What the entries say, which strips show and where the root stands; a
# change refits the root.
func _qis_signature() -> String:
	var all := []
	_qis_collect(qis_root, all, false)
	# Where the root starts and the room it has (the layout may move it).
	var parts := ["%d|%d" % [int(qis_root.rect_global_position.x), int(qis_limit())]]
	for entry in all:
		if entry.has_meta(QIS_MORE_META):
			continue
		var holder: Node = entry.get_parent()
		var shown: bool = holder is CanvasItem and holder.visible
		parts.append("%s|%s|%s" % [entry.name, QIS_PANEL.qip_text(entry), shown])
	return "\n".join(PoolStringArray(parts))


# The right edge the root must stay inside: the screen, a parent that does
# not size itself to its children (a Container grows with the root, so its
# edge says nothing), and in co-op the player's share of the screen.
func qis_limit() -> float:
	var limit: float = qis_root.get_viewport_rect().size.x
	var parent = qis_root.get_parent()
	if parent is Control and not parent is Container:
		limit = min(limit, parent.get_global_rect().end.x)
	if RunData.is_coop_run:
		var scope := _qis_scope()
		if scope is Control and scope != qis_root.get_parent():
			var share: float = qis_root.get_viewport_rect().size.x / max(1, RunData.get_player_count())
			limit = min(limit, scope.rect_global_position.x + share)
	return limit


func _qis_needed() -> float:
	return qis_root.rect_global_position.x + qis_root.get_combined_minimum_size().x


# Full entries if they fit; else icons alone; else the first entries that fit
# beside a "+N" entry naming the rest.
func qis_fit() -> void:
	var all := []
	_qis_collect(qis_root, all, false)
	var entries := []
	for entry in all:
		if entry.has_meta(QIS_MORE_META):
			entry.get_parent().remove_child(entry)  # qol-own-node
			entry.queue_free()
		else:
			entry.show()
			_qis_show_labels(entry, true)
			entries.append(entry)
	var shown := []
	for entry in entries:
		if entry.is_visible_in_tree():
			shown.append(entry)
	shown.sort_custom(self, "_qis_before")
	# Nothing shown, or everything fits: the root is left as the layout made
	# it (a shrink is only for room this fit took back).
	var limit := qis_limit()
	if shown.empty() or _qis_needed() <= limit:
		return
	for entry in shown:
		if _qis_has_icon(entry):
			_qis_show_labels(entry, false)
	if _qis_needed() <= limit:
		_qis_shrink()
		return
	var more := _qis_make_more(shown)
	var hidden := []
	while shown.size() > 1 and _qis_needed() > limit:
		var last: Control = shown.pop_back()
		last.hide()
		hidden.push_front(last)
		_qis_update_more(more, hidden, shown[shown.size() - 1])
	if hidden.empty():
		more.get_parent().remove_child(more)  # qol-own-node
		more.queue_free()
	_qis_shrink()


# After this fit hid labels or folded entries: a root whose parent is not a
# container keeps its old size when its minimum shrinks; a container parent
# sizes it by itself.
func _qis_shrink() -> void:
	if not qis_root.get_parent() is Container:
		qis_root.rect_size = Vector2.ZERO


func _qis_has_icon(entry: Node) -> bool:
	for child in entry.get_children():
		if child is TextureRect:
			return true
	return false


func _qis_show_labels(entry: Node, value: bool) -> void:
	for child in entry.get_children():
		if child is Label:
			child.visible = value


func _qis_make_more(shown: Array) -> Label:
	var more := Label.new()
	more.name = QIS_MORE_NAME
	more.set_meta(QIS_MORE_META, true)
	more.valign = Label.VALIGN_CENTER
	more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	more.add_color_override("font_color", QIS_PALETTE.QPL_INFO_COLOR)
	var holder: Node = shown[shown.size() - 1].get_parent()
	var font = holder.get("irm_font")
	if font is Font:
		more.add_font_override("font", font)
	holder.add_child(more)
	return more


# The "+N" entry goes right after the last shown entry, in its strip, and
# lists the hidden entries' texts.
func _qis_update_more(more: Label, hidden: Array, last_shown: Control) -> void:
	more.text = "+%d" % hidden.size()
	var texts := []
	for entry in hidden:
		texts.append(QIS_PANEL.qip_text(entry))
	QIS_PANEL.qip_set_text(more, "\n".join(PoolStringArray(texts)))
	var holder: Node = last_shown.get_parent()
	if more.get_parent() != holder:
		more.get_parent().remove_child(more)  # qol-own-node
		holder.add_child(more)
	holder.move_child(more, last_shown.get_index() + 1)
