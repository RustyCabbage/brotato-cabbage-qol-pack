extends Reference

# weapon_dps and structure_dps: the burn and number formatting shared by the
# weapon DPS line and the turret DPS line, with no node state.

const FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")

# BurningTimer.wait_time in entities/units/unit/unit.tscn: one burn tick.
const BURN_TICK := 0.5


# Burning damage per second on one target hit by attacks every `cooldown`
# seconds, each firing `projectiles` projectiles. A burn tick deals the burn's
# damage; a new burn resets the remaining ticks to the burn's duration (the
# tick timer keeps running, so a refreshed burn lasts about duration - 0.5
# ticks). Each attack burns with chance 1 - (1 - chance)^projectiles.
static func burn_dps(burn, cooldown: float, projectiles: int, player_index: int) -> float:
	if burn == null or cooldown <= 0.0:
		return 0.0
	if burn.chance <= 0.0 or burn.damage <= 0 or burn.duration <= 0:
		return 0.0
	# Codex and other views with no player pass -1.
	if player_index < 0:
		return 0.0
	if RunData.get_player_effect(Keys.can_burn_enemies_hash, player_index) <= 0:
		return 0.0
	var tick: float = burn_tick()
	var attack_burns: float = 1.0 - pow(1.0 - min(burn.chance, 1.0), max(1, projectiles))
	var lit: float = (burn.duration - 0.5) * tick
	return burn.damage / tick * uptime(attack_burns, lit / cooldown)


# Share of time a target stays lit when attacks come every cooldown, each burns
# with chance q, and a burn lasts k cooldowns. With u the time since the last
# attack (uniform over one cooldown), floor(k) + 1 attacks fall inside the lit
# window for a share frac(k) of the time, floor(k) attacks otherwise.
static func uptime(q: float, k: float) -> float:
	if q <= 0.0 or k <= 0.0:
		return 0.0
	var whole: int = int(floor(k))
	var part: float = k - whole
	var miss: float = 1.0 - q
	return part * (1.0 - pow(miss, whole + 1)) + (1.0 - part) * (1.0 - pow(miss, whole))


# Seconds per burn tick, as Unit.init sets it from every player's effects.
static func burn_tick() -> float:
	var reduction: float = RunData.sum_all_player_effects(Keys.burning_cooldown_reduction_hash) / 100.0
	var increase: float = RunData.sum_all_player_effects(Keys.burning_cooldown_increase_hash) / 100.0
	return max(0.1, BURN_TICK * (1.0 + increase - reduction))


# Total damage of one projectile over its first hit and its bounces, as a
# multiple of the first hit. Each bounce goes to another enemy and cuts the
# hitbox damage, an int, by bounce_dmg_reduction with a floor of 1
# (player_projectile.gd bounce): the steps below repeat that expression, so the
# int truncation matches (5 damage, 2 bounces at 50%: 5, 2, 1 = 1.6). Current
# stats already hold the player's extra bounces and bounce damage. 1.0 for
# weapons that cannot bounce or deal no damage.
static func bounce_factor(weapon_stats) -> float:
	if weapon_stats == null or not ("bounce" in weapon_stats):
		return 1.0
	var bounces: int = int(weapon_stats.bounce)
	var first: int = int(weapon_stats.damage)
	if bounces <= 0 or first <= 0:
		return 1.0
	var reduction: float = weapon_stats.bounce_dmg_reduction
	var hit: int = first
	var total: int = first
	for _i in range(bounces):
		hit = int(max(1, hit - (hit * reduction)))
		total += hit
	return float(total) / first


# Average damage multiplier from crits.
static func crit_factor(crit_chance: float, crit_damage: float) -> float:
	return 1.0 + clamp(crit_chance, 0.0, 1.0) * max(crit_damage - 1.0, 0.0)


# A DPS figure: one decimal below 100 ("14.2", "3"), a whole number from 100
# up with the thousands separator ("1,420").
static func format(dps: float) -> String:
	if abs(dps) >= 99.95:
		return FIGURES.qfg_int(dps)
	return FIGURES.qfg_dec(dps, 1)


# now's DPS figure coloured against the unmodified base, by the printed
# figures (shared/figures.gd qfg_against).
static func against(now: float, base: float) -> String:
	return FIGURES.qfg_against(now, base, format(now), format(base))
