extends "res://items/global/weapon_data.gd"

# Adds a "DPS" line right under the Damage line of a weapon's tooltip: average
# damage per second against one target, from the same current stats the
# tooltip shows (damage, projectiles, crit chance and damage, cooldown).
# Weapons that can burn add "(+N burn)": the burning damage per second the
# weapon keeps up on that one target. Bouncing projectiles and projectiles
# spawned on hit (Lightning Shiv) add "xN": all that damage as a multiple of
# the first hit (each bounce or spawned projectile hits another enemy). In an
# upgrade preview a gray "(+N DPS)" follows the figure and its "xN": the change
# in the whole figure.
# Pierce, explosion area and other on-hit effects are not counted.
#
# Carbon Bow: each arrow uses one of four variants scaled by Melee, Ranged,
# Elemental or Engineering Damage with the bow's coefficient (carbon_bow.gd
# _build_variants), so damage is the chance-weighted mean of the four, and the
# burn is the Elemental variant's with its chance scaled by that variant's
# chance.
#
# In the Codex (shared/screen.gd qsc_codex_render, in a run or not) the figure
# is the weapon's base one with no player part: base stats and cooldown, no
# burn (it needs a player's burn effects), white.
#
# The value is coloured like the other stats: against the weapon's base stats,
# or against the current weapon in the upgrade preview, green or red only
# when the printed figures differ.

const WDPS_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const WDPS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WDPS_LABEL := "shared.dps"
const WDPS_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const WDPS_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
# Longest every-X-shots cycle averaged (shots); past it the plain shot is used.
const WDPS_MAX_CYCLE := 1000
const WDPS_MATH := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/weapon_dps/dps_math.gd")
const WDPS_BOW := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/carbon_bow_odds/carbon_bow_math.gd")
const WDPS_SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")


func get_weapon_stats_text(player_index: int, hide_if_non_unlock_in_codex: bool = false) -> String:
	var text: String = .get_weapon_stats_text(player_index, hide_if_non_unlock_in_codex)
	if not WDPS_SWITCHES.qsw_on("weapon_dps"):
		return text
	if text == "" or stats == null:
		return text
	if WDPS_SCREEN.qsc_codex_render():
		return wdps_codex_text(text)

	var current = get_current_stats(player_index)
	var dps: float = wdps_get_dps(current, player_index, effects, false)
	if dps <= 0.0:
		return text

	var base_dps: float = wdps_get_dps(stats, player_index, [], true)
	if type == Type.RANGED and not effects.empty():
		base_dps *= wdps_every_x_ratio(current, player_index, effects)
	if stats_compare_to != null and stats_compare_to.has_method("wdps_get_dps"):
		var compared = stats_compare_to.get_current_stats(player_index)
		var compared_effects: Array = stats_compare_to.effects
		base_dps = stats_compare_to.wdps_get_dps(compared, player_index, compared_effects, false)

	# Coloured by the printed figures, so a figure that prints as its base
	# stays white.
	var shown_base: float = base_dps if wdps_format(dps) != wdps_format(base_dps) else dps
	var value_text: String = current.get_signed_col_a(dps, shown_base) + wdps_format(dps) + current.col_b
	var factor: float = stepify(wdps_factor(current, player_index, effects, dps), 0.1)
	if factor > 1.0:
		value_text += " x" + WDPS_FIGURES.qfg_dec(factor, 1)
	# Upgrade, Combine and Mechanize previews: the change in the whole figure
	# (hit x bounces and on-hit projectiles, plus burn) against the weapon now.
	if stats_compare_to != null and stats_compare_to.has_method("wdps_total"):
		var compared_now = stats_compare_to.get_current_stats(player_index)
		var before: float = stats_compare_to.wdps_total(compared_now, player_index, stats_compare_to.effects)
		var change: float = wdps_total(current, player_index, effects) - before
		var change_text: String = wdps_format(abs(change))
		if change_text != "0":
			var signed: String = ("+" if change > 0.0 else "-") + change_text
			value_text += (
				" "
				+ WDPS_PALETTE.qpl_wrap(WDPS_PALETTE.QPL_NOTE, WDPS_FIGURES.qfg_note(signed, WDPS_FIGURES.qfg_dps()))
			)
	var burn_dps: float = wdps_get_burn_dps(current, player_index)
	if burn_dps > 0.0:
		value_text += " (+" + wdps_format(burn_dps) + WDPS_TXT.t("weapon_dps.burn")
	var label: String = current.get_col_a() + WDPS_TXT.t(WDPS_LABEL) + current.col_b
	return wdps_insert_after_first_line(text, Text.text("STAT_FORMATTED", [label, value_text]))


