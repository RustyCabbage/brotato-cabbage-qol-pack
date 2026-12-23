extends "res://items/global/inventory_element.gd"

# meca_parts_count: a mechanized weapon's current Mechanize tier on its slot in the
# owned weapons grid.

const MPC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const MPC_BADGE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/meca_parts_count/parts_badge.gd")


func set_element(item_data: Resource) -> void:
	.set_element(item_data)
	MPC_BADGE.apply(self, item_data if MPC_SWITCHES.qsw_on("meca_parts_count") else null)


func set_icon(p_icon: Resource) -> void:
	.set_icon(p_icon)
	if item == null:
		MPC_BADGE.apply(self, null)


func mpc_get_badge() -> Label:
	return MPC_BADGE.get_badge(self)
