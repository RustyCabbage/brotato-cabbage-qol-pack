extends "res://ui/menus/shop/item_description.gd"

# fog_reminder: a character card with Caveman's fog effect ("There is a permanent
# obscuring fog increasing each wave") gets an indented line under it with
# the light diameter ("Ø1707"). Shop: the same lines as the shop's fog reminder
# (next wave). Wave (pause menu): this wave's diameter and the next loss.
# Anywhere else (character select, codex, run history, end of run): the
# diameter at wave 1 and the wave the light runs out with no burns.

const FGL_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const FGL_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const FGL_MATH := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/fog_reminder/fog_math.gd")
const FGL_SYNERGY := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/stat_synergy/synergy_math.gd")
const FGL_LINE_META := "fgl_line"
const FGL_KEY := "fog_of_war_permanent"
const FGL_SHOP_SCENES := ["res://ui/menus/shop/shop.tscn", "res://ui/menus/shop/coop_shop.tscn"]
const FGL_WAVE_SCENE := "res://main.tscn"


func _generate_description_effects(
	player_index, effects: Array, colored: bool = true, activate_tab: bool = true, removed_effects: Array = []
):
	._generate_description_effects(player_index, effects, colored, activate_tab, removed_effects)
	if not FGL_SWITCHES.qsw_on("fog_reminder"):
		return
	fgl_add_line(player_index, effects, removed_effects)


# Adds the light size line under the fog effect's line. Returns its text, or ""
# when the card has no such line.
func fgl_add_line(player_index, effects: Array, removed_effects: Array = []) -> String:
	if item == null or not item is CharacterData:
		return ""
	var anchor = null
	for line in get_effects().get_children():
		if line.is_queued_for_deletion() or not line is EffectLine or line.effect == null:
			continue
		if line.effect in removed_effects or not line.effect in effects:
			continue
		if "key" in line.effect and line.effect.key == FGL_KEY:
			anchor = line
			break
	if anchor == null:
		return ""
	var text: String = fgl_text(player_index)
	# In the label colour, like the other lines the pack adds under effects.
	FGL_SYNERGY.add_indented_line(
		get_effects(), anchor, effect_line, FGL_PALETTE.qpl_wrap(FGL_PALETTE.QPL_LABEL, text), FGL_LINE_META
	)
	return text


# The card's text for where it shows. In a run it reads the player's own
# effect (Caveman's losses leave halves); a player without the fog falls back
# to the general text.
func fgl_text(player_index) -> String:
	var scene: String = fgl_scene()
	var in_shop: bool = scene in FGL_SHOP_SCENES
	if not (in_shop or scene == FGL_WAVE_SCENE):
		return FGL_MATH.card_text()
	if not player_index is int or player_index < 0 or player_index >= RunData.players_data.size():
		return FGL_MATH.card_text()
	var effects: Dictionary = RunData.get_player_effects(player_index)
	var flag = effects.get(Keys.fog_of_war_permanent_hash, 0)
	if not (flag is int and flag != 0):
		return FGL_MATH.card_text()
	var fog := 0.0
	var raw = effects.get(Keys.stat_fog_visibility_hash, 0)
	if raw is int or raw is float:
		fog = float(raw)
	if in_shop:
		return FGL_MATH.tooltip(fog, FGL_MATH.next_wave(), true, RunData.burned_weapon)
	return FGL_MATH.wave_text(fog, RunData.current_wave)


func fgl_scene() -> String:
	if not is_inside_tree():
		var loop = Engine.get_main_loop()
		if not loop is SceneTree or loop.current_scene == null:
			return ""
		return loop.current_scene.filename
	var scene = get_tree().current_scene
	return scene.filename if scene != null else ""
