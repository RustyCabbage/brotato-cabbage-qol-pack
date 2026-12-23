extends Reference

# Splits Giant Belt, Greek Fire and Scared Sausage damage off the source the
# game credits the same hit to. The game adds the belt's crit bonus and Greek
# Fire's burn bonus to the hit (enemy.gd get_damage_value) and passes a whole
# burn tick to the weapon or pet that set the burn (unit.gd
# _on_BurningTimer_timeout), while also tracking that part for the item. An
# enemy behaviour (overlap_behavior.gd) measures each hit's item part and
# records it here against the credited source: a weapon (meta on its
# WeaponData, saved at wave end by main.gd for the shop after a resume) or a
# tracking key (turrets, pets, burn keys). The counter subtracts it there
# (damage_stats.gd weapon_own_damage, damage_panel.gd _wdc_grown), so the
# three items count as ordinary rows. Damage-amp bonus is taken off the same
# way (amp_split.gd). A wave's figures are dropped when the next wave starts.

const SAUSAGE := "item_scared_sausage"
const ITEMS := ["item_giant_belt", "item_greek_fire", SAUSAGE]
# On a WeaponData: the item damage inside its dmg_dealt_last_wave.
const WEAPON_META := "wdc_overlap"
# On RunData: per player, {tracking key hash: item damage inside that key}.
const KEYS_META := "wdc_overlap_keys"
# On RunData: a burn tick whose Sausage part is not tracked yet.
const PENDING_META := "wdc_overlap_pending"
const BEHAVIOR := "res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/overlap_behavior.gd"
const DATA_META := "wdc_overlap_data"
# On RunData: a hit of an item that strikes without a hitbox (STAT_ITEMS),
# its figure not tracked yet: [player, dealt, amp shares, amp appliers, before].
const STAT_META := "wdc_stat_pending"
# Items and characters that hit a random enemy (main.gd handle_stat_damages)
# or the attacker (Riposte). The game tracks the damage before the enemy's
# bonuses (damage taken, vs bosses), so the rest counted nowhere.
const STAT_ITEMS := ["item_cyberball", "item_baby_elephant", "item_riposte", "character_lucky", "character_lich"]
const STAT_EFFECTS := ["dmg_when_death", "dmg_when_pickup_gold", "dmg_when_heal", "dmg_on_dodge"]
# Holders of damage the game credits to nobody (hit_source.gd, the Chef's burn),
# beside exploding melee weapons.
const GAP_ITEMS := ["character_chef", "item_ammosaurus"]
const BUILDER_PREFIX := "item_builder_turret_"
# On RunData: per player, the weapons that broke this wave (Brick), whose data
# leaves the held list with its damage (damage_stats.gd note_broken).
const BROKEN_META := "wdc_broken_weapons"
const TREE_NODE := "WdcTreeSplit"
const AMP := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/amp_split.gd")


# Before the wave's effect behaviours are chosen: drops the last wave's
# figures and, with the counter on, offers the behaviour to every enemy (it
# joins only while a player holds one of the items, a weapon that spawns a
# burning turret or a damage-amp source, amp_split.gd).
static func wdc_wave_start(on: bool) -> void:
	AMP.wave_start(on)
	RunData.set_meta(KEYS_META, [])
	RunData.set_meta(PENDING_META, [])
	RunData.set_meta(STAT_META, [])
	RunData.set_meta(BROKEN_META, [])
	for i in RunData.get_player_count():
		for weapon in RunData.get_player_weapons_ref(i):
			if weapon.has_meta(WEAPON_META):
				weapon.remove_meta(WEAPON_META)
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


# Something is held whose damage the behaviour splits or credits.
static func wdc_wanted() -> bool:
	return wdc_any_held() or wdc_burning_turret_held() or wdc_gap_held()


