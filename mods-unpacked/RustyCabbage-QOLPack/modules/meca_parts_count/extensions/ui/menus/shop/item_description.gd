extends "res://ui/menus/shop/item_description.gd"

# meca_parts_count: a mechanized weapon's current Mechanize tier on its icon in every
# item description (shop, inventory pop-up, item boxes, end-of-run screens).

const MPC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const MPC_BADGE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/meca_parts_count/parts_badge.gd")


func set_item(item_data: ItemParentData, player_index: int, item_count := 1) -> void:
	.set_item(item_data, player_index, item_count)
	# Off: an old badge on this reused description is hidden.
	MPC_BADGE.apply(icon_panel, item_data if MPC_SWITCHES.qsw_on("meca_parts_count") else null)


# Custom data (a name and icon, no item) clears the badge.
func set_custom_data(name: String, icon: Resource) -> void:
	.set_custom_data(name, icon)
	MPC_BADGE.apply(icon_panel, null)


func mpc_get_badge() -> Label:
	return MPC_BADGE.get_badge(icon_panel)
