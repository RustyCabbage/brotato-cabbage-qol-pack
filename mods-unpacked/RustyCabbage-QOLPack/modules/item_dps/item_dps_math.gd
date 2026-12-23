extends Reference

# item_dps: the DPS of an item that fires projectiles on a fixed timer (Alien
# Eyes), with no node state, so the smoke checks can call it directly.
#
# Game 1.2.0.5: ProjectileEffect.apply stores [count, stats, auto_target,
# cooldown] under the effect's key; for Alien Eyes Player._ready starts a Timer
# with wait_time = cooldown seconds (attack speed does not change it), and
# on_alien_eyes_timeout fires `count` projectiles in a ring, each one
# projectile with WeaponService.init_ranged_stats(stats, player, true).
# Effects with no timer (cooldown <= 0, Baby with a Beard's projectiles on
# death) get no line.
#
# Catling Gun (CatlingGunEffect, a PetEffect, game 1.2.0.6): the pet's two guns
# take turns (catling_gun.gd _physics_process). A shot sets its own gun's
# cooldown to the stats' cooldown C (int frames; init_base_stats sets attack
# speed to 0 for pets, so only minimum/maximum cooldown effects change it) and the other gun's to C / 2 (int
# division), so with targets in range one shot leaves every C / 2 frames. While
# the player or a pet other than a Catling Gun is close, both cooldowns are
# multiplied by boosted_attack_speed_ratio (0.5 in catling_gun.tscn): one shot
# every ceil(C / 2 x 0.5) frames. The cooldowns count down once per physics
# frame and the gun fires in the same frame it reaches 0, so no extra frame.

const IDPS_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const DPS_MATH := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/weapon_dps/dps_math.gd")
const LABEL := "shared.dps"
const PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const CATLING_BOOST := 0.5
const CATLING_NEAR := "item_dps.near_you_or_pets"


# The line for one effect, or "" when the effect fires nothing on a timer.
static func get_line(effect, player_index: int) -> String:
	if is_catling(effect):
		return catling_line(effect, player_index)
	if not applies(effect):
		return ""
	var now = projectile_stats(effect, player_index)
	var dps: float = hit_dps(effect, now)
	if dps <= 0.0:
		return ""
	var base: float = hit_dps(effect, projectile_stats(effect, -1))
	var text: String = DPS_MATH.against(dps, base)
	var burn: float = burn_dps(effect, now, player_index)
	if burn > 0.0:
		text += " (+" + DPS_MATH.format(burn) + IDPS_TXT.t("item_dps.burn")
	return PALETTE.qpl_wrap(PALETTE.QPL_LABEL, IDPS_TXT.t(LABEL)) + ": " + text


static func applies(effect) -> bool:
	if effect == null or not effect is ProjectileEffect:
		return false
	return effect.cooldown > 0 and effect.value > 0 and effect.weapon_stats != null


# The stats each projectile gets, as on_alien_eyes_timeout builds them. A
# player index outside the run gives the unmodified stats.
static func projectile_stats(effect, player_index: int):
	if not _valid_player(player_index):
		return effect.weapon_stats
	return WeaponService.init_ranged_stats(effect.weapon_stats, player_index, true)


# Damage per second of all the item's projectiles together, each counted as
# hitting once: count x damage x crit factor / cooldown seconds.
static func hit_dps(effect, stats) -> float:
	if stats == null:
		return 0.0
	var damage := float(stats.damage)
	if damage <= 0.0:
		return 0.0
	var crit: float = DPS_MATH.crit_factor(stats.crit_chance, stats.crit_damage)
	return effect.value * damage * crit / float(effect.cooldown)


# Burning on one target: the ring sends one projectile its way per volley.
static func burn_dps(effect, stats, player_index: int) -> float:
	if stats == null or not _valid_player(player_index):
		return 0.0
	return DPS_MATH.burn_dps(stats.burning_data, float(effect.cooldown), 1, player_index)


static func _valid_player(player_index: int) -> bool:
	return player_index >= 0 and player_index < RunData.get_player_count()


static func is_catling(effect) -> bool:
	return effect != null and effect is CatlingGunEffect and effect.weapon_stats != null


# The pet's stats as catling_gun.gd builds them. A player index outside the run
# gives the unmodified stats.
static func catling_stats(effect, player_index: int):
	if not _valid_player(player_index):
		return effect.weapon_stats
	var args = WeaponServiceInitStatsArgs.new()
	return WeaponService.init_ranged_pet_stats(effect.weapon_stats, player_index, false, args)


# Frames between two shots, normal or boosted.
static func catling_frames(stats, boosted: bool) -> float:
	var half: int = int(stats.cooldown) / 2
	if boosted:
		return max(1.0, ceil(half * CATLING_BOOST))
	return max(1.0, float(half))


# Damage per second of one Catling Gun, each bullet counted as hitting once.
static func catling_hit_dps(stats, boosted: bool) -> float:
	if stats == null or stats.damage <= 0:
		return 0.0
	var crit: float = DPS_MATH.crit_factor(stats.crit_chance, stats.crit_damage)
	var shots: int = int(max(1, stats.nb_projectiles))
	return float(stats.damage) * shots * crit * 60.0 / catling_frames(stats, boosted)


static func catling_burn_dps(stats, boosted: bool, player_index: int) -> float:
	if stats == null or not _valid_player(player_index):
		return 0.0
	var seconds: float = catling_frames(stats, boosted) / 60.0
	return DPS_MATH.burn_dps(stats.burning_data, seconds, int(max(1, stats.nb_projectiles)), player_index)


# "DPS: 22.2 / 42.9 near you or pets", each figure coloured against the
# unmodified pet; burn as "(+N / +M burn)".
static func catling_line(effect, player_index: int) -> String:
	var now = catling_stats(effect, player_index)
	var base = catling_stats(effect, -1)
	var normal: float = catling_hit_dps(now, false)
	if normal <= 0.0:
		return ""
	var boosted: float = catling_hit_dps(now, true)
	var text: String = (
		DPS_MATH.against(normal, catling_hit_dps(base, false))
		+ " / "
		+ DPS_MATH.against(boosted, catling_hit_dps(base, true))
		+ " "
		+ IDPS_TXT.t(CATLING_NEAR)
	)
	var burn: float = catling_burn_dps(now, false, player_index)
	if burn > 0.0:
		var burn_boosted: float = catling_burn_dps(now, true, player_index)
		text += " (+" + DPS_MATH.format(burn) + " / +" + DPS_MATH.format(burn_boosted) + IDPS_TXT.t("item_dps.burn")
	return PALETTE.qpl_wrap(PALETTE.QPL_LABEL, IDPS_TXT.t(LABEL)) + ": " + text
