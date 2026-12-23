extends "res://ui/menus/shop/shop.gd"

# reroll_focus, solo shop: with every offer bought, banned or stolen, the game
# links Down from Reroll to nothing (it looks for an offer below), so the
# press lands on no visible control. Here it goes to the first weapon (else
# the first item, else Go), as Down from the last offer does. A link the game
# or the co-op style layout set is left alone.

const RRF_SHOP_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const RRF_SHOP_KEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/coop_shop_hotkeys/page_keys.gd")


func _update_shop_items_focus_neighbours() -> void:
	._update_shop_items_focus_neighbours()
	if not RRF_SHOP_SWITCHES.qsw_on("reroll_focus"):
		return
	var reroll = _get_reroll_button(0)
	if reroll == null or not is_instance_valid(reroll) or not reroll.focus_neighbour_bottom.is_empty():
		return
	var below = rrf_below_reroll()
	if below != null:
		_set_focus_neighbour(reroll, MARGIN_BOTTOM, below)


# The first weapon slot, else the first item slot, else Go.
func rrf_below_reroll():
	var gear = _get_gear_container(0)
	if gear != null and is_instance_valid(gear):
		var first = RRF_SHOP_KEYS.first_slot(gear.weapons_container, gear.items_container)
		if first != null:
			return first
	var go = _get_go_button(0)
	return go if go != null and go.is_visible_in_tree() else null
