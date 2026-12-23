extends "res://ui/menus/shop/item_description.gd"

# curse_indicator: a cursed item's curse percent on its icon in every item
# description (shop, inventory pop-up, item boxes, end-of-run screens).

const CIN_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CIN_BADGE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/curse_indicator/curse_badge.gd")


func set_item(item_data: ItemParentData, player_index: int, item_count := 1) -> void:
	.set_item(item_data, player_index, item_count)
	# Off: an old badge on this reused description is hidden.
	if not CIN_SWITCHES.qsw_on("curse_indicator"):
		CIN_BADGE.apply(icon_panel, null)
		return
	CIN_BADGE.apply(icon_panel, item_data)


# Custom data (a name and icon, no item) clears the badge left by a cursed item.
func set_custom_data(name: String, icon: Resource) -> void:
	.set_custom_data(name, icon)
	CIN_BADGE.apply(icon_panel, null)


func cin_get_badge() -> Label:
	return CIN_BADGE.get_badge(icon_panel)
