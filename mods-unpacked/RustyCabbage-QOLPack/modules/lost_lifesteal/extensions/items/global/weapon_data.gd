extends "res://items/global/weapon_data.gd"

# Keeps a weapon's Life Steal line when the player's Life Steal stat cancels
# the weapon's own. WeaponService adds the stat / 100 to the weapon's base
# life steal, and WeaponStats.get_lifesteal_text drops the line at 0 or less,
# so a Druid (-100 Life Steal) never sees the 10% a weapon would give. The
# line reads "Life Steal: 0% | 10%": the 0 always in the game's negative (red)
# colour (the Options setting), the
# weapon's own base after a gray bar, as the Damage line shows a changed value.
# It goes where vanilla puts the line: after Knockback, Range, Bounce and
# Pierce, before the long reload line and the attack notes.
# Shown for any Life Steal stat low enough (items too), not only a character's.

const LLS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")


func get_weapon_stats_text(player_index: int, hide_if_non_unlock_in_codex: bool = false) -> String:
	var text: String = .get_weapon_stats_text(player_index, hide_if_non_unlock_in_codex)
	if not LLS_SWITCHES.qsw_on("lost_lifesteal"):
		return text
	if text == "" or stats == null or not "lifesteal" in stats:
		return text
	if stats.lifesteal <= 0.0:
		return text
	var current = get_current_stats(player_index)
	if current == null or current.lifesteal > 0.0:
		return text
	return lls_insert(text, current, lls_line(current))


# The line as vanilla would build it, with the weapon's own base kept; the 0
# always red: the weapon's life steal is lost, whatever it is compared to.
func lls_line(current) -> String:
	var value: String = "[color=#%s]0%%[/color]" % ProgressData.settings.color_negative
	value += current.get_init_a() + str(round(stats.lifesteal * 100.0)) + "%" + current.col_b
	return "\n" + Text.text("STAT_FORMATTED", [current.get_col_a() + tr("LIFESTEAL") + current.col_b, value])


# Inserts the line after the last of the lines vanilla puts before Life Steal
# (Knockback, Range, Bounce, Pierce), found by their labels, so a value another
# fix or a compared weapon changed does not matter; after the Cooldown line
# when none is found; at the end otherwise.
func lls_insert(text: String, current, line: String) -> String:
	var lines: Array = Array(text.split("\n"))
	var labels := []
	for key in ["KNOCKBACK", "STAT_RANGE", "BOUNCE", "PIERCING"]:
		labels.append(current.get_col_a() + tr(key) + current.col_b)
	var after := -1
	for i in lines.size():
		for label in labels:
			if lines[i].begins_with(label):
				after = i
	if after < 0:
		var cooldown: String = current.get_col_a() + tr("COOLDOWN") + current.col_b
		for i in lines.size():
			if lines[i].begins_with(cooldown):
				after = i
	if after < 0:
		return text + line
	lines.insert(after + 1, line.substr(1))
	return PoolStringArray(lines).join("\n")
