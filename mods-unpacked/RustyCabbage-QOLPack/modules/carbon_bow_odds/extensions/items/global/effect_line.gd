extends "res://items/global/effect_line.gd"

# carbon_bow_odds: each Carbon Bow arrow line (Melee, Ranged, Elemental,
# Engineering) ends with the chance an arrow is that type, " (40%)", for
# the player whose tooltip it is. The figures come from
# carbon_bow_math.gd.

const CBO_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CBO_SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")
const CBO_HELPER := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/carbon_bow_odds/carbon_bow_math.gd")


func _display_effect(
	player_index: int,
	_effect: Effect,
	colored: bool = true,
	activate_tab: bool = true,
	removed_by_mutation: bool = false
):
	._display_effect(player_index, _effect, colored, activate_tab, removed_by_mutation)
	if not CBO_SWITCHES.qsw_on("carbon_bow_odds"):
		return
	if removed_by_mutation or is_queued_for_deletion() or text_descr == null:
		return
	# In the Codex outside a run: base figures, no player part
	# (shared/screen.gd).
	var suffix: String = CBO_HELPER.get_suffix(_effect, CBO_SCREEN.qsc_player(self, player_index))
	if suffix != "":
		text_descr.bbcode_text += suffix


func cbo_get_suffix(effect_res, player_index: int) -> String:
	return CBO_HELPER.get_suffix(effect_res, player_index)
