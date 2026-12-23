extends Reference

# coop_select_lock_back helpers shared by the three selection screens.


# Whether this input event is a co-op player's Back (their own ui_cancel) that
# should leave the screen: the player has no locked pick and no partial pick
# (the game's own _input clears those on the same press, which must not also
# leave), and the screen is not already leaving or done. Streamplay (online
# guests on Nintendo) is left alone: a remote guest must not send the lobby back.
static func csl_is_back(scene: Node, event: InputEvent) -> bool:
	if not RunData.is_coop_run or RunData.is_streamplay_run or scene.get("__going_back") == true:
		return false
	if scene.get("difficulty_selected") == true:
		return false
	var selected = scene.get("_has_player_selected")
	var weapons = scene.get("_player_weapons")
	for player_index in RunData.get_player_count():
		if not Utils.is_player_cancel_pressed(event, player_index):
			continue
		if selected is Array and player_index < selected.size() and selected[player_index]:
			return false
		if weapons is Array and player_index < weapons.size() and not weapons[player_index].empty():
			return false
		return true
	return false
