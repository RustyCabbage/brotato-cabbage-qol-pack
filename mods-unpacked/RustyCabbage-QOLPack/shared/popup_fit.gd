extends Reference

# The order in which the item pop-up is fitted after tooltip_columns puts a
# description's short lines in columns, named in one place. Four fixes each
# own one step, a method on the pop-up (or its description) that they
# register here with qpf_register; no fix calls another fix's method by name.
#
# Steps, in order:
# 1. font floor (character_select_fit, on the description): the text's font
#    sized again for the width the pop-up has now, down to the "Smallest
#    text" floor.
# 2. columns (tooltip_columns): the short lines in two columns, within the
#    room the pop-up has (qpf_room).
# 3. widen (solo_shop_layout): a pop-up held over the solo Details panel
#    that is still too tall gets a wider item panel, then is scaled to fit.
# 4. scale (solo_shop_layout): the held pop-up scaled to the panel's height.
# A widen changes the width the text wraps at, so the font floor runs again
# after it and starts a second pass (font floor, scale). Helpers the
# step owners also register: "narrow" (back to the item panel's own width),
# "layout" (lay the pop-up out now), "held" (true while the pop-up is held
# over a panel), "room" (the widest the item panel may get there, -1 when
# not held), "columns_possible" (the lines could go in columns).
#
# qpf_refit is the one entry point: tooltip_columns asks for a refit through
# it once a frame's display_item_data calls have run. Without the steps of a
# fix (its switch off, or not in the build) that step is skipped. The steps
# run are kept in meta QPF_TRACE_META on the pop-up (smoke checks read it).

const QPF_FONT_FLOOR := "font_floor"
const QPF_COLUMNS := "columns"
const QPF_WIDEN := "widen"
const QPF_SCALE := "scale"
const QPF_ORDER := [QPF_FONT_FLOOR, QPF_COLUMNS, QPF_WIDEN, QPF_SCALE]
const QPF_NARROW := "narrow"
const QPF_LAYOUT := "layout"
const QPF_HELD := "held"
const QPF_ROOM := "room"
const QPF_COLUMNS_POSSIBLE := "columns_possible"
const QPF_META := "qpf_steps"
const QPF_TRACE_META := "qpf_trace"


# node (the pop-up, or for the font floor its description) answers step with
# its method.
static func qpf_register(node: Object, step: String, method: String) -> void:
	var steps: Dictionary = node.get_meta(QPF_META) if node.has_meta(QPF_META) else {}
	steps[step] = method
	node.set_meta(QPF_META, steps)


static func qpf_has(popup: Object, step: String) -> bool:
	return _qpf_owner(popup, step) != null


# Runs the pop-up's refit in the order above. Returns the columns box, or
# null when the lines stay in one column.
static func qpf_refit(popup: Object):
	popup.set_meta(QPF_TRACE_META, [])
	var held: bool = qpf_held(popup)
	var refit: bool = held and qpf_has(popup, QPF_SCALE) and _qpf_call(popup, QPF_COLUMNS_POSSIBLE, [], false) == true
	if refit:
		# Measured at the item panel's own width, whatever the last item
		# widened it to.
		_qpf_narrow(popup)
		_qpf_step(popup, QPF_FONT_FLOOR)
	var box = _qpf_step(popup, QPF_COLUMNS)
	if not box is Control:
		if refit:
			# One column after all: widen and scale as for any tall text, the
			# text fitted at the width it shows.
			_qpf_step(popup, QPF_WIDEN)
			_qpf_step(popup, QPF_FONT_FLOOR)
			_qpf_call(popup, QPF_LAYOUT, [], null)
			_qpf_step(popup, QPF_SCALE)
		return null
	if held and qpf_has(popup, QPF_SCALE):
		# Columns made the text shorter: the item panel's own width, scaled
		# only if still too tall.
		_qpf_narrow(popup)
		_qpf_step(popup, QPF_SCALE)
	return box


static func qpf_held(popup: Object) -> bool:
	return _qpf_call(popup, QPF_HELD, [], false) == true


# The widest the held pop-up's item panel may get, or -1 when not held.
static func qpf_room(popup: Object) -> float:
	var room = _qpf_call(popup, QPF_ROOM, [], -1.0)
	return float(room) if room is float or room is int else -1.0


# The steps the last refit ran, in order.
static func qpf_trace(popup: Object) -> Array:
	return popup.get_meta(QPF_TRACE_META) if popup.has_meta(QPF_TRACE_META) else []


# True when the trace keeps the declared order: each step after the one
# before it in QPF_ORDER, except the font floor that starts a second pass
# right after a widen.
static func qpf_in_order(trace: Array) -> bool:
	var last := -1
	var previous := ""
	for step in trace:
		var index: int = QPF_ORDER.find(step)
		if index < 0:
			return false
		if index <= last and not (step == QPF_FONT_FLOOR and previous == QPF_WIDEN):
			return false
		last = index
		previous = step
	return true


static func _qpf_narrow(popup: Object) -> void:
	_qpf_call(popup, QPF_NARROW, [], null)
	_qpf_call(popup, QPF_LAYOUT, [], null)


static func _qpf_step(popup: Object, step: String):
	if not qpf_has(popup, step):
		return null
	var trace: Array = qpf_trace(popup)
	trace.append(step)
	popup.set_meta(QPF_TRACE_META, trace)
	return _qpf_call(popup, step, [], null)


static func _qpf_call(popup: Object, step: String, args: Array, fallback):
	var node = _qpf_owner(popup, step)
	if node == null:
		return fallback
	return node.callv(node.get_meta(QPF_META)[step], args)


# The pop-up, or its description, that registered step; null for none.
static func _qpf_owner(popup: Object, step: String):
	for node in [popup, _qpf_description(popup)]:
		if node == null or not is_instance_valid(node) or not node.has_meta(QPF_META):
			continue
		var steps = node.get_meta(QPF_META)
		if steps is Dictionary and steps.has(step) and node.has_method(steps[step]):
			return node
	return null


static func _qpf_description(popup: Object):
	var panel = popup.get("_panel")
	if panel == null or not is_instance_valid(panel):
		return null
	var description = panel.get("_item_description")
	return description if description != null and is_instance_valid(description) else null
