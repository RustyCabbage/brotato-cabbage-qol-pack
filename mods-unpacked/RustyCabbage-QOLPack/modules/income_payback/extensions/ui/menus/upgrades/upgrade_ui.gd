extends "res://ui/menus/upgrades/upgrade_ui.gd"

# income_payback: a level-up choice that changes Harvesting shows what it adds
# by the last wave. A level-up is free, so there is no payback wave. Solo and
# co-op level-up screens share this script; the codex does not use it.

const IPB_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const IPB := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/income_payback/income_estimate.gd")


func set_upgrade(p_upgrade_data: UpgradeData, player_index: int) -> void:
	.set_upgrade(p_upgrade_data, player_index)
	if not IPB_SWITCHES.qsw_on("income_payback"):
		return
	ipb_refresh(player_index)


func ipb_refresh(player_index: int) -> void:
	if upgrade_data == null or _upgrade_description == null:
		return
	IPB.apply(_upgrade_description, player_index, 0, IPB.Cost.NONE)
