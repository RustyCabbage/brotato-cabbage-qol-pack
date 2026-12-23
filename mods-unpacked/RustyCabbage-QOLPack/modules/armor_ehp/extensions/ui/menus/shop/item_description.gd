extends "res://ui/menus/shop/item_description.gd"

# armor_ehp: in an item or upgrade description, a plain Armor or Dodge line ends with
# the effective HP it adds at the player's current Max HP and Armor:
# "+1 Armor (+2.6 EHP)", and so does a "+1 Armor for every <X>" line, for the
# Armor its bracket gives (rules in ehp_math.gd); Dodge lines the same way, at
# the current Armor, none past the dodge cap. An item with two or more Armor,
# Dodge or Max HP lines (Leather Vest, Medal) also gets a first line with the
# whole item's figure, "EHP 120 → 135" in amber, after dps_gain's DPS line.
# Max HP lines get their own figure too; on an item with no Armor or Dodge
# line only while Armor is not 0 or Dodge is above 0. The
# per-line figures are gray notes, like dps_gain's. An offered
# item counts up from the current stats, an owned one down to the stats
# without it. Character cards, the codex and lines removed by a mutation are
# left alone.

const EHP_SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")
const EHP_ITEM_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const EHP_ITEM_MATH := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/armor_ehp/ehp_math.gd")
const EHP_OWNED := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/stat_synergy/synergy_math.gd")
const EHP_TOTAL_META := "ehp_line"
const EHP_ITEM_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
const EHP_DPS_META := EHP_ITEM_CONTRACTS.QCT_DPG_LINE_META
const EHP_NOTES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/line_notes.gd")


func _generate_description_effects(
	player_index, effects: Array, colored: bool = true, activate_tab: bool = true, removed_effects: Array = []
):
	._generate_description_effects(player_index, effects, colored, activate_tab, removed_effects)
	if not EHP_ITEM_SWITCHES.qsw_on("armor_ehp"):
		return
	ehp_add_gains(player_index, effects, removed_effects)


# Appends the EHP gain to the item's Armor, Dodge and Max HP lines just
# generated, each line alone (a Max HP line on an item with no Armor or Dodge
# line only while Armor is not 0 or Dodge is above 0); with two or more such
# lines, adds the whole item's line too. Returns the texts added.
func ehp_add_gains(player_index, effects: Array, removed_effects: Array = []) -> Array:
	var added := []
	if not ehp_applies(player_index):
		return added
	var owned: bool = EHP_OWNED.is_owned_in(self, item, player_index)
	var amounts := {}
	var stat_lines := []  # [line, key, amount] of Armor, Dodge and Max HP lines
	var defense := false
	for line in get_effects().get_children():
		if line.is_queued_for_deletion() or not line is EffectLine or line.text_descr == null:
			continue
		var effect = line.effect
		if effect == null or not effect in effects or effect in removed_effects:
			continue
		var amount = null
		if EHP_ITEM_MATH.is_ehp_line(effect, EHP_ITEM_MATH.ITEM_KEYS):
			amount = EHP_ITEM_MATH.line_amount(effect, player_index)
		elif EHP_ITEM_MATH.is_scaling_ehp_line(effect, EHP_ITEM_MATH.ITEM_KEYS):
			amount = EHP_ITEM_MATH.scaling_amount(effect, item, player_index, owned, removed_effects)
		# Godot 3 errors on float == null, so test the type.
		if typeof(amount) != TYPE_REAL:
			continue
		amounts[effect.key] = amounts.get(effect.key, 0.0) + amount
		stat_lines.append([line, effect.key, amount])
		if effect.key in EHP_ITEM_MATH.EHP_KEYS:
			defense = true
	# With only Max HP lines and no Armor or Dodge held, "+5 Max HP (+5 EHP)"
	# says nothing new, nor would a whole-item line.
	if not defense and not ehp_defense_held(player_index):
		return added
	for entry in stat_lines:
		var gain = EHP_ITEM_MATH.change_gain({entry[1]: entry[2]}, player_index, owned, item)
		if typeof(gain) != TYPE_REAL:
			continue
		var text: String = EHP_ITEM_MATH.gain_text(gain)
		if text == "":
			continue
		# At its place among other fixes' notes (shared/line_notes.gd order).
		entry[0].text_descr.bbcode_text = EHP_NOTES.qln_insert(
			entry[0].text_descr.bbcode_text, " " + EHP_ITEM_MATH.note(text)
		)
		added.append(text)
	if stat_lines.size() < 2:
		return added
	var total: String = EHP_ITEM_MATH.total_text(EHP_ITEM_MATH.change_pair(amounts, player_index, owned, item))
	if total == "":
		return added
	var container = get_effects()
	var line = effect_line.instance()
	line.set_meta(EHP_TOTAL_META, true)
	container.add_child(line)
	line._display_special_text(EHP_ITEM_MATH.total_color(total), null)
	# First line, or right after dps_gain's DPS line (which moves itself to the
	# top), so the order is the same whichever fix runs first.
	var at := 0
	for child in container.get_children():
		if child.has_meta(EHP_DPS_META) and not child.is_queued_for_deletion():
			at = child.get_index() + 1
	container.move_child(line, at)
	container.visible = true
	added.append(total)
	return added


# Armor other than 0 or Dodge above 0: an HP point is worth more or less than
# one EHP.
func ehp_defense_held(player_index) -> bool:
	if int(Utils.get_stat(Keys.stat_armor_hash, player_index)) != 0:
		return true
	return Utils.get_stat(Keys.stat_dodge_hash, player_index) > 0.0


func ehp_applies(player_index) -> bool:
	if not EHP_OWNED.is_player_valid(player_index):
		return false
	if item == null or item is CharacterData:
		return false
	return not ehp_in_codex()


func ehp_in_codex() -> bool:
	return EHP_SCREEN.qsc_in_codex(self)
