extends Reference

# wave_overkill: damage past the kill. The game counts a hit only up to the
# HP the enemy had left (unit.gd take_damage: dmg_taken); the rest of the
# killing blow is lost. An enemy behaviour (overkill_hit.gd) notes that rest
# and files it under the source the game credited the hit to:
# - a weapon's own hit, projectile or burn: the held weapon in its slot
#   (meta on the WeaponData, read live by the wave's damage panel; at wave
#   end main.gd stores each weapon row's total, which the shop reads:
#   damage_stats.gd weapon_overkill);
# - anything with a tracking key (items, pets, turrets, mines, a weapon's
#   structures, Blazemander, fire puddles, Flame Turret burns): pack key
#   "wok_<key>" in tracked_item_effects, read by damage_panel.gd _wdc_grown.
# Kills with no player source (charmed enemies, the dummy index) are left out.
# On an enemy with damage-amp (Lute, Blowgun, Ice Cube...), the part
# A / (100 + A) of the overkill goes to the amp sources by their percent, as
# the damage counter moves amp damage (amp_split.gd), the rest to the hitter
# (wok_amp_split).
# Overkill is never part of a damage figure, share or total: it shows apart,
# gray "\u2191N (X%)" where X is its share of damage + overkill, after the
# panel's total ("Total") and also after each row ("Per row"), and as its own
# line in the shop's "Damage dealt last wave" box (wave_overkill_mode).

const WOK_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
# Loaded when used: damage_stats.gd preloads this script.
const DAMAGE_STATS := "res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/damage_stats.gd"
const BEHAVIOR := "res://mods-unpacked/RustyCabbage-QOLPack/shared/overkill_hit.gd"
# Loaded when used, as DAMAGE_STATS.
const HIT_SOURCE := "res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/hit_source.gd"
const SPLIT := "res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/overlap_split.gd"
# On RunData: overkill of a hit without a hitbox (Cyberball, Riposte...), whose
# item the game names only after the blow: [player, overkill, figures before].
const PENDING_META := "wok_pending"
# On the Brachiosaurus's body: instance id of the foot whose hit it takes.
const FOOT_META := "wok_foot"
const AMP := "res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/amp_split.gd"
const DATA_META := "wok_behavior_data"
# On a WeaponData: [wave number, overkill of this copy that wave].
const WEAPON_META := "wok_overkill"
const KEY_PREFIX := "wok_"
const FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
# The mark before a figure of damage past the kill.
const DETAIL_ARROW := "\u2191"

const MODE_OPTION := "wave_overkill_mode"
const MODE_PER_ROW := "per_row"
const OPTIONS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/options.gd")


# The Overkill picker is not Off: overkill is noted and shown.
static func wok_on() -> bool:
	return WOK_SWITCHES.qsw_on("wave_overkill")


# "Per row": each damage row also gets its own note.
static func wok_per_row() -> bool:
	return wok_on() and str(OPTIONS.qop_get(MODE_OPTION)) == MODE_PER_ROW


# Before the wave's enemy behaviours are chosen: offers the behaviour while
# the fix is on, takes it back while it is off, and clears the weapons' last
# figures (a retried wave keeps its number).
static func wok_wave_start() -> void:
	RunData.set_meta(PENDING_META, [])
	var on: bool = wok_on()
	for i in RunData.get_player_count():
		for weapon in RunData.get_player_weapons_ref(i):
			if weapon != null and weapon.has_meta(WEAPON_META):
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


# True while this wave's enemies get the behaviour: it was offered when the
# wave started (the switch off then: nothing is noted all wave).
static func wok_installed() -> bool:
	var data = RunData.get_meta(DATA_META) if RunData.has_meta(DATA_META) else null
	return data != null and data in EffectBehaviorService.enemy_effect_behaviors


static func wok_key(key: int) -> int:
	return Keys.generate_hash(KEY_PREFIX + str(key))


# A killing blow of full damage value on an enemy that had hp_before left.
# one_shot (Vorpal Sword): none of it is amp, as for the damage.
static func wok_record(enemy, value: int, hp_before: int, args, one_shot := false) -> void:
	wok_resolve()
	var overkill: int = value - hp_before
	if overkill <= 0 or args == null or not wok_on():
		return
	var player_index: int = int(args.from_player_index)
	if player_index < 0 or player_index >= RunData.get_player_count():
		return
	if args.hitbox == null and not args.is_burning:
		# None of these items is an amp source, so any of their keys will do.
		overkill -= wok_amp_split(enemy, player_index, [null, Keys.item_riposte_hash], overkill)
		RunData.set_meta(PENDING_META, [player_index, overkill, load(SPLIT).wdc_stat_values(player_index)])
		return
	var target: Array = wok_target(enemy, player_index, args)
	if target.empty():
		return
	if target.size() > 2:
		player_index = int(target[2])
	if not one_shot:
		overkill -= wok_amp_split(enemy, player_index, target, overkill)
	if overkill <= 0:
		return
	if target[0] != null:
		var weapon = target[0]
		var figure = weapon.get_meta(WEAPON_META) if weapon.has_meta(WEAPON_META) else null
		if not figure is Array or int(figure[0]) != RunData.current_wave:
			figure = [RunData.current_wave, 0]
		figure[1] = int(figure[1]) + overkill
		weapon.set_meta(WEAPON_META, figure)
		return
	_wok_file(player_index, int(target[1]), overkill)


static func _wok_file(player_index: int, key: int, overkill: int) -> void:
	var tracked: Dictionary = RunData.tracked_item_effects[player_index]
	var stored: int = wok_key(key)
	tracked[stored] = int(tracked.get(stored, 0)) + overkill


