extends "res://ui/menus/shop/item_description.gd"

# no_healing_warning: while healing does nothing for the player shown (no_heal,
# torture, die_in_one_hit, materials_as_health), an item, weapon or upgrade's
# healing lines show 0 in gray ("+3 HP Regeneration" reads "+0 HP
# Regeneration"), and so does a weapon's Life Steal stats line. Rules in
# heal_block.gd. Character cards, the codex and lines removed by a mutation are
# left alone.

const NHW_SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")
const NHW_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const NHW_RULES := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/no_healing_warning/heal_block.gd")


func set_item(item_data: ItemParentData, player_index: int, item_count := 1) -> void:
	.set_item(item_data, player_index, item_count)
	if not NHW_SWITCHES.qsw_on("no_healing_warning"):
		return
	nhw_zero_weapon_stats(item_data, player_index)


func _generate_description_effects(
	player_index, effects: Array, colored: bool = true, activate_tab: bool = true, removed_effects: Array = []
):
	._generate_description_effects(player_index, effects, colored, activate_tab, removed_effects)
	if not NHW_SWITCHES.qsw_on("no_healing_warning"):
		return
	nhw_update(player_index, effects, removed_effects)


# Shows the blocked healing lines among the ones just generated as 0. Returns
# how many changed.
func nhw_update(player_index, effects: Array, removed_effects: Array = []) -> int:
	if not nhw_applies(player_index) or not NHW_RULES.is_blocked(player_index):
		return 0
	var container = get_effects()
	if container == null:
		return 0
	var changed := 0
	for line in container.get_children():
		if line.is_queued_for_deletion() or not line is EffectLine or line.text_descr == null:
			continue
		var effect = line.effect
		if effect == null or not effect in effects or not NHW_RULES.is_heal_gain(effect, removed_effects):
			continue
		if not NHW_RULES.is_key_blocked(effect.key, player_index):
			continue
		var text: String = NHW_RULES.zero_text(effect, player_index, line.text_descr.bbcode_text)
		if text == "":
			continue
		line.text_descr.bbcode_text = text
		if line.effect_icon != null:
			line.effect_icon.modulate = NHW_RULES.GUS.ICON_MODULATE
		changed += 1
	return changed


# A weapon's Life Steal stats line reads 0% while life steal does nothing.
func nhw_zero_weapon_stats(item_data, player_index) -> void:
	if not item_data is WeaponData or not nhw_applies(player_index):
		return
	if not NHW_RULES.is_key_blocked("stat_lifesteal", player_index):
		return
	var label = get_weapon_stats()
	if label == null or label.bbcode_text == "":
		return
	label.bbcode_text = NHW_RULES.zero_weapon_lifesteal(label.bbcode_text, tr("LIFESTEAL"))


func nhw_applies(player_index) -> bool:
	if typeof(player_index) != TYPE_INT or not NHW_RULES.GUS.is_player_valid(player_index):
		return false
	if item == null or item is CharacterData:
		return false
	return not nhw_in_codex()


# The codex shows items for player 0 even mid-run; its pages stay vanilla.
func nhw_in_codex() -> bool:
	return NHW_SCREEN.qsc_in_codex(self)
