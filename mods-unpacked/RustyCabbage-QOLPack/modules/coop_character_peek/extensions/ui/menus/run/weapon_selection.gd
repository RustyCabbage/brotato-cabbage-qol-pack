extends "res://ui/menus/run/weapon_selection.gd"

# coop_character_peek: in co-op weapon selection, holding the show-character
# key (F on keyboard, Y/Triangle on gamepad) swaps a player's panel to their
# character and back on release. The game does this only for players with
# weapon slots, so Beast Master (no weapon slots, picks a starting pet) never
# gets it. This adds the same hold for players who pick a starting item
# without having weapon slots. Players with neither already see their
# character the whole time, and players with weapon slots keep the game's own
# handling.

const CCP_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")


# Godot 3 calls both this and the game's own _input (this one first); they
# handle different players.
func _input(event: InputEvent) -> void:
	if not CCP_SWITCHES.qsw_on("coop_character_peek"):
		return
	# No peek starts while the game's bug report box is open; a release still
	# ends one held before it opened.
	if BugReporter.visible and event.is_pressed():
		return
	if not RunData.is_coop_run:
		return
	var panels: Array = _get_panels()
	for player_index in RunData.get_player_count():
		if not ccp_is_peek_player(player_index) or player_index >= panels.size():
			continue
		var panel = panels[player_index]
		if Utils.is_player_action_pressed(event, player_index, CoopShowCharacterHint.UI_ACTION):
			panel.set_data(RunData.get_player_character(player_index), player_index)
			panel.selected = false
		elif (
			Utils.is_player_action_released(event, player_index, CoopShowCharacterHint.UI_ACTION)
			and _displayed_panel_data_element[player_index] != null
		):
			_display_element_panel_data(_displayed_panel_data_element[player_index], player_index)
			panel.selected = _has_player_selected[player_index]


# A player the game skips: no weapon slots, but a starting item to pick.
func ccp_is_peek_player(player_index: int) -> bool:
	return not RunData.player_has_weapon_slots(player_index) and RunData.player_has_starting_items(player_index)
