extends "res://main.gd"

# poacher_zone_count: once the wave's players exist, adds one node that
# writes the kill count toward the next Poacher bonus in each Poacher circle.
# The node exists only while the switch is on: the wave listens for switch
# changes (shared/switches.gd) and adds or frees it at once; an option change
# reaches it in the same call.

const PZC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const PZC_LABEL := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/poacher_zone_count/zone_count.gd")
const PZC_LABEL_NAME := "PzcZoneCount"


func _on_EntitySpawner_players_spawned(players: Array) -> void:
	._on_EntitySpawner_players_spawned(players)
	PZC_SWITCHES.qsw_listen(self)
	pzc_sync()


func pzc_qsw_changed() -> void:
	pzc_sync()


# Adds the label while the switch is on and the wave runs; else frees it.
func pzc_sync() -> void:
	if PZC_SWITCHES.qsw_on("poacher_zone_count") and not _players.empty() and not _cleaning_up:
		pzc_add_label()
		return
	var label = get_node_or_null(PZC_LABEL_NAME)
	if label != null:
		remove_child(label)  # qol-own-node
		label.queue_free()


func pzc_add_label() -> void:
	if has_node(PZC_LABEL_NAME):
		get_node(PZC_LABEL_NAME).pzc_recheck()
		return
	var label = PZC_LABEL.new()
	label.name = PZC_LABEL_NAME
	add_child(label)