static func wdc_gap_held() -> bool:
	for i in RunData.get_player_count():
		for name in STAT_EFFECTS:
			if not RunData.get_player_effect(Keys.generate_hash(name), i).empty():
				return true
		for item in RunData.get_player_items_ref(i):
			if item.my_id in GAP_ITEMS or item.my_id.begins_with(BUILDER_PREFIX):
				return true
		for weapon in RunData.get_player_weapons_ref(i):
			if weapon.type != WeaponType.MELEE:
				continue
			for effect in weapon.effects:
				if effect is ExplodingEffect:
					return true
	return false


# A tree gets the behaviour too: the game gives trees none, and a burn tick on
# one counted for the Sausage and for the burn's source.
static func wdc_watch_tree(neutral) -> void:
	if not is_instance_valid(neutral) or neutral.get("effect_behaviors") == null or not wdc_wanted():
		return
	for child in neutral.effect_behaviors.get_children():
		if child.has_method("wdc_init_tree") and not child.is_queued_for_deletion():
			return
	var behavior = load(BEHAVIOR).new()
	behavior.name = TREE_NODE
	behavior.wdc_init_tree(neutral)
	neutral.effect_behaviors.add_child(behavior)


static func wdc_any_held() -> bool:
	for i in RunData.get_player_count():
		for id in ITEMS:
			if RunData.get_nb_item(Keys.generate_hash(id), i) > 0:
				return true
	return false


# A held weapon spawns a burning turret (Wrench tier 2's Flame Turret): the
# behaviour moves its burn ticks to the weapon's key (overlap_behavior.gd).
static func wdc_burning_turret_held() -> bool:
	for i in RunData.get_player_count():
		for weapon in RunData.get_player_weapons_ref(i):
			for effect in weapon.effects:
				if effect == null:
					continue
				var turret = effect if effect is TurretEffect else effect.get("structure_effect")
				if turret is TurretEffect and turret.is_burning:
					return true
	return false


# One tracked value per player.
static func wdc_tracked(key: int) -> Array:
	var out := []
	for i in RunData.get_player_count():
		out.append(int(RunData.tracked_item_effects[i].get(key, 0)))
	return out


# Growth since before, summed over the players.
static func wdc_growth(key: int, before: Array) -> int:
	var now: Array = wdc_tracked(key)
	var sum := 0
	for i in min(now.size(), before.size()):
		sum += int(now[i]) - int(before[i])
	return int(max(0, sum))


# A burn tick: the belt and Greek Fire part is known now, the Sausage part
# once the game tracks it (wdc_resolve). greek: the Greek Fire part of a Sausage
# burn's tick, 0 for any other burn.
static func wdc_pending(player_index: int, target: Array, known: int, greek: int, dealt: int) -> void:
	if player_index < 0 or player_index >= RunData.get_player_count():
		return
	var sausage: int = int(RunData.tracked_item_effects[player_index].get(Keys.item_scared_sausage_hash, 0))
	RunData.set_meta(PENDING_META, [player_index, target, known, greek, dealt, sausage])


static func wdc_resolve() -> void:
	_wdc_stat_resolve()
	if not RunData.has_meta(PENDING_META):
		return
	var pending: Array = RunData.get_meta(PENDING_META)
	if pending.empty():
		return
	RunData.set_meta(PENDING_META, [])
	var player_index: int = pending[0]
	var target: Array = pending[1]
	var known: int = pending[2]
	var greek: int = pending[3]
	var dealt: int = pending[4]
	var now: int = int(RunData.tracked_item_effects[player_index].get(Keys.item_scared_sausage_hash, 0))
	var sausage: int = int(max(0, now - int(pending[5])))
	if target.size() == 3:
		wdc_take(target[0], target[1], target[2], int(min(known + sausage, dealt)))
	# A Sausage burn's whole tick is tracked for the Sausage, Greek Fire's
	# bonus inside it too: that part counts on the Greek Fire row only.
	if sausage > 0 and greek > 0:
		wdc_take(player_index, null, Keys.item_scared_sausage_hash, int(min(greek, sausage)))


