extends "res://ui/menus/shop/item_description.gd"

# clash_warning: an item that clashes with the character or a held item gets
# a last line in the negative colour: "Clash:" and the icons of the clashing
# items, e.g. Tardigrade with Bloody Hand held. Rules in clash_rules.gd.
# Character cards and the codex are left alone.

const CLW_SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")
const CLW_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CLW_RULES := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/clash_warning/clash_rules.gd")
const CLW_LINE_META := "clw_line"


func _generate_description_effects(
	player_index, effects: Array, colored: bool = true, activate_tab: bool = true, removed_effects: Array = []
):
	._generate_description_effects(player_index, effects, colored, activate_tab, removed_effects)
	if not CLW_SWITCHES.qsw_on("clash_warning"):
		return
	clw_update(player_index, effects, removed_effects)


# Adds the warning lines at the end; returns their plain texts.
func clw_update(player_index, effects: Array, removed_effects: Array = []) -> Array:
	if not clw_applies(player_index) or effects != item.effects:
		return []
	var texts: Array = CLW_RULES.lines(item, player_index, removed_effects)
	if texts.empty():
		return texts
	var container = get_effects()
	for text in texts:
		var line = effect_line.instance()
		line.set_meta(CLW_LINE_META, true)
		container.add_child(line)
		line._display_special_text(CLW_RULES.colored(text), null)
	container.visible = true
	return texts


func clw_applies(player_index) -> bool:
	if not CLW_RULES.is_player_valid(player_index):
		return false
	if item == null or item is CharacterData or not item is ItemParentData:
		return false
	return not CLW_SCREEN.qsc_in_codex(self)
