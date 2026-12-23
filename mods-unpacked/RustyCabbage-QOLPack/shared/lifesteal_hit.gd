extends "res://effect_behaviors/enemy_effect_behavior.gd"

# lifesteal_sources: on each enemy while the fix is on. on_hurt runs at the
# start of every hit on the enemy (unit.gd hurt_area_entered_deferred), and
# the hit ends with the hitbox's hit_something signal, which makes the weapon,
# projectile or pet roll its life steal, so the hit noted here is the one the
# roll belongs to (lifesteal_source.gd).

const LSS_SOURCE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/lifesteal_source.gd")


func should_add_on_spawn() -> bool:
	return LSS_SOURCE.lss_on() and LSS_SOURCE.lss_any_lifesteal()


func on_moved(_delta_position: Vector2) -> void:
	pass


func on_hurt(hitbox: Hitbox) -> void:
	var from = hitbox.from if is_instance_valid(hitbox.from) else null
	if from == null or from.get("player_index") == null:
		return
	LSS_SOURCE.lss_record(int(from.player_index), hitbox)
