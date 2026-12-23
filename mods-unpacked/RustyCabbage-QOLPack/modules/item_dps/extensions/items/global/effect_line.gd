extends "res://items/global/effect_line.gd"

# item_dps: an item effect that fires projectiles on a fixed timer (Alien Eyes)
# gets a second line with the DPS of all its projectiles; the Catling Gun pet
# gets its DPS normal and boosted (player or pet close). The figures come
# from item_dps_math.gd.

const IDPS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const IDPS_SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")
const IDPS_HELPER := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/item_dps/item_dps_math.gd")


func _display_effect(
	player_index: int,
	_effect: Effect,
	colored: bool = true,
	activate_tab: bool = true,
	removed_by_mutation: bool = false
):
	._display_effect(player_index, _effect, colored, activate_tab, removed_by_mutation)
	if not IDPS_SWITCHES.qsw_on("item_dps"):
		return
	# A removed effect no longer applies, and vanilla strikes its text through
	# by measuring it as one paragraph.
	if removed_by_mutation or is_queued_for_deletion() or text_descr == null:
		return
	# In the Codex outside a run: base figures, no player part
	# (shared/screen.gd).
	var line: String = IDPS_HELPER.get_line(_effect, IDPS_SCREEN.qsc_player(self, player_index))
	if line != "":
		text_descr.bbcode_text += "\n" + line


func idps_get_line(effect_res, player_index: int) -> String:
	return IDPS_HELPER.get_line(effect_res, player_index)