# The Codex line: the base figure and its "xN", no player part.
func wdps_codex_text(text: String) -> String:
	var dps: float = wdps_get_dps(stats, -1, [], true)
	if dps <= 0.0:
		return text
	var value_text: String = wdps_format(dps)
	var factor: float = stepify(wdps_factor(stats, -1, effects, dps), 0.1)
	if factor > 1.0:
		value_text += " x" + WDPS_FIGURES.qfg_dec(factor, 1)
	var label: String = stats.get_col_a() + WDPS_TXT.t(WDPS_LABEL) + stats.col_b
	return wdps_insert_after_first_line(text, Text.text("STAT_FORMATTED", [label, value_text]))


# Vanilla WeaponStats.get_text starts with the Damage line, so the DPS line
# goes after the first line break; text with no line break gets it appended.
func wdps_insert_after_first_line(text: String, line: String) -> String:
	var at: int = text.find("\n")
	if at < 0:
		return text + "\n" + line
	return text.substr(0, at) + "\n" + line + text.substr(at)


# Average damage per second of one weapon stats resource. With is_base, the
# stats are the weapon's unmodified ones (no player bonuses).
func wdps_get_dps(weapon_stats, player_index: int, weapon_effects: Array, is_base: bool) -> float:
	if weapon_stats == null or weapon_stats.is_healing:
		return 0.0

	var damage := float(weapon_stats.damage)
	if not is_base:
		var bow_damage: float = wdps_carbon_bow_damage(player_index)
		if bow_damage >= 0.0:
			damage = bow_damage
		for effect in weapon_effects:
			if effect is PlayerHealthStatEffect and effect.key == "stat_damage":
				damage += effect.get_bonus_damage(player_index)
	if damage <= 0.0:
		return 0.0

	var projectiles := 1
	if "nb_projectiles" in weapon_stats:
		projectiles = max(1, weapon_stats.nb_projectiles) as int

	var crit_factor: float = WDPS_MATH.crit_factor(weapon_stats.crit_chance, weapon_stats.crit_damage)

	var cooldown: float = wdps_get_average_cooldown(weapon_stats, player_index, is_base)
	if cooldown <= 0.0:
		return 0.0

	var per_shot: float = damage * projectiles * crit_factor
	if not is_base:
		per_shot = wdps_every_x_average(per_shot, damage - float(weapon_stats.damage), player_index)
	return per_shot / cooldown


# The every-X-shots average as a multiple of the plain figure, for colouring the
# base figure on the same footing (the Javelin's sure crit is the weapon's own,
# not a bonus). 1.0 when there is none.
func wdps_every_x_ratio(weapon_stats, player_index: int, weapon_effects: Array) -> float:
	var with_x: float = wdps_get_dps(weapon_stats, player_index, weapon_effects, false)
	var cooldown: float = wdps_get_average_cooldown(weapon_stats, player_index, false)
	if with_x <= 0.0 or cooldown <= 0.0:
		return 1.0
	var projectiles := 1
	if "nb_projectiles" in weapon_stats:
		projectiles = max(1, weapon_stats.nb_projectiles) as int
	var crit: float = WDPS_MATH.crit_factor(weapon_stats.crit_chance, weapon_stats.crit_damage)
	var plain: float = float(weapon_stats.damage) * projectiles * crit / cooldown
	if plain <= 0.0 or type != Type.RANGED:
		return 1.0
	return with_x / plain


# Ranged weapons fire different stats every X shots (weapon.gd shoot): the
# Javelin's own effect (a sure crit) and items such as Seashell (more
# projectiles) give WeaponService.init_stats_every_x_projectiles one stats set
# per X; shot n uses the set of the last X that divides n. Returns the mean
# damage per shot over one full cycle, from `normal` (one plain shot) and the
# special sets (extra: HP-based damage added to every shot). `normal` when the
# weapon has no such stats or no player is known.
func wdps_every_x_average(normal: float, extra: float, player_index: int) -> float:
	if type != Type.RANGED or stats == null or player_index < 0 or player_index >= RunData.get_player_count():
		return normal
	var args := WeaponServiceInitStatsArgs.new()
	args.sets = sets
	args.effects = effects
	var every: Dictionary = WeaponService.init_stats_every_x_projectiles(stats, player_index, args)
	if every.empty():
		return normal
	var shot_values := {}
	var cycle := 1
	for x in every:
		if int(x) <= 0:
			continue
		var special = every[x]
		var count: int = max(1, special.nb_projectiles) as int
		var crit: float = WDPS_MATH.crit_factor(special.crit_chance, special.crit_damage)
		shot_values[int(x)] = (float(special.damage) + extra) * count * crit
		cycle = wdps_lcm(cycle, int(x))
	if shot_values.empty() or cycle > WDPS_MAX_CYCLE:
		return normal
	var total := 0.0
	for n in range(1, cycle + 1):
		var value: float = normal
		for x in shot_values:
			if n % int(x) == 0:
				value = shot_values[x]
		total += value
	return total / cycle


