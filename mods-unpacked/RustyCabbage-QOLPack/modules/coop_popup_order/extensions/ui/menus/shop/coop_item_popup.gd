extends "res://ui/menus/shop/coop_item_popup.gd"

# coop_popup_order: the co-op weapon popup lists Mechanize last, after
# Cancel (vanilla coop_item_popup.tscn), while the solo popup lists
# Combine, Mechanize, Recycle, Cancel. Moves Mechanize to just after
# Combine, as in solo; off puts it back after Cancel. Runs on every
# button refresh, so the switch applies live, and rebuilds the up/down focus
# chain, which vanilla orders by node index.

const CPO_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")


func _update_button_visibilities() -> void:
	._update_button_visibilities()
	cpo_place_upgrade_button()


func cpo_place_upgrade_button() -> void:
	if _upgrade_button == null or _combine_button == null or _cancel_button == null:
		return
	var box: Node = _upgrade_button.get_parent()
	if box == null or box != _combine_button.get_parent() or box != _cancel_button.get_parent():
		return
	var anchor: Control = _combine_button if CPO_SWITCHES.qsw_on("coop_popup_order") else _cancel_button
	var target: int = anchor.get_index() + 1
	if _upgrade_button.get_index() < anchor.get_index():
		target -= 1
	if _upgrade_button.get_index() == target:
		return
	box.move_child(_upgrade_button, target)
	_update_button_focus_neighbours()
