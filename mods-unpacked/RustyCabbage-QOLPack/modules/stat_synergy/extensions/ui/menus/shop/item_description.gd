extends "res://ui/menus/shop/item_description.gd"

# stat_synergy: an item or upgrade whose stat lines raise a stat that one of the
# player's "+X for every Y <stat>" effects reads (Bloody Hand reads Life Steal)
# gets an indented line under that stat line with what those effects gain
# ("+2 Life Steal", then "+4% Damage" indented below it). With Snowball, an
# item not yet owned also shows the Elemental Damage its Elemental Damage
# line brings. An item that counts towards an item-count effect (Fairy: +1 HP
# Regeneration for every tier 1 item) gets a last, indented line with the
# amount. Level-up upgrades are not items and get no count line.
# Rules in synergy_math.gd. Character cards, the codex and lines removed by a
# mutation are left alone.

const SSY_SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")
const SSY_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const SSY_MATH := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/stat_synergy/synergy_math.gd")
const SSY_LINE_META := "ssy_line"
const SSY_COUNT_META := "ssy_count_line"


func _generate_description_effects(
	player_index, effects: Array, colored: bool = true, activate_tab: bool = true, removed_effects: Array = []
):
	._generate_description_effects(player_index, effects, colored, activate_tab, removed_effects)
	if not SSY_SWITCHES.qsw_on("stat_synergy"):
		return
	ssy_update(player_index, effects, removed_effects)


# Adds, under each stat line whose stat a "for every" effect reads, an
# indented line with what those effects gain. Returns the texts added, in
# order of the item's stats.
func ssy_update(player_index, effects: Array, removed_effects: Array = []) -> Array:
	var added := []
	if not ssy_applies(player_index) or effects != item.effects:
		return added
	var owned: bool = SSY_MATH.is_owned_in(self, item, player_index)
	var container = get_effects()
	var anchors := {}  # stat hash -> first live line for that stat
	for line in container.get_children():
		if line.is_queued_for_deletion() or not line is EffectLine or line.effect == null:
			continue
		if line.effect in removed_effects or not SSY_MATH.is_stat_line(line.effect):
			continue
		var h: int = Keys.generate_hash(line.effect.key)
		if not anchors.has(h):
			anchors[h] = line
	for h in SSY_MATH.item_stat_amounts(item, player_index, removed_effects):
		# A stat whose line the game hid has nowhere to put the amount.
		if not anchors.has(h):
			continue
		var text: String = SSY_MATH.line_text(SSY_MATH.stat_line_gains(item, player_index, owned, removed_effects, h))
		if text == "":
			continue
		SSY_MATH.add_indented_line(container, anchors[h], effect_line, text, SSY_LINE_META)
		added.append(text)
	# Item counts (Fairy: +1 HP Regeneration for every tier 1 item): an
	# indented line at the end, indented from the line right above it (a
	# struck-through or tracking line when the item has one).
	var count_text: String = SSY_MATH.count_line_text(
		SSY_MATH.count_synergy(item, player_index, owned, removed_effects)
	)
	if count_text != "":
		var last = null
		for line in container.get_children():
			if line is EffectLine and not line.is_queued_for_deletion():
				last = line
		var line = effect_line.instance()
		line.set_meta(SSY_COUNT_META, true)
		container.add_child(line)
		line._display_special_text(count_text, null)
		line.add_constant_override("margin_left", SSY_MATH.indent_for(last))
		added.append(count_text)
	if not added.empty():
		container.visible = true
	return added


func ssy_applies(player_index) -> bool:
	if not SSY_MATH.is_player_valid(player_index):
		return false
	if item == null or item is CharacterData or not item is ItemParentData:
		return false
	return not ssy_in_codex()


func ssy_in_codex() -> bool:
	return SSY_SCREEN.qsc_in_codex(self)
