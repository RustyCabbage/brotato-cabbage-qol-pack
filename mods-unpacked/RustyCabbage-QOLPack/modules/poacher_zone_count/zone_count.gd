extends Node2D

# Shows each Poacher circle's kills toward the next bonus: every N enemies
# killed inside a player's circle give that player a stat (Poacher: +3%
# Damage every 15 kills) and move the circle; the count restarts each wave.
# Parts (option poacher_zone_count_parts, any mix, such as "ring+number"):
# ring, an arc that fills clockwise just inside the circle's edge; grow, an
# outline that grows from the centre to the edge; number, "kills/needed" at
# the centre.
#
# Game state read each frame (game 1.2.0.6): RunData.get_player_effect(
# gain_stat_for_killed_enemies_in_zone) holds [stat, needed, gain, value3,
# kills, 0] per effect; enemy.gd die() adds 1 to kills for each player whose
# circle holds the enemy and sets it to 0 at the bonus; RunData resets it at
# wave start. The circles are PoacherZoneSceneEffectBehavior.poacher_zones,
# a child of main's _effect_behaviors. Drawn in world space, so it follows
# the camera. Redraws every frame only while a player has a circle effect
# (checked as the wave starts, when a switch or option changes and every
# PZC_RECHECK_S); else it stops processing. The parts option is read on
# those checks, not every frame.

const PZC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const PZC_FONT := preload("res://resources/fonts/actual/base/font_26_outline.tres")
const PZC_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const PZC_RECHECK_S := 1.0
const PZC_OPTIONS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/options.gd")
const PZC_OPTION := "poacher_zone_count_parts"
const PZC_RING := "ring"
const PZC_GROW := "grow"
const PZC_NUMBER := "number"
const PZC_PARTS := [PZC_RING, PZC_GROW, PZC_NUMBER]
const PZC_DEFAULT := [PZC_RING, PZC_NUMBER]
# Half size of the circle's drawn edge at scale 1 (poacher_zone.png: 774 x 640,
# visible edge 731 x 619 px), and the ring's inset and width.
const PZC_RADII := Vector2(365.5, 309.5)
const PZC_INSET := 12.0
const PZC_WIDTH := 7.0
const PZC_GROW_WIDTH := 4.0
const PZC_POINTS := 96

var _pzc_behavior = null
# The parts option as last read (pzc_recheck).
var _pzc_parts := PZC_DEFAULT.duplicate()


func _ready() -> void:
	# The world's own layer: added to main last, so drawn over the circles and
	# enemies, but under the fog sprite (fog_viewport.gd puts it at z 1), so a
	# circle the fog hides stays hidden.
	z_index = 0
	z_as_relative = false
	var timer := Timer.new()
	timer.wait_time = PZC_RECHECK_S
	timer.autostart = true
	add_child(timer)
	var pzc_err = timer.connect("timeout", self, "pzc_recheck")
	pzc_recheck()


# Reads the parts option and processes only while a player has a circle.
func pzc_recheck() -> void:
	_pzc_parts = pzc_parts()
	var active := false
	for i in RunData.get_player_count():
		if not pzc_count(i).empty():
			active = true
	if active != is_processing():
		set_process(active)
	update()


func _process(_delta: float) -> void:
	update()


func _draw() -> void:
	if not is_processing():
		return
	if get_parent().get("_cleaning_up") == true:
		return
	var parts: Array = _pzc_parts
	for row in pzc_texts():
		var centre: Vector2 = to_local(row[1])
		var radii: Vector2 = PZC_RADII * row[4]
		if PZC_RING in parts:
			var ring: Vector2 = radii - Vector2(PZC_INSET, PZC_INSET)
			draw_polyline(pzc_arc(centre, ring, 1.0), PZC_PALETTE.QPL_SHADE, PZC_WIDTH, true)
			if row[3] > 0.0:
				draw_polyline(pzc_arc(centre, ring, row[3]), row[2], PZC_WIDTH, true)
		if PZC_GROW in parts and row[3] > 0.0:
			draw_polyline(pzc_arc(centre, radii * row[3], 1.0), row[2], PZC_GROW_WIDTH, true)
		if not PZC_NUMBER in parts:
			continue
		var text: String = row[0]
		var size: Vector2 = PZC_FONT.get_string_size(text)
		var at: Vector2 = centre + Vector2(-size.x / 2.0, PZC_FONT.get_ascent() / 2.0)
		draw_string(PZC_FONT, at, text, row[2])


# Points of an ellipse arc from the top, clockwise, over `share` of a turn.
static func pzc_arc(centre: Vector2, radii: Vector2, share: float) -> PoolVector2Array:
	var points := PoolVector2Array()
	var steps := int(max(2, ceil(PZC_POINTS * share)))
	for i in steps + 1:
		var angle: float = TAU * share * i / float(steps)
		points.append(centre + Vector2(radii.x * sin(angle), -radii.y * cos(angle)))
	return points


# The parts the poacher_zone_count_parts option names, in PZC_PARTS order;
# ring and number when the value is missing or names no known part.
static func pzc_parts() -> Array:
	var value = PZC_OPTIONS.qop_get(PZC_OPTION)
	if typeof(value) != TYPE_STRING:
		return PZC_DEFAULT.duplicate()
	var named := Array(value.split("+"))
	var parts := []
	for part in PZC_PARTS:
		if part in named:
			parts.append(part)
	return parts if not parts.empty() else PZC_DEFAULT.duplicate()


# What _draw shows: [text, circle centre (global), colour, share of the way
# to the bonus, circle scale] per shown circle. A circle is shown once it has
# grown to half size (wave start, after a move).
func pzc_texts() -> Array:
	var rows := []
	for zone in pzc_zones():
		if not zone.is_active() or zone.scale.x < 0.5:
			continue
		var count: Array = pzc_count(zone.player_index)
		if count.empty():
			continue
		var color: Color = PZC_PALETTE.QPL_WORLD_WHITE
		if RunData.is_coop_run:
			color = CoopService.get_player_color(zone.player_index)
		var share: float = clamp(count[0] / float(max(1, count[1])), 0.0, 1.0)
		rows.append(["%d/%d" % [count[0], count[1]], zone.global_position, color, share, zone.scale.x])
	return rows


# The live Poacher circles of this wave; empty when nobody has one.
func pzc_zones() -> Array:
	if not is_instance_valid(_pzc_behavior):
		_pzc_behavior = null
		var holder = get_parent().get("_effect_behaviors")
		if holder is Node:
			for child in holder.get_children():
				if child is PoacherZoneSceneEffectBehavior:
					_pzc_behavior = child
					break
	if _pzc_behavior == null:
		return []
	var zones := []
	for zone in _pzc_behavior.poacher_zones:
		if is_instance_valid(zone) and zone.is_inside_tree():
			zones.append(zone)
	return zones


# [kills toward the next bonus, kills needed] for the player's first circle
# effect, or [] when the player has none.
static func pzc_count(player_index: int) -> Array:
	if player_index < 0 or player_index >= RunData.get_player_count():
		return []
	var effects: Array = RunData.get_player_effect(Keys.gain_stat_for_killed_enemies_in_zone_hash, player_index)
	for effect in effects:
		if effect is Array and effect.size() > 4 and int(effect[1]) > 0:
			return [int(effect[4]), int(effect[1])]
	return []