static func wdps_lcm(a: int, b: int) -> int:
	var x: int = a
	var y: int = b
	while y != 0:
		var t: int = y
		y = x % y
		x = t
	return int(a / int(max(1, x))) * b


# Damage per second of the projectiles the weapon's hits spawn
# (ProjectilesOnHitEffect: Lightning Shiv, Thunder Sword III-IV, Cactus Mace,
# Dextroyer IV, Sniper Gun III-IV). Every hit spawns `value` of them at
# another enemy (unit.gd), each with its own damage, crit and bounces, from
# WeaponService.init_ranged_stats(..., is_special_spawn) as weapon.gd builds
# them. A projectile weapon's bounces are hits too. 0 without such an effect.
func wdps_on_hit_dps(weapon_stats, player_index: int, weapon_effects: Array) -> float:
	if weapon_stats == null or weapon_stats.is_healing:
		return 0.0
	var per_hit := 0.0
	for effect in weapon_effects:
		if not effect is ProjectilesOnHitEffect or effect.weapon_stats == null:
			continue
		var spawned = effect.weapon_stats
		if player_index >= 0 and player_index < RunData.get_player_count():
			var args := WeaponServiceInitStatsArgs.new()
			spawned = WeaponService.init_ranged_stats(effect.weapon_stats, player_index, true, args)
		if spawned == null or spawned.damage <= 0:
			continue
		var crit: float = WDPS_MATH.crit_factor(spawned.crit_chance, spawned.crit_damage)
		per_hit += int(effect.value) * spawned.damage * crit * WDPS_MATH.bounce_factor(spawned)
	if per_hit <= 0.0:
		return 0.0
	var hits := 1
	if "nb_projectiles" in weapon_stats:
		hits = max(1, weapon_stats.nb_projectiles) as int
		if "bounce" in weapon_stats and weapon_stats.bounce > 0:
			hits *= 1 + int(weapon_stats.bounce)
	var cooldown: float = wdps_get_average_cooldown(weapon_stats, player_index, false)
	if cooldown <= 0.0:
		return 0.0
	return per_hit * hits / cooldown


# The "xN" after the DPS value: all the weapon's damage (first hit, bounces,
# on-hit projectiles with their bounces) as a multiple of the one-target
# figure dps. 1.0 when dps is 0.
func wdps_factor(weapon_stats, player_index: int, weapon_effects: Array, dps: float) -> float:
	if dps <= 0.0:
		return 1.0
	return WDPS_MATH.bounce_factor(weapon_stats) + wdps_on_hit_dps(weapon_stats, player_index, weapon_effects) / dps


# The whole figure: dps x the factor, plus burn. Read by dps_gain's total and
# by the preview change.
func wdps_total(weapon_stats, player_index: int, weapon_effects: Array) -> float:
	var dps: float = wdps_get_dps(weapon_stats, player_index, weapon_effects, false)
	if dps <= 0.0:
		return 0.0
	var factor: float = wdps_factor(weapon_stats, player_index, weapon_effects, dps)
	return dps * factor + wdps_get_burn_dps(weapon_stats, player_index)


# Burning damage per second on one target that the weapon keeps hitting (see
# dps_math.gd). One weapon's burn alone: the game keeps only the strongest burn
# on a target unless an item makes burns stack.
func wdps_get_burn_dps(weapon_stats, player_index: int) -> float:
	if weapon_stats.is_healing:
		return 0.0
	var cooldown: float = wdps_get_average_cooldown(weapon_stats, player_index, false)
	var projectiles := 1
	if "nb_projectiles" in weapon_stats:
		projectiles = max(1, weapon_stats.nb_projectiles) as int
	var bow_effects: Dictionary = wdps_carbon_bow_effects()
	if bow_effects.empty() or type != Type.RANGED or not WDPS_BOW.valid_player(player_index):
		return WDPS_MATH.burn_dps(weapon_stats.burning_data, cooldown, projectiles, player_index)
	# Carbon Bow: each arrow kind's own burn (the Elemental arrow's, or the
	# burn an item gives every weapon), weighted by the odds of that arrow.
	var total := 0.0
	for stat_name in WDPS_BOW.STAT_NAMES:
		var odds: float = WDPS_BOW.chance(stat_name, player_index)
		if odds > 0.0:
			var variant = wdps_carbon_bow_variant(stat_name, bow_effects, player_index)
			total += odds * WDPS_MATH.burn_dps(variant.burning_data, cooldown, projectiles, player_index)
	return total


