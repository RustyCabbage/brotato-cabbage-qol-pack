extends "res://main.gd"

# wave_stats_gained: notes each player's run-long stat gains (Dwarf's
# Engineering) as the wave starts, so the wave tab can show this wave's part
# (shared/stats_gained.gd).

const WSG_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WSG_GAINS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/stats_gained.gd")


func _ready() -> void:
	if not WSG_SWITCHES.qsw_on("wave_stats_gained"):
		return
	wsg_snapshot_all()


func wsg_snapshot_all() -> void:
	for player_index in RunData.get_player_count():
		WSG_GAINS.wsg_snapshot(player_index)
