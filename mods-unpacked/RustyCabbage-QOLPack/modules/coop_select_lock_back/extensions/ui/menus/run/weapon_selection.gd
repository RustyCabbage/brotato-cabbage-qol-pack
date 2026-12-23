extends "res://ui/menus/run/weapon_selection.gd"

# coop_select_lock_back: in co-op weapon selection a player with nothing
# picked can press Back on their own controller to go back to character
# selection, as the Back button does (the game lets Back leave only in solo).
# Locked picks already stay locked here in the game.

const CSL_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CSL_BACK := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/coop_select_lock_back/back.gd")


# Godot 3 calls both this and the game's own _input (this one first).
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
