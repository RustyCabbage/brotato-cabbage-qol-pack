extends "res://main.gd"

# wave_overkill: before the parent picks the wave's enemy behaviours, offers
# (or, with the Overkill picker on Off, takes back) the behaviour that notes
# damage past the kill (shared/overkill.gd). Runs whatever the switch says.

const WOK_SOURCE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/overkill.gd")


func _on_EntitySpawner_players_spawned(players: Array) -> void:
	wok_wave_start()
	._on_EntitySpawner_players_spawned(players)


func wok_wave_start() -> void:
	WOK_SOURCE.wok_wave_start()
