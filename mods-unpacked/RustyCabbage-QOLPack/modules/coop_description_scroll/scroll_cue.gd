extends Control

# Small arrows drawn at the ends of an item description's vertical scrollbar:
# one at the bottom while there is more text below, one at the top while there
# is more text above. It is a child of the scrollbar, so it is hidden whenever
# the scrollbar is (that is, whenever the description fits).
# Only shown for the mouse-and-keyboard player in co-op.

const CDS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const STRIP_WIDTH := 16.0
const ARROW_HALF_WIDTH := 6.0
const ARROW_HEIGHT := 7.0
const EDGE_MARGIN := 3.0
const OUTLINE_WIDTH := 2.0
const CDS_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const FILL_COLOR := CDS_PALETTE.QPL_ARROW
const OUTLINE_COLOR := CDS_PALETTE.QPL_ARROW_OUTLINE

var _bar = null
var _description = null
var _more_above := false
var _more_below := false


func setup(bar, description) -> void:
	_bar = bar
	_description = description
	mouse_filter = MOUSE_FILTER_IGNORE

	# A strip over the right edge of the scrollbar, as tall as the scrollbar.
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 1.0
	margin_left = -STRIP_WIDTH
	margin_right = 0.0
	margin_top = 0.0
	margin_bottom = 0.0


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		set_process(false)
		return

	var above := false
	var below := false
	if _is_active():
		above = _bar.value > 1.0
		below = _bar.value + _bar.page < _bar.max_value - 1.0

	if above != _more_above or below != _more_below:
		_more_above = above
		_more_below = below
		update()


# While hidden, _process stops (a wave keeps many of these hidden); the
# visibility change that shows this node again starts it.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_ENTER_TREE:
		set_process(is_visible_in_tree())


# Off (switched in pause > Options): no arrows; they come back when on.
func _is_active() -> bool:
	if not CDS_SWITCHES.qsw_on("coop_description_scroll"):
		return false
	if not is_instance_valid(_bar) or not is_instance_valid(_description):
		return false
	return _description.cds_is_keyboard_owner()


func _draw() -> void:
	var center_x: float = rect_size.x * 0.5
	if _more_above:
		_draw_arrow(Vector2(center_x, EDGE_MARGIN), 1.0)
	if _more_below:
		_draw_arrow(Vector2(center_x, rect_size.y - EDGE_MARGIN), -1.0)


# tip is the pointed end; base_direction is +1 when the base lies below the tip
# (arrow points up) and -1 when it lies above (arrow points down).
func _draw_arrow(tip: Vector2, base_direction: float) -> void:
	var base_y: float = tip.y + ARROW_HEIGHT * base_direction
	var outline := PoolVector2Array(
		[
			Vector2(tip.x, tip.y - OUTLINE_WIDTH * base_direction),
			Vector2(tip.x + ARROW_HALF_WIDTH + OUTLINE_WIDTH, base_y + OUTLINE_WIDTH * base_direction),
			Vector2(tip.x - ARROW_HALF_WIDTH - OUTLINE_WIDTH, base_y + OUTLINE_WIDTH * base_direction),
		]
	)
	var fill := PoolVector2Array(
		[
			tip,
			Vector2(tip.x + ARROW_HALF_WIDTH, base_y),
			Vector2(tip.x - ARROW_HALF_WIDTH, base_y),
		]
	)
	draw_colored_polygon(outline, OUTLINE_COLOR)
	draw_colored_polygon(fill, FILL_COLOR)
