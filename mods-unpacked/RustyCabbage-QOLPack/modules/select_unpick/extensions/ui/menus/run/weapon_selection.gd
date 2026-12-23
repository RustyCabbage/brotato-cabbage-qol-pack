extends "res://ui/menus/run/weapon_selection.gd"

# select_unpick: a right-click takes back the mouse player's starting weapon,
# as their Back does in the game (which has no mouse way to do it). Clicking
# the weapon again picks a second copy, so that cannot be the way.

const SUP_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const SUP_HOTKEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/hotkeys.gd")


# Godot 3 calls both this and the game's own _input.
func _input(event: InputEvent) -> void:
	if not SUP_SWITCHES.qsw_on("select_unpick") or BugReporter.visible or __going_back:
		return
	if event is InputEventMouseButton and event.button_index == BUTTON_RIGHT and event.pressed:
		sup_unpick()


# Removes the last pick of the mouse's player and returns whether it did. Never
# leaves the screen, and leaves a player who had nothing to pick alone.
func sup_unpick() -> bool:
	var player_index: int = SUP_HOTKEYS.qhk_keyboard_player()
	if player_index < 0 or player_index >= _player_weapons.size():
		return false
	if not _has_player_selected[player_index]:
		return _cancel_partial_selection(player_index)
	# Solo: the pick is complete and the screen is moving on.
	if not RunData.is_coop_run or _player_weapons[player_index].empty():
		return false
	_clear_selected_element(player_index)
	return true
