extends "res://ui/menus/shop/item_popup.gd"

# income_payback: the solo "Co-op style shop" (solo_shop_layout) shows an
# offer's description in this pop-up, pinned in its Details panel, while the
# row hides the card's own text. The payback line goes here too, for an offer
# (a shop card), not a held item. Co-op pop-ups get it again in
# show_shop_hints (coop_item_popup.gd); the line is updated, not doubled.

const IPB_POPUP_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const IPB_POPUP := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/income_payback/income_estimate.gd")


func display_item_data(item_data: ItemParentData, attachment: Control, is_inventory_element := false) -> void:
	.display_item_data(item_data, attachment, is_inventory_element)
	if is_inventory_element or not IPB_POPUP_SWITCHES.qsw_on("income_payback"):
		return
	ipb_popup_refresh(attachment)


func ipb_popup_refresh(shop_item) -> void:
	if shop_item == null or not is_instance_valid(shop_item) or not shop_item is ShopItem or _panel == null:
		return
	var description = _panel.get("_item_description")
	if description == null or description.item != shop_item.item_data:
		return
	var index: int = shop_item.player_index
	var cost: int = IPB_POPUP.Cost.PRICE
	if RunData.get_player_effect_bool(Keys.hp_shop_hash, index):
		cost = IPB_POPUP.Cost.NONE
	IPB_POPUP.apply(description, index, shop_item.value, cost)
	# display_item_data placed the box before the line made it taller.
	if _attachment != null and is_instance_valid(_attachment):
		call_deferred("set_pos_from", _attachment, _panel)
