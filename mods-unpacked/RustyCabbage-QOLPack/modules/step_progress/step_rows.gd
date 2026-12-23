extends Reference

# step_progress: the rows of the "every N steps" bars (Hiker under the player,
# Hiking Pole under the weapon), none while the switch is off. They are drawn
# by bonus_progress's bars node (modules/bonus_progress/bonus_bars.gd), which
# exists while either switch is on.

const STP_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const STP_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")


static func stp_on() -> bool:
	return STP_SWITCHES.qsw_on("step_progress")


# One row per player step effect: [done, every, colour, count text].
static func stp_player_rows(player_index: int, steps: float) -> Array:
	var rows := []
	if not stp_on():
		return rows
	var effects: Array = RunData.get_player_effect(Keys.gain_stat_for_every_step_after_equip_hash, player_index)
	for effect in effects:
		var every := int(effect[2])
		if every <= 0:
			continue
		var colour: Color = STP_PALETTE.QPL_GOOD
		if effect[0] == Keys.gold_hash:
			colour = STP_PALETTE.QPL_GOLD
		elif effect[0] == Keys.stat_max_hp_hash:
			colour = STP_PALETTE.QPL_HP
		rows.append(stp_row(steps, every, colour))
	return rows


# A step row: [done, every, colour, count text "done/every"].
static func stp_row(steps: float, every: int, colour: Color) -> Array:
	var done: float = fmod(steps, every)
	return [done, every, colour, "%d/%d" % [int(done), every]]
