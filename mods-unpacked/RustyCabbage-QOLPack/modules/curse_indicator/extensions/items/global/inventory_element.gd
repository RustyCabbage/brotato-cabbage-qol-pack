extends "res://items/global/inventory_element.gd"

# curse_indicator: a cursed item's curse percent on its slot in the owned-items
# and weapons grids.

const CIN_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CIN_BADGE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/curse_indicator/curse_badge.gd")


func set_element(item_data: Resource) -> void:
	.set_element(item_data)
	if not CIN_SWITCHES.qsw_on("curse_indicator"):
		return
	CIN_BADGE.apply(self, item_data)


func set_icon(p_icon: Resource) -> void:
	.set_icon(p_icon)
	if not CIN_SWITCHES.qsw_on("curse_indicator"):
		return
	if item == null:
		CIN_BADGE.apply(self, null)


func cin_get_badge() -> Label:
	return CIN_BADGE.get_badge(self)
