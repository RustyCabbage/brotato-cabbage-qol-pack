extends "res://main.gd"

# stomach_progress: once the wave's players exist, adds one node that draws
# a bar toward this wave's capped consumable stat gain (Extra Stomach: +1 Max
# HP per consumable picked up at full HP, at most +8 a wave). The node exists
# only while the switch is on: the wave listens for switch changes
# (shared/switches.gd) and adds or frees it at once.

const ESB_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const ESB_BAR := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/stomach_progress/stomach_bar.gd")
const ESB_BAR_NAME := "EsbStomachBar"


func _on_EntitySpawner_players_spawned(players: Array) -> void:
	._on_EntitySpawner_players_spawned(players)
	ESB_SWITCHES.qsw_listen(self)
	esb_sync()


func esb_qsw_changed() -> void:
	esb_sync()


# Adds the bar while the switch is on and the wave runs; else frees it.
func esb_sync() -> void:
	if ESB_SWITCHES.qsw_on("stomach_progress") and not _players.empty() and not _cleaning_up:
		esb_add_bar(_players)
		return
	var bar = get_node_or_null(ESB_BAR_NAME)
	if bar != null:
		remove_child(bar)  # qol-own-node
		bar.queue_free()


func esb_add_bar(players: Array) -> void:
	if has_node(ESB_BAR_NAME):
		get_node(ESB_BAR_NAME).esb_players = players
		get_node(ESB_BAR_NAME).esb_recheck()
		# The step rows above may have changed: redraw, paused too.
		get_node(ESB_BAR_NAME).update()
		return
	var bar = ESB_BAR.new()
	bar.name = ESB_BAR_NAME
	bar.esb_players = players
	add_child(bar)
