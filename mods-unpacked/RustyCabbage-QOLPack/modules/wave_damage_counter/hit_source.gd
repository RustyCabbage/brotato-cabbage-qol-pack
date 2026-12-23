extends Reference

# Who a hit or burn tick belongs to: [player index, WeaponData or null,
# tracking key], or [] for nobody. Read by the damage split
# (overlap_behavior.gd) and by Overkill (shared/overkill.gd), so both file a
# hit under the same row. Follows what the game credits:
# - the hitbox's tracking key (structures, pets' projectiles, item blasts);
# - a weapon's own hit or projectile, Blazemander, a fire puddle's stand-in;
# - a weapon's explosion: its hitbox comes from the PlayerExplosion, and the
#   weapon is credited through the explosion's hit_something signal;
# - a pet's own bite (Bonk Dog, Ratzilla, Hungry Hungry Dinosaur), which the
#   pet's script tracks itself.
# Two kinds of hit the game credits to nobody (wdc_uncredited), credited here
# to where they come from:
# - the second blast of an exploding melee weapon (weapon.gd
#   _on_Hitbox_hit_something explodes with no signal and no key). Its burning
#   data is the weapon's own, whose source is the weapon;
# - the projectiles a Builder's turret hit throws (unit.gd hurt_area_entered_
#   deferred passes on no key and links only weapons).

const WDC_STATS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/damage_stats.gd")
const WDC_CHEF_ID := "character_chef"
# On a burn the Chef's blast set: the Chef's player. In co-op the game gives
# such a burn, which has no source, to any player.
const WDC_CHEF_META := "wdc_chef"


static func wdc_of_hitbox(hitbox) -> Array:
	if hitbox == null or not is_instance_valid(hitbox.from):
		return []
	var from = hitbox.from
	if from.get("player_index") == null or int(from.player_index) < 0:
		return []
	var index: int = int(from.player_index)
	if hitbox.damage_tracking_key_hash != Keys.empty_hash:
		return [index, null, hitbox.damage_tracking_key_hash]
	if from.has_method("on_weapon_hit_something"):
		return wdc_of_source(from)
	if from is PlayerExplosion:
		var weapon = _wdc_linked_weapon(from)
		if weapon == null:
			weapon = _wdc_blast_weapon(hitbox)
		return wdc_of_source(weapon) if weapon != null else []
	var key: int = _wdc_own_key(from)
	return [index, null, key] if key != Keys.empty_hash else []


# A weapon node, Blazemander or the pack's fire puddle stand-in.
static func wdc_of_source(from) -> Array:
	var index: int = int(from.player_index) if from.get("player_index") != null else -1
	if index < 0:
		return []
	# The pack's fire puddle stand-in tracks under its own key.
	if from.get("wdc_key") != null:
		return [index, null, int(from.wdc_key)]
	# The game's only other non-weapon with on_weapon_hit_something.
	if from.get("weapon_pos") == null:
		return [index, null, Keys.item_blazemander_hash]
	# The weapon an Ammosaurus holds.
	if from.damage_tracking_key_hash != Keys.empty_hash:
		return [index, null, from.damage_tracking_key_hash]
	var weapons: Array = RunData.get_player_weapons_ref(index)
	var pos: int = int(from.weapon_pos)
	if pos < 0 or pos >= weapons.size() or weapons[pos] == null:
		return []
	return [index, weapons[pos], Keys.empty_hash]


# A burn tick: the source that set the burn, else the burn's tracking key,
# else, for an Engineering burn, the turret that set it (wdc_turret_burn_key)
# or Flame Turret.
static func wdc_of_burn(burning, burn_index: int) -> Array:
	var from = burning.from
	if is_instance_valid(from) and from.has_method("on_weapon_hit_something"):
		return wdc_of_source(from)
	if not is_instance_valid(from) and burning.has_meta(WDC_CHEF_META):
		return [int(burning.get_meta(WDC_CHEF_META)), null, Keys.generate_hash(WDC_CHEF_ID)]
	if burn_index < 0:
		return []
	if burning.tracking_key_hash != Keys.empty_hash:
		return [burn_index, null, burning.tracking_key_hash]
	if wdc_is_engineering(burning):
		var turret_key: int = wdc_turret_burn_key(burning, burn_index)
		if turret_key != Keys.empty_hash:
			return [burn_index, null, turret_key]
		return [burn_index, null, Keys.item_turret_flame_hash]
	return []


static func wdc_is_engineering(burning) -> bool:
	return (
		burning.scaling_stats.size() > 0
		and Utils.get_first_scaling_stat(burning.scaling_stats) == Keys.stat_engineering_hash
	)


# The key of the turret that set an Engineering burn when that is not the
# Flame Turret item's: a turret a weapon spawned with the fix on, or the
# Builder's turret copying a burning weapon. The burn's player is the
# turret's. Else Keys.empty_hash.
static func wdc_turret_burn_key(burning, burn_index: int) -> int:
	var from = burning.from
	if burn_index < 0 or not is_instance_valid(from) or from.get("player_index") == null:
		return Keys.empty_hash
	if int(from.player_index) != burn_index:
		return Keys.empty_hash
	var key = from.get("_damage_tracking_key_hash")
	if key == null or not (from is BuilderTurret or WDC_STATS.is_spawn_copy_key(int(key))):
		return Keys.empty_hash
	return int(key)


# The game adds this hit's damage to no weapon and no tracking key.
static func wdc_uncredited(hitbox) -> bool:
	if hitbox.damage_tracking_key_hash != Keys.empty_hash or not is_instance_valid(hitbox.from):
		return false
	if hitbox.from is PlayerExplosion:
		return _wdc_linked_weapon(hitbox.from) == null
	return hitbox.from is Structure


# Adds a hit the game credits to nobody to its weapon or key (wdc_of_hitbox).
static func wdc_credit(target: Array, dealt: int) -> void:
	if target.size() != 3 or dealt <= 0:
		return
	if target[1] != null:
		target[1].dmg_dealt_last_wave += dealt
		return
	var tracked: Dictionary = RunData.tracked_item_effects[int(target[0])]
	if tracked.get(int(target[2])) is Array:
		return
	tracked[int(target[2])] = WDC_STATS.stored_int(tracked.get(int(target[2]), 0)) + dealt


# The weapon an explosion's hits are passed on to (unit.gd and
# grenade_mine_projectile.gd connect it), null when none.
static func _wdc_linked_weapon(explosion):
	for link in explosion.get_signal_connection_list("hit_something"):
		if link.method == "on_weapon_hit_something" and is_instance_valid(link.target):
			return link.target
	return null


# The weapon whose burning data a blast carries, null when none.
static func _wdc_blast_weapon(hitbox):
	var burn = hitbox.burning_data
	if burn == null or not is_instance_valid(burn.from) or not burn.from is Weapon:
		return null
	return burn.from


static func _wdc_own_key(from) -> int:
	if from is BonkDog:
		return Keys.item_bonk_dog_hash
	if from is Ratzilla:
		return Keys.item_ratzilla_hash
	if from is HungryHungryDinosaur:
		return Keys.item_hungry_hungry_dinosaur_hash
	if from is Structure:
		var key = from.get("_damage_tracking_key_hash")
		return int(key) if key != null else Keys.empty_hash
	return Keys.empty_hash
