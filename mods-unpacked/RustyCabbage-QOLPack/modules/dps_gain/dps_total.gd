extends Reference

# dps_gain: the player's total DPS, and how much an item's plain stat lines
# change it, with no node state, so the smoke checks can call it directly.
#
# Weapons are read through weapon_dps's weapon_data.gd extension
# (wdps_get_dps), installed in every build that holds weapon_dps.
#
# Total DPS is the sum, against one target each, of every held weapon's DPS
# line (weapon_dps: damage x projectiles x crit / average cooldown, times the
# bounce factor, plus its burn), every turret the player's structures list
# holds (structure_dps, once per turret spawned), and every item projectile
# effect (item_dps: Alien Eyes; Catling Gun at its unboosted rate). Pierce,
# explosion area, overkill, on-hit items and the time with no target are not
# counted.
#
# A change is measured by applying the lines to the player's stats with the
# game's own Effect.apply, reading the total, and taking them off again with
# Effect.unapply (owned items: the reverse). Lines applied: plain stat lines
# (effect.gd, SUM storage, no custom key; custom arguments only format the
# number, as Raptor Eye's "+0.5x" Crit Damage), which add to one number in the
# player's effects and reset the stat cache, and "+X for every Y" lines
# (GainStatForEveryStatEffect: Power Generator's % Damage for every Speed),
# which add one entry to the player's stat_links. When a line is a link, or
# changes a stat a held link reads, the game's LinkedStats are worked out
# again around the change, so a Speed line counts the % Damage Power
# Generator gives for it; stat_links is put back in its order after. No signal.
# Weapon scaling lines (KEY_VALUE storage under weapon_scaling_stats: Nail's
# "+20% Engineering scaling") add to one [stat, value] entry the game reads
# when it builds weapon stats (WeaponService._apply_weapon_scaling_stat_effects);
# that list is put back exactly after.
# Per-weapon-count lines (Focus's Attack Speed per different weapon) add to a
# KEY_VALUE list in the same way; the game's own RunData.update_* method then
# turns the list into stats, and is run again once the list is put back.

const SYN := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/stat_synergy/synergy_math.gd")
const DPS_MATH := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/weapon_dps/dps_math.gd")
const TURRET := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/structure_dps/turret_dps.gd")
const ITEM_DPS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/item_dps/item_dps_math.gd")
const FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const OPTIONS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/options.gd")
const PARTS_OPTION := "dps_gain_parts"
const UNITS_OPTION := "dps_gain_units"
const TOTAL := "total"
const PER_LINE := "per_line"
const PARTS := [TOTAL, PER_LINE]
const VALUE := "value"
const PERCENT := "percent"
const BOTH := "both"
const UNITS := [VALUE, PERCENT, BOTH]
const SCALING_KEY := "weapon_scaling_stats"
# "-3% Attack Speed for every different weapon" (Focus) and its kin: the list
# each line adds to, and the RunData method that turns the list into stats.
const COUNTED := {
	"unique_weapon_effects": "update_unique_bonuses",
	"additional_weapon_effects": "update_additional_weapon_bonuses",
	"tier_iv_weapon_effects": "update_tier_iv_weapon_bonuses",
	"tier_i_weapon_effects": "update_tier_i_weapon_bonuses",
}


# Total DPS of one player, or -1.0 when the player is unknown.
static func total(player_index) -> float:
	if not SYN.is_player_valid(player_index):
		return -1.0
	var sum := 0.0
	for weapon in RunData.get_player_weapons_ref(player_index):
		if weapon == null or not weapon.has_method("wdps_get_dps"):
			continue
		var stats = weapon.get_current_stats(player_index)
		sum += weapon.wdps_total(stats, player_index, weapon.effects)
	var structures = RunData.get_player_effect(Keys.structures_hash, player_index)
	if typeof(structures) == TYPE_ARRAY:
		for effect in structures:
			var turret = TURRET.turret_stats(effect, player_index)
			if turret == null or int(effect.value) <= 0:
				continue
			var one: float = (
				TURRET.hit_dps(effect, turret, player_index)
				+ TURRET.burn_dps(effect, turret, player_index)
			)
			sum += one * int(effect.value)
	for item in RunData.get_player_items_ref(player_index):
		if item == null or not "effects" in item:
			continue
		for effect in item.effects:
			if ITEM_DPS.applies(effect):
				var stats = ITEM_DPS.projectile_stats(effect, player_index)
				sum += (ITEM_DPS.hit_dps(effect, stats) + ITEM_DPS.burn_dps(effect, stats, player_index))
			elif ITEM_DPS.is_catling(effect):
				# Unboosted rate: the boost needs the player or a pet close.
				var pet = ITEM_DPS.catling_stats(effect, player_index)
				sum += (ITEM_DPS.catling_hit_dps(pet, false) + ITEM_DPS.catling_burn_dps(pet, false, player_index))
	return sum


