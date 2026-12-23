extends "res://items/global/weapon_data.gd"

# Adds an "Accuracy" line at the end of a weapon's stats in its tooltip. The
# game already tracks accuracy (each attack is aimed off by a random angle of
# up to |1 - accuracy| radians) and has a formatter for it, but never shows it.
# The line appears only when the weapon, or what it is compared to, is not at
# exactly 100%, so most weapons are unchanged.
#
# Coloured like the other stats: against the weapon's base stats, or against
# the current weapon in the upgrade preview, with the base value in grey when
# it differs.

const WACC_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const WACC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WACC_FALLBACK_LABEL := "weapon_accuracy.accuracy"


func get_weapon_stats_text(player_index: int, hide_if_non_unlock_in_codex: bool = false) -> String:
	var text: String = .get_weapon_stats_text(player_index, hide_if_non_unlock_in_codex)
	if not WACC_SWITCHES.qsw_on("weapon_accuracy"):
		return text
	if text == "" or stats == null:
		return text

	var current = get_current_stats(player_index)
	var base = stats
	if stats_compare_to != null and stats_compare_to.has_method("get_current_stats"):
		base = stats_compare_to.get_current_stats(player_index)
	if current == null or base == null:
		return text
	if is_equal_approx(current.accuracy, 1.0) and is_equal_approx(base.accuracy, 1.0):
		return text

	var label: String = current.get_col_a() + wacc_get_label() + current.col_b
	return text + "\n" + Text.text("STAT_FORMATTED", [label, current.get_accuracy_text(base)])


func wacc_get_label() -> String:
	var label: String = tr("ACCURACY")
	if label == "ACCURACY":
		return WACC_TXT.t(WACC_FALLBACK_LABEL)
	return label
