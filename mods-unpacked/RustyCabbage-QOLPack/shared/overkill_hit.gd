extends "res://effect_behaviors/enemy_effect_behavior.gd"

# wave_overkill: on each enemy while the fix is on. The enemy's health_updated
# signal comes just before took_damage in the same hit (unit.gd take_damage),
# so the health it held before the killing blow is the one noted before the
# last update (refreshed at the start of each hit and burn tick); took_damage
# carries the blow's full value (overkill.gd).

const WOK := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/overkill.gd")

var _wok_hp := -1
var _wok_before := -1


func should_add_on_spawn() -> bool:
	return WOK.wok_on()


func on_moved(_delta_position: Vector2) -> void:
	pass


# Health just before a hit or burn tick (enemy.gd boost() resets health
# without health_updated).
func on_hurt(_hitbox: Hitbox) -> void:
	if _parent != null:
		_wok_hp = int(_parent.current_stats.health)


# A hit without a hitbox (Cyberball, Riposte) calls no on_hurt; this runs
# before every hit's damage.
func get_bonus_damage(_hitbox: Hitbox, _from_player_index: int) -> int:
	if _parent != null:
		_wok_hp = int(_parent.current_stats.health)
	return 0


func on_burned(_burning_data, _from_player_index: int) -> void:
	if _parent != null:
		_wok_hp = int(_parent.current_stats.health)


func _ready() -> void:
	if _parent == null:
		return
	if _parent.connect("health_updated", self, "_wok_on_health_updated") != OK:
		return
	if _parent.connect("took_damage", self, "_wok_on_took_damage") != OK:
		return


func _wok_on_health_updated(_unit, current_health, max_health) -> void:
	WOK.wok_resolve()
	_wok_before = _wok_hp if _wok_hp >= 0 else int(max_health)
	_wok_hp = int(current_health)


func _wok_on_took_damage(
	unit, value, _knockback, _is_crit, _is_dodge, _is_protected, _armor, args, _hit_type, _one_shot
) -> void:
	if not is_instance_valid(unit):
		return
	# The Brachiosaurus's foot: the whole blow goes on to the body right after
	# this signal, which reads whose burn it was off the foot (wok_target).
	var body = unit.get("dino_mom")
	if body != null:
		if is_instance_valid(body):
			body.set_meta(WOK.FOOT_META, unit.get_instance_id())
		return
	if int(unit.current_stats.health) > 0 or _wok_before < 0:
		return
	WOK.wok_record(unit, int(value), _wok_before, args, _one_shot == true)
	_wok_before = -1
