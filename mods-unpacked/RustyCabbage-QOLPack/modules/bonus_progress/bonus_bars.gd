extends Node2D

# Draws progress toward the next "every N steps" bonus (switch step_progress)
# or "every N kills" bonus (switch bonus_progress):
#  - under the player, one bar per step effect the player holds (Hiker: gold
#    every 10 steps, Max HP every 80 steps);
#  - under each weapon, one bar per step effect (Hiking Pole: Range every 70
#    to 40 steps) or kill effect (Ethereal weapons: Damage every 20 to 12
#    kills; Crowbar: a turret every N kills).
# Each bar fills as the count grows and empties when the bonus is given.
# While the game is paused every bar shows its count as small text on its
# right ("13/20"), one line per bar (stomach_progress's bars below go on in
# the same column). Weapon bars are as tall as reload_indicator's (4 px).
#
# Game state read each frame (game 1.2.0.6): ForEveryStepEffectBehavior
# _steps_taken (float, one per player, starts at 0 each wave) gives a bonus at
# each whole multiple of N (handle_stat_for_steps); weapon.gd
# _enemies_killed_this_wave_count (starts at 0 each wave) gives one when it is
# a multiple of the effect's value (on_killed_something).
# Drawn in world space, so it follows the camera like the weapons.
# Redraws every frame only while a player has a bar: checked as the wave
# starts, when a switch changes (main.gd) and every BPG_RECHECK_S (items and
# weapons rarely change mid-wave); else it stops processing. While paused it
# draws once, with the counts.

const BPG_WIDTH := 32.0
const BPG_PLAYER_WIDTH := 40.0
const BPG_HEIGHT := 3.0
const BPG_ROW := 5.0
# Weapon bars match reload_indicator's bar height.
const BPG_WEAPON_HEIGHT := 4.0
const BPG_WEAPON_ROW := 6.0
# reload_indicator's bar sits at the hold point + 16; these go below it.
const BPG_WEAPON_OFFSET := Vector2(0, 22)
const BPG_PLAYER_OFFSET := Vector2(0, 44)
const BPG_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const BPG_STEPS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/step_progress/step_rows.gd")
const BPG_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const BPG_FONT := preload("res://resources/fonts/actual/base/font_26_outline.tres")
# The count text is the 26 px outlined font drawn at this scale (about 13 px).
const BPG_TEXT_SCALE := 0.5
const BPG_TEXT_GAP := 3.0

const BPG_RECHECK_S := 1.0

var bpg_players: Array = []
# Whether the last frame drew the paused look (counts), drawn once a pause.
var _bpg_paused := false


func _ready() -> void:
	# Same layer as reload_indicator's bars (101), above pet_marker's arrows.
	z_index = 101
	z_as_relative = false
	# Keeps _process running in the pause menu, so the counts appear there.
	pause_mode = Node.PAUSE_MODE_PROCESS
	var timer := Timer.new()
	timer.wait_time = BPG_RECHECK_S
	timer.autostart = true
	add_child(timer)
	var bpg_err = timer.connect("timeout", self, "bpg_recheck")
	bpg_recheck()


# Processes only while some player has a bar.
func bpg_recheck() -> void:
	var active := bpg_has_any()
	if active != is_processing():
		set_process(active)
		update()


func bpg_has_any() -> bool:
	for player in bpg_players:
		if not is_instance_valid(player) or player.dead:
			continue
		if not bpg_player_rows(player.player_index, 0.0).empty():
			return true
		for weapon in player.current_weapons:
			if is_instance_valid(weapon) and not bpg_weapon_rows(weapon, 0.0).empty():
				return true
	return false


func _process(_delta: float) -> void:
	var paused: bool = get_tree().paused
	if paused and _bpg_paused:
		return
	_bpg_paused = paused
	update()


