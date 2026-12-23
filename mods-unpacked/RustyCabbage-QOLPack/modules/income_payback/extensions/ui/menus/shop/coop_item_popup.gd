extends "res://ui/menus/shop/coop_item_popup.gd"

# income_payback: in the co-op shop the item rows are compact and the
# description shows in this popup instead of on the card, so the payback
# line goes here. The popup learns which shop item (and so the price) it
# shows only in show_shop_hints, called right after display_item_data.

const IPB_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const IPB := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/income_payback/income_estimate.gd")


func show_shop_hints(p_shop_item: ShopItem) -> void:
	.show_shop_hints(p_shop_item)
	if not IPB_SWITCHES.qsw_on("income_payback"):
		return
	ipb_refresh(p_shop_item)


func ipb_refresh(p_shop_item) -> void:
	if p_shop_item == null or not is_instance_valid(p_shop_item) or _panel == null:
		return
	var description = _panel.get("_item_description")
	if description == null or description.item != p_shop_item.item_data:
		return
	var index: int = p_shop_item.player_index
	var cost: int = IPB.Cost.PRICE
	if RunData.get_player_effect_bool(Keys.hp_shop_hash, index):
		cost = IPB.Cost.NONE
	IPB.apply(description, index, p_shop_item.value, cost)
	# display_item_data placed the box before the line made it taller; place
	# it again once it has its new size, so it stays on screen.
	if _attachment != null and is_instance_valid(_attachment):
		call_deferred("set_pos_from", _attachment, _panel)
