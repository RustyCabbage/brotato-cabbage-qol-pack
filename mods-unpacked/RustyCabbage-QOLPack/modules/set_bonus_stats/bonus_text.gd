extends Reference

# set_bonus_stats: the text of one set bonus effect, read for the player's
# character. Static only; no state. Uses the helpers of character_stat_gains
# and gray_useless_stats, each only while that module is installed, so the set
# panel follows the same switches as item descriptions.
#
# An applied bonus (the set's current tier) is already in the player's stats,
# so the gray-out rules judge it as an owned item's line; the other tiers are
# judged as a line not yet owned.

const PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const GAIN_TEXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/character_stat_gains/gain_text.gd")
const USELESS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/gray_useless_stats/useless_stats.gd")


static func module_on(key: String) -> bool:
	return SWITCHES.qsw_on(key)


static func applies(player_index) -> bool:
	if not GAIN_TEXT.is_player_valid(player_index):
		return false
	return module_on("character_stat_gains") or module_on("gray_useless_stats")


# The effect's text as the game shows it in the set panel (colored when
# applied), grayed without its colours when the stat is useless, then with the
# real amount and the set's own number in gray.
static func bonus_text(effect, player_index: int, applied: bool) -> String:
	var text: String = effect.get_text(player_index, applied)
	if module_on("gray_useless_stats") and is_useless(effect, player_index, applied):
		text = effect.get_text(player_index, false)
		if applied:
			text = PALETTE.qpl_wrap(PALETTE.QPL_NOTE, text)
	# Only the applied tier is in the stat, and the game applies one tier at a
	# time, so only that tier is cut at a cap (other tiers would replace it).
	if module_on("character_stat_gains"):
		text = GAIN_TEXT.scale_text(text, effect, player_index, applied, null, applied)
	return text


static func is_useless(effect, player_index: int, applied: bool) -> bool:
	if effect == null or not effect is Effect:
		return false
	return USELESS.is_useless(effect, player_index, applied)


static func strip_colors(text: String) -> String:
	return USELESS.strip_colors(text)
