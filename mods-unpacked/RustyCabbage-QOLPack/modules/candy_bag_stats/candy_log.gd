extends Reference

# candy_bag_stats: which primary stats Candy Bag gave. The game rolls them in
# main.gd _ready at the start of each wave: for each roll RunData.add_stat
# (stat, 1) emits stat_added, then add_tracked_value raises the Candy Bag
# count. Only the game keeps that count; the stats are not kept anywhere.
# The main.gd extension listens to stat_added from _enter_tree (before the
# roll) to its own _ready (after it, Godot runs the game's _ready first) and
# passes each gain here. A gain counts only while the Candy Bag count has
# risen once for every gain counted so far, so a stat added in reaction to a
# Candy Bag stat (before the count rises) is left out.
# Entries are kept in RunData.tracked_item_effects (saved with the run) under
# a key no vanilla item uses, each [wave, "res://qol_stat/<stat key>", count,
# play]. play is the run's count of wave ends when the wave started (kept by
# character_wave_stats with its switch on or off), so an Hourglass replay of a
# wave number gets entries of its own. Entries saved before play was kept
# have 3 fields and read as play -1.
# Continue and Retry wave pass them through Utils.convert_to_hash_array, which
# keeps Strings starting with "res://" (a Retry restores the save from before
# the wave, so its rolls are not counted twice).

const CBS_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const CBS_KEY := "qol_candy_bag_log"
const CBS_STAT_PREFIX := "res://qol_stat/"
# Entries kept per player (one per wave and stat, at most 16 a wave, so about
# 100 waves); the oldest go first in a very long endless run.
const CBS_MAX_ENTRIES := 1600
# Items whose stats come every wave and whose count sums them; see
# cbs_wave_item_totals.
const CBS_WAVE_ITEMS := ["item_robot_arm", "item_grinds_magical_leaf"]
const CBS_QSV := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/saved_value.gd")
const CBS_RUN_KEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/run_keys.gd")
const CBS_WAVES_ENDED_KEY := CBS_RUN_KEYS.QRK_WAVES_ENDED
# Gains in entries dropped past CBS_MAX_ENTRIES (a number; 0 when absent).
const CBS_DROPPED_KEY := "qol_candy_bag_dropped"


# The game's Candy Bag count for the player (0 when not tracked).
static func cbs_count(player_index: int) -> int:
	if player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return 0
	return CBS_QSV.qsv_int(RunData.tracked_item_effects[player_index].get(Keys.item_candy_bag_hash, 0))


# The play the player is in: wave ends counted so far, -1 before the first.
static func cbs_play(player_index: int) -> int:
	if player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return -1
	return CBS_QSV.qsv_int(
		RunData.tracked_item_effects[player_index].get(Keys.generate_hash(CBS_WAVES_ENDED_KEY), -1), -1
	)


static func _cbs_entry_play(entry: Array) -> int:
	return CBS_QSV.qsv_int(entry[3], -1) if entry.size() >= 4 else -1


# Adds one gain of the stat (a stat key hash) to this play's entries.
static func cbs_add(player_index: int, stat_hash: int, wave: int) -> void:
	if player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return
	if not Keys.hash_to_string.has(stat_hash):
		return
	var stat: String = CBS_STAT_PREFIX + str(Keys.hash_to_string[stat_hash])
	var entries: Array = cbs_saved(player_index)
	var play: int = cbs_play(player_index)
	var found := false
	for entry in entries:
		if not entry is Array or entry.size() < 4 or str(entry[1]) != stat:
			continue
		if CBS_QSV.qsv_int(entry[0], -1) == wave and _cbs_entry_play(entry) == play:
			entry[2] = CBS_QSV.qsv_int(entry[2]) + 1
			found = true
			break
	if not found:
		entries.append([wave, stat, 1, play])
	var dropped: int = cbs_dropped(player_index)
	while entries.size() > CBS_MAX_ENTRIES:
		var old = entries.pop_front()
		if old is Array and old.size() >= 3:
			dropped += CBS_QSV.qsv_int(old[2])
	RunData.tracked_item_effects[player_index][Keys.generate_hash(CBS_KEY)] = entries
	if dropped > 0:
		RunData.tracked_item_effects[player_index][Keys.generate_hash(CBS_DROPPED_KEY)] = dropped


# Gains the log held but dropped as the oldest entries (counted, not missed).
static func cbs_dropped(player_index: int) -> int:
	if player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return 0
	return CBS_QSV.qsv_int(RunData.tracked_item_effects[player_index].get(Keys.generate_hash(CBS_DROPPED_KEY), 0))


static func cbs_saved(player_index: int) -> Array:
	if player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return []
	return CBS_QSV.qsv_array(RunData.tracked_item_effects[player_index].get(Keys.generate_hash(CBS_KEY))).duplicate(
		true
	)


