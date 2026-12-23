extends Reference

# Text for the two stat choices of a mechanized item or weapon (Primal Dread
# DLC). Vanilla labels each choice with the stat's icon and "+N" only. This
# adds what the player has now and what they would have after taking it, as
# the stats page would show them: "+3 (10 → 13)", or on two lines in a
# smaller font where space is short (shop cards, co-op item boxes, the
# weapon Upgrade popup).
#
# A chosen option becomes a ModularEffect, a plain stat addition, so the
# stats page value goes from get_stat to get_stat + value x the player's gain
# for that stat (RunData.get_stat multiplies the stored value by it). The
# stats page truncates to an int and, for a capped stat over its cap, adds
# the cap; the after value does the same, as ", max cap" ("(55 → 70, max
# 60)"): in the pack's text " | " marks a base value only.

const ARROW := " → "
const COMPACT_ARROW := "→"
# Compact text uses at most this font (the 21 px one vanilla gives the co-op
# shop card's choices), so two lines fit where one large "+N" did.
const COMPACT_FONT := preload("res://resources/fonts/actual/base/font_smallest_text.tres")
const MCS_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const GAIN_TEXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/character_stat_gains/gain_text.gd")


# The two EffectOption effects of item, in the order vanilla gives them to
# its buttons, or [] when it has fewer than two.
static func get_options(item) -> Array:
	var options := []
	if item == null or not ("effects" in item):
		return options
	for effect in item.effects:
		if effect is EffectOption:
			options.append(effect)
			if options.size() == 2:
				break
	return options if options.size() == 2 else []


# The cap the stats page shows after a stat value, or -1 when it shows none.
static func get_cap(key_hash: int, value: float, player_index: int) -> int:
	var cap := -1.0
	match key_hash:
		Keys.stat_dodge_hash:
			cap = RunData.get_player_effect(Keys.dodge_cap_hash, player_index)
			if not (cap < value or cap < 60):
				return -1
		Keys.stat_max_hp_hash:
			cap = RunData.get_player_effect(Keys.hp_cap_hash, player_index)
		Keys.stat_speed_hash:
			cap = RunData.get_player_effect(Keys.speed_cap_hash, player_index)
		Keys.stat_crit_chance_hash:
			cap = RunData.get_player_effect(Keys.crit_chance_cap_hash, player_index)
		_:
			return -1
	if key_hash != Keys.stat_dodge_hash and cap >= Utils.LARGE_NUMBER:
		return -1
	return int(cap)


# [now, after] as floats, before truncation. For an item not owned yet (a
# shop card or an item box) item is that item: taking it also applies its own
# plain effects on the same stat, so they count too. For the Upgrade of an
# owned weapon pass null: its effects are already in the player's stats.
static func get_values(option, player_index: int, item = null) -> Array:
	var key_hash: int = option.key_hash
	var now: float = Utils.get_stat(key_hash, player_index)
	var added: float = option.get_applied_value(player_index)
	if item != null:
		for effect in item.effects:
			if effect == null or effect is EffectOption or effect.key_hash != key_hash:
				continue
			# A mechanized item keeps its base item's effects, whatever their
			# script: only a plain effect or an earlier choice (ModularEffect)
			# adds its value to the stat as it is. A scaled one (a stat per
			# other stat, a conditional gain) is left out.
			if not (effect is ModularEffect or _is_plain_effect(effect)):
				continue
			if effect.storage_method == Effect.StorageMethod.SUM:
				added += effect.get_applied_value(player_index)
	return [now, now + added * RunData.get_stat_gain(key_hash, player_index)]


static func _is_plain_effect(effect) -> bool:
	var script = effect.get_script()
	return script != null and script.resource_path == "res://items/global/effect.gd"


# The choice's own "+N". With character_stat_gains on, when the character
# gains more or less of the stat, or a cap cuts it, the amount it really adds
# comes first and the option's number after a bar, as item lines show it:
# Cyborg's +3 Ranged Damage reads "+9 | +3". A button label has one colour,
# so the bar alone marks the base. Compact text, where space is short, shows
# the real amount alone ("+9"), so the button keeps about its vanilla width.
# values: get_values for the option; cap: get_cap, -1 for none.
static func get_amount_text(option, player_index: int, values: Array, cap: int, compact := false) -> String:
	var base := "+" + str(option.value)
	if not SWITCHES.qsw_on("character_stat_gains"):
		return base
	var gain: float = RunData.get_stat_gain(option.key_hash, player_index)
	var real: float = option.get_applied_value(player_index) * gain
	if cap >= 0 and real > 0.0:
		var after: float = values[1]
		var before: float = after - real
		real = min(after, cap) - min(before, cap)
	if abs(real - option.get_applied_value(player_index)) < 0.0001:
		return base
	var shown: String = GAIN_TEXT.format_number(real)
	if real >= 0.0:
		shown = "+" + shown
	return shown if compact else shown + " | " + base


# One line, "+3 (10 → 13)", or compact where space is short: two lines, "+3"
# over "10→13", where a capped stat shows both values capped instead of
# ", max cap".
# stack_large: compact text with a value of 100 or more takes three lines,
# "+5" over "150" over "→155", for the solo shop card, which is too narrow
# for two such buttons side by side.
static func get_text(option, player_index: int, compact := false, item = null, stack_large := false) -> String:
	var values := get_values(option, player_index, item)
	var now: int = int(values[0])
	var after: int = int(values[1])
	var cap := get_cap(option.key_hash, values[1], player_index)
	var amount := get_amount_text(option, player_index, values, cap, compact)
	if compact:
		if cap >= 0:
			now = int(min(now, cap))
			after = int(min(after, cap))
		if stack_large and (abs(now) >= 100 or abs(after) >= 100):
			return "%s\n%d\n%s%d" % [amount, now, COMPACT_ARROW, after]
		return "%s\n%d%s%d" % [amount, now, COMPACT_ARROW, after]
	var after_text := str(after)
	if cap >= 0:
		after_text += MCS_TXT.t("meca_choice_stats.max") % str(cap)
	return "%s (%d%s%s)" % [amount, now, ARROW, after_text]


# Sets both buttons' text for item; does nothing unless item has two options.
# owned: item is the preview of an owned weapon's next mechanization.
# Only the text (and, for compact text, its centring and a smaller font when
# the button's is larger) changes: vanilla keeps the icons and the selection.
# Returns true when a text changed.
static func relabel(
	item, button_0, button_1, player_index: int, compact := false, owned := false, stack_large := false
) -> bool:
	var options := get_options(item)
	if options.empty() or button_0 == null or button_1 == null:
		return false
	if player_index < 0 or player_index >= RunData.get_player_count():
		return false
	var changed := false
	var buttons := [button_0, button_1]
	for i in 2:
		var text := get_text(options[i], player_index, compact, null if owned else item, stack_large)
		if buttons[i]._label.text != text:
			buttons[i].set_text(text)
			if compact:
				var label: Label = buttons[i]._label
				label.align = Label.ALIGN_CENTER
				if label.get_font("font").get_height() > COMPACT_FONT.get_height():
					label.add_font_override("font", COMPACT_FONT)
			changed = true
	return changed
