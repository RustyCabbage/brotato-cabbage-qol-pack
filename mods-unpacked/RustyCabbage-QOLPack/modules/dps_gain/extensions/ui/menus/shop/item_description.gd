extends "res://ui/menus/shop/item_description.gd"

# dps_gain: in an item or level-up description, how the item's stat lines
# change the player's total DPS (all held weapons, turrets and item
# projectiles; rules in dps_total.gd). Parts (option dps_gain_parts):
# "total", a first line "DPS 142 → 159 (+12%)" in amber for all the stat lines
# together; "per_line", each stat line that changes it ends with
# "(+17 DPS, +12%)". Units (option dps_gain_units): value, percent or both.
# The total line is left out when it would repeat the one line's figure. An
# offered item counts up from the current stats, an owned one down to the
# stats without it. A weapon's stat lines (Mechanize "MOD" lines too) get
# per-line figures but no total line (its own DPS line is there). A
# character's lines count down from the player's own character (in-game
# character panel); character select cards and the codex are left alone. A
# % Damage line whose change rounds to nothing says "(0 DPS)": the game
# rounds weapon damage to whole numbers, so small % lines often move nothing.

const DPG_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const DPG_SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")
const DPG_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const DPG_TOTAL := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/dps_gain/dps_total.gd")
const DPG_ITEM_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
const DPG_LINE_META := DPG_ITEM_CONTRACTS.QCT_DPG_LINE_META
const DPG_NOTES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/line_notes.gd")


func _generate_description_effects(
	player_index, effects: Array, colored: bool = true, activate_tab: bool = true, removed_effects: Array = []
):
	._generate_description_effects(player_index, effects, colored, activate_tab, removed_effects)
	if not DPG_SWITCHES.qsw_on("dps_gain"):
		return
	dpg_update(player_index, effects, removed_effects)


# Adds the figures; returns [total line text or "", [line suffixes added]].
func dpg_update(player_index, effects: Array, removed_effects: Array = []) -> Array:
	var result := ["", []]
	if not dpg_applies(player_index) or effects != item.effects:
		return result
	var parts: Array = DPG_TOTAL.parts()
	var units: String = DPG_TOTAL.units()
	var owned: bool = DPG_TOTAL.SYN.is_owned_in(self, item, player_index)
	if item is CharacterData:
		owned = RunData.get_player_character(player_index) == item
	var live := []
	for effect in effects:
		if not effect in removed_effects and DPG_TOTAL.can_apply(effect, player_index):
			live.append(effect)
	if live.empty():
		return result
	var now: float = DPG_TOTAL.total(player_index)
	if now < 0.0:
		return result
	var per_line: bool = DPG_TOTAL.PER_LINE in parts
	var changed := 0
	if per_line:
		for line in get_effects().get_children():
			if line.is_queued_for_deletion() or not line is EffectLine or line.text_descr == null:
				continue
			if line.effect == null or not line.effect in live:
				continue
			var one: Array = DPG_TOTAL.change([line.effect], player_index, owned, now)
			# An offered weapon scaling line (Nail: +20% Engineering scaling)
			# is measured on top of the item's other lines (its +Engineering),
			# as the player would have them. An owned one already is.
			if not owned and DPG_TOTAL.is_scaling(line.effect) and live.size() > 1:
				one = dpg_on_top(line.effect, live, player_index, now)
			var suffix: String = DPG_TOTAL.line_text(one, units)
			if suffix == "" and one.size() == 2 and now > 0.0 and line.effect.key == "stat_percent_damage":
				suffix = DPG_TOTAL.zero_text(units)
			elif suffix != "":
				changed += 1
			if suffix == "":
				continue
			line.text_descr.bbcode_text = dpg_with_suffix(line.text_descr.bbcode_text, dpg_gray(suffix))
			result[1].append(suffix)
	# A weapon's own DPS line is its total.
	if not DPG_TOTAL.TOTAL in parts or item is WeaponData:
		return result
	var pair: Array = DPG_TOTAL.change(live, player_index, owned, now)
	var text: String = DPG_TOTAL.total_text(pair, units)
	# One changed line already shows the same figure.
	if text == "" or (per_line and changed == 1):
		return result
	var container = get_effects()
	var line = effect_line.instance()
	line.set_meta(DPG_LINE_META, true)
	container.add_child(line)
	line._display_special_text(dpg_amber(text), null)
	# First line, so the place does not depend on which other fix adds lines
	# at the end first.
	container.move_child(line, 0)
	container.visible = true
	result[0] = text
	return result


# [DPS with the item's other lines, DPS with all of them], or [] when
# unknown: the change one offered line brings on top of the rest of the item.
func dpg_on_top(effect, live: Array, player_index, now: float) -> Array:
	var rest := []
	for other in live:
		if other != effect:
			rest.append(other)
	var with_all: Array = DPG_TOTAL.change(live, player_index, false, now)
	var with_rest: Array = DPG_TOTAL.change(rest, player_index, false, now)
	if with_all.size() != 2 or with_rest.size() != 2:
		return []
	return [with_rest[1], with_all[1]]


# The text with " suffix" put first among the notes other fixes appended
# (EHP, HP/s, orange source note; order in shared/line_notes.gd), so the
# result is the same whichever fix runs first.
func dpg_with_suffix(text: String, suffix: String) -> String:
	return DPG_NOTES.qln_insert(text, " " + suffix)


# Figures are notes, in the note gray.
func dpg_gray(text: String) -> String:
	return DPG_PALETTE.qpl_wrap(DPG_PALETTE.QPL_NOTE, text)


# The total line, in the label amber (the colour of the game's own tracking
# lines).
func dpg_amber(text: String) -> String:
	return DPG_PALETTE.qpl_wrap(DPG_PALETTE.QPL_LABEL, text)


func dpg_applies(player_index) -> bool:
	if not DPG_TOTAL.SYN.is_player_valid(player_index):
		return false
	if item == null or not item is ItemParentData:
		return false
	# Character select cards (character_description.gd); the in-game
	# character panel uses a plain ItemDescription.
	if item is CharacterData and dpg_is_select_card():
		return false
	return not DPG_SCREEN.qsc_in_codex(self)


# By script path, not "is CharacterDescription": naming that class here loads
# character_description.gd while this extension is still compiling, so it
# gets a broken base ("Script inherits from native type 'Reference'") and the
# character select cards lose their descriptions (the game can crash there).
func dpg_is_select_card() -> bool:
	var script: Script = get_script()
	while script != null:
		if script.resource_path.ends_with("/character_description.gd"):
			return true
		script = script.get_base_script()
	return false
