extends "res://main.gd"

# reload_indicator: once the wave's players exist, adds one node that draws a
# small bar under each weapon that has a long reload every X shots. The node
# exists only while the switch is on: the wave listens for switch changes
# (shared/switches.gd) and adds or frees it at once.

const RLD_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const RLD_BARS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/reload_indicator/reload_bars.gd")
const RLD_BARS_NAME := "RldReloadBars"


func _on_EntitySpawner_players_spawned(players: Array) -> void:
	._on_EntitySpawner_players_spawned(players)
	RLD_SWITCHES.qsw_listen(self)
	rld_sync()


func rld_qsw_changed() -> void:
	rld_sync()


# Adds the bars while the switch is on and the wave runs; else frees them.
func rld_sync() -> void:
	if RLD_SWITCHES.qsw_on("reload_indicator") and not _players.empty() and not _cleaning_up:
		rld_add_bars(_players)
		return
	var bars = get_node_or_null(RLD_BARS_NAME)
	if bars != null:
		remove_child(bars)  # qol-own-node
		bars.queue_free()


func rld_add_bars(players: Array) -> void:
	if has_node(RLD_BARS_NAME):
		get_node(RLD_BARS_NAME).rld_players = players
		get_node(RLD_BARS_NAME).rld_recheck()
		return
	var bars = RLD_BARS.new()
	bars.name = RLD_BARS_NAME
	bars.rld_players = players
	add_child(bars)