# Files the overkill of the last hit without a hitbox under the item whose
# figure grew most since. Called before the next hit and by the panel.
static func wok_resolve() -> void:
	if not RunData.has_meta(PENDING_META):
		return
	var pending: Array = RunData.get_meta(PENDING_META)
	if pending.empty():
		return
	RunData.set_meta(PENDING_META, [])
	var grown: Dictionary = load(SPLIT).wdc_stat_growth(int(pending[0]), pending[2])
	var best = null
	for key in grown:
		if best == null or int(grown[key]) > int(grown[best]):
			best = key
	if best != null and int(pending[1]) > 0:
		_wok_file(int(pending[0]), int(best), int(pending[1]))


# Files each amp source's part of a killing blow's overkill under that
# source's amp key (damage_stats.gd amp_key, read on its row by the damage
# panel like its amp damage); returns the amount filed. Follows the damage
# counter's rules: only while it moves amp (its switch on, an amp source this
# wave), only sources whose applier is known and held, and a source's own
# hits keep theirs. Whole numbers; the rest stays with the hitter. The whole
# overkill is split, flat bonuses inside it (Giant Belt, Greek Fire, Chainsaw)
# included, with the percents active as the blow lands: an estimate, like the
# damage split.
static func wok_amp_split(enemy, player_index: int, target: Array, overkill: int) -> int:
	if not WOK_SWITCHES.qsw_on("wave_damage_counter"):
		return 0
	var amp = load(AMP)
	if not amp.possible():
		return 0
	var appliers: Dictionary = wok_amp_appliers(enemy)
	if appliers.empty():
		return 0
	var pcts: Dictionary = amp.active(enemy)
	if pcts.empty():
		return 0
	var hit := [player_index, target[0], int(target[1])]
	var hitter_row: String = amp.source_row(hit, str(Keys.hash_to_string.get(int(target[1]), "")))
	var shares: Dictionary = amp.shares(overkill, pcts)
	var used := 0
	for source in shares:
		var from = appliers.get(source)
		if not from is Array or from.size() < 2:
			continue
		var index: int = int(from[0])
		var row: String = str(from[1])
		if index == player_index and row == hitter_row:
			continue
		if not amp.held(index, row) or index >= RunData.tracked_item_effects.size():
			continue
		var part: int = int(min(floor(shares[source]), overkill - used))
		if part <= 0:
			continue
		var tracked: Dictionary = RunData.tracked_item_effects[index]
		var stored: int = wok_key(load(DAMAGE_STATS).amp_key(row))
		tracked[stored] = int(tracked.get(stored, 0)) + part
		used += part
	return used


# The damage counter's applier of each amp source on the enemy (its overlap
# behaviour); {} without one.
static func wok_amp_appliers(enemy) -> Dictionary:
	var behaviors = enemy.get("effect_behaviors")
	if behaviors == null or not is_instance_valid(behaviors):
		return {}
	for behavior in behaviors.get_children():
		if behavior.has_method("wdc_amp_appliers"):
			return behavior.wdc_amp_appliers()
	return {}


# [held WeaponData or null, tracking key] the blow counts for, as the damage
# counter has it (hit_source.gd); a Scared Sausage burn tick is the Sausage's,
# whoever set it. A third entry is the player it counts for when not
# player_index. [] when none.
static func wok_target(enemy, player_index: int, args) -> Array:
	var hit = load(HIT_SOURCE)
	var target := []
	if args.hitbox != null and is_instance_valid(args.hitbox):
		target = hit.wdc_of_hitbox(args.hitbox)
	elif args.is_burning:
		var burnt = enemy
		if args.hide_feedback and enemy.has_meta(FOOT_META):
			burnt = instance_from_id(int(enemy.get_meta(FOOT_META)))
		var burning = burnt.get("_burning") if is_instance_valid(burnt) else null
		if burning == null:
			return []
		if burning.is_global_burn:
			return [null, Keys.item_scared_sausage_hash]
		target = hit.wdc_of_burn(burning, player_index)
	if target.size() != 3:
		return []
	if int(target[0]) == player_index:
		return [target[1], int(target[2])]
	# A Chef's burn the game gave another player (co-op).
	if args.is_burning and args.hitbox == null and int(target[2]) == Keys.generate_hash(hit.WDC_CHEF_ID):
		return [null, int(target[2]), int(target[0])]
	return []


# This copy's overkill this wave (0 when none was noted).
static func wok_weapon_noted(weapon) -> int:
	if weapon == null or not weapon.has_meta(WEAPON_META):
		return 0
	var figure = weapon.get_meta(WEAPON_META)
	if not figure is Array or figure.size() < 2 or int(figure[0]) != RunData.current_wave:
		return 0
	return int(figure[1])


# Overkill filed under a tracking key since the wave started.
static func wok_key_noted(key: int, tracked: Dictionary, at_start: Dictionary) -> int:
	wok_resolve()
	var stored: int = wok_key(key)
	return int(max(0, int(tracked.get(stored, 0)) - int(at_start.get(stored, 0))))


# The gray note after a total line: "\u2191N (X%)", the damage past the kill
# and its share of damage + overkill; "" for none or with the fix off.
static func wok_total_text(damage: int, overkill: int) -> String:
	if overkill <= 0 or not wok_on():
		return ""
	return wok_note(damage, overkill)


# The same note after a damage row, only with "Per row" picked. The HUD
# panel and the Wave tab both use it.
static func wok_row_text(damage: int, overkill: int) -> String:
	if overkill <= 0 or not wok_per_row():
		return ""
	return wok_note(damage, overkill)


static func wok_note(damage: int, overkill: int) -> String:
	var share := int(round(100.0 * overkill / max(1, damage + overkill)))
	return "%s%s (%d%%)" % [DETAIL_ARROW, FIGURES.qfg_int(overkill), share]
