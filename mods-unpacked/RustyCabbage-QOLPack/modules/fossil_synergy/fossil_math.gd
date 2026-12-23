extends Reference

# fossil_synergy: what a fossil adds through the other fossils. Static only.
#
# Primal Dread fossils each have "+X <stat> for every fossil item equipped"
# (GainStatForEveryStatEffect, stat_scaled "fossil_count") and a hidden
# "fossil_count" +1 effect; Fossil Tooth only counts as a fossil, and some
# mutations make an item count as 1 or 2 fossils. The game pushes each
# "for every" effect into the player's stat_links as
# [key_hash, value, stat_scaled_hash, nb_stat_scaled, perm_stats_only] and
# LinkedStats grants int(value * count / nb_stat_scaled), count being
# RunData.get_stat(fossil_count) (RunData.get_scaling_bonus).
#
# So an item that counts as d fossils gives each other fossil's effect
# int(v * with / n) - int(v * without / n), with and without being the count
# with and without the item. For an item the player owns, without = count - d;
# for one in the shop or an item box, with = count + d. Amounts are the raw
# linked stat, as the game's own "[N]" on the fossil line. A linked stat with a
# cap (Shackles, Handcuffs) counts only up to it, as in stat_synergy.

const SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")
const SYN := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/stat_synergy/synergy_math.gd")
const FOSSIL := "fossil_count"
const NOTES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/line_notes.gd")


# A player of the current run (shared/screen.gd).
static func is_player_valid(player_index) -> bool:
	return SCREEN.qsc_player_valid(player_index)


static func fossil_hash() -> int:
	return Keys.generate_hash(FOSSIL)


# How many fossils the item counts as (its plain "fossil_count" effects).
static func item_fossil_count(item, removed: Array = []) -> int:
	if item == null or not "effects" in item:
		return 0
	var count := 0
	for e in item.effects:
		if e == null or not e is Effect or e in removed or e is GainStatForEveryStatEffect:
			continue
		if e.key == FOSSIL:
			count += int(e.value)
	return count


# The item's own "for every fossil" effects.
static func own_links(item, removed: Array = []) -> Array:
	var links := []
	if item == null or not "effects" in item:
		return links
	for e in item.effects:
		if e is GainStatForEveryStatEffect and not e in removed and e.stat_scaled == FOSSIL:
			links.append(e)
	return links


static func is_owned(item, player_index: int) -> bool:
	return RunData.get_player_items_ref(player_index).has(item)


static func fossil_count(player_index: int) -> int:
	return int(RunData.get_stat(fossil_hash(), player_index))


static func link_of(e) -> Array:
	return [Keys.generate_hash(e.key), e.value, fossil_hash(), e.nb_stat_scaled, e.perm_stats_only]


static func bonus(value, count: int, nb) -> int:
	if nb == 0:
		return 0
	return int(value * (float(count) / nb))


# [[stat key, amount], ...] that the player's other fossils gain from the item,
# one entry per stat in the order first met, zero amounts left out.
static func synergy(item, player_index: int, removed: Array = []) -> Array:
	var out := []
	if not is_player_valid(player_index):
		return out
	var d: int = item_fossil_count(item, removed)
	if d == 0:
		return out
	var owned: bool = is_owned(item, player_index)
	var count: int = fossil_count(player_index)
	var count_with: int = count if owned else count + d
	var count_without: int = count - d if owned else count
	var links: Array = RunData.get_player_effects(player_index).get(Keys.stat_links_hash, []).duplicate()
	if owned:
		for e in own_links(item, removed):
			links.erase(link_of(e))
	# Offered: the item's own lines for a capped stat go in before the links.
	var own_lines: Dictionary = {} if owned else SYN.item_stat_amounts(item, player_index, removed)
	var hash_fossil: int = fossil_hash()
	var keys := []
	var amounts := {}
	for link in links:
		if typeof(link) != TYPE_ARRAY or link.size() < 4 or link[2] != hash_fossil:
			continue
		var gain: int = bonus(link[1], count_with, link[3]) - bonus(link[1], count_without, link[3])
		if gain == 0:
			continue
		var key: String = Keys.hash_to_string.get(link[0], "")
		if key == "":
			continue
		if not amounts.has(key):
			keys.append(key)
			amounts[key] = 0
		amounts[key] += gain
	for key in keys:
		var amount: int = cap_raw(key, amounts[key], player_index, owned, own_lines.get(Keys.generate_hash(key), 0.0))
		if amount != 0:
			out.append([key, amount])
	return out


# A raw linked amount cut to what still fits under the stat's cap. The cap
# applies to the stat after the character's gain factor, so the cut is made
# there and turned back into a raw amount.
static func cap_raw(key: String, raw: int, player_index: int, owned: bool, own_raw := 0.0) -> int:
	var cap = SYN.stat_cap(key, player_index)
	if cap == null:
		return raw
	var factor: float = SYN.gain_factor(key, player_index)
	if factor <= 0.0:
		return raw
	var amount: float = raw * factor
	var now: float = Utils.get_stat(Keys.generate_hash(key), player_index)
	var base: float = now - amount if owned else now + own_raw * factor
	return int(round(SYN.capped_amount(amount, base, cap) / factor))


# "+1 Armor, +3% Speed", amounts in the game's sign colours; "" when there is
# nothing. Shown indented under the item's fossil line. The same shape as
# stat_synergy's lines (synergy_math.gd line_text).
static func line_text(gains: Array) -> String:
	return SYN.line_text(gains)


# Left margin under the anchor, as stat_synergy's lines (synergy_math.gd).
static func indent_for(anchor) -> int:
	return SYN.indent_for(anchor)


# The bonus the item's own "for every fossil" effect would give once bought.
static func own_bonus_after(effect, item, player_index: int, removed: Array = []) -> int:
	return bonus(effect.value, fossil_count(player_index) + item_fossil_count(item, removed), effect.nb_stat_scaled)


# text with the last stand-alone old number replaced by new; unchanged when
# old is not found.
static func replace_last_number(text: String, old: String, new: String) -> String:
	var at := -1
	var from := 0
	while true:
		var found: int = text.find(old, from)
		if found < 0:
			break
		var before: String = text.substr(found - 1, 1) if found > 0 else ""
		var next: String = text.substr(found + old.length(), 1)
		if not _is_number_char(before) and not _is_number_char(next) and before != "#":
			at = found
		from = found + 1
	if at < 0:
		return text
	return text.left(at) + new + text.substr(at + old.length())


# replace_last_number on the text before every trailing note (a DPS, EHP and
# HP/s note may all end one line), so a number inside a note is never taken
# for the line's own.
static func replace_last_number_before_note(text: String, old: String, new: String) -> String:
	var cut: int = NOTES.qln_notes_start(text)
	if cut < 0:
		return replace_last_number(text, old, new)
	return replace_last_number(text.left(cut), old, new) + text.substr(cut)


static func _is_number_char(s: String) -> bool:
	return s != "" and (s.is_valid_integer() or s == "." or (s >= "a" and s <= "f") or (s >= "A" and s <= "F"))
