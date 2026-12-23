extends Reference

# structure_pierce: piercing and bounce lines for a turret an item or weapon
# spawns, with no node state, so the smoke checks can call it directly.
#
# Game 1.2.0.6: WeaponService.init_structure_stats runs
# _set_common_ranged_stats, which adds the player's piercing and bounce
# effects (Sharp Bullet, Bandana, Ricochet, Renegade) and % Piercing / Bounce
# Damage to a structure's stats; Turret._spawn_projectile fires
# player_projectile with those stats, which pierces and bounces as a weapon's
# projectile does. Vanilla turret texts show neither. The lines reuse the
# weapon tooltip's own text (RangedWeaponStats.get_piercing_text and
# get_bouncing_text), coloured against the unmodified turret.

const SDPS_MATH := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/structure_dps/turret_dps.gd")


# The lines for one effect, each starting with a line break, or "" when the
# turret neither pierces nor bounces, or spawns nothing that shoots.
static func get_lines(effect, player_index: int) -> String:
	var now = SDPS_MATH.turret_stats(effect, player_index)
	if now == null or not now is RangedWeaponStats:
		return ""
	# The Builder Turret copies a weapon, so it has no base of its own: its
	# figures stay white.
	var base = now
	if effect.get_id() != "builder_turret":
		var unmodified = SDPS_MATH.turret_stats(effect, -1)
		if unmodified is RangedWeaponStats:
			base = unmodified
	var text := ""
	# Every Flame Turret hit deals 1 damage and goes through all enemies
	# (piercing 99), so a piercing line says nothing there.
	if not effect.is_burning:
		text += now.get_piercing_text(base)
	text += now.get_bouncing_text(base)
	return text