# A hit without a hitbox took dealt health; amp is its damage-amp part per
# source, from who applied each (overlap_behavior.gd). The game tracks the
# item's figure after this call (_wdc_stat_resolve).
static func wdc_stat_pending(player_index: int, dealt: int, amp: Dictionary, from: Dictionary) -> void:
	if player_index < 0 or player_index >= RunData.get_player_count():
		return
	RunData.set_meta(STAT_META, [player_index, dealt, amp, from.duplicate(), wdc_stat_values(player_index)])


# {tracking key: figure} of the items that strike without a hitbox.
static func wdc_stat_values(player_index: int) -> Dictionary:
	var out := {}
	var tracked: Dictionary = RunData.tracked_item_effects[player_index]
	for id in STAT_ITEMS:
		var key: int = Keys.generate_hash(id)
		out[key] = int(tracked.get(key, 0))
	return out


# {tracking key: growth} of the figures that grew since before.
static func wdc_stat_growth(player_index: int, before: Dictionary) -> Dictionary:
	var out := {}
	var now: Dictionary = wdc_stat_values(player_index)
	for key in now:
		if int(now[key]) > int(before.get(key, 0)):
			out[key] = int(now[key]) - int(before.get(key, 0))
	return out


# The amp part goes to its sources; the items' rows get the rest of the hit,
# shared by what the game tracked for each.
static func _wdc_stat_resolve() -> void:
	if not RunData.has_meta(STAT_META):
		return
	var pending: Array = RunData.get_meta(STAT_META)
	if pending.empty():
		return
	RunData.set_meta(STAT_META, [])
	var player_index: int = pending[0]
	var dealt: int = pending[1]
	var grown: Dictionary = wdc_stat_growth(player_index, pending[4])
	var sum := 0
	for key in grown:
		sum += int(grown[key])
	if sum <= 0:
		return
	var moved := 0
	for source in pending[2]:
		var from = pending[3].get(source)
		if from == null or not AMP.held(int(from[0]), str(from[1])):
			continue
		var amount: int = AMP.whole(int(from[0]), str(from[1]), "moved", float(pending[2][source]), dealt - moved)
		AMP.add(int(from[0]), str(from[1]), amount)
		moved += amount
	var missing: int = dealt - moved - sum
	var left: int = missing
	var last = grown.keys().back()
	for key in grown:
		var part: int = left if key == last else int(missing * int(grown[key]) / sum)
		left -= part
		_wdc_shift(player_index, key, -part)


# Records amount against what the game credited the hit to.
static func wdc_take(player_index: int, weapon, key: int, amount: int) -> void:
	if amount <= 0 or player_index < 0:
		return
	if weapon != null:
		weapon.set_meta(WEAPON_META, wdc_weapon_taken(weapon) + amount)
		return
	if key == Keys.empty_hash:
		return
	_wdc_shift(player_index, key, amount)


# Below 0, a key's row counts more than the game tracked under it.
static func _wdc_shift(player_index: int, key: int, amount: int) -> void:
	var all: Array = RunData.get_meta(KEYS_META) if RunData.has_meta(KEYS_META) else []
	while all.size() <= player_index:
		all.append({})
	all[player_index][key] = int(all[player_index].get(key, 0)) + amount
	RunData.set_meta(KEYS_META, all)


# This session's figure, 0 when none (wdc_weapon_has tells: a run resumed in
# the shop has none, and damage_stats.gd reads the figure saved at wave end).
static func wdc_weapon_taken(weapon) -> int:
	return int(weapon.get_meta(WEAPON_META)) if weapon != null and weapon.has_meta(WEAPON_META) else 0


static func wdc_weapon_has(weapon) -> bool:
	return weapon != null and weapon.has_meta(WEAPON_META)


static func wdc_key_taken(player_index: int, key: int) -> int:
	if not RunData.has_meta(KEYS_META):
		return 0
	var all: Array = RunData.get_meta(KEYS_META)
	if player_index < 0 or player_index >= all.size():
		return 0
	return int(all[player_index].get(key, 0))
