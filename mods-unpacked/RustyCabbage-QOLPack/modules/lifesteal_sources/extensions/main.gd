extends "res://main.gd"

# lifesteal_sources: before the parent picks the wave's enemy behaviours,
# offers (or, with the fix off, takes back) the behaviour that notes each
# player's last hit (shared/lifesteal_source.gd).

const LSS_SOURCE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/lifesteal_source.gd")


func _on_EntitySpawner_players_spawned(players: Array) -> void:
	lss_wave_start()
	._on_EntitySpawner_players_spawned(players)


func lss_wave_start() -> void:
	LSS_SOURCE.lss_wave_start(LSS_SOURCE.lss_on())
