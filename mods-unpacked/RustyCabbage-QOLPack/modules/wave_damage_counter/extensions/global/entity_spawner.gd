extends "res://global/entity_spawner.gd"

# wave_damage_counter: a weapon's structure effect (Crowbar's Bleeding Turret,
# Wrench's turret, a different one per tier) sits in the player's structure list beside the matching
# item's, often as the very same resource, and the game tracks every turret
# spawned from it under the item's key. While the structure timer queues
# spawns, the entries a held weapon added stand in as copies tracked under the
# weapon tier's own key (damage_stats.gd spawn_copy); the list is put back
# afterwards, so nothing else sees the copies.

const WDC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WDC_STATS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/damage_stats.gd")


func _on_StructureTimer_timeout() -> void:
	if not WDC_SWITCHES.qsw_on("wave_damage_counter"):
		._on_StructureTimer_timeout()
		return
	var wdc_saved := []
	for player_index in RunData.get_player_count():
		var effects: Dictionary = RunData.get_player_effects(player_index)
		var original = effects.get(Keys.structures_hash)
		wdc_saved.append(original)
		if not (original is Array) or original.empty():
			continue
		var swapped: Array = _wdc_weapon_entries(original, player_index)
		if swapped != original:
			effects[Keys.structures_hash] = swapped
	._on_StructureTimer_timeout()
	for player_index in wdc_saved.size():
		if wdc_saved[player_index] is Array:
			RunData.get_player_effects(player_index)[Keys.structures_hash] = wdc_saved[player_index]


# The structure list with one entry per held weapon's structure effect
# replaced by that weapon's copy; the same array when no weapon added one.
func _wdc_weapon_entries(structures: Array, player_index: int) -> Array:
	var result: Array = structures
	var taken := {}
	for weapon in RunData.get_player_weapons_ref(player_index):
		for effect in weapon.effects:
			# Turrets only: a weapon's landmines and dart traps have keys of
			# their own (landmine.gd, dart_trap.gd extensions).
			if not (effect is TurretEffect):
				continue
			for i in structures.size():
				if taken.has(i) or structures[i] != effect:
					continue
				if result == structures:
					result = structures.duplicate()
				result[i] = WDC_STATS.spawn_copy(effect, weapon.my_id, player_index)
				taken[i] = true
				break
	return result
