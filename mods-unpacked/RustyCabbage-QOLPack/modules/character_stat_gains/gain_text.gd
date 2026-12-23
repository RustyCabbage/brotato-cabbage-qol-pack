extends Reference

# character_stat_gains: rewrites the number on an effect line so it shows what
# the stat really gains for the player's character. Static only; no state.
#
# Some characters change how much of a stat they get ("+200% Ranged Damage
# gains" for Cyborg, "+25% Max HP gains" for Chunky, "-75% Damage gains" for
# Builder). The game stores the raw stat and multiplies it when read:
# RunData.get_stat, TempStats.get_stat and LinkedStats all return
# raw x (1 + gain / 100), where gain is the player's "gain_<stat>" effect.
# So an item's "+3" adds 3 x that factor, and the line is shown as
# "+9 | +3": the real amount, then the item's own number in gray, as weapon
# tooltips show a changed value and its base.
#
# Only plain effects (effect.gd, and the Mechanize ModularEffect, which adds
# no code to it) whose first argument is the effect's value are
# rewritten: the plain stat lines, and the forms that add the same stat later
# through RunData.add_stat or TempStats.add_stat (at the end of the wave, on
# level up, on hit, while not moving, while in a puddle, while at max HP from
# consumables), plus "+X <stat> every N seconds" (TempStatsPerIntervalEffect,
# Wisdom: Player adds the value through TempStats.add_stat, so the gain factor
# applies). Other effect scripts use their value for other things.
#
# A plain stat line on a capped stat (dodge, crit chance, speed, max HP; the
# game reads min(stat, cap), Utils.get_capped_stat) shows only the part that
# counts under the cap: min(base + amount, cap) - min(base, cap), base being
# the stat without the line (an owned line is already in it). At 55 Dodge
# with the 60 cap, "+10% Dodge" reads "+5% | +10% Dodge". Gains only: a loss
# keeps its number. An offered item that sets the cap itself (Ghost Outfit's
# dodge_cap 70) is judged with its own cap.

const SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")
const FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const CLOSE := "[/color]"
# custom_key of the plain effects that grant the effect's stat.
const STAT_CUSTOM_KEYS := [
	"",
	"stats_end_of_wave",
	"stats_on_level_up",
	"temp_stats_on_hit",
	"temp_stats_while_not_moving",
	"temp_stats_while_being_in_puddle",
	"temp_consumable_stats_while_max",
]
# custom_key of the DoubleValueEffect lines (value: stat, value2: seconds)
# that grant the stat through TempStats.
const DECAYING_CUSTOM_KEYS := [
	"decaying_stats_on_hit",
	"decaying_stats_on_consumable",
]
# Utils.get_capped_stat: stat -> its cap effect (curse left out: the game
# reads curse through get_max_capped_stat, a different rule).
const CAP_KEYS := {
	"stat_dodge": "dodge_cap",
	"stat_crit_chance": "crit_chance_cap",
	"stat_speed": "speed_cap",
	"stat_max_hp": "hp_cap",
}


# A player of the current run (shared/screen.gd).
static func is_player_valid(player_index) -> bool:
	return SCREEN.qsc_player_valid(player_index)


# The factor the player's character applies to the stat the effect grants, or
# 1.0 when the effect is not rewritten.
static func get_factor(effect, player_index) -> float:
	if effect == null or not effect is Effect:
		return 1.0
	if not is_player_valid(player_index) or effect.key == "":
		return 1.0
	if effect is TempStatsPerIntervalEffect:
		# Its own custom arg (the interval) is not the value; the value is arg 0.
		pass
	elif effect is DoubleValueEffect:
		# Saltwater: value is the stat, value2 the seconds; player.gd adds it
		# through TempStats, which applies the gain factor.
		if not effect.custom_key in DECAYING_CUSTOM_KEYS:
			return 1.0
	elif not is_plain(effect):
		return 1.0
	elif effect.custom_args.size() > 0 or not effect.custom_key in STAT_CUSTOM_KEYS:
		return 1.0
	elif effect.custom_key == "" and effect.storage_method != Effect.StorageMethod.SUM:
		return 1.0
	var effects: Dictionary = RunData.get_player_effects(player_index)
	var gain = effects.get(Keys.generate_hash("gain_" + effect.key), 0)
	if typeof(gain) != TYPE_INT and typeof(gain) != TYPE_REAL:
		return 1.0
	return 1.0 + gain / 100.0


