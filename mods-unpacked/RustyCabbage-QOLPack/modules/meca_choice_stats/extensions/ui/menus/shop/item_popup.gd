extends "res://ui/menus/shop/item_popup.gd"

# The Upgrade button on an owned weapon (solo and co-op popups; the co-op one
# extends this script): the two stat choices of the next mechanization also
# show the player's current and after value, compact (two lines, smaller
# font): vanilla sizes the popup to at most 350 px and places it by that size
# every frame (base_popup.gd _reposition), so wider one-line buttons made the
# panel spill past the popup and off screen.

const MCS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const MCS_TEXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/meca_choice_stats/meca_choice_text.gd")


func _on_UpgradeButton_pressed() -> void:
	._on_UpgradeButton_pressed()
	if not MCS_SWITCHES.qsw_on("meca_choice_stats"):
		return
	if _pending_upgrade == null:
		return
	MCS_TEXT.relabel(_pending_upgrade, _effect_button_0, _effect_button_1, player_index, true, true)
