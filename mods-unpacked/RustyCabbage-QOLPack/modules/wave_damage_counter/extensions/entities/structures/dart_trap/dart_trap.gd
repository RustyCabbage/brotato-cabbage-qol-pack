extends "res://entities/structures/dart_trap/dart_trap.gd"

# wave_damage_counter: dart traps a weapon spawns (Awl) have no tracking key,
# so the game drops their damage. Tracks it under a key of the pack's own per
# weapon tier (damage_stats.gd weapon_dart_key), which the damage panel counts
# on that tier's row (damage_panel.gd). A trap no held weapon spawned keeps
# the shared key.

const WDC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WDC_STATS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/damage_stats.gd")


func set_data(data: Resource) -> void:
	.set_data(data)
	if not WDC_SWITCHES.qsw_on("wave_damage_counter"):
		return
	if _damage_tracking_key_hash != Keys.empty_hash or player_index < 0:
		return
	var tracked: Dictionary = RunData.tracked_item_effects[player_index]
	var spawner_id: String = _wdc_weapon_id(data)
	if spawner_id != "":
		_damage_tracking_key_hash = WDC_STATS.weapon_dart_key(spawner_id)
	else:
		_damage_tracking_key_hash = Keys.generate_hash(WDC_STATS.DART_TRAP_ID)
	# Also when a saved value there is not a number (another version, a hand
	# edit), which the game's tracking could not add to.
	var stored = tracked.get(_damage_tracking_key_hash)
	if typeof(stored) != TYPE_INT and typeof(stored) != TYPE_REAL:
		tracked[_damage_tracking_key_hash] = 0


# The my_id of the held weapon whose effect this is; "" for none.
func _wdc_weapon_id(data: Resource) -> String:
	for weapon in RunData.get_player_weapons_ref(player_index):
		for effect in weapon.effects:
			if effect == data:
				return weapon.my_id
	return ""
