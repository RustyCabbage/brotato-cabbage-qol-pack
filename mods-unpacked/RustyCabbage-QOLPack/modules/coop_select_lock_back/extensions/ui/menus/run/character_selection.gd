extends "res://ui/menus/run/character_selection.gd"

# coop_select_lock_back: in co-op character selection a confirm toggles the
# pick. Confirming the element a player already picked unpicks it; confirming
# another element (Random included) switches the pick to it. The game already
# switches between characters but ignores Random once a pick is locked. The
# cursor stays free, as in the game. A player with nothing locked can press
# Back on their own controller to leave the screen, as the Back button does
# (the game lets Back leave only in solo).

const CSL_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CSL_BACK := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/coop_select_lock_back/back.gd")

# Whether each player's pick came from Random. Picks are matched by item and
# this flag, not by element: inventories are rebuilt when a player joins.
var csl_picked_random := [false, false, false, false]


func _on_element_pressed(element: InventoryElement, _inventory_player_index: int) -> void:
	if not CSL_SWITCHES.qsw_on("coop_select_lock_back"):
		._on_element_pressed(element, _inventory_player_index)
		return
	var player_index: int = FocusEmulatorSignal.get_player_index(element)
	if not RunData.is_coop_run or player_index < 0 or player_index >= _has_player_selected.size():
		._on_element_pressed(element, _inventory_player_index)
		return
	# Random is also a special element; other special elements are locked ones.
	if _has_player_selected[player_index] and (element.is_random or not element.is_special):
		var same: bool = csl_is_same_pick(player_index, element)
		csl_unlock(player_index)
		if same:
			return
		if element.is_random:
			# Show the Random panel again: while locked, focusing Random kept the
			# old pick on the panel.
			_on_element_focused(element, _inventory_player_index)
	._on_element_pressed(element, _inventory_player_index)
	if player_index < csl_picked_random.size() and _has_player_selected[player_index]:
		csl_picked_random[player_index] = element.is_random


# Whether confirming this element repeats the player's current pick.
func csl_is_same_pick(player_index: int, element: InventoryElement) -> bool:
	if player_index >= csl_picked_random.size():
		return false
	if element.is_random:
		return csl_picked_random[player_index]
	return not csl_picked_random[player_index] and _player_characters[player_index] == element.item


# Clears a locked pick, as Back does, and lets players join again (the game
# stops listening once everyone is locked).
func csl_unlock(player_index: int) -> void:
	_clear_selected_element(player_index)
	CoopService.listening_for_inputs = RunData.is_coop_run


# Godot 3 calls both this and the game's own _input (this one first, before
# the game's clears a locked pick on the same press).
func _input(event: InputEvent) -> void:
	# The game's bug report box closes on its own Back.
	if not CSL_SWITCHES.qsw_on("coop_select_lock_back") or BugReporter.visible:
		return
	if csl_try_back(event):
		return


# Leaves the screen as the Back button does when the event is a co-op
# player's Back that should. Returns whether it left.
func csl_try_back(event: InputEvent) -> bool:
	if not CSL_BACK.csl_is_back(self, event):
		return false
	_on_BackButton_pressed()
	return true
