extends "res://main.gd"

# character_wave_stats: after the game's wave end (end-of-wave stats applied),
# notes the wave for the characters' run totals (wave_stats.gd). The count is
# kept with the switch off too (a plain int in tracked_item_effects), so a
# switch turned back on mid-run shows the full total; the switch gates only the
# tooltip line.

const CWS_STATS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/character_wave_stats/wave_stats.gd")


func _on_WaveTimer_timeout() -> void:
	._on_WaveTimer_timeout()
	# Deliberately not gated by the switch: see the header.
	CWS_STATS.cws_record_wave_end()