func _draw() -> void:
	if not is_processing():
		return
	if get_parent().get("_cleaning_up") == true:
		return
	for player in bpg_players:
		if not is_instance_valid(player) or player.dead:
			continue
		var steps: float = bpg_steps(player)
		var rows := bpg_player_rows(player.player_index, steps)
		if not rows.empty():
			var origin: Vector2 = to_local(player.global_position) + BPG_PLAYER_OFFSET
			bpg_draw_rows(origin, BPG_PLAYER_WIDTH, rows, BPG_HEIGHT, BPG_ROW)
		for weapon in player.current_weapons:
			if not is_instance_valid(weapon) or not weapon.is_visible_in_tree():
				continue
			rows = bpg_weapon_rows(weapon, steps)
			if rows.empty():
				continue
			# The hold point, as reload_indicator: it does not turn with aim.
			var hold: Vector2 = weapon.position + weapon._attach.position
			var at: Vector2 = to_local(weapon.get_parent().to_global(hold)) + BPG_WEAPON_OFFSET
			bpg_draw_rows(at, BPG_WIDTH, rows, BPG_WEAPON_HEIGHT, BPG_WEAPON_ROW)


# Steps the player took this wave, read from the game's step behavior; 0 when
# it is missing.
static func bpg_steps(player) -> float:
	var behaviors = player.get("effect_behaviors")
	if behaviors == null or not is_instance_valid(behaviors):
		return 0.0
	for behavior in behaviors.get_children():
		if behavior is ForEveryStepEffectBehavior:
			return behavior._steps_taken
	return 0.0


# The step rows are step_progress's (its switch is checked there).
static func bpg_player_rows(player_index: int, steps: float) -> Array:
	return BPG_STEPS.stp_player_rows(player_index, steps)


# One row per weapon step or kill effect: [done, every, colour, count text
# "done/every"].
static func bpg_weapon_rows(weapon, steps: float) -> Array:
	var rows := []
	var kills_on: bool = BPG_SWITCHES.qsw_on("bonus_progress")
	var steps_on: bool = BPG_STEPS.stp_on()
	for effect in weapon.effects:
		if effect is GainStatEveryKilledEnemiesEffect or effect is SpawnStructureEveryKilledEnemiesEffect:
			var every := int(effect.value)
			if kills_on and every > 0:
				var done: int = weapon._enemies_killed_this_wave_count % every
				rows.append([float(done), every, BPG_PALETTE.QPL_MUTATION, "%d/%d" % [done, every]])
		elif effect.custom_key_hash == Keys.gain_stat_for_every_step_after_equip_hash:
			var every := int(effect.value2)
			if steps_on and every > 0:
				rows.append(BPG_STEPS.stp_row(steps, every, BPG_PALETTE.QPL_GOOD))
	return rows


func bpg_draw_rows(origin: Vector2, width: float, rows: Array, height: float, step: float) -> void:
	var paused: bool = get_tree().paused
	for i in rows.size():
		var row: Array = rows[i]
		var top_left: Vector2 = origin + Vector2(-width / 2.0, i * step - height / 2.0)
		draw_rect(Rect2(top_left - Vector2.ONE, Vector2(width + 2, height + 2)), BPG_PALETTE.QPL_BAR_BORDER)
		draw_rect(Rect2(top_left, Vector2(width, height)), BPG_PALETTE.QPL_BAR_EMPTY)
		var share: float = clamp(row[0] / float(row[1]), 0.0, 1.0)
		draw_rect(Rect2(top_left, Vector2(width * share, height)), row[2])
		if paused and row.size() > 3:
			bpg_count(bpg_count_at(origin, width, i), row[3])


# Where the count of a stack's row-th bar starts: right of the bars, one text
# line per bar from the first bar's middle down, so counts of bars 5 px apart
# do not overlap.
static func bpg_count_at(origin: Vector2, width: float, row: int) -> Vector2:
	var line: float = BPG_FONT.get_height() * BPG_TEXT_SCALE
	return origin + Vector2(width / 2.0 + BPG_TEXT_GAP, row * line)


# A row's count on these bars (the one place they draw one; the smoke check
# counts these calls).
func bpg_count(left: Vector2, text: String) -> void:
	bpg_draw_count(self, left, text)


# Draws a count at half size on item, left edge at `left`, centred on its y.
static func bpg_draw_count(item: CanvasItem, left: Vector2, text: String) -> void:
	var base_y: float = (BPG_FONT.get_ascent() - BPG_FONT.get_descent()) / 2.0
	item.draw_set_transform(left, 0.0, Vector2(BPG_TEXT_SCALE, BPG_TEXT_SCALE))
	item.draw_string(BPG_FONT, Vector2(0, base_y), text, BPG_PALETTE.QPL_WORLD_WHITE)
	item.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
