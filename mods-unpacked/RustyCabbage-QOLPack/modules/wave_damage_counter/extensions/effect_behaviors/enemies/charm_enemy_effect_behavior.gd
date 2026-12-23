extends "res://effect_behaviors/enemies/charm_enemy_effect_behavior.gd"

# wave_damage_counter: the game keeps no figure for the damage charmed enemies
# deal. As an enemy is charmed this marks it with the player and the source of
# the charm. When a marked enemy's hit (its own or its projectile's) lands on
# another enemy, that enemy's charm behaviour (every enemy has one while any
# player can charm) tracks the health the hit took under a key of the pack's
# own (damage_stats.gd charm_key), counted on the source's row
# (damage_panel.gd). The hit's health is read around the game's damage, as
# hitbox scenes are loaded before mods and cannot be extended. Sources: Virus
# (an evolved enemy charmed instead of dying), the weapon whose hit charmed
# the enemy (Flute), else the player's character (Romantic). An enemy charmed
# some other way (spawned by a charmed enemy, Iron Lung) takes that player's
# last source this run (kept on RunData, cleared as a run's first wave starts).

const WDC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WDC_STATS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/damage_stats.gd")
const WDC_VIRUS_ID := "item_virus"

var _wdc_source := ""
# The hit being handled in on_hurt; its source is worked out only if it charms.
var _wdc_charm_hitbox = null
# A hit from a charmed enemy: its hitbox, and this enemy's health before it.
var _wdc_hit_box = null
var _wdc_hit_health := 0


func on_hurt(hitbox: Hitbox) -> void:
	if not WDC_SWITCHES.qsw_on("wave_damage_counter"):
		.on_hurt(hitbox)
		return
	_wdc_hit_box = null
	if (
		hitbox != null
		and is_instance_valid(hitbox.from)
		and hitbox.from != _parent
		and hitbox.from.has_meta(WDC_STATS.CHARM_META)
	):
		_wdc_hit_box = hitbox
		_wdc_hit_health = _parent.current_stats.health
	_wdc_charm_hitbox = hitbox
	.on_hurt(hitbox)
	_wdc_charm_hitbox = null


func on_taken_damage(args: TakeDamageArgs) -> int:
	if not WDC_SWITCHES.qsw_on("wave_damage_counter"):
		return .on_taken_damage(args)
	if _wdc_hit_box != null and args.hitbox == _wdc_hit_box:
		_wdc_track_charmed_hit(_wdc_hit_box.from, _wdc_hit_health - _parent.current_stats.health)
	_wdc_hit_box = null
	_wdc_source = WDC_VIRUS_ID
	var result: int = .on_taken_damage(args)
	_wdc_source = ""
	return result


func charm(from_player_index: int) -> void:
	var was_charmed: bool = charmed
	.charm(from_player_index)
	if not WDC_SWITCHES.qsw_on("wave_damage_counter"):
		return
	if was_charmed or not charmed:
		return
	# A pooled enemy keeps its node's meta from an earlier charm.
	if _parent.has_meta(WDC_STATS.CHARM_META):
		_parent.remove_meta(WDC_STATS.CHARM_META)
	if from_player_index < 0:
		return
	var last: Dictionary = (
		RunData.get_meta(WDC_STATS.CHARM_LAST_META)
		if RunData.has_meta(WDC_STATS.CHARM_LAST_META)
		else {}
	)
	var source: String = _wdc_source
	if source == "" and _wdc_charm_hitbox != null:
		source = _wdc_hit_source(_wdc_charm_hitbox)
	if source == "":
		source = str(last.get(from_player_index, ""))
	if source == "":
		return
	last[from_player_index] = source
	RunData.set_meta(WDC_STATS.CHARM_LAST_META, last)
	_parent.set_meta(WDC_STATS.CHARM_META, [from_player_index, WDC_STATS.charm_key(source)])


# Adds a charmed enemy's damage to the key it was marked with.
func _wdc_track_charmed_hit(from: Node, damage: int) -> void:
	if damage <= 0 or not is_instance_valid(from) or not from.has_meta(WDC_STATS.CHARM_META):
		return
	var mark: Array = from.get_meta(WDC_STATS.CHARM_META)
	var player_index: int = mark[0]
	if player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return
	var tracked: Dictionary = RunData.tracked_item_effects[player_index]
	tracked[mark[1]] = WDC_STATS.stored_int(tracked.get(mark[1], 0)) + damage


# The weapon whose hit carries a charm effect (Flute), else the character.
func _wdc_hit_source(hitbox: Hitbox) -> String:
	if hitbox == null or not is_instance_valid(hitbox.from) or not hitbox.from is Weapon:
		return _wdc_character_source(hitbox)
	for effect in hitbox.effects:
		if effect.custom_key_hash == Keys.charm_on_hit_hash:
			var weapon = hitbox.from
			var weapons: Array = RunData.get_player_weapons_ref(weapon.player_index)
			if weapon.weapon_pos >= 0 and weapon.weapon_pos < weapons.size():
				return weapons[weapon.weapon_pos].my_id
	return _wdc_character_source(hitbox)


func _wdc_character_source(hitbox: Hitbox) -> String:
	if hitbox == null or not is_instance_valid(hitbox.from):
		return ""
	var index = hitbox.from.get("player_index")
	if not index is int or index < 0 or index >= RunData.get_player_count():
		return ""
	var character = RunData.get_player_character(index)
	return character.my_id if character != null else ""