# The Carbon Bow's stat effects by stat name; empty for other weapons.
func wdps_carbon_bow_effects() -> Dictionary:
	var found := {}
	for effect in effects:
		if effect is CarbonBowStatEffect and effect.stat_name != "":
			found[effect.stat_name] = effect
	return found


# One Carbon Bow variant's current stats, built as carbon_bow.gd
# _build_variants builds it (bow coefficient, the stat's scaling, the
# Elemental effect's burn).
func wdps_carbon_bow_variant(stat_name: String, bow_effects: Dictionary, player_index: int):
	var coefficient: float = stats.scaling_stats[0][1] if not stats.scaling_stats.empty() else 1.0
	var variant_stats = stats.duplicate()
	variant_stats.scaling_stats = [[stat_name, coefficient]]
	var effect = bow_effects.get(stat_name)
	if stat_name == "stat_elemental_damage" and effect != null and effect.burning_data != null:
		variant_stats.burning_data = effect.burning_data
	_init_stats_args_data.sets = sets
	_init_stats_args_data.effects = effects
	return WeaponService.init_ranged_stats(variant_stats, player_index, false, _init_stats_args_data)


# Chance-weighted mean damage of the Carbon Bow's four arrow variants, or -1.0
# for other weapons or when no player is known.
func wdps_carbon_bow_damage(player_index: int) -> float:
	var bow_effects: Dictionary = wdps_carbon_bow_effects()
	if bow_effects.empty() or type != Type.RANGED or not WDPS_BOW.valid_player(player_index):
		return -1.0
	var total := 0.0
	for stat_name in WDPS_BOW.STAT_NAMES:
		var odds: float = WDPS_BOW.chance(stat_name, player_index)
		if odds > 0.0:
			total += odds * wdps_carbon_bow_variant(stat_name, bow_effects, player_index).damage
	return total


# Seconds per attack, averaged over the long reload of weapons that take one
# every X shots.
func wdps_get_average_cooldown(weapon_stats, player_index: int, is_base: bool) -> float:
	var normal: float = wdps_get_cooldown(weapon_stats, player_index, is_base, 1.0)
	var every: int = weapon_stats.additional_cooldown_every_x_shots
	if every <= 0 or weapon_stats.additional_cooldown_multiplier <= 0.0:
		return normal
	var long_multiplier: float = weapon_stats.additional_cooldown_multiplier
	var long_reload: float = wdps_get_cooldown(weapon_stats, player_index, is_base, long_multiplier)
	return ((every - 1) * normal + long_reload) / every


func wdps_get_cooldown(weapon_stats, player_index: int, is_base: bool, multiplier: float) -> float:
	var value: float
	if is_base:
		value = weapon_stats.get_base_cooldown_value(weapon_stats, multiplier)
	else:
		value = weapon_stats.get_cooldown_value(player_index, multiplier)
	# The long reload is not randomised (weapon.gd get_next_cooldown).
	if multiplier == 1.0:
		value += wdps_random_cooldown_extra(int(weapon_stats.cooldown), wdps_weapon_count(player_index))
	return value


# The game draws each normal cooldown (in frames) as rand_range(max(1, c - r),
# c + r), r = min(n * c / 5, 5 * n), n the player's weapon count up to 6
# (weapon.gd get_next_cooldown, get_max_rand_cooldown). The mean is c unless
# the low end is raised to 1 frame; then it is (1 + c + r) / 2. Returns the
# mean less c, in seconds; 0 when the count is unknown (n 0).
static func wdps_random_cooldown_extra(cooldown: int, weapon_count: int) -> float:
	var n: int = int(min(weapon_count, 6))
	if n <= 0 or cooldown <= 0:
		return 0.0
	var spread: float = min(n * cooldown / 5.0, n * 5.0)
	var low: float = max(1.0, cooldown - spread)
	return ((low + cooldown + spread) / 2.0 - cooldown) / 60.0


# The weapon count the cooldown spread uses: the player's weapons, plus this
# one when it is not among them (offered in the shop or at a level-up, it
# would join them). An upgrade preview is compared with the held weapon it
# replaces, so the count stays. 0 when no player is known (codex, character
# selection).
func wdps_weapon_count(player_index: int) -> int:
	if player_index < 0 or player_index >= RunData.get_player_count():
		return 0
	var held: Array = RunData.get_player_weapons_ref(player_index)
	for weapon in held:
		if weapon == self or weapon == stats_compare_to:
			return held.size()
	return held.size() + 1


func wdps_format(dps: float) -> String:
	return WDPS_MATH.format(dps)
