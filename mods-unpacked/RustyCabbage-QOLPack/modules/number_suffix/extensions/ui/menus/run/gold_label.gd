extends "res://ui/menus/run/gold_label.gd"

# number_suffix: the shop's materials counter (solo and each co-op player)
# shows 12.3K for 12,345 and up. The game's setter runs first, then the label
# gets the short text.

const NSX_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const NSX_TEXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/number_suffix/number_text.gd")


func update_value(value: int):
	.update_value(value)
	if not NSX_SWITCHES.qsw_on("number_suffix"):
		return
	nsx_refresh(value)


func nsx_refresh(value: int) -> void:
	text = NSX_TEXT.short(value)
