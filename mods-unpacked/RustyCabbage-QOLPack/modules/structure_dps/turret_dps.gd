extends Reference

# structure_dps: the DPS of a turret an item or weapon spawns (Turret, Laser
# and Rocket Turrets, Flame Turret, Tyler, Builder Turret, the Wrench's
# turret), with no node state, so the smoke checks can call it directly.
#
# Turret loop from game 1.2.0.5 entities/structures/turret/turret.gd: a shot
# plays the "shoot" animation (turret_shoot_animation.tres, 0.3 s = 18 frames,
# at the effect's shooting_animation_speed, sped up to fit inside the
# cooldown, at most 3x or 5x for the Builder Turret), then waits a random
# cooldown between max(1, 0.7 x c) and 1.3 x c frames, c being the stats'
# cooldown after structure attack speed. Every shot fires all its projectiles.
# Healing turrets, spawners (Garden, Pruner) and turrets that never shoot
# (Wandering Bot) get no line.

const SDPS_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const DPS_MATH := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/weapon_dps/dps_math.gd")
const SHOOT_FRAMES := 18.0
const MAX_ANIM_SPEED := 3.0
const BUILDER_MAX_ANIM_SPEED := 5.0
# Wandering Bot's cooldown is 999999999: it never shoots.
const MAX_COOLDOWN := 3600
const LABEL := "shared.dps"
const PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")


# The line for one effect, or "" when the effect spawns nothing that shoots.
static func get_line(effect, player_index: int) -> String:
	var now = turret_stats(effect, player_index)
	if now == null:
		return ""
	var dps: float = hit_dps(effect, now, player_index)
	var burn: float = burn_dps(effect, now, player_index)
	if dps <= 0.0 and burn <= 0.0:
		return ""
	# The Builder Turret copies a weapon, so it has no base of its own to
	# compare with: it stays white.
	var base: float = dps
	var base_stats = null if _is_builder(effect) else turret_stats(effect, -1)
	if base_stats != null:
		base = hit_dps(effect, base_stats, -1)
	var text: String = DPS_MATH.against(dps, base)
	if burn > 0.0:
		text += " (+" + DPS_MATH.format(burn) + SDPS_TXT.t("structure_dps.burn")
	return label() + ": " + text


# "DPS" in the label colour, the start of the line; structure_pierce finds
# the line by it (line_mark).
static func label() -> String:
	return PALETTE.qpl_wrap(PALETTE.QPL_LABEL, SDPS_TXT.t(LABEL))


static func line_mark() -> String:
	return "\n" + label() + ":"


# The turret's stats as the spawned turret gets them, or null when the effect
# spawns nothing that shoots. A player index outside the run gives the
# unmodified stats.
static func turret_stats(effect, player_index: int):
	if effect == null or not effect is TurretEffect or effect.is_spawning:
		return null
	if effect.stats == null or effect.stats.is_healing:
		return null
	var from_stats = effect.stats
	var effects: Array = effect.effects
	if _is_builder(effect) and _valid_player(player_index):
		var level: int = BuilderTurret.get_level(RunData.get_player_effect(Keys.structure_range_hash, player_index))
		var best_weapon = BuilderTurret.get_best_ranged_weapon(player_index)
		if best_weapon != null:
			from_stats = best_weapon.stats
			effects = BuilderTurret.update_effects(best_weapon.effects)
		# apply_scaling also clamps the cooldown, as the Builder Turret's own
		# tooltip shows it.
		from_stats = BuilderTurret.apply_scaling(from_stats, level)
	if from_stats.cooldown <= 0 or from_stats.cooldown > MAX_COOLDOWN:
		return null
	if not _valid_player(player_index):
		return from_stats
	var args := WeaponServiceInitStatsArgs.new()
	args.effects = effects
	if effect.is_pet:
		return WeaponService.init_structure_pet_stats(from_stats, player_index, args)
	return WeaponService.init_structure_stats(from_stats, player_index, args)


# Direct hit damage per second against one target in range.
static func hit_dps(effect, stats, player_index: int) -> float:
	var damage := float(stats.damage)
	# FlameTurret.set_current_stats sets every hit to 1 damage.
	if effect.is_burning:
		damage = 1.0
	if damage <= 0.0:
		return 0.0
	var projectiles: int = max(1, stats.nb_projectiles) as int
	var crit: float = DPS_MATH.crit_factor(stats.crit_chance, stats.crit_damage)
	var cycle: float = cycle_seconds(effect, stats, player_index)
	if cycle <= 0.0:
		return 0.0
	return damage * projectiles * crit / cycle


static func burn_dps(effect, stats, player_index: int) -> float:
	var projectiles: int = max(1, stats.nb_projectiles) as int
	var cycle: float = cycle_seconds(effect, stats, player_index)
	return DPS_MATH.burn_dps(stats.burning_data, cycle, projectiles, player_index)


# Average seconds from one shot to the next: the shoot animation plus the
# random cooldown, with the long reload of stats that take one every X shots.
static func cycle_seconds(effect, stats, player_index: int) -> float:
	var cooldown: float = _cooldown_frames(stats.cooldown, player_index)
	if cooldown <= 0.0:
		return 0.0
	var anim: float = anim_frames(effect, cooldown)
	var wait: float = (max(1.0, cooldown * 0.7) + cooldown * 1.3) / 2.0
	var cycle: float = anim + wait
	var every: int = stats.additional_cooldown_every_x_shots
	if every > 0 and stats.additional_cooldown_multiplier > 0.0:
		var long_wait: float = _cooldown_frames(stats.cooldown * stats.additional_cooldown_multiplier, player_index)
		cycle = ((every - 1) * cycle + anim + long_wait) / every
	return cycle / 60.0


# Turret.set_shooting_speed: the animation is sped up when it would last
# longer than the cooldown.
static func anim_frames(effect, cooldown: float) -> float:
	var speed: float = effect.shooting_animation_speed
	if speed <= 0.0:
		speed = 1.0
	if SHOOT_FRAMES / speed > cooldown:
		var cap: float = BUILDER_MAX_ANIM_SPEED if _is_builder(effect) else MAX_ANIM_SPEED
		speed = min(SHOOT_FRAMES / cooldown, cap)
	return SHOOT_FRAMES / speed


static func _cooldown_frames(cooldown: float, player_index: int) -> float:
	if not _valid_player(player_index):
		return cooldown
	return float(WeaponService.apply_structure_attack_speed_effects(int(cooldown), player_index))


static func _is_builder(effect) -> bool:
	return effect.get_id() == "builder_turret"


static func _valid_player(player_index: int) -> bool:
	return player_index >= 0 and player_index < RunData.get_player_count()
