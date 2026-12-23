extends "res://ui/menus/shop/item_description.gd"

# fossil_synergy: an item that counts as a fossil gets an indented line, under
# its fossil line, listing what the player's other fossils gain from it
# ("+1 Armor, +3% Speed").
# For an item the player does not own yet (shop, item box), the bracket on its
# own "for every fossil" line shows the amount once bought, counting itself.
# Rules in fossil_math.gd. Character cards, the codex and lines removed by a
# mutation are left alone.

const FSY_SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")
const FSY_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const FSY_MATH := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/fossil_synergy/fossil_math.gd")
const FSY_LINE_META := "fsy_line"


func _generate_description_effects(
	player_index, effects: Array, colored: bool = true, activate_tab: bool = true, removed_effects: Array = []
):
	._generate_description_effects(player_index, effects, colored, activate_tab, removed_effects)
	if not FSY_SWITCHES.qsw_on("fossil_synergy"):
		return
	fsy_update(player_index, effects, removed_effects)


# Adds the indented synergy line and fixes the own bracket. Returns the line's text, or
# "" when nothing was added.
func fsy_update(player_index, effects: Array, removed_effects: Array = []) -> String:
	if not fsy_applies(player_index) or effects != item.effects:
		return ""
	if FSY_MATH.item_fossil_count(item, removed_effects) == 0:
		return ""
	if not FSY_MATH.is_owned(item, player_index):
		fsy_fix_own_brackets(player_index, removed_effects)
	var text: String = FSY_MATH.line_text(FSY_MATH.synergy(item, player_index, removed_effects))
	if text == "":
		return ""
	var container = get_effects()
	var anchor = fsy_anchor(removed_effects)
	# Without a fossil line (a mutation removed the own link and the count line
	# is hidden) an unlabelled line would read as part of the last line.
	if anchor == null:
		return ""
	var line = effect_line.instance()
	line.set_meta(FSY_LINE_META, true)
	container.add_child(line)
	line._display_special_text(text, null)
	line.add_constant_override("margin_left", FSY_MATH.indent_for(anchor))
	container.move_child(line, anchor.get_index() + 1)
	container.visible = true
	return text


# The line the synergy goes under: the item's visible "Counts as a fossil"
# line (Fossil Tooth, mutations), else its own "for every fossil" line (the
# eight fossils hide their count line), else null (no line is added).
func fsy_anchor(removed_effects: Array):
	var own: Array = FSY_MATH.own_links(item, removed_effects)
	var fallback = null
	for line in get_effects().get_children():
		if line.is_queued_for_deletion() or not line is EffectLine or line.effect == null:
			continue
		if line.effect in removed_effects:
			continue
		if line.effect.key == FSY_MATH.FOSSIL and not line.effect is GainStatForEveryStatEffect:
			return line
		if fallback == null and line.effect in own:
			fallback = line
	return fallback


func fsy_fix_own_brackets(player_index: int, removed_effects: Array) -> void:
	var own: Array = FSY_MATH.own_links(item, removed_effects)
	if own.empty():
		return
	for line in get_effects().get_children():
		if line.is_queued_for_deletion() or not line is EffectLine or line.text_descr == null:
			continue
		if not line.effect in own:
			continue
		var effect = line.effect
		var key_text: String = (effect.key if effect.text_key.length() == 0 else effect.text_key).to_lower()
		var needs_op: bool = Text.get_args_needing_operator(key_text).has(4)
		var needs_percent: bool = Text.get_args_needing_percent(key_text).has(4)
		var now: int = RunData.get_scaling_bonus(
			effect.value, effect.stat_scaled, effect.nb_stat_scaled, effect.perm_stats_only, player_index
		)
		var after: int = FSY_MATH.own_bonus_after(effect, item, player_index, removed_effects)
		if after == now:
			continue
		var old_text: String = Text.get_value(str(now), needs_op, needs_percent)
		var new_text: String = Text.get_value(str(after), needs_op, needs_percent)
		var text: String = line.text_descr.bbcode_text
		line.text_descr.bbcode_text = FSY_MATH.replace_last_number_before_note(text, old_text, new_text)


func fsy_applies(player_index) -> bool:
	if not FSY_MATH.is_player_valid(player_index):
		return false
	if item == null or item is CharacterData or not item is ItemParentData:
		return false
	return not fsy_in_codex()


func fsy_in_codex() -> bool:
	return FSY_SCREEN.qsc_in_codex(self)
