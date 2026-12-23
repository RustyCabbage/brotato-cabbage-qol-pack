extends "res://ui/menus/shop/synergy_panel.gd"

# set_bonus_stats: a weapon's set (class) bonus panel gets the same treatment
# as item stat lines (rules in bonus_text.gd): with character_stat_gains a
# bonus shows the amount the character really gets, the set's own number in
# gray after it (Hunter, -100% harvesting: Support "+0 | +5 Harvesting"); with
# gray_useless_stats a bonus that does nothing for the character is grayed.

const SBS_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const SBS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const SBS_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
const SBS_TEXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/set_bonus_stats/bonus_text.gd")


func set_data(set: SetData, player_index: int) -> void:
	.set_data(set, player_index)
	if not SBS_SWITCHES.qsw_on("set_bonus_stats"):
		return
	sbs_rewrite(set, player_index)


# Rebuilds the bonus lines as the game does (set_data), each effect's text
# passed through bonus_text.gd. Returns true when the text changed.
func sbs_rewrite(set, player_index) -> bool:
	if set == null or not SBS_TEXT.applies(player_index):
		return false
	var active_sets = RunData.players_data[player_index].active_sets
	var nb := 0
	if active_sets.has(set.my_id_hash):
		nb = int(min(set.set_bonuses.size() + 1, active_sets[set.my_id_hash]))
	var text := ""
	var plain := ""
	for i in set.set_bonuses.size():
		var is_applied: bool = i + 2 == nb
		var line := "(" + str(i + 2) + ") "
		var bonuses: Array = set.set_bonuses[i]
		for j in bonuses.size():
			line += SBS_TEXT.bonus_text(bonuses[j], player_index, is_applied)
			if j != bonuses.size() - 1:
				line += ", "
		if i != set.set_bonuses.size() - 1:
			line += "\n"
		plain += SBS_TEXT.strip_colors(line)
		text += line if is_applied else SBS_PALETTE.qpl_wrap(SBS_PALETTE.QPL_NOTE, line)
	if text == _synergy_effects.bbcode_text:
		return false
	_synergy_effects.bbcode_text = text
	_plain_text = plain
	# The game picks the co-op font from the text length; the text grew.
	if RunData.is_coop_run:
		_synergy_effects.add_font_override("normal_font", small_font if text.length() >= 300 else normal_font)
	_resize_to_text()
	# dps_gain's figures, when its extension ran before this one.
	if has_method(SBS_CONTRACTS.QCT_DPG_ADD_ROWS):
		call(SBS_CONTRACTS.QCT_DPG_ADD_ROWS, set, player_index)
	return true