# A line the change can be measured for: a plain stat line whose key the
# player's effects hold (Mechanize "MOD" lines too: ModularEffect is a bare
# subclass that applies the same way), or a "for every" line.
static func can_apply(effect, player_index) -> bool:
	if effect == null or not SYN.is_player_valid(player_index):
		return false
	var effects = RunData.get_player_effects(player_index)
	if is_link(effect):
		return effects.has(Keys.stat_links_hash) and effect.nb_stat_scaled != 0
	if not effect is Effect or not (effect.get_script() == Effect or effect is ModularEffect):
		return false
	if is_scaling(effect) or is_counted(effect):
		return effects.has(effect.custom_key_hash)
	if effect.key == "" or effect.custom_key != "" or effect.storage_method != Effect.StorageMethod.SUM:
		return false
	if effect.key in SYN.NOT_STATS or effect.key.begins_with("item_"):
		return false
	return effects.has(effect.key_hash)


# A weapon scaling line: "+20% Engineering scaling" (Nail) adds the stat to
# every weapon's damage scaling.
static func is_scaling(effect) -> bool:
	return (
		effect.custom_key == SCALING_KEY
		and effect.storage_method == Effect.StorageMethod.KEY_VALUE
		and effect.key != ""
	)


# A "+X <stat> for every <counted> weapon" line.
static func is_counted(effect) -> bool:
	return (
		COUNTED.has(effect.custom_key)
		and effect.storage_method == Effect.StorageMethod.KEY_VALUE
		and effect.key != ""
	)


# Turns the per-weapon lists these lines use into stats again.
static func _recount(lines: Array, player_index) -> void:
	for effect in lines:
		if not is_link(effect) and is_counted(effect):
			RunData.call(COUNTED[effect.custom_key], player_index)
			Utils.reset_stat_cache(player_index)


# A "+X <stat> for every Y <stat>" line (gain_stat_for_every_stat_effect.gd,
# not a subclass): apply adds one stat_links entry, unapply takes it off.
static func is_link(effect) -> bool:
	return effect != null and effect.get_script() == GainStatForEveryStatEffect


# Whether the linked stats must be worked out again for these lines: one is a
# link, or one changes a stat that a held link reads (Speed for Power
# Generator).
static func _needs_relink(lines: Array, player_index) -> bool:
	var read := {}
	var links = RunData.get_player_effect(Keys.stat_links_hash, player_index)
	if typeof(links) == TYPE_ARRAY:
		for link in links:
			if typeof(link) == TYPE_ARRAY and link.size() > 2:
				read[link[2]] = true
	for effect in lines:
		if is_link(effect) or read.has(effect.key_hash):
			return true
	return false


# Works the linked stats out again from the player's effects, as the game
# does after a purchase (LinkedStats.reset_player also clears the stat cache).
static func _relink(player_index) -> void:
	LinkedStats.reset_player(player_index)


# [DPS without the lines, DPS with them], or [] when unknown. owned: the lines
# are in the player's stats already. The stats are restored before the total
# is checked, so an error while totalling cannot leave them changed.
# now: the current total when already known, else null.
static func change(effects: Array, player_index, owned: bool, now = null) -> Array:
	var lines := []
	for effect in effects:
		if can_apply(effect, player_index):
			lines.append(effect)
	if lines.empty():
		return []
	var relink: bool = _needs_relink(lines, player_index)
	var links = RunData.get_player_effect(Keys.stat_links_hash, player_index)
	var saved_links: Array = links.duplicate() if typeof(links) == TYPE_ARRAY else []
	# KEY_VALUE lists the lines add to, with their contents before.
	var lists := []
	var saved := []
	for effect in lines:
		if not is_link(effect) and (is_scaling(effect) or is_counted(effect)):
			var list = RunData.get_player_effect(effect.custom_key_hash, player_index)
			if typeof(list) == TYPE_ARRAY:
				lists.append(list)
				saved.append(list.duplicate(true))
	if relink:
		_relink(player_index)
		now = total(player_index)
	elif typeof(now) != TYPE_REAL:
		now = total(player_index)
	for effect in lines:
		if owned:
			effect.unapply(player_index)
		else:
			effect.apply(player_index)
	_recount(lines, player_index)
	if relink:
		_relink(player_index)
	var moved = total(player_index)
	for effect in lines:
		if owned:
			effect.apply(player_index)
		else:
			effect.unapply(player_index)
	# unapply then apply moves an owned link to the end: same entries, old order.
	if typeof(links) == TYPE_ARRAY and links.size() == saved_links.size():
		links.clear()
		links.append_array(saved_links)
	# Unapply drops an entry that reaches 0 and apply appends it again: put
	# each list back as it was (entries, values, order).
	for i in lists.size():
		lists[i].clear()
		lists[i].append_array(saved[i])
		Utils.reset_stat_cache(player_index)
	_recount(lines, player_index)
	if relink:
		_relink(player_index)
	if typeof(now) != TYPE_REAL or typeof(moved) != TYPE_REAL or now < 0.0 or moved < 0.0:
		return []
	return [moved, now] if owned else [now, moved]