# {stat key: count} for one wave, or the whole run when wave is -1. With play
# given, only that play of the wave (an Hourglass replay is another play).
static func cbs_totals(player_index: int, wave: int, play: int = -2) -> Dictionary:
	var totals := {}
	for entry in cbs_saved(player_index):
		if not entry is Array or entry.size() < 3:
			continue
		if wave != -1 and CBS_QSV.qsv_int(entry[0], -1) != wave:
			continue
		if play != -2 and _cbs_entry_play(entry) != play:
			continue
		var stat: String = str(entry[1])
		if not stat.begins_with(CBS_STAT_PREFIX):
			continue
		stat = stat.substr(CBS_STAT_PREFIX.length())
		totals[stat] = totals.get(stat, 0) + CBS_QSV.qsv_int(entry[2])
	return totals


# The latest wave with an entry, or -1.
static func cbs_last_wave(player_index: int) -> int:
	return int(cbs_last_play(player_index)[0])


# [wave, play] of the latest play: the highest play (an Hourglass replay
# repeats the wave number, two in co-op go back a wave, each with a higher
# play), then among entries without a play (-1, saved before it was kept) the
# highest wave, or [-1, -2] when there is none.
static func cbs_last_play(player_index: int) -> Array:
	var last := [-1, -2]
	for entry in cbs_saved(player_index):
		if not entry is Array or entry.size() < 3:
			continue
		var wave: int = CBS_QSV.qsv_int(entry[0], -1)
		var play: int = _cbs_entry_play(entry)
		if play > int(last[1]) or (play == int(last[1]) and wave > int(last[0])):
			last = [wave, play]
	return last


# Gains the log holds for the whole run.
static func cbs_logged_sum(player_index: int) -> int:
	var sum := 0
	var totals: Dictionary = cbs_totals(player_index, -1)
	for stat in totals:
		sum += int(totals[stat])
	return sum


# "+3<armor icon> +2<luck icon>", most first, then by name, losses last
# ("-1<max HP icon>"). Each stat is the game's own small stat icon, at the
# size item descriptions use for theirs; a stat with no icon keeps its name.
# "" when empty.
static func cbs_text(totals: Dictionary) -> String:
	var rows := []
	for stat in totals:
		if int(totals[stat]) != 0:
			rows.append([int(totals[stat]), cbs_tr_stat(stat), stat])
	rows.sort_custom(CbsSorter, "cbs_before")
	var parts := []
	for row in rows:
		parts.append(CBS_FIGURES.qfg_signed(CBS_FIGURES.qfg_int(row[0])) + cbs_icon(row[2], row[1]))
	return PoolStringArray(parts).join(" ")


static func cbs_tr_stat(stat: String) -> String:
	return TranslationServer.translate(stat.to_upper())


# The stat's small icon as inline BBCode, or " <name>" when it has none.
static func cbs_icon(stat: String, name: String) -> String:
	var icon = ItemService.get_stat_small_icon(Keys.generate_hash(stat))
	if not icon is Texture or icon.resource_path == "":
		return " " + name
	return CBS_FIGURES.qfg_icon(icon.resource_path)


# Gains over the run of an item whose stats come every wave and whose game
# count ("Stats gained: N") sums its positive stats: Robot Arm (+3 Melee, +3
# Engineering, -1 Max HP each wave) and Grinds Magical Leaf (+3 Max HP, +1 HP
# Regeneration, +1 Life Steal). main.gd adds each wave the non-curse values
# of all copies held (Robot Arm's positive ones only; Leaf has no negative
# one), so the count splits by the shown item's own values: exact while every
# copy and the shown item have the same values (a cursed copy's bigger values
# make a mix approximate). {stat key: amount}, losses negative; empty before the first
# wave's gain.
static func cbs_wave_item_totals(item, player_index: int) -> Dictionary:
	var totals := {}
	if item == null or player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return totals
	if not str(item.get("my_id")) in CBS_WAVE_ITEMS:
		return totals
	var count: int = CBS_QSV.qsv_int(RunData.tracked_item_effects[player_index].get(Keys.generate_hash(item.my_id), 0))
	if count <= 0:
		return totals
	var gains := []
	var positive := 0
	for effect in item.effects:
		if effect == null or effect.key_hash == Keys.stat_curse_hash or effect.value == 0:
			continue
		gains.append([str(effect.key), int(effect.value)])
		if effect.value > 0:
			positive += int(effect.value)
	if positive <= 0:
		return totals
	for gain in gains:
		var amount := int(round(float(count) * gain[1] / positive))
		if amount != 0:
			totals[gain[0]] = totals.get(gain[0], 0) + amount
	return totals


class CbsSorter:
	static func cbs_before(a: Array, b: Array) -> bool:
		if a[0] != b[0]:
			return a[0] > b[0]
		return a[1] < b[1]
