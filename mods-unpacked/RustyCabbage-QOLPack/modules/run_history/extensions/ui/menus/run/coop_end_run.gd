extends "res://ui/menus/run/coop_end_run.gd"

# run_history: adds the finished co-op run, every player, to the run history
# when this screen opens (run_history_store.gd). The game runs its own _ready
# first. Tooltips are filled in a hidden
# description added to this screen and freed again.

const RH_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const RH_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_store.gd")


func _ready() -> void:
	if not RH_SWITCHES.qsw_on("run_history"):
		return
	RH_STORE.rh_record_current_run(self)
