extends Reference

# no_healing_warning: which effects of the player make healing do nothing,
# and the text of a healing line shown as 0 for them.
# Blockers:
#   - no_heal (Golem): player.gd heal() returns 0 before any healing;
#   - torture (item Torture): player.gd heal() adds HP only when torture is 0
#     or the heal is Torture's own tick, so while torture > 0 every other heal
#     (HP Regeneration, Life Steal, consumables, heal over time) does nothing;
#   - die_in_one_hit (Wounded): any hit that gets through kills;
#   - materials_as_health (Droid): damage comes off materials, not HP.
# HP Regeneration and Life Steal still count while something the player owns
# scales on or reads them (useless_stats.gd is_stat_scaled_on), so they keep
# their number then.

const GUS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/gray_useless_stats/useless_stats.gd")
const CSG := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/character_stat_gains/gain_text.gd")
# Effects read by name through useless_stats.gd (no_heal and torture are read
# by their Keys hashes in is_blocked()).
const BLOCKERS := ["die_in_one_hit", "materials_as_health"]
const PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const CLOSE := "[/color]"


# True when the effect is a healing gain (value above 0) that is not a line a
# mutation removed. Only the effect scripts gray_useless_stats judges count
# (get_stat_key: plain effects with their conditional forms, "+X for every Y").
static func is_heal_gain(effect, removed_effects: Array = []) -> bool:
	if effect == null or not effect is Effect or effect in removed_effects:
		return false
	if not GUS.get_stat_key(effect) in GUS.HEAL_KEYS:
		return false
	var value = effect.value
	if (typeof(value) == TYPE_INT or typeof(value) == TYPE_REAL) and value <= 0:
		return false
	return true


# The healing keys among the effects' gains, each once.
static func heal_keys(effects: Array, removed_effects: Array = []) -> Array:
	var keys := []
	for effect in effects:
		if is_heal_gain(effect, removed_effects) and not effect.key in keys:
			keys.append(effect.key)
	return keys


# True when the player has an effect that blocks all healing.
static func is_blocked(player_index: int) -> bool:
	if not GUS.is_player_valid(player_index):
		return false
	if RunData.get_player_effect_bool(Keys.no_heal_hash, player_index):
		return true
	if RunData.get_player_effect(Keys.torture_hash, player_index) > 0:
		return true
	var all: Dictionary = RunData.get_player_effects(player_index)
	for blocker in BLOCKERS:
		if GUS._effect_on(all, blocker):
			return true
	return false


# True when the healing key does nothing for the player: healing is blocked and
# nothing the player owns scales on the stat.
static func is_key_blocked(key: String, player_index: int) -> bool:
	if not key in GUS.HEAL_KEYS or not is_blocked(player_index):
		return false
	return not (key in GUS.SCALABLE_HEAL_KEYS and GUS.is_stat_scaled_on(key, player_index))


# The effect's line with its number replaced by 0, all in gray: "+3 HP
# Regeneration" reads "+0 HP Regeneration". A "+X for every Y" line, whose
# other numbers say what the stat gives now, and a line whose number is not
# found are only grayed. line_text is the line's text as it stands: a line that
# is only grayed keeps it, so a change another fix made first (fossil_synergy's
# bracket) stays whichever runs last. A plain line is rebuilt from the effect,
# so that its number is the one found and zeroed.
static func zero_text(effect, player_index: int, line_text := "") -> String:
	var text: String = GUS.strip_colors(effect.get_text(player_index, false))
	if text == "" or text == "[EMPTY]":
		return ""
	if effect.get_script() != Effect:
		var current: String = GUS.strip_colors(line_text)
		if current != "" and current != "[EMPTY]":
			text = current
	# effect_line.gd already appends a coloured " MOD" to a ModularEffect line.
	if effect is ModularEffect and not text.ends_with(" MOD"):
		text += " MOD"
	if effect.get_script() != Effect:
		return "[color=" + PALETTE.QPL_NOTE + "]" + text + CLOSE
	var key_text: String = effect.key if effect.text_key.length() == 0 else effect.text_key
	var needs_op: bool = Text.get_args_needing_operator(key_text.to_lower()).has(0)
	var needs_percent: bool = Text.get_args_needing_percent(key_text.to_lower()).has(0)
	var old: String = Text.get_value(str(effect.get_applied_value(player_index)), needs_op, needs_percent)
	var at: int = CSG.find_number(text, old)
	if at >= 0:
		text = text.left(at) + Text.get_value("0", needs_op, needs_percent) + text.substr(at + old.length())
	return "[color=" + PALETTE.QPL_NOTE + "]" + text + CLOSE


# A weapon's stats text with its Life Steal line (label_text, translated) set
# to 0% and grayed. Returns the text unchanged when no line has that label.
static func zero_weapon_lifesteal(text: String, label_text: String) -> String:
	var lines: Array = Array(text.split("\n"))
	var regex := RegEx.new()
	if regex.compile("[+-]?[0-9]+(\\.[0-9]+)?%") != OK:
		return text
	var changed := false
	for i in lines.size():
		var plain: String = GUS.strip_colors(lines[i])
		if not plain.begins_with(label_text):
			continue
		var rest: String = plain.substr(label_text.length())
		var found = regex.search(rest)
		if found == null:
			continue
		rest = rest.left(found.get_start()) + "0%" + rest.substr(found.get_end())
		lines[i] = "[color=" + PALETTE.QPL_NOTE + "]" + label_text + rest + CLOSE
		changed = true
	if not changed:
		return text
	return PoolStringArray(lines).join("\n")
