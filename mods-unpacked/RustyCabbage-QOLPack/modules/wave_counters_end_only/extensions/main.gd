extends "res://main.gd"

# wave_counters_end_only: the HUD counter panels (damage, healing, materials)
# hide while the wave runs and show once it ends. A watcher node
# (end_only_watcher.gd) does it, since it must also run while the end-of-wave
# screens pause the game. The watcher exists only while the switch is on:
# the wave listens for switch changes (shared/switches.gd) and adds it, or
# shows the panels it hid and frees it, at once.

const WEO_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WEO_WATCHER := preload(
	"res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_counters_end_only/end_only_watcher.gd"
)
const WEO_WATCHER_NAME := "WeoEndOnlyWatcher"


func _on_EntitySpawner_players_spawned(players: Array) -> void:
	._on_EntitySpawner_players_spawned(players)
	WEO_SWITCHES.qsw_listen(self)
	weo_sync()


func weo_qsw_changed() -> void:
	weo_sync()


# Adds the watcher while the switch is on; else shows what it hid and frees it.
func weo_sync() -> void:
	var watcher = get_node_or_null(WEO_WATCHER_NAME)
	if WEO_SWITCHES.qsw_on("wave_counters_end_only"):
		if watcher == null:
			watcher = WEO_WATCHER.new()
			watcher.name = WEO_WATCHER_NAME
			add_child(watcher)
		return
	if watcher == null:
		return
	watcher.weo_release()
	remove_child(watcher)  # qol-own-node
	watcher.queue_free()
