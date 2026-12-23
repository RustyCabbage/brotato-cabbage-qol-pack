extends "res://ui/menus/shop/item_description.gd"

# gray_useless_stats: in an item or weapon description, lines whose stat does
# nothing for the player's character are grayed (rules in useless_stats.gd),
# and so is a weapon's Life Steal stats line. Character cards, the codex
# (opened from the title screen or the pause menu) and lines removed by a
# mutation stay as they are.

const GUS_SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")
const GUS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const GUS_RULES := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/gray_useless_stats/useless_stats.gd")
const GUS_HEAL_BLOCK := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/no_healing_warning/heal_block.gd")
const GUS_OWNED := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/stat_synergy/synergy_math.gd")


func set_item(item_data: ItemParentData, player_index: int, item_count := 1) -> void:
	.set_item(item_data, player_index, item_count)
	if not GUS_SWITCHES.qsw_on("gray_useless_stats"):
		return
	gus_gray_weapon_stats(item_data, player_index)


func _generate_description_effects(
	player_index, effects: Array, colored: bool = true, activate_tab: bool = true, removed_effects: Array = []
):
	._generate_description_effects(player_index, effects, colored, activate_tab, removed_effects)
	if not GUS_SWITCHES.qsw_on("gray_useless_stats"):
		return
	gus_gray_lines(player_index, effects, removed_effects)


# Grays the useless lines among the ones just generated. Returns how many.
func gus_gray_lines(player_index, effects: Array, removed_effects: Array = []) -> int:
	if not gus_applies(player_index):
		return 0
	var grayed := 0
	# Shop pools hold the very resource the player bought, so a held item's
	# twin on sale is the same instance: ask where the description sits.
	var owned: bool = GUS_OWNED.is_owned_in(self, item, player_index)
	for line in get_effects().get_children():
		if line.is_queued_for_deletion() or not line is EffectLine:
			continue
		var effect = line.effect
		if effect == null or not effect in effects or effect in removed_effects:
			continue
		var verdict: int = GUS_RULES.effect_verdict(effect, player_index, owned, item)
		if verdict == GUS_RULES.COUNTS:
			continue
		# no_healing_warning writes a blocked healing line as 0. ModLoader
		# does not keep the pack's module order on one script, so this line
		# is left to it whichever of the two runs last.
		if (
			GUS_SWITCHES.qsw_on("no_healing_warning")
			and GUS_HEAL_BLOCK.is_heal_gain(effect, removed_effects)
			and GUS_HEAL_BLOCK.is_key_blocked(str(effect.key), player_index)
		):
			continue
		if verdict == GUS_RULES.SCALING_ONLY:
			# Nothing for the character, but something owned reads the stat.
			var names: Array = GUS_RULES.scaling_marks(GUS_RULES.get_stat_key(effect), player_index)
			GUS_RULES.orange_line(line, effect, player_index, names)
		else:
			GUS_RULES.gray_line(line, effect, player_index)
		grayed += 1
	return grayed


# Grays a weapon's Life Steal stats line when life steal does nothing.
func gus_gray_weapon_stats(item_data, player_index: int) -> void:
	if not item_data is WeaponData or not gus_applies(player_index):
		return
	var base_lifesteal := 0.0
	if item_data.stats != null and "lifesteal" in item_data.stats:
		base_lifesteal = float(item_data.stats.lifesteal)
	if not GUS_RULES.is_stat_useless("stat_lifesteal", player_index, 0, false, base_lifesteal):
		return
	var label = get_weapon_stats()
	if label == null or label.bbcode_text == "":
		return
	label.bbcode_text = GUS_RULES.gray_weapon_stat_line(label.bbcode_text, tr("LIFESTEAL"))


func gus_applies(player_index) -> bool:
	if typeof(player_index) != TYPE_INT or not GUS_RULES.is_player_valid(player_index):
		return false
	if item == null or item is CharacterData:
		return false
	return not gus_in_codex()


# The codex shows items for player 0 even mid-run; its pages stay vanilla.
func gus_in_codex() -> bool:
	return GUS_SCREEN.qsc_in_codex(self)
