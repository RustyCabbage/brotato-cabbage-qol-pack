extends "res://items/global/effect_line.gd"

# structure_dps: a turret effect's line (Turret, Wrench, Laser Turret, Tyler,
# Builder Turret and others) gets a second line with the DPS of one spawned
# turret against one target in range; the Flame Turret adds its burning
# damage. The figures come from turret_dps.gd.

const SDPS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const SDPS_SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")
const SDPS_HELPER := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/structure_dps/turret_dps.gd")


func _display_effect(
	player_index: int,
	_effect: Effect,
	colored: bool = true,
	activate_tab: bool = true,
	removed_by_mutation: bool = false
):
	._display_effect(player_index, _effect, colored, activate_tab, removed_by_mutation)
	if not SDPS_SWITCHES.qsw_on("structure_dps"):
		return
	# A removed effect no longer applies, and vanilla strikes its text through
	# by measuring it as one paragraph.
	if removed_by_mutation or is_queued_for_deletion() or text_descr == null:
		return
	# In the Codex outside a run: base figures, no player part
	# (shared/screen.gd).
	var line: String = SDPS_HELPER.get_line(_effect, SDPS_SCREEN.qsc_player(self, player_index))
	if line != "":
		text_descr.bbcode_text += "\n" + line


func sdps_get_line(effect_res, player_index: int) -> String:
	return SDPS_HELPER.get_line(effect_res, player_index)
