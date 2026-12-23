extends "res://ui/menus/ingame/upgrades_ui_player_container.gd"

# income_payback: an item box holding an item that earns materials each wave
# shows the wave it out-earns the box's recycle value by, and its total by
# the last wave. Solo and co-op item boxes share this script.

const IPB_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const IPB := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/income_payback/income_estimate.gd")


func show_item(item_data: ItemParentData) -> void:
	.show_item(item_data)
	if not IPB_SWITCHES.qsw_on("income_payback"):
		return
	ipb_refresh(item_data)


# Called by name from coop_description_scroll (shared/contracts.gd QCT_IPB_REFRESH).
func ipb_refresh(item_data: ItemParentData) -> void:
	if item_data == null or _item_description == null:
		return
	var recycle: int = ItemService.get_item_box_recycling_value(
		RunData.current_wave, item_data.value, player_index, item_data is WeaponData
	)
	IPB.apply(_item_description, player_index, recycle, IPB.Cost.RECYCLE)
