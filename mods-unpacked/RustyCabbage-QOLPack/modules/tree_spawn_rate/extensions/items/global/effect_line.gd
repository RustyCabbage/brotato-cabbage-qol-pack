extends "res://items/global/effect_line.gd"

# tree_spawn_rate: a "more trees" effect line (Tree, Explorer, Survivor,
# Cryptid and others) gets a second line "[tree icon]/min: +2" with the
# trees a minute it adds; in a wave or shop it also shows the current rate,
# ", now 5". The figures come from tree_math.gd.

const TSR_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const TSR_HELPER := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/tree_spawn_rate/tree_math.gd")


func _display_effect(
	player_index: int,
	_effect: Effect,
	colored: bool = true,
	activate_tab: bool = true,
	removed_by_mutation: bool = false
):
	._display_effect(player_index, _effect, colored, activate_tab, removed_by_mutation)
	if not TSR_SWITCHES.qsw_on("tree_spawn_rate"):
		return
	# A removed effect no longer applies, and vanilla strikes its text through
	# by measuring it as one paragraph.
	if removed_by_mutation or is_queued_for_deletion() or text_descr == null:
		return
	var line: String = TSR_HELPER.get_line(_effect, player_index, TSR_HELPER.in_run())
	if line != "":
		text_descr.bbcode_text += "\n" + line


func tsr_get_line(effect_res, player_index: int) -> String:
	return TSR_HELPER.get_line(effect_res, player_index, TSR_HELPER.in_run())
