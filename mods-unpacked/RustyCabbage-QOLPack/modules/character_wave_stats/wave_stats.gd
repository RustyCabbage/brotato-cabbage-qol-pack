extends Reference

# character_wave_stats: run totals of a character's per-wave stats (Loud -3
# Harvesting, Creature, Captain, Romantic, Droid, Mad Scientist). The game
# applies them in main.gd _on_WaveTimer_timeout (stats_end_of_wave) but keeps
# no count for characters, so the module counts wave ends in
# RunData.tracked_item_effects (saved with the run; Retry wave restores the
# value from before the wave). Total = that count x the effect's value. The
# wave number is not the count: Hourglass replays a wave number.

const CWS_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const CWS_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const CWS_QSV := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/saved_value.gd")
const CWS_TEXT_KEY := "effect_gain_stat_end_of_wave"
const CWS_RUN_KEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/run_keys.gd")


static func cws_key() -> int:
	return Keys.generate_hash(CWS_RUN_KEYS.QRK_WAVES_ENDED)


# Called after the game's wave end: every player has had this wave's stats.
# Runs with the switch off too. A run with no count yet (saved by a pack
# version before the count was kept) starts from the wave number.
static func cws_record_wave_end() -> void:
	for player_index in RunData.get_player_count():
		if player_index >= RunData.tracked_item_effects.size():
			continue
		var tracked: Dictionary = RunData.tracked_item_effects[player_index]
		if tracked.has(cws_key()):
			tracked[cws_key()] = CWS_QSV.qsv_int(tracked[cws_key()]) + 1
		else:
			tracked[cws_key()] = RunData.current_wave


# Waves whose end-of-wave stats the player has had this run (0 when unknown).
static func cws_waves_ended(player_index: int) -> int:
	if player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return 0
	return CWS_QSV.qsv_int(RunData.tracked_item_effects[player_index].get(cws_key(), 0))


# True for an effect the game applies at every wave's end.
static func cws_is_wave_effect(effect) -> bool:
	return effect != null and str(effect.get("text_key")).to_lower() == CWS_TEXT_KEY


# "This run: -12 Harvesting" for one effect, or "" when nothing to show.
static func cws_text(effect, player_index: int) -> String:
	if not cws_is_wave_effect(effect):
		return ""
	var waves := cws_waves_ended(player_index)
	var total := int(effect.get_applied_value(player_index)) * waves
	if waves <= 0 or total == 0:
		return ""
	# The game's stat name; a key it cannot translate shows the number alone
	# (the effect line above names the stat).
	var key: String = str(effect.key).to_upper()
	var stat_name: String = TranslationServer.translate(key)
	if stat_name == key or stat_name == "":
		stat_name = ""
	elif not stat_name.begins_with("%"):
		stat_name = " " + stat_name
	return CWS_TXT.t("character_wave_stats.this_run") % [CWS_FIGURES.qfg_signed(CWS_FIGURES.qfg_int(total)), stat_name]
