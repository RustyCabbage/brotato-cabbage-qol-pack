extends Reference

# Whether a player's shop offers, Reroll and Go are on screen and take the
# pack's keys (shop_pick_keys) and controller triggers (pad_triggers).


# Solo: without the pop-up block (a pressed weapon's pop-up). Co-op: the
# player's panel with its carousel on the Shop page, not locked (Mechanize
# choice open), and no clicked inventory slot's pop-up holding the focus.
# any_page (Go): the game's co-op Go button sits under every page of the
# carousel, so it takes its key and trigger from all of them.
static func qsp_shows(shop: Node, player_index: int, any_page := false) -> bool:
	if not RunData.is_coop_run:
		var block = shop.get("_block_background")
		return not (block is CanvasItem and block.visible)
	var popup = shop._get_item_popup(player_index)
	if popup != null and is_instance_valid(popup) and popup.get("_focused") == true:
		return false
	if not shop.has_method("_get_coop_player_container"):
		return false
	var panel = shop.call("_get_coop_player_container", player_index)
	if panel == null or not is_instance_valid(panel) or not panel.is_visible_in_tree():
		return false
	var carousel = panel.get("carousel")
	if carousel == null or not is_instance_valid(carousel):
		return true
	return (any_page or carousel.index == 0) and not carousel.locked
