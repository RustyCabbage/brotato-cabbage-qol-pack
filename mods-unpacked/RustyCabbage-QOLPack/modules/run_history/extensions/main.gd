extends "res://main.gd"

# run_history: starts the run clock (run_clock.gd) in the wave scene; in the
# first wave of a run it also starts the run's time and kill count.

const RH_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const RH_CLOCK := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_clock.gd")


func _ready() -> void:
	if not RH_SWITCHES.qsw_on("run_history"):
		# This part of the run goes untimed: the run is saved without a time.
		RH_CLOCK.rh_stop_timing()
		return
	RH_CLOCK.rh_start_if_new()
	add_child(RH_CLOCK.new())