# A weapon set (class) bonus row: [DPS with no bonus of this set, DPS with
# this row's bonus], or [] when unknown. The applied row is measured down to
# no bonus; another row is measured with the applied row taken off first and
# put back after (RunData.update_sets applies one row per set).
static func set_row_change(set, row: int, player_index, now = null) -> Array:
	if set == null or not SYN.is_player_valid(player_index):
		return []
	if row < 0 or row >= set.set_bonuses.size():
		return []
	var applied: int = applied_set_row(set, player_index)
	if applied == row:
		return change(set.set_bonuses[row], player_index, true, now)
	# Only lines change() can measure are taken off; set rows are plain stat
	# lines, so nothing else (links, KEY_VALUE lists) is touched.
	var held := []
	if applied >= 0:
		for effect in set.set_bonuses[applied]:
			if can_apply(effect, player_index):
				held.append(effect)
	if held.empty():
		return change(set.set_bonuses[row], player_index, false, now)
	var relink: bool = _needs_relink(held, player_index)
	for effect in held:
		effect.unapply(player_index)
	if relink:
		_relink(player_index)
	var pair: Array = change(set.set_bonuses[row], player_index, false)
	for effect in held:
		effect.apply(player_index)
	if relink:
		_relink(player_index)
	return pair


# The set bonus row the game applies for the player (update_sets), -1 none.
static func applied_set_row(set, player_index) -> int:
	var active_sets = RunData.players_data[player_index].active_sets
	if not active_sets.has(set.my_id_hash) or int(active_sets[set.my_id_hash]) < 2:
		return -1
	return int(min(int(active_sets[set.my_id_hash]) - 2, set.set_bonuses.size() - 1))


# "(0 DPS)" or "(0% DPS)": a % Damage line whose change rounds to nothing
# (the game rounds weapon damage to whole numbers).
static func zero_text(units: String) -> String:
	return FIGURES.qfg_note("0%" if units == PERCENT else "0", FIGURES.qfg_dps())


# The suffix for one line: "(+17 DPS)", "(+12% DPS)" or "(+17 DPS, +12%)";
# "" when the DPS change rounds to 0.
static func line_text(pair: Array, units: String) -> String:
	if pair.size() != 2:
		return ""
	var value: String = _signed_value(pair[1] - pair[0])
	var percent: String = _signed_percent(pair[0], pair[1])
	if value == "":
		return ""
	if units == PERCENT:
		return FIGURES.qfg_note(percent, FIGURES.qfg_dps())
	if units == BOTH and percent != "":
		return FIGURES.qfg_note(value, FIGURES.qfg_dps() + ", " + percent)
	return FIGURES.qfg_note(value, FIGURES.qfg_dps())


# The total line: "DPS 142 → 159 (+12%)", "DPS 142 → 159" or "DPS +12%"; ""
# when the DPS change rounds to 0.
static func total_text(pair: Array, units: String) -> String:
	if pair.size() != 2:
		return ""
	var value: String = _signed_value(pair[1] - pair[0])
	var percent: String = _signed_percent(pair[0], pair[1])
	if value == "":
		return ""
	var texts: Array = FIGURES.qfg_apart(pair[0], pair[1], [DPS_MATH.format(pair[0]), DPS_MATH.format(pair[1])])
	var move: String = FIGURES.qfg_total(FIGURES.qfg_dps(), texts[0], texts[1])
	if units == PERCENT:
		return FIGURES.qfg_dps() + " " + percent if percent != "" else ""
	if units == BOTH and percent != "":
		return move + " (" + percent + ")"
	return move


# "+16.8" (DPS_MATH.format), "" when it rounds to 0.
static func _signed_value(delta: float) -> String:
	var text: String = DPS_MATH.format(abs(delta))
	if text == "0":
		return ""
	return ("-" if delta < 0.0 else "+") + text


# "+12%" (one decimal under 10%), "" with no base DPS or when it rounds to 0.
static func _signed_percent(before: float, after: float) -> String:
	if before <= 0.0:
		return ""
	var pct: float = (after - before) / before * 100.0
	var text: String = FIGURES.qfg_change(pct, 1 if abs(pct) < 9.95 else 0)
	if text == "":
		return ""
	return text + "%"


# The parts the dps_gain_parts option names, in PARTS order; both when the
# value is missing or names no known part.
static func parts() -> Array:
	var value = _option(PARTS_OPTION)
	var named := Array(value.split("+"))
	var out := []
	for part in PARTS:
		if part in named:
			out.append(part)
	return out if not out.empty() else PARTS.duplicate()


# The dps_gain_units option; both when missing or unknown.
static func units() -> String:
	var value: String = _option(UNITS_OPTION)
	return value if value in UNITS else BOTH


static func _option(key: String) -> String:
	var value = OPTIONS.qop_get(key)
	return value if typeof(value) == TYPE_STRING else ""
