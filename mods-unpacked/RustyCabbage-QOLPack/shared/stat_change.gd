extends Reference

# How much a level-up choice changes a player's stats, as the stats panel
# shows them: coop_levelup_stats ("+9" beside each stat a hovered card
# changes, co-op) and solo_wave_layout (the same beside the solo stats panel).


# How much `upgrade` would add to the shown value of a stat: the sum of its
# plain stat effects on that key, times the player's gain for that stat
# (RunData.get_stat multiplies the stored value by it). A mechanized item's
# stat choice is one Effect, not an UpgradeData; taking the item
# (item_data) also applies its own effects, so they count as well.
static func qch_stat_change(upgrade, key_hash: int, player_index: int, item_data = null) -> float:
	if upgrade == null:
		return 0.0
	var effects: Array = upgrade.effects if not (upgrade is Effect) else [upgrade]
	if upgrade is Effect and item_data != null:
		for effect in item_data.effects:
			if not (effect is EffectOption):
				effects.append(effect)
	var total := 0.0
	for effect in effects:
		if effect == null or effect.key_hash != key_hash:
			continue
		if effect.storage_method != Effect.StorageMethod.SUM:
			continue
		total += effect.get_applied_value(player_index)
	if total == 0.0:
		return 0.0
	return total * RunData.get_stat_gain(key_hash, player_index)


# The change on the stats page, which shows each value truncated to an int.
static func qch_shown_change(upgrade, key_hash: int, player_index: int, item_data = null) -> int:
	var delta: float = qch_stat_change(upgrade, key_hash, player_index, item_data)
	if delta == 0.0:
		return 0
	var now: float = Utils.get_stat(key_hash, player_index)
	return int(now + delta) - int(now)


# The preview text and colour: "+9" in the player's positive colour, "-3" in
# the negative one (the game's options).
static func qch_text(shown: int) -> String:
	return "%+d" % shown


static func qch_color(shown: int) -> Color:
	var color = ProgressData.settings.color_positive if shown > 0 else ProgressData.settings.color_negative
	return Color(color)
