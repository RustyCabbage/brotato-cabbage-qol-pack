extends Node

# run_history: counts the current run's play time and keeps where the game's
# lifetime kill count stood when the run started, so the run's entry can say
# how long it took and how many enemies it killed (run_history_store.gd).
# One clock is added to the wave scene (main.gd) and to the shop
# (base_shop.gd). It stops while the game is paused (pause menu) and counts
# every other frame there, level-up and item box screens included. Both
# figures live in RunData.tracked_item_effects[0], which resets with each run
# and is saved with the run, so a run continued later keeps counting; a run
# is timed only when the clock started in its first wave and run_history
# stayed on (rh_stop_timing). A wave restarted by
# Retry wave goes back to the figures at that wave's start (the game restores
# the tracked values), so the lost try's time is not counted; its kills are.
# Wave 1 included: the start also goes into the wave's Retry wave snapshot.

const RH_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const RH_TIME_KEY := "qol_rh_run_ms"
const RH_KILLS_KEY := "qol_rh_kills_from"
# Materials each player spent, kept like the time (from the first wave, while
# run_history stays on), in that player's tracked values: shop rerolls,
# level-up rerolls, shop buys and dismantles.
const RH_SPEND_KEYS := ["qol_rh_spent_shop_reroll", "qol_rh_spent_level_reroll", "qol_rh_spent_shop"]
const RH_SPEND_SHOP_REROLL := 0
const RH_SPEND_LEVEL_REROLL := 1
const RH_SPEND_SHOP := 2
# The most one frame adds: a hitch, or the frame after unpausing, counts as
# this at most.
const RH_MAX_STEP_MS := 250

var _rh_last := 0
var _rh_time_hash := 0
# Set once the switch was found off: the stop is done once, not every frame.
var _rh_stopped := false


func _ready() -> void:
	name = "QolRunClock"
	pause_mode = PAUSE_MODE_STOP
	_rh_last = OS.get_ticks_msec()
	_rh_time_hash = Keys.generate_hash(RH_TIME_KEY)


func _process(_delta: float) -> void:
	var now := OS.get_ticks_msec()
	var step := int(min(now - _rh_last, RH_MAX_STEP_MS))
	_rh_last = now
	if not RH_SWITCHES.qsw_on("run_history"):
		if not _rh_stopped:
			rh_stop_timing()
			_rh_stopped = true
		return
	var marks = rh_marks()
	if marks == null:
		return
	var ms = marks.get(_rh_time_hash)
	if ms == null:
		return
	marks[_rh_time_hash] = int(ms) + step


# Player 1's tracked values, or null.
static func rh_marks():
	if RunData.tracked_item_effects.empty():
		return null
	var marks = RunData.tracked_item_effects[0]
	return marks if marks is Dictionary else null


# Starts the clock and the kill count when the first wave of a run starts.
static func rh_start_if_new() -> void:
	var marks = rh_marks()
	if marks == null or RunData.current_wave != 1:
		return
	var key: int = Keys.generate_hash(RH_TIME_KEY)
	if marks.has(key):
		return
	var kills_key: int = Keys.generate_hash(RH_KILLS_KEY)
	marks[key] = 0
	marks[kills_key] = rh_kills_now()
	# The game took wave 1's Retry wave snapshot (on_wave_start) before this
	# ran; without these keys a retried wave 1 would start the kill count
	# again and drop the lost try's kills.
	var tracked = RunData.start_wave_state.get("tracked_item_effects")
	if tracked is Array and not tracked.empty() and tracked[0] is Dictionary:
		tracked[0][key] = 0
		tracked[0][kills_key] = marks[kills_key]
	for i in RunData.tracked_item_effects.size():
		for spend_key in RH_SPEND_KEYS:
			var spend_hash: int = Keys.generate_hash(spend_key)
			if RunData.tracked_item_effects[i] is Dictionary:
				RunData.tracked_item_effects[i][spend_hash] = 0
			if tracked is Array and i < tracked.size() and tracked[i] is Dictionary:
				tracked[i][spend_hash] = 0


# run_history off during a run (pause > Options, or a wave or shop started
# with it off): the clock misses that time, so the run is saved untimed, and
# the spending it would miss is dropped the same way.
# Also out of the wave's Retry wave snapshot, which would bring the time back.
# The kill count needs no such stop: it reads the game's lifetime count,
# which counts with the switch off too.
static func rh_stop_timing() -> void:
	var key: int = Keys.generate_hash(RH_TIME_KEY)
	var marks = rh_marks()
	if marks != null:
		marks.erase(key)
	var tracked = RunData.start_wave_state.get("tracked_item_effects")
	if tracked is Array and not tracked.empty() and tracked[0] is Dictionary:
		tracked[0].erase(key)
	for spend_key in RH_SPEND_KEYS:
		var spend_hash: int = Keys.generate_hash(spend_key)
		for values in RunData.tracked_item_effects:
			if values is Dictionary:
				values.erase(spend_hash)
		if tracked is Array:
			for values in tracked:
				if values is Dictionary:
					values.erase(spend_hash)


static func rh_kills_now() -> int:
	return int(ProgressData.data.get("enemies_killed", 0))


# The run's play time in whole seconds, or -1 when the clock did not start
# in its first wave.
static func rh_run_seconds() -> int:
	var marks = rh_marks()
	var ms = marks.get(Keys.generate_hash(RH_TIME_KEY)) if marks != null else null
	if not (ms is int or ms is float):
		return -1
	return int(ms) / 1000


# Enemies killed since the run started, or -1 when unknown.
static func rh_run_kills() -> int:
	var marks = rh_marks()
	var start = marks.get(Keys.generate_hash(RH_KILLS_KEY)) if marks != null else null
	if not (start is int or start is float):
		return -1
	return int(max(0, rh_kills_now() - int(start)))


# Adds materials a player spent to one of the RH_SPEND_KEYS counts, when the
# run keeps them.
static func rh_spend_add(player_index: int, slot: int, amount: int) -> void:
	if amount <= 0 or player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return
	var values = RunData.tracked_item_effects[player_index]
	if not values is Dictionary:
		return
	var key: int = Keys.generate_hash(RH_SPEND_KEYS[slot])
	var now = values.get(key)
	if now is int or now is float:
		values[key] = int(now) + amount


# A player's [shop rerolls, level-up rerolls, shop] spending this run, or
# null when it was not kept for the whole run.
static func rh_spend_of(player_index: int):
	if player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return null
	var values = RunData.tracked_item_effects[player_index]
	if not values is Dictionary:
		return null
	var out := []
	for spend_key in RH_SPEND_KEYS:
		var amount = values.get(Keys.generate_hash(spend_key))
		if not (amount is int or amount is float):
			return null
		out.append(int(amount))
	return out
