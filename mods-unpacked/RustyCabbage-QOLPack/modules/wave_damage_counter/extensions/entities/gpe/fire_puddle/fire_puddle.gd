extends "res://entities/gpe/fire_puddle/fire_puddle.gd"

# wave_damage_counter: a burn this puddle sets has no source in the game, so
# its ticks count for nothing. When the burn the enemy carries after the
# game's apply_burning is this puddle's (the enemy was not burning, or the
# puddle's burn was at least as strong, unit.gd apply_burning) and still has
# no source, it gets the puddle's stand-in source (gpe_spawner.gd extension,
# fire_puddle_source.gd). A burn set to spread (Snake, Torch) gets it too;
# the stand-in hands the game's empty source back while the burn spreads and
# gives the spread burn its source after (fire_puddle_source.gd).

const WDC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WDC_STATS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/damage_stats.gd")


func _on_body_entered(body):
	if (
		not WDC_SWITCHES.qsw_on("wave_damage_counter")
		or not has_meta(WDC_STATS.FIRE_PUDDLE_META)
		or _is_dying
		or burning_data == null
		or not is_instance_valid(body)
		or not (body is Enemy or body is Neutral)
		or body.get("dead") != false
		or not "_burning" in body
	):
		._on_body_entered(body)
		return
	var source = get_meta(WDC_STATS.FIRE_PUDDLE_META)
	var before = body._burning
	var took_over: bool = before == null or before.damage <= burning_data.damage
	._on_body_entered(body)
	if not took_over or not is_instance_valid(source) or not is_instance_valid(body):
		return
	var burn = body._burning
	if burn == null or is_instance_valid(burn.from):
		return
	burn.from = source
	source.wdc_watch(body)
