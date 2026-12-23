extends "res://entities/structures/landmine/landmine.gd"

# wave_damage_counter: a weapon's landmines (Screwdriver) explode with the
# Landmines item's explosion, so the game tracks their damage under that
# item's key and, with the item held, its row took the weapon's mines too.
# A landmine spawned by a held weapon's effect explodes with a copy tracked
# under the weapon's own key (damage_stats.gd weapon_mine_key), which the
# damage panel counts on the weapon's row.

const WDC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WDC_STATS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/damage_stats.gd")
# Explosion copies, made once per explosion and weapon key.
const WDC_COPIES := {}


func set_data(data: Resource) -> void:
	.set_data(data)
	if not WDC_SWITCHES.qsw_on("wave_damage_counter"):
		return
	if player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return
	if effects.empty() or effects[0] == null or effects[0].get("tracking_key_hash") == null:
		return
	var weapon_id: String = _wdc_weapon_id(data)
	if weapon_id == "":
		return
	var key: int = WDC_STATS.weapon_mine_key(weapon_id)
	var explosion = effects[0]
	var cache_id: String = "%d:%d" % [key, explosion.get_instance_id()]
	var copy = WDC_COPIES.get(cache_id)
	if copy == null:
		copy = explosion.duplicate()
		copy.tracking_key = WDC_STATS.WEAPON_MINE_PREFIX + weapon_id
		copy.tracking_key_hash = key
		WDC_COPIES[cache_id] = copy
	# A new array: data.effects is the weapon effect's own.
	var new_effects: Array = effects.duplicate()
	new_effects[0] = copy
	effects = new_effects
	var tracked: Dictionary = RunData.tracked_item_effects[player_index]
	var stored = tracked.get(key)
	if typeof(stored) != TYPE_INT and typeof(stored) != TYPE_REAL:
		tracked[key] = 0


# The id of the held weapon whose effect this is; "" for an item's or a
# pet's landmine.
func _wdc_weapon_id(data: Resource) -> String:
	for weapon in RunData.get_player_weapons_ref(player_index):
		for effect in weapon.effects:
			if effect == data:
				return weapon.my_id
	return ""
