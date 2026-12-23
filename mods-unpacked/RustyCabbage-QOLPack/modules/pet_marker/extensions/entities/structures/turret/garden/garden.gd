extends "res://entities/structures/turret/garden/garden.gd"

# pet_marker: a Planter (the Garden structure) grown by a Pruner is marked in
# the Pruner's rarity colour (white, blue, purple, red; the game's own tier
# colours, so a recoloured tier in the game settings follows) in every style;
# other Planters (the Garden item's) get the normal turret colour.
# A Planter comes from a structure effect in the player's `structures` list,
# which holds the weapon's effect resource itself (weapons are duplicated
# without their sub-resources), so the Pruner is found by looking for the
# effect among the player's Pruners. The Garden item shares its effect with a
# tier 1 Pruner: its Planters get the white colour only while the player also
# holds an uncursed tier 1 Pruner.
# With wave_damage_counter on, the structure timer spawns a weapon's Planters
# from a copy of the effect tracked under that weapon's own key
# (damage_stats.gd spawn_copy), so the Pruner is found by that key instead,
# and the Garden item's Planters (still the original effect) get no tier.

const PMK_GARDEN_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const PMK_GARDEN_STYLE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/pet_marker/pet_markers.gd")
const PMK_WDC_STATS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/damage_stats.gd")

# The Pruner's tier, or -1. Outline style: the tier colour goes first in the
# outline list here; pet_markers.gd pmk_mark_structure keeps it there (and
# drops the game's highlight entry) after spawns and setting changes. Arrow
# and ring styles read it for the mark's colour.
var pmk_planter_tier := -1


func set_data(data: Resource) -> void:
	.set_data(data)
	pmk_planter_tier = -1
	if not PMK_GARDEN_SWITCHES.qsw_on("pet_marker"):
		return
	pmk_planter_tier = pmk_tier(data)
	if pmk_planter_tier < 0 or PMK_GARDEN_STYLE.pmk_style() != PMK_GARDEN_STYLE.PMK_OUTLINE:
		return
	var colour: Color = ItemService.get_color_from_tier(pmk_planter_tier)
	if not _outline_colors.empty() and _outline_colors[0] == colour:
		return
	# The outline shader has four slots; leave a full list as it is.
	if _outline_colors.size() - (1 if _outline_colors.has(colour) else 0) >= 4:
		return
	_outline_colors.erase(colour)
	_outline_colors.push_front(colour)
	_set_outlines()


func pmk_tier(data: Resource) -> int:
	if data == null or player_index < 0 or player_index >= RunData.get_player_count():
		return -1
	var key = data.get("tracking_key_hash")
	# Copies only exist while wave_damage_counter swaps them in; the original
	# effect is then the Garden item's.
	var by_identity: bool = not PMK_GARDEN_SWITCHES.qsw_on("wave_damage_counter")
	var tier := -1
	for weapon in RunData.get_player_weapons_ref(player_index):
		if weapon == null or weapon.weapon_id_hash != Keys.weapon_pruner_hash:
			continue
		if key == PMK_WDC_STATS.weapon_spawn_key(weapon.my_id):
			return int(weapon.tier)
		if by_identity and weapon.effects.has(data):
			tier = int(max(tier, weapon.tier))
	return tier
