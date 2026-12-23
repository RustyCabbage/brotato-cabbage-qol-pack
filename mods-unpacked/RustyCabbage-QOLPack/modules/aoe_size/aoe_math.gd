extends Reference

# aoe_size: the area figures and the tooltip line, with no node state, so the
# smoke checks can call them directly.

const AOE_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
# Hitbox radius of projectiles/explosion.tscn at scale 1.
const EXPLOSION_RADIUS := 147.34
# fire_puddle.tscn: CircleShape2D radius 40 under a root scaled (1, 0.7).
const PUDDLE_RADIUS := 40.0
const PUDDLE_SQUASH := 0.7
# GPESpawner.FIRE_PUDDLE_SCALE x 2: burning-death puddles (main.gd).
const BURNING_DEATH_SIZE := 1.6
# player_explosion.gd: fire explosions leave a puddle at 2 x the explosion's scale.
const FIRE_EXPLOSION_FACTOR := 2.0
const PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
# The text shows diameters (twice the radii above), in range units. The
# English game font has Ø but no ellipse or diameter sign; its × draws as a
# dot-sized mark, so a plain x stands in.
const SYMBOL := "Ø"
const TIMES := "x"


# The line for one effect, or "" when the effect has no area.
static func get_line(effect, player_index: int) -> String:
	if effect == null:
		return ""
	var boom = inner_explosion(effect)
	if boom != null:
		var now: float = explosion_radius(boom.scale, explosion_size(player_index))
		var base: float = explosion_radius(boom.scale, 0.0)
		return _format(_value(2.0 * now, 2.0 * base))
	if effect is FirePuddleOnHitEffect:
		return _puddle_line(effect.puddle_scale.x, player_index)
	if effect.key_hash == Keys.fire_puddle_on_burning_death_hash:
		return _puddle_line(BURNING_DEATH_SIZE, player_index)
	if effect.key_hash == Keys.fire_trail_hash and "puddle_scale" in effect:
		return _puddle_line(effect.puddle_scale.x, player_index)
	if effect.key_hash == Keys.fire_explosion_hash:
		# The puddle follows each explosion's own scale; show it for a scale 1
		# explosion, with the player's explosion size.
		var size: float = FIRE_EXPLOSION_FACTOR * explosion_scale(1.0, explosion_size(player_index))
		var now: float = puddle_radius(size, puddle_size(player_index))
		var base: float = puddle_radius(FIRE_EXPLOSION_FACTOR, 0.0)
		var value: String = _value(2.0 * now, 2.0 * base, PUDDLE_SQUASH)
		return _format(value + PALETTE.qpl_wrap(PALETTE.QPL_LABEL, AOE_TXT.t("aoe_size.puddle_standard_explosion")))
	return ""


# The explosion an effect sets off: the effect itself, or the one carried by
# what it spawns (Landmines, Screwdriver and Bot-o-mine landmines, Rocket
# Turret shots, Bonk Dog, Carbon Bow landmines). Null when there is none.
static func inner_explosion(effect, depth: int = 0):
	if effect == null or depth > 2:
		return null
	if effect is ExplodingEffect:
		return effect if effect.explosion_scene != null else null
	if effect is StructureEffect and not effect.effects.empty():
		return inner_explosion(effect.effects[0], depth + 1)
	for field in ["landmine_effect_stat", "explosion_effect", "structure_effect"]:
		if field in effect:
			var found = inner_explosion(effect.get(field), depth + 1)
			if found != null:
				return found
	return null


static func explosion_scale(scale: float, size_stat: float) -> float:
	return max(0.1, scale * (1.0 + size_stat / 100.0))


static func explosion_radius(scale: float, size_stat: float) -> float:
	return EXPLOSION_RADIUS * explosion_scale(scale, size_stat)


# Widest radius of a puddle of the given size; it is PUDDLE_SQUASH as tall.
static func puddle_radius(size: float, size_stat: float) -> float:
	return PUDDLE_RADIUS * size * max(0.1, 1.0 + size_stat / 100.0)


static func explosion_size(player_index: int) -> float:
	if not _valid_player(player_index):
		return 0.0
	return float(Utils.get_stat(Keys.explosion_size_hash, player_index))


static func puddle_size(player_index: int) -> float:
	if not _valid_player(player_index):
		return 0.0
	return float(Utils.get_stat(Keys.fire_puddle_size_hash, player_index))


static func _valid_player(player_index: int) -> bool:
	return player_index >= 0 and player_index < RunData.get_player_count()


static func _puddle_line(size: float, player_index: int) -> String:
	var now: float = puddle_radius(size, puddle_size(player_index))
	var base: float = puddle_radius(size, 0.0)
	return _format(_value(2.0 * now, 2.0 * base, PUDDLE_SQUASH))


# Coloured like the Range line: green or red against the unmodified size, with
# the unmodified size in gray after " | " when the printed sizes differ.
static func _value(now: float, base: float, squash: float = 0.0) -> String:
	var now_text: String = _size_text(now, squash)
	var base_text: String = _size_text(base, squash)
	var text: String = FIGURES.qfg_against(now, base, now_text, base_text)
	if now_text != base_text:
		text += " " + PALETTE.qpl_wrap(PALETTE.QPL_NOTE, "| " + base_text)
	return text


# "354", or "224x157" for an oval squash times as tall as it is wide.
static func _size_text(width: float, squash: float) -> String:
	var text := str(int(round(width)))
	if squash > 0.0:
		text += TIMES + str(int(round(width * squash)))
	return text


# "(Ø354)", or "(Ø224x157)" for an oval fire pool (width x height).
static func _format(value: String) -> String:
	return PALETTE.qpl_wrap(PALETTE.QPL_LABEL, "(" + SYMBOL) + value + PALETTE.qpl_wrap(PALETTE.QPL_LABEL, ")")
