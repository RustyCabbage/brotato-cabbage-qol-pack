extends "res://ui/menus/shop/item_description.gd"

# character_stat_gains: in an item or weapon description, a stat line whose
# stat the player's character gains more or less of shows the real amount,
# with the item's own number in gray after it (rules in gain_text.gd).
# Character cards, the codex (it shows items for player 0, even mid-run) and
# lines removed by a mutation stay as they are.

const CSG_SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")
const CSG_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CSG_TEXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/character_stat_gains/gain_text.gd")
const CSG_OWNED := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/stat_synergy/synergy_math.gd")


func _generate_description_effects(
	player_index, effects: Array, colored: bool = true, activate_tab: bool = true, removed_effects: Array = []
):
	._generate_description_effects(player_index, effects, colored, activate_tab, removed_effects)
	if not CSG_SWITCHES.qsw_on("character_stat_gains"):
		return
	csg_scale_lines(player_index, effects, removed_effects)


# Rewrites the lines just generated. Returns how many changed.
func csg_scale_lines(player_index, effects: Array, removed_effects: Array = []) -> int:
	if not csg_applies(player_index):
		return 0
	var changed := 0
	# A capped stat counts only up to its cap, judged without an owned line.
	var owned: bool = CSG_OWNED.is_owned_in(self, item, player_index)
	for line in get_effects().get_children():
		if line.is_queued_for_deletion() or not line is EffectLine or line.text_descr == null:
			continue
		var effect = line.effect
		if effect == null or not effect in effects or effect in removed_effects:
			continue
		var text: String = line.text_descr.bbcode_text
		var scaled: String = CSG_TEXT.scale_text(text, effect, player_index, owned, item)
		if scaled != text:
			line.text_descr.bbcode_text = scaled
			changed += 1
	return changed


func csg_applies(player_index) -> bool:
	if not CSG_TEXT.is_player_valid(player_index):
		return false
	if item == null or item is CharacterData:
		return false
	return not csg_in_codex()


func csg_in_codex() -> bool:
	return CSG_SCREEN.qsc_in_codex(self)
