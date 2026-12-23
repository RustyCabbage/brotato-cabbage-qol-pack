extends Node2D

# Draws, under each weapon with a long reload every X shots (Revolver, Machine
# Gun, Combat Shotgun, Chain Gun, Grenade Launcher, Chainsaw), a bar of the
# shots left before the long reload. During the long reload the bar fills
# orange as the reload runs. Bars with RLD_MAX_SEGMENTS shots or fewer are cut
# into one segment per shot.
#
# Reads weapon.gd state each frame (game 1.2.0.5): _nb_shots_taken counts
# attacks this wave; the attack that makes it a multiple of X sets
# _current_cooldown to cooldown * additional_cooldown_multiplier
# (is_big_reload_active), and _current_cooldown counts down by 60 a second.
# Drawn in world space, so it follows the camera like the weapons.
# Redraws every frame only while some player holds such a weapon: checked as
# the wave starts, when a switch changes (main.gd) and every RLD_RECHECK_S
# (weapons rarely change mid-wave); else it stops processing.

const RLD_WIDTH := 32.0
const RLD_HEIGHT := 4.0
const RLD_OFFSET := Vector2(0, 16)
const RLD_MAX_SEGMENTS := 8
const RLD_GAP := 1.0
const RLD_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const RLD_RECHECK_S := 1.0

var rld_players: Array = []


func _ready() -> void:
	# One above pet_marker's arrows (100): the bar shows the player's own state.
	z_index = 101
	z_as_relative = false
	var timer := Timer.new()
	timer.wait_time = RLD_RECHECK_S
	timer.autostart = true
	add_child(timer)
	var rld_err = timer.connect("timeout", self, "rld_recheck")
	rld_recheck()


# Processes (redraws each frame) only while a bar has something to show.
func rld_recheck() -> void:
	var active := rld_has_any()
	if active != is_processing():
		set_process(active)
		update()


func rld_has_any() -> bool:
	for player in rld_players:
		if not is_instance_valid(player):
			continue
		for weapon in player.current_weapons:
			if is_instance_valid(weapon) and weapon.current_stats != null:
				if weapon.current_stats.additional_cooldown_every_x_shots > 0:
					return true
	return false


func _process(_delta: float) -> void:
	update()


func _draw() -> void:
	if not is_processing():
		return
	# The wave is over once main.gd's clean_up_room runs; the weapons stay
	# until the scene changes, the bars do not.
	if get_parent().get("_cleaning_up") == true:
		return
	for player in rld_players:
		if not is_instance_valid(player) or player.dead:
			continue
		for weapon in player.current_weapons:
			if is_instance_valid(weapon) and weapon.is_visible_in_tree():
				rld_draw_weapon(weapon)


# Returns [shots left, shots per reload, reload progress 0..1 or -1 when not
# reloading], or [] for a weapon without a long reload.
static func rld_state(weapon) -> Array:
	var stats = weapon.current_stats
	if stats == null:
		return []
	var every: int = stats.additional_cooldown_every_x_shots
	if every <= 0:
		return []
	var shots: int = weapon._nb_shots_taken
	if shots > 0 and shots % every == 0 and weapon._current_cooldown > 0:
		var total: float = stats.cooldown * stats.additional_cooldown_multiplier
		var progress := 1.0
		if total > 0:
			progress = clamp(1.0 - weapon._current_cooldown / total, 0.0, 1.0)
		return [0, every, progress]
	return [every - shots % every, every, -1.0]


func rld_draw_weapon(weapon) -> void:
	var state := rld_state(weapon)
	if state.empty():
		return
	# The hold point: weapon.gd attach() sets position = hold point - Attach
	# offset, in the weapons container's space, so it does not turn with aim.
	var hold: Vector2 = weapon.position + weapon._attach.position
	var origin: Vector2 = to_local(weapon.get_parent().to_global(hold)) + RLD_OFFSET
	var top_left := origin - Vector2(RLD_WIDTH / 2.0, RLD_HEIGHT / 2.0)
	var border := Rect2(top_left - Vector2.ONE, Vector2(RLD_WIDTH, RLD_HEIGHT) + Vector2(2, 2))
	draw_rect(border, RLD_PALETTE.QPL_BAR_BORDER)

	var left: int = state[0]
	var every: int = state[1]
	var progress: float = state[2]
	if progress >= 0:
		draw_rect(Rect2(top_left, Vector2(RLD_WIDTH, RLD_HEIGHT)), RLD_PALETTE.QPL_BAR_EMPTY)
		draw_rect(Rect2(top_left, Vector2(RLD_WIDTH * progress, RLD_HEIGHT)), RLD_PALETTE.QPL_BUSY)
		return

	if every > RLD_MAX_SEGMENTS:
		draw_rect(Rect2(top_left, Vector2(RLD_WIDTH, RLD_HEIGHT)), RLD_PALETTE.QPL_BAR_EMPTY)
		draw_rect(Rect2(top_left, Vector2(RLD_WIDTH * left / float(every), RLD_HEIGHT)), RLD_PALETTE.QPL_BAR_READY)
		return

	var seg_width := (RLD_WIDTH - RLD_GAP * (every - 1)) / every
	for i in every:
		var x: float = top_left.x + i * (seg_width + RLD_GAP)
		var colour: Color = RLD_PALETTE.QPL_BAR_READY if i < left else RLD_PALETTE.QPL_BAR_EMPTY
		draw_rect(Rect2(Vector2(x, top_left.y), Vector2(seg_width, RLD_HEIGHT)), colour)
