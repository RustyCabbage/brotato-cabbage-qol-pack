extends "res://ui/menus/shop/shop_item.gd"

# income_payback: a shop card for an item that earns materials each wave
# (Harvesting, Crown, Piggy Bank) ends its description with the wave it pays
# back its price by and its total by the last wave. Solo and co-op cards
# share this script. The line is worked out again whenever the shop refreshes
# its price colors (gold or stats changed), since both change the estimate.

const IPB_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const IPB := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/income_payback/income_estimate.gd")


func set_shop_item(p_item_data: ItemParentData, p_wave_value: int = RunData.current_wave) -> void:
	.set_shop_item(p_item_data, p_wave_value)
	if not IPB_SWITCHES.qsw_on("income_payback"):
		return
	ipb_refresh()


func update_color() -> void:
	.update_color()
	if not IPB_SWITCHES.qsw_on("income_payback"):
		return
	ipb_refresh()


func ipb_refresh() -> void:
	if item_data == null or _item_description == null:
		return
	var cost: int = IPB.Cost.PRICE
	if RunData.get_player_effect_bool(Keys.hp_shop_hash, player_index):
		cost = IPB.Cost.NONE
	IPB.apply(_item_description, player_index, value, cost)
