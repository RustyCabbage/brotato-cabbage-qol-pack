extends Node2D

# Draws, under each living player, one bar per capped "stat while at full HP"
# effect the player holds: Extra Stomach gives +1 Max HP for each consumable
# picked up at full HP, at most +8 a wave. The bar fills with this wave's
# gain and gets a white border once the cap is reached (no more gain until
# the next wave). It sits below bonus_progress's step bars when those show.
# While the game is paused each bar shows its count ("3/8") on its right, in
# the column of bonus_progress's counts. Redraws every frame only while a
# player has a bar (checked as the wave starts, when a switch changes and
# every ESB_RECHECK_S); else it stops processing.
#
# Game state read each frame (game 1.2.0.6): RunData.get_player_effect(
# consumable_stats_while_max) holds [stat, value] or [stat, value, cap];
# RunData.max_consumable_stats_gained_this_wave[player] holds a copy of the
# same list, its index 2 counting this wave's gain from 0 (reset_wave_caches;
# player.gd on_consumable_picked_up adds to it). Uncapped entries (Farmer,
# Glutton) have no bar. Drawn in world space, so it follows the camera.

const ESB_WIDTH := 40.0
const ESB_HEIGHT := 3.0
const ESB_ROW := 5.0
# bonus_progress draws its player rows from here, ESB_ROW apart.
const ESB_PLAYER_OFFSET := Vector2(0, 44)
const ESB_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const ESB_STEP_BARS_NAME := "BpgBonusBars"
const ESB_STEP_BARS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/bonus_progress/bonus_bars.gd")
const ESB_RECHECK_S := 1.0

var esb_players: Array = []
# Whether the last frame drew the paused look (counts), drawn once a pause.
var _esb_paused := false


func _ready() -> void:
	# Same layer as bonus_progress's and reload_indicator's bars.
	z_index = 101
	z_as_relative = false
	# Runs in the pause menu, so the counts appear there.
	pause_mode = Node.PAUSE_MODE_PROCESS
	var timer := Timer.new()
	timer.wait_time = ESB_RECHECK_S
	timer.autostart = true
	add_child(timer)
	var esb_err = timer.connect("timeout", self, "esb_recheck")
	esb_recheck()


# Processes only while some player has a bar.
func esb_recheck() -> void:
	var active := false
	for player in esb_players:
		if is_instance_valid(player) and not esb_rows(player.player_index).empty():
			active = true
	if active != is_processing():
		set_process(active)
		update()


func _process(_delta: float) -> void:
	var paused: bool = get_tree().paused
	if paused and _esb_paused:
		return
	_esb_paused = paused
	update()


func _draw() -> void:
	if not is_processing():
		return
	if get_parent().get("_cleaning_up") == true:
		return
	for player in esb_players:
		if not is_instance_valid(player) or player.dead:
			continue
		var rows := esb_rows(player.player_index)
		if rows.empty():
			continue
		var skip := 0
		# That node exists only while step_progress or bonus_progress is on.
		if get_parent().has_node(ESB_STEP_BARS_NAME):
			skip = ESB_STEP_BARS.bpg_player_rows(player.player_index, 0.0).size()
		var stack: Vector2 = to_local(player.global_position) + ESB_PLAYER_OFFSET
		esb_draw_rows(stack + Vector2(0, skip * ESB_ROW), rows)
		if get_tree().paused:
			for i in rows.size():
				var at: Vector2 = ESB_STEP_BARS.bpg_count_at(stack, ESB_WIDTH, skip + i)
				ESB_STEP_BARS.bpg_draw_count(self, at, "%d/%d" % [rows[i][0], rows[i][1]])


# One row per capped effect: [gained this wave, cap].
static func esb_rows(player_index: int) -> Array:
	var rows := []
	if player_index < 0 or player_index >= RunData.get_player_count():
		return rows
	if player_index >= RunData.max_consumable_stats_gained_this_wave.size():
		return rows
	var effects: Array = RunData.get_player_effect(Keys.consumable_stats_while_max_hash, player_index)
	var gained: Array = RunData.max_consumable_stats_gained_this_wave[player_index]
	for i in effects.size():
		var effect: Array = effects[i]
		if effect.size() <= 2 or int(effect[2]) <= 0:
			continue
		var done := 0
		if i < gained.size() and gained[i].size() > 2:
			done = int(gained[i][2])
		rows.append([done, int(effect[2])])
	return rows


func esb_draw_rows(origin: Vector2, rows: Array) -> void:
	for i in rows.size():
		var row: Array = rows[i]
		var top_left: Vector2 = origin + Vector2(-ESB_WIDTH / 2.0, i * ESB_ROW - ESB_HEIGHT / 2.0)
		var full: bool = row[0] >= row[1]
		var border: Color = ESB_PALETTE.QPL_WORLD_WHITE if full else ESB_PALETTE.QPL_BAR_BORDER
		draw_rect(Rect2(top_left - Vector2.ONE, Vector2(ESB_WIDTH + 2, ESB_HEIGHT + 2)), border)
		draw_rect(Rect2(top_left, Vector2(ESB_WIDTH, ESB_HEIGHT)), ESB_PALETTE.QPL_BAR_EMPTY)
		var share: float = clamp(row[0] / float(max(1, row[1])), 0.0, 1.0)
		draw_rect(Rect2(top_left, Vector2(ESB_WIDTH * share, ESB_HEIGHT)), ESB_PALETTE.QPL_BUSY)
