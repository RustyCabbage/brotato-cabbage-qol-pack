extends "res://ui/menus/ingame/upgrades_ui_player_container.gd"

# Item boxes (solo and co-op, which extends this script): a mechanized item's
# two stat choices also show the player's current and after value. In co-op
# the text is compact (two lines, smaller font), so the item box keeps its
# vanilla width and the co-op stats column still fits beside it.

const MCS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const MCS_TEXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/meca_choice_stats/meca_choice_text.gd")


func show_item(item_data: ItemParentData) -> void:
	.show_item(item_data)
	if not MCS_SWITCHES.qsw_on("meca_choice_stats"):
		return
	if item_data != null and item_data.is_meca:
		var compact: bool = RunData.is_coop_run
		MCS_TEXT.relabel(item_data, _meca_effect_button_0, _meca_effect_button_1, player_index, compact)
