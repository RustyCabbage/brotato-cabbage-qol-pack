extends Reference

# projectile_reminder: whether a wave has the Danger 6 projectile event
# (environmental bullets from the arena), as main.gd decides when the wave
# starts in game 1.2.0.6:
# - player 1 has the difficulty effect bullet_hell_event (Danger 6), and the
#   game's "projectile waves" setting (RunData.constant_projectile) is not 0;
# - the setting is 2 (every wave), or the wave is in RunData.events_bullet_hell
#   (rolled ahead like the fog waves: one of 1-2, 3-4, 5-7 and 8-10 plus
#   three of 11-19 at the start, three of the next block's nine at waves
#   10, 20 and so on);
# - with setting 1, not a wave whose data spawns holes;
# - not a fog wave (Caveman's fog or a Danger 6 fog wave): fog wins.

const PRJ_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const PRJ_FOG := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/fog_reminder/fog_math.gd")


static func projectile_wave(wave: int) -> bool:
	if RunData.get_player_count() == 0:
		return false
	var event = RunData.get_player_effects(0).get(Keys.bullet_hell_event_hash, 0)
	if not (event is int and event != 0):
		return false
	var setting = RunData.get("constant_projectile")
	if not setting is int or setting == 0:
		return false
	if setting != 2:
		var waves = RunData.get("events_bullet_hell")
		if not (waves is Array and wave in waves):
			return false
		if spawns_holes(wave):
			return false
	return not PRJ_FOG.fog_wave(wave)


# The wave's data has spawn_holes, read the way ZoneService.get_wave_data
# picks it, without its side effects (it may roll the Time Shifter mapping).
static func spawns_holes(wave: int) -> bool:
	var zone = ZoneService.get_zone_data(RunData.current_zone)
	if zone == null:
		return false
	var waves_data = zone.get("waves_data")
	if not waves_data is Array or waves_data.empty():
		return false
	var index: int = wave
	var mapping = RunData.get("time_shifter_wave_mapping")
	if mapping is Dictionary and RunData.get_players_effect_bool(Keys.effect_mixing_up_wave_hash):
		index = int(mapping.get(index, index))
	var slot: int = index - 1
	if index > waves_data.size():
		slot = (index - 1) % waves_data.size()  # qol-check: nonzero
		if slot < 10:
			slot += 10
	if slot < 0 or slot >= waves_data.size():
		return false
	var data = waves_data[slot]
	return data != null and data.get("spawn_holes") == true


static func tooltip(wave: int) -> String:
	return PRJ_TXT.t("projectile_reminder.wave_projectile_wave") % wave
