extends "res://ui/menus/ingame/upgrades_ui_player_container.gd"

# run_history: counts materials spent on level-up rerolls for the run's entry
# (run_clock.gd rh_spend_add).

const RH_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const RH_CLOCK := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_clock.gd")


func _on_RerollButton_pressed() -> void:
	# The game's own checks, read before it changes anything.
	var price: int = _reroll_price
	var pays: bool = RunData.get_player_gold(player_index) >= price and not _button_pressed
	._on_RerollButton_pressed()
	if pays and RH_SWITCHES.qsw_on("run_history"):
		RH_CLOCK.rh_spend_add(player_index, RH_CLOCK.RH_SPEND_LEVEL_REROLL, price)