# A plain stat effect: effect.gd itself, or a chosen Mechanize bonus
# (ModularEffect, shown with " MOD"), which is effect.gd with no code of its
# own; the game adds its value to the stat as is. The choices not taken yet
# (EffectOption) are left to meca_choice_stats.
static func is_plain(effect) -> bool:
	var script = effect.get_script()
	return script == Effect or script == ModularEffect


# A number with at most two decimals and no trailing zeros: 9, 0.75, 1.5.
static func format_number(value: float) -> String:
	return FIGURES.qfg_dec(value, 2)


# The line's text with the effect's number replaced by the real amount and the
# original number added in gray after it; the text unchanged when neither the
# gain factor nor a cap changes the amount, or the number is not found.
# owned: the line's item is held, so its amount is already in the stat.
# item: the line's item, whose own cap effects count for an offered line.
# use_cap false leaves caps out (set bonus tiers that are not applied).
static func scale_text(text: String, effect, player_index, owned := false, item = null, use_cap := true) -> String:
	var factor: float = get_factor(effect, player_index)
	if effect == null or not effect is Effect:
		return text
	var value = effect.get_applied_value(player_index)
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_REAL:
		return text
	if value == 0:
		return text
	var real: float = value * factor
	var capped: float = real
	if use_cap:
		capped = cap_amount(effect, player_index, real, owned, item)
	if abs(factor - 1.0) < 0.0001 and abs(capped - real) < 0.0001:
		return text
	real = capped
	var key_text: String = effect.key if effect.text_key.length() == 0 else effect.text_key
	var needs_op: bool = Text.get_args_needing_operator(key_text.to_lower()).has(0)
	var needs_percent: bool = Text.get_args_needing_percent(key_text.to_lower()).has(0)
	var old: String = Text.get_value(str(value), needs_op, needs_percent)
	var at: int = find_number(text, old)
	if at < 0:
		return text
	var shown: String = format_number(real)
	if needs_op and real >= 0.0:
		shown = "+" + shown
	if needs_percent:
		shown += "%"
	var after: int = at + old.length()
	var tail: String = text.substr(after)
	var base: String = " [color=" + PALETTE.QPL_NOTE + "]| " + old + CLOSE
	# Inside a sign colour the gray part goes after the colour's closing tag.
	if tail.begins_with(CLOSE):
		return text.left(at) + shown + CLOSE + base + tail.substr(CLOSE.length())
	return text.left(at) + shown + base + tail


# The part of amount (already times the gain factor) that counts under the
# stat's cap; amount itself for a line that is not a plain line on a capped
# stat, a loss, or when the player has no cap below Utils.LARGE_NUMBER.
static func cap_amount(effect, player_index, amount: float, owned := false, item = null) -> float:
	if amount <= 0.0:
		return amount
	if effect == null or not effect is Effect or not is_plain(effect):
		return amount
	if effect.custom_key != "" or effect.custom_args.size() > 0:
		return amount
	if effect.storage_method != Effect.StorageMethod.SUM or not CAP_KEYS.has(effect.key):
		return amount
	if not is_player_valid(player_index):
		return amount
	var cap = RunData.get_player_effects(player_index).get(Keys.generate_hash(CAP_KEYS[effect.key]), null)
	if typeof(cap) != TYPE_INT and typeof(cap) != TYPE_REAL:
		return amount
	if not owned:
		cap = item_cap(item, CAP_KEYS[effect.key], cap)
	if cap >= Utils.LARGE_NUMBER:
		return amount
	var now: float = Utils.get_stat(Keys.generate_hash(effect.key), player_index)
	var base: float = now - amount if owned else now
	return min(base + amount, cap) - min(base, cap)


# The cap once an offered item's own plain cap effects apply (REPLACE sets it,
# SUM adds to it); cap itself when the item has none.
static func item_cap(item, cap_key: String, cap):
	if item == null or not item is Object or not "effects" in item:
		return cap
	for e in item.effects:
		if e == null or not e is Effect or e.get_script() != Effect or e.key != cap_key:
			continue
		if e.storage_method == Effect.StorageMethod.REPLACE:
			cap = e.value
		elif e.storage_method == Effect.StorageMethod.SUM:
			cap += e.value
	return cap


# Index of number in text where it is not part of a longer number, or -1.
static func find_number(text: String, number: String) -> int:
	var from := 0
	while true:
		var at: int = text.find(number, from)
		if at < 0:
			return -1
		var before: String = text.substr(at - 1, 1) if at > 0 else ""
		var next: String = text.substr(at + number.length(), 1)
		var digit_before: bool = before != "" and (before.is_valid_integer() or before == ".")
		var digit_after: bool = next != "" and (next.is_valid_integer() or next == ".")
		if not digit_before and not digit_after:
			return at
		from = at + 1
	return -1
