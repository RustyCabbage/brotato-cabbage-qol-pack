extends "res://items/global/effect_line.gd"

# aoe_size: effect lines for explosions and fire pools end with the area's
# diameter in range units (the units of a weapon's Range line), for example
# "(Ø354)" or "(Ø224x157)", with the player's explosion size and fire puddle
# size stats included.
#
# Sizes from the game 1.2.0.5 scenes: an explosion's hitbox is a circle of
# radius 147.34 at scale 1 (projectiles/explosion.tscn), scaled by
# max(0.1, scale x (1 + explosion size / 100)) (player_explosion.gd set_area).
# A fire puddle is a circle of radius 40 squashed to 0.7 tall
# (entities/gpe/fire_puddle/fire_puddle.tscn), scaled by its size x
# max(0.1, 1 + fire puddle size / 100) (fire_puddle.gd init).

const AOE_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const AOE_SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")
const AOE_HELPER := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/aoe_size/aoe_math.gd")


func _display_effect(
	player_index: int,
	_effect: Effect,
	colored: bool = true,
	activate_tab: bool = true,
	removed_by_mutation: bool = false
):
	._display_effect(player_index, _effect, colored, activate_tab, removed_by_mutation)
	if not AOE_SWITCHES.qsw_on("aoe_size"):
		return
	# A removed effect no longer applies, and vanilla strikes its text through
	# by measuring it as one paragraph.
	if removed_by_mutation or is_queued_for_deletion() or text_descr == null:
		return
	# In the Codex outside a run: base figures, no player part
	# (shared/screen.gd).
	var line: String = AOE_HELPER.get_line(_effect, AOE_SCREEN.qsc_player(self, player_index))
	if line != "":
		text_descr.bbcode_text = aoe_insert(text_descr.bbcode_text, line)


# At the end of the effect's first line, before any line another module
# (structure_dps, tree_spawn_rate) appended after a line break.
func aoe_insert(text: String, size: String) -> String:
	var at: int = text.find("\n")
	if at < 0:
		return text + " " + size
	return text.substr(0, at) + " " + size + text.substr(at)


func aoe_get_line(effect_res, player_index: int) -> String:
	return AOE_HELPER.get_line(effect_res, player_index)
