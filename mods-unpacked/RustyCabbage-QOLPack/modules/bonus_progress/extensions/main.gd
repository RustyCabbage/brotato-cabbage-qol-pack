extends "res://main.gd"

# bonus_progress: once the wave's players exist, adds one node that draws a
# progress bar toward the next step or kill bonus (Hiker, Hiking Pole,
# Ethereal weapons, Crowbar). The node exists only while step_progress or
# bonus_progress (kills) is on:
# the wave listens for switch changes (shared/switches.gd) and adds or frees
# it at once.

const BPG_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const BPG_BARS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/bonus_progress/bonus_bars.gd")
const BPG_BARS_NAME := "BpgBonusBars"


func _on_EntitySpawner_players_spawned(players: Array) -> void:
	._on_EntitySpawner_players_spawned(players)
	BPG_SWITCHES.qsw_listen(self)
	bpg_sync()


func bpg_qsw_changed() -> void:
	bpg_sync()


# Adds the bars while either switch is on and the wave runs; else frees them.
func bpg_sync() -> void:
	var bpg_on: bool = BPG_SWITCHES.qsw_on("bonus_progress") or BPG_SWITCHES.qsw_on("step_progress")
	if bpg_on and not _players.empty() and not _cleaning_up:
		bpg_add_bars(_players)
		return
	var bars = get_node_or_null(BPG_BARS_NAME)
	if bars != null:
		remove_child(bars)  # qol-own-node
		bars.queue_free()


func bpg_add_bars(players: Array) -> void:
	if has_node(BPG_BARS_NAME):
		get_node(BPG_BARS_NAME).bpg_players = players
		get_node(BPG_BARS_NAME).bpg_recheck()
		# One switch of the two may have changed: redraw, paused too.
		get_node(BPG_BARS_NAME).update()
		return
	var bars = BPG_BARS.new()
	bars.name = BPG_BARS_NAME
	bars.bpg_players = players
	add_child(bars)
