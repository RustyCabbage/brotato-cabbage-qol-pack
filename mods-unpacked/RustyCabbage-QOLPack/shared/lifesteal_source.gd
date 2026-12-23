extends Reference

# lifesteal_sources: which weapon or pet a life steal heal came from. The game
# rolls life steal right after a hit (RunData.manage_life_steal, called from
# the weapon's, projectile's or pet's hit handler) and heals through a signal
# that carries no source. An enemy behaviour (lifesteal_hit.gd) notes each
# player's last hit just before that roll; the healing counter
# (wave_heal_counter player.gd) asks here which source the heal belongs to and
# files it under "lifesteal:<id>" (a weapon's id, or a pet's item), shown
# with the source's icon and a small Life Steal badge. A heal with no hit noted in the same frame (a tree, an
# enemy already dying) stays on the plain Life Steal row.

const LSS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const PREFIX := "lifesteal:"
const BADGE := preload("res://items/stats/lifesteal.png")
const BEHAVIOR := "res://mods-unpacked/RustyCabbage-QOLPack/shared/lifesteal_hit.gd"
const DATA_META := "lss_behavior_data"
# On RunData: per player, [idle frame, instance id of hitbox.from, hitbox key].
const HITS_META := "lss_hits"


static func lss_on() -> bool:
	return LSS_SWITCHES.qsw_on("lifesteal_sources")


# Before the wave's enemy behaviours are chosen: offers the behaviour to
# every enemy while the fix is on, takes it back while it is off.
static func lss_wave_start(on: bool) -> void:
	RunData.set_meta(HITS_META, [])
	var list: Array = EffectBehaviorService.enemy_effect_behaviors
	var data = RunData.get_meta(DATA_META) if RunData.has_meta(DATA_META) else null
	if data != null and data in list:
		if not on:
			list.erase(data)
		return
	if not on:
		return
	if data == null:
		var node = load(BEHAVIOR).new()
		var scene := PackedScene.new()
		scene.pack(node)
		node.free()
		data = EffectBehaviorData.new()
		data.scene = scene
		RunData.set_meta(DATA_META, data)
	list.append(data)


# True when a player can life steal: the stat (items, which also give pets
# their chance), a weapon of their own with it, or a pet (its own base chance).
static func lss_any_lifesteal() -> bool:
	for i in RunData.get_player_count():
		if RunData.get_stat(Keys.stat_lifesteal_hash, i) > 0:
			return true
		for weapon in RunData.get_player_weapons_ref(i):
			if weapon != null and weapon.stats != null and weapon.stats.lifesteal > 0:
				return true
		for item in RunData.get_player_items_ref(i):
			if item == null or item.get("effects") == null:
				continue
			for effect in item.effects:
				if effect is PetEffect:
					return true
	return false


# A hit on an enemy, noted just before the game rolls its life steal.
static func lss_record(player_index: int, hitbox) -> void:
	if player_index < 0 or hitbox == null or not RunData.has_meta(HITS_META):
		return
	var hits: Array = RunData.get_meta(HITS_META)
	while hits.size() <= player_index:
		hits.append([-1, 0, Keys.empty_hash])
	var hit: Array = hits[player_index]
	hit[0] = Engine.get_idle_frames()
	hit[1] = hitbox.from.get_instance_id() if is_instance_valid(hitbox.from) else 0
	hit[2] = hitbox.damage_tracking_key_hash


# "lifesteal:<id>" for the source of the life steal heal running now for
# player_index, or "" when the fix is off or no hit was noted this frame.
static func lss_source_id(player_index: int) -> String:
	if not lss_on() or not RunData.has_meta(HITS_META):
		return ""
	var hits: Array = RunData.get_meta(HITS_META)
	if player_index < 0 or player_index >= hits.size():
		return ""
	var hit: Array = hits[player_index]
	if int(hit[0]) != Engine.get_idle_frames():
		return ""
	hit[0] = -1
	var from = instance_from_id(int(hit[1])) if int(hit[1]) != 0 else null
	# A weapon (its melee hit or its projectile): the held weapon in its slot.
	if from != null and from.get("weapon_pos") != null:
		var weapons: Array = RunData.get_player_weapons_ref(player_index)
		var pos: int = int(from.weapon_pos)
		if pos >= 0 and pos < weapons.size():
			return PREFIX + str(weapons[pos].my_id)
		return ""
	# A hitbox that carries an item's key.
	var key: int = int(hit[2])
	if key != Keys.empty_hash:
		var id: String = lss_id_of_key(player_index, key)
		return PREFIX + id if id != "" else ""
	# A pet (Bonk Dog, Ratzilla, Hungry Hungry Dinosaur, Blazemander): the
	# held item whose pet effect spawns its scene.
	if from != null and from is Node and from.filename != "":
		var id: String = lss_id_of_pet(player_index, from.filename)
		if id != "":
			return PREFIX + id
	return ""


# The id of the player's item that spawns the pet scene at path, "" when none.
static func lss_id_of_pet(player_index: int, path: String) -> String:
	for item in RunData.get_player_items_ref(player_index):
		if item == null or item.get("effects") == null:
			continue
		for effect in item.effects:
			if effect is PetEffect and effect.scene != null and effect.scene.resource_path == path:
				return str(item.my_id)
	return ""


# The id of the item or weapon whose tracking key is key, "" when none.
static func lss_id_of_key(player_index: int, key: int) -> String:
	var lists := [RunData.get_player_items_ref(player_index), RunData.get_player_weapons_ref(player_index)]
	lists.append(ItemService.items)
	lists.append(ItemService.weapons)
	for list in lists:
		for data in list:
			if data != null and data.get_my_id_hash() == key:
				return str(data.my_id)
	return ""


# The source's own id inside a "lifesteal:<id>" id, else "".
static func lss_inner(id: String) -> String:
	return id.substr(PREFIX.length()) if id.begins_with(PREFIX) else ""
