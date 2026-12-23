extends "res://ui/menus/shop/item_description.gd"

# character_wave_stats: in a character's description, a gray indented line
# under each per-wave stat line with the run's total so far:
#   -3 Harvesting at the end of each wave
#     This run: -12 Harvesting

const CWS_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const CWS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CWS_STATS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/character_wave_stats/wave_stats.gd")
const CWS_SYNERGY := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/stat_synergy/synergy_math.gd")
const CWS_LINE_META := "cws_line"


func _generate_description_effects(
	player_index, effects: Array, colored: bool = true, activate_tab: bool = true, removed_effects: Array = []
):
	._generate_description_effects(player_index, effects, colored, activate_tab, removed_effects)
	if not CWS_SWITCHES.qsw_on("character_wave_stats"):
		return
	cws_add_lines(player_index, effects)


# Adds the lines and returns their texts.
func cws_add_lines(player_index, effects: Array) -> Array:
	if item == null or not item is CharacterData:
		return []
	if not player_index is int or player_index < 0 or player_index >= RunData.get_player_count():
		return []
	# The game's line for each effect (EffectLine.effect), so lines other fixes
	# add do not shift the place.
	var by_effect := {}
	for line in get_effects().get_children():
		if line is EffectLine and not line.is_queued_for_deletion() and line.effect != null:
			if not by_effect.has(line.effect):
				by_effect[line.effect] = line
	var texts := []
	for effect in effects:
		if effect is EffectOption or not by_effect.has(effect):
			continue
		var text: String = CWS_STATS.cws_text(effect, player_index)
		if text == "":
			continue
		texts.append(text)
		CWS_SYNERGY.add_indented_line(
			get_effects(),
			by_effect[effect],
			effect_line,
			CWS_PALETTE.qpl_wrap(CWS_PALETTE.QPL_LABEL, text),
			CWS_LINE_META
		)
	return texts
