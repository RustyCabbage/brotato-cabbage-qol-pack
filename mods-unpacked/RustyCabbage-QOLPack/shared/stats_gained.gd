extends Reference

# wave_stats_gained: stats a character gains during waves that the game only
# counts for the whole run (its "Stats gained" tooltip figure). Dwarf gains
# Engineering when one attack kills enough enemies (weapon.gd
# on_killed_something adds it to the character's tracked value). The wave tab
# shows this wave's gain: the tracked value now less its value as the wave
# started, noted by the module's main.gd _ready. The Run tab shows the
# tracked value. Lives outside the module so wave_list.gd (wave_breakdown_tab)
# does not depend on the module's folder.

# [wave, value of each WSG_SOURCES entry] as the wave started, in the player's
# tracked values (saved with the run, so Continue in the shop still has it).
const WSG_START_KEY := "qol_wsg_start"
# [character id, stat key]: the tracked value under the character's id is the
# run's total gain of that stat.
const WSG_SOURCES := [["character_dwarf", "stat_engineering"]]


static func wsg_valid(player_index: int) -> bool:
	return (
		player_index >= 0
		and player_index < RunData.get_player_count()
		and player_index < RunData.tracked_item_effects.size()
	)


# Notes each source's tracked value as a wave starts.
static func wsg_snapshot(player_index: int) -> void:
	if not wsg_valid(player_index):
		return
	var tracked: Dictionary = RunData.tracked_item_effects[player_index]
	var start := [int(RunData.current_wave)]
	for source in WSG_SOURCES:
		start.append(int(tracked.get(Keys.generate_hash(source[0]), 0)))
	tracked[Keys.generate_hash(WSG_START_KEY)] = start


# Rows for the player's character: {icon, tier, amount, text}; this wave's
# gain, or the run's with whole_run. None when the gain is 0 or this wave's
# start was not noted (the switch was off as the wave started).
static func wsg_read(player_index: int, whole_run: bool) -> Array:
	var rows := []
	if not wsg_valid(player_index):
		return rows
	var character = RunData.get_player_character(player_index)
	if character == null:
		return rows
	var tracked: Dictionary = RunData.tracked_item_effects[player_index]
	var start = tracked.get(Keys.generate_hash(WSG_START_KEY))
	for i in WSG_SOURCES.size():
		var source: Array = WSG_SOURCES[i]
		if character.my_id != source[0]:
			continue
		var amount := int(tracked.get(Keys.generate_hash(source[0]), 0))
		if not whole_run:
			if not start is Array or start.size() != WSG_SOURCES.size() + 1:
				continue
			if int(start[0]) != int(RunData.current_wave):
				continue
			amount -= int(start[i + 1])
		if amount == 0:
			continue
		var sign_text := "+" if amount > 0 else "-"
		rows.append(
			{
				"icon": character.icon,
				"tier": int(character.tier),
				"amount": amount,
				"text": "%s%d %s" % [sign_text, abs(amount), TranslationServer.translate(source[1].to_upper())],
			}
		)
	return rows
