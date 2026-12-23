extends "res://ui/menus/pages/menu_end_run.gd"

# run_history: End run confirmed in the pause menu (shop or wave). The game
# saves such a run as not won on the current wave, which in the shop is the
# wave just cleared; the run is marked quit (run_history_store.gd
# rh_mark_quit), so it is saved with no hazards and left out of the lost-wave
# figures. A death never comes through here (the game opens the end screen
# itself), and an endless run past wave 20 ends here as won and gets no mark.

const RH_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const RH_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_store.gd")


func _on_ConfirmButton_pressed() -> void:
	var rh_first: bool = not confirm_button_pressed
	._on_ConfirmButton_pressed()
	if not rh_first or not RH_SWITCHES.qsw_on("run_history"):
		return
	# The game decided run_won above; the end screen opens next frame.
	if not RunData.run_won:
		RH_STORE.rh_mark_quit()
