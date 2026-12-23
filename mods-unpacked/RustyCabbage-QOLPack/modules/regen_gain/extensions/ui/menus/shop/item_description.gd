extends "res://ui/menus/shop/item_description.gd"

# regen_gain: in an item or upgrade description, a plain HP Regeneration
# line ends with the change it makes to HP per second, in gray like the DPS
# change figures: "+3 HP Regeneration (+0.4 HP/s)". An offered line counts up
# from the current stat, an owned one down to the stat without it. Character
# cards, the codex and lines removed by a mutation are left alone.

const RGN_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const RGN_SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")
const RGN_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const RGN_MATH := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/regen_gain/regen_math.gd")
const RGN_EHP := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/armor_ehp/ehp_math.gd")
const RGN_OWNED := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/stat_synergy/synergy_math.gd")
const RGN_KEYS := ["stat_hp_regeneration"]
const RGN_NOTES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/line_notes.gd")


func _generate_description_effects(
	player_index, effects: Array, colored: bool = true, activate_tab: bool = true, removed_effects: Array = []
):
	._generate_description_effects(player_index, effects, colored, activate_tab, removed_effects)
	if not RGN_SWITCHES.qsw_on("regen_gain"):
		return
	rgn_add_rates(player_index, effects, removed_effects)


# Appends the HP/s change to the HP Regeneration lines just generated.
# Returns the texts added.
func rgn_add_rates(player_index, effects: Array, removed_effects: Array = []) -> Array:
	var added := []
	if not rgn_applies(player_index):
		return added
	var owned: bool = RGN_OWNED.is_owned_in(self, item, player_index)
	# The stat as a float (raw sum times the gain modifier: Chunky, Bull, Time
	# Shifter), cut to a whole number only after the change, as player.gd
	# set_hp_regen_timer_value does (`as int`, toward 0).
	var now: float = Utils.get_stat(Keys.stat_hp_regeneration_hash, player_index)
	for line in get_effects().get_children():
		if line.is_queued_for_deletion() or not line is EffectLine or line.text_descr == null:
			continue
		var effect = line.effect
		if effect == null or not effect in effects or effect in removed_effects:
			continue
		if not RGN_EHP.is_ehp_line(effect, RGN_KEYS):
			continue
		var amount = RGN_EHP.line_amount(effect, player_index)
		# Godot 3 errors on float == null, so test the type.
		if typeof(amount) != TYPE_REAL:
			continue
		var without: int = int(now - amount) if owned else int(now)
		var with_line: int = int(now) if owned else int(now + amount)
		var text: String = RGN_MATH.change_text(RGN_MATH.per_second(with_line) - RGN_MATH.per_second(without))
		if text == "":
			continue
		# At its place among other fixes' notes (shared/line_notes.gd order).
		var note: String = " " + RGN_PALETTE.qpl_wrap(RGN_PALETTE.QPL_NOTE, text)
		line.text_descr.bbcode_text = RGN_NOTES.qln_insert(line.text_descr.bbcode_text, note)
		added.append(text)
	return added


func rgn_applies(player_index) -> bool:
	if not RGN_OWNED.is_player_valid(player_index):
		return false
	if item == null or item is CharacterData:
		return false
	if not RGN_MATH.stat_counts(player_index):
		return false
	return not rgn_in_codex()


func rgn_in_codex() -> bool:
	return RGN_SCREEN.qsc_in_codex(self)
