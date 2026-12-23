extends "res://ui/menus/shop/base_shop.gd"

# dismantle_hold: the ban key on a focused meca weapon (the co-op Dismantle
# shortcut) starts the card's hold; letting go stops it. The game dismantles
# on the key's release, which the shop_item extension holds back while a
# hold is asked. Also runs in a streamplay run, as the game's shortcut does.

const DSH_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")


func _input(event: InputEvent) -> void:
	if not DSH_SWITCHES.qsw_on("dismantle_hold"):
		return
	# Only presses start a hold here; none while the game's bug report box is
	# open over the shop, the pause menu is up (a paused tree) or the shop is
	# not shown.
	if event.is_echo() or BugReporter.visible:
		return
	if not is_inside_tree() or get_tree().paused or not is_visible_in_tree():
		return
	for player_index in RunData.get_player_count():
		if not Utils.is_player_ui_coop_ban_pressed(event, player_index):
			continue
		var shop_item = _focused_shop_item[player_index]
		if shop_item == null or not is_instance_valid(shop_item) or not shop_item.active:
			continue
		if not _can_dismantle_with_shortcut(shop_item, player_index) or not shop_item.has_method("dsh_start_hold"):
			continue
		if shop_item.dsh_active():
			shop_item.dsh_start_hold(self, player_index)


func _on_ban_shortcut_released(shop_item: ShopItem, player_index: int) -> void:
	var dsh_item = _dismantle_press_item[player_index]
	._on_ban_shortcut_released(shop_item, player_index)
	# Runs with the switch off too: a hold started before it went off still
	# ends here, and nothing else happens.
	if dsh_item != null and is_instance_valid(dsh_item) and dsh_item.has_method("dsh_key_released"):
		dsh_item.dsh_key_released()
