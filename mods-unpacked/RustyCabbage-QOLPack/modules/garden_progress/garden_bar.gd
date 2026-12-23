extends Node2D

# A small bar under one Garden structure (the Garden item's and a Pruner's
# Planters) that fills toward its next fruit. The garden counts _cooldown
# down to 0, plays its shoot animation, drops the fruit and draws a new
# cooldown (70% to 130% of the weapon's); the extension keeps that drawn value
# in gdp_full, so the bar is exact. A garden that has not fired yet (it
# starts ready) shows a full bar. Redraws only when the filled width changes.

const GDP_WIDTH := 40.0
const GDP_HEIGHT := 4.0
const GDP_OFFSET := Vector2(0, 24)
const GDP_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")

var _garden = null
var _filled := -1.0


func _ready() -> void:
	# Same layer as the other in-wave bars.
	z_index = 101
	z_as_relative = false
	position = GDP_OFFSET
	_garden = get_parent()


func _process(_delta: float) -> void:
	visible = not _garden.dead
	var filled: float = stepify(GDP_WIDTH * gdp_share(_garden._cooldown, _garden.gdp_full), 0.5)
	if filled != _filled:
		_filled = filled
		update()


# Share of the wait that has passed: 1 when ready (or not fired yet).
static func gdp_share(cooldown: float, full: float) -> float:
	if full <= 0.0:
		return 1.0
	return clamp(1.0 - cooldown / full, 0.0, 1.0)


func _draw() -> void:
	var top_left := Vector2(-GDP_WIDTH / 2.0, -GDP_HEIGHT / 2.0)
	draw_rect(Rect2(top_left - Vector2.ONE, Vector2(GDP_WIDTH + 2, GDP_HEIGHT + 2)), GDP_PALETTE.QPL_BAR_BORDER)
	draw_rect(Rect2(top_left, Vector2(GDP_WIDTH, GDP_HEIGHT)), GDP_PALETTE.QPL_BAR_EMPTY)
	draw_rect(Rect2(top_left, Vector2(max(_filled, 0.0), GDP_HEIGHT)), GDP_PALETTE.QPL_GOOD)
