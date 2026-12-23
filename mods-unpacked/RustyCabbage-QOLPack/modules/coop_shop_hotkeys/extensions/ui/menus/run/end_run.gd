extends "res://ui/menus/run/end_run.gd"

# coop_shop_hotkeys, solo end of run: key 2 (Inventory, page_keys.gd) puts the
# focus on the first weapon (else the first item), as on the end-of-wave
# screen and the co-op end-of-run panels. Keys 3 to 6
# turn the stats tabs (stats_container.gd).

const CSH_END_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CSH_END_KEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/coop_shop_hotkeys/page_keys.gd")


# Unhandled, so a key the screen's other parts use first stays theirs.
func _unhandled_key_input(event: InputEventKey) -> void:
	if RunData.is_coop_run or not CSH_END_SWITCHES.qsw_on("coop_shop_hotkeys"):
		return
	if CSH_END_KEYS.page_for_event(event) != CSH_END_KEYS.INVENTORY_KEY:
		return
	if not is_inside_tree() or get_tree().paused:
		return
	var first = CSH_END_KEYS.first_slot(_weapons_container, _items_container)
	if first == null:
		return
	first.grab_focus()
	get_tree().set_input_as_handled()
