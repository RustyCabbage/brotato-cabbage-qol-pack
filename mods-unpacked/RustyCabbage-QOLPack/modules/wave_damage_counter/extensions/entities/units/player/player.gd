extends "res://entities/units/player/player.gd"

# wave_damage_counter: a weapon that spawns a structure every N kills
# (Crowbar) spawns it with the matching item's own effect (Bleeding Turret),
# so the game tracks its damage under that item's key. The structure gets a
# copy tracked under the weapon tier's own key (damage_stats.gd spawn_copy).

const WDC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WDC_STATS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/damage_stats.gd")


func on_weapon_wanted_to_spawn_structure(structure_effect: Resource, spawn_position: Vector2) -> void:
	if structure_effect is TurretEffect and WDC_SWITCHES.qsw_on("wave_damage_counter"):
		var spawner_id: String = _wdc_spawning_weapon(structure_effect)
		if spawner_id != "":
			structure_effect = WDC_STATS.spawn_copy(structure_effect, spawner_id, player_index)
	.on_weapon_wanted_to_spawn_structure(structure_effect, spawn_position)


# A weapon that breaks (Brick) leaves the held list with its damage: its
# figures are kept for its row (damage_stats.gd note_broken).
func on_weapon_wanted_to_break(weapon: Weapon, gold_dropped: int) -> void:
	var key: int = Keys.empty_hash
	if WDC_SWITCHES.qsw_on("wave_damage_counter") and current_weapons.has(weapon):
		key = WDC_STATS.note_broken(player_index, weapon.weapon_pos)
	.on_weapon_wanted_to_break(weapon, gold_dropped)
	# Its other hits this frame would count for the weapon now in its slot.
	if key != Keys.empty_hash:
		weapon.damage_tracking_key_hash = key


# The my_id of the held weapon that spawns this structure on kills; "" for
# none. Every Crowbar tier spawns the same Bleeding Turret effect and the
# signal does not say which Weapon node sent it, so with two tiers held the
# sender is the node whose kill count just reached a multiple of its effect's
# value (its counter rose by one for the kill that emitted); the first match
# when more than one fits.
func _wdc_spawning_weapon(structure_effect: Resource) -> String:
	var tiers := []
	for node in current_weapons:
		if not is_instance_valid(node):
			continue
		for effect in node.effects:
			if not (effect is SpawnStructureEveryKilledEnemiesEffect) or effect.structure_effect != structure_effect:
				continue
			var kills: int = node._enemies_killed_this_wave_count
			if effect.value > 0 and kills > 0 and kills % effect.value == 0:
				tiers.append("%s:%d" % [node.weapon_id, node.tier])
	var first := ""
	for weapon in RunData.get_player_weapons_ref(player_index):
		for effect in weapon.effects:
			if effect == null or effect.get("structure_effect") != structure_effect:
				continue
			if first == "":
				first = weapon.my_id
			if ("%s:%d" % [weapon.weapon_id, weapon.tier]) in tiers:
				return weapon.my_id
	return first
