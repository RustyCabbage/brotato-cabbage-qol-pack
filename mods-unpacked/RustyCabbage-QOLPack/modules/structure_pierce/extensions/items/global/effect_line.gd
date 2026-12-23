extends "res://items/global/effect_line.gd"

# structure_pierce: a turret effect's line (Turret, Wrench, Laser Turret,
# Tyler, Builder Turret and others) gets the turret's piercing and bounce,
# which items such as Sharp Bullet and Ricochet raise. The lines go before
# structure_dps's DPS line when it is there, so the result is the same in
# either module order. The figures come from turret_pierce.gd.

const SPB_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const SPB_SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")
const SPB_HELPER := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/structure_pierce/turret_pierce.gd")


func _display_effect(
	player_index: int,
	_effect: Effect,
	colored: bool = true,
	activate_tab: bool = true,
	removed_by_mutation: bool = false
):
	._display_effect(player_index, _effect, colored, activate_tab, removed_by_mutation)
	if not SPB_SWITCHES.qsw_on("structure_pierce"):
		return
	# A removed effect no longer applies, and vanilla strikes its text through
	# by measuring it as one paragraph.
	if removed_by_mutation or is_queued_for_deletion() or text_descr == null:
		return
	# In the Codex outside a run: base figures, no player part
	# (shared/screen.gd).
	var lines: String = SPB_HELPER.get_lines(_effect, SPB_SCREEN.qsc_player(self, player_index))
	if lines == "":
		return
	var text: String = text_descr.bbcode_text
	var at: int = text.find(SPB_HELPER.SDPS_MATH.line_mark())
	if at < 0:
		text_descr.bbcode_text = text + lines
	else:
		text_descr.bbcode_text = text.substr(0, at) + lines + text.substr(at)


func spb_get_lines(effect_res, player_index: int) -> String:
	return SPB_HELPER.get_lines(effect_res, player_index)
