extends Reference

# stat_synergy: what an item's stat lines add through "+X for every Y <stat>"
# effects. Static only; no state.
#
# GainStatForEveryStatEffect (Bloody Hand: +2% Damage for every 1 Life Steal;
# Lucky Coin, Power Generator, Stone Skin, Strange Book, Pearl, Esty's Couch,
# Retromation's Hoodie, Coil, and character effects such as Knight, Speedy,
# Hunter, Chunky, Generalist, Dwarf, Diver, Romantic) pushes
# [key_hash, value, stat_scaled_hash, nb_stat_scaled, perm_stats_only] into the
# player's stat_links. LinkedStats.reset_player grants
# int(value * (scaled / nb_stat_scaled)) of the key, scaled being
# RunData.get_stat(stat), plus TempStats.get_stat(stat) when not
# perm_stats_only. Linked amounts never feed other links (LinkedStats reads
# RunData and TempStats only), so there is no chain to follow.
#
# An item line "+x <stat>" raises RunData.get_stat(stat) by x times the
# character's gain factor (RunData.get_stat_gain). Each link on that stat then
# gives int(v * with / n) - int(v * without / n), with and without being the
# scaled amount with and without the item's lines: for an item the player owns,
# without = now - d, and its own links are left out (the game's [+N] on them
# already shows their amount); for one in the shop, an item box or a level-up,
# with = now + d, and its own links count too (buying a second Bloody Hand
# adds its link as well as its Life Steal). LinkedStats.get_stat applies
# the gain factor of the linked stat, so amounts are shown after it.
#
# A linked stat with a cap (Shackles and Handcuffs cap speed and max HP,
# characters cap dodge or crit chance) counts only up to it: the game reads
# min(stat, cap) (Utils.get_capped_stat), so an amount over the cap is cut to
# what still fits, and one wholly over it is left out. The scaled stat itself
# is read uncapped (LinkedStats uses RunData.get_stat), so links reading max HP
# keep counting past Handcuffs' cap.
#
# Fossil counts are left to fossil_synergy; item counts are handled by
# count_synergy below; the other non-stat scales (materials, structures,
# enemies, missing health) are never raised by an item's plain stat line.

const SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")
const FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const CLOSE := "[/color]"
const INDENT := 24  # px, how far a synergy line sits right of its stat line
# stat_scaled values LinkedStats counts in other ways than a stat.
const NOT_STATS := [
	"materials",
	"structure",
	"pet",
	"stat_pet",
	"burning_enemy",
	"living_enemy",
	"living_tree",
	"percent_player_missing_health",
	"different_item",
	"common_item",
	"legendary_item",
	"duplicate_item",
	"free_weapon_slots",
	"fossil_count",
]
# Item-count scales count_synergy handles (plus "item_<id>").
const COUNT_SCALES := ["common_item", "legendary_item", "different_item", "duplicate_item"]
# Utils.get_capped_stat: stat -> its cap effect.
const CAP_KEYS := {
	"stat_dodge": "dodge_cap",
	"stat_crit_chance": "crit_chance_cap",
	"stat_speed": "speed_cap",
	"stat_max_hp": "hp_cap",
	"stat_curse": "curse_cap",
}


# A player of the current run (shared/screen.gd).
static func is_player_valid(player_index) -> bool:
	return SCREEN.qsc_player_valid(player_index)


# Whether the item a description shows is one the player owns. Shop pools hold
# the same resource the player bought (ItemService pools are shallow copies),
# so the item being in the inventory is not enough: a shop card or an item box
# showing the same item is not owned. Item pop-ups know what they are attached
# to: an InventoryElement for an owned item, a shop card's button otherwise.
static func is_owned_in(description: Node, item, player_index: int) -> bool:
	var node: Node = description.get_parent() if description != null else null
	while node != null:
		if node is ItemPopup:
			return node.get("_attachment") is InventoryElement
		if node is ShopItem:
			return false
		var script = node.get_script()
		if script != null:
			var path: String = script.resource_path
			# Item boxes and level-ups (upgrades_ui_*, upgrade_ui).
			if path.find("upgrades_ui") >= 0 or path.find("upgrade_ui") >= 0:
				return false
		node = node.get_parent()
	return is_owned(item, player_index)


static func is_owned(item, player_index: int) -> bool:
	if not is_player_valid(player_index):
		return false
	if RunData.get_player_items_ref(player_index).has(item):
		return true
	return RunData.get_player_weapons_ref(player_index).has(item)


# Whether an effect is a plain stat line the game sums into the player's stats.
static func is_stat_line(e) -> bool:
	if e == null or not e is Effect or e.get_script() != Effect:
		return false
	if e.key == "" or e.custom_key != "" or e.custom_args.size() > 0:
		return false
	if e.storage_method != Effect.StorageMethod.SUM:
		return false
	return not e.key in NOT_STATS and not e.key.begins_with("item_")


# {stat hash: raw amount} the item's plain stat lines add.
static func item_stat_amounts(item, player_index: int, removed: Array = []) -> Dictionary:
	var out := {}
	if item == null or not "effects" in item:
		return out
	for e in item.effects:
		if e in removed or not is_stat_line(e):
			continue
		var value = e.get_applied_value(player_index)
		if typeof(value) != TYPE_INT and typeof(value) != TYPE_REAL:
			continue
		var h: int = Keys.generate_hash(e.key)
		out[h] = out.get(h, 0.0) + float(value)
	return out


static func link_of(e) -> Array:
	return [Keys.generate_hash(e.key), e.value, Keys.generate_hash(e.stat_scaled), e.nb_stat_scaled, e.perm_stats_only]


# The item's own "for every <stat>" effects, as stat_links entries.
static func own_links(item, removed: Array = []) -> Array:
	var links := []
	if item == null or not "effects" in item:
		return links
	for e in item.effects:
		if e is GainStatForEveryStatEffect and not e in removed:
			links.append(link_of(e))
	return links


static func gain_factor(key: String, player_index: int) -> float:
	var gain = RunData.get_player_effects(player_index).get(Keys.generate_hash("gain_" + key), 0)
	if typeof(gain) != TYPE_INT and typeof(gain) != TYPE_REAL:
		return 1.0
	return 1.0 + gain / 100.0


# What LinkedStats counts for the stat now.
static func scaled_now(stat_hash: int, perm_only: bool, player_index: int) -> float:
	var now: float = RunData.get_stat(stat_hash, player_index)
	if not perm_only:
		now += TempStats.get_stat(stat_hash, player_index)
	return now


static func bonus(value, scaled: float, nb) -> int:
	if nb == 0:
		return 0
	return int(value * (scaled / nb))


# [[linked stat key, amount], ...] the item adds through the player's links,
# one entry per linked stat in the order first met, zero amounts left out.
# only_stat: a stat hash to count only the item's lines for that stat, or 0
# for all of them. Each link reads one stat, so per-stat amounts add up.
# extra: {stat hash: raw amount} the item adds on top of its lines (Snowball's
# gains, see equipped_gains), counted after only_stat.
static func synergy(
	item, player_index: int, owned: bool, removed: Array = [], only_stat: int = 0, extra: Dictionary = {}
) -> Array:
	var out := []
	if not is_player_valid(player_index):
		return out
	var raw: Dictionary = item_stat_amounts(item, player_index, removed)
	var all_raw: Dictionary = raw.duplicate()
	if only_stat != 0:
		raw = {only_stat: raw[only_stat]} if raw.has(only_stat) else {}
	for h in extra:
		raw[h] = raw.get(h, 0.0) + extra[h]
		all_raw[h] = all_raw.get(h, 0.0) + extra[h]
	if raw.empty():
		return out
	var effects: Dictionary = RunData.get_player_effects(player_index)
	var links: Array = effects.get(Keys.stat_links_hash, []).duplicate()
	# An owned item's own links already show their amount in the game's
	# bracket; leave them out. A new copy adds its links, so count them.
	for own in own_links(item, removed):
		if owned:
			links.erase(own)
		else:
			links.append(own)
	# LinkedStats caches the scaled amount per stat, so the first link on a
	# stat decides whether TempStats is added for every later one.
	var now_cache := {}
	var keys := []
	var amounts := {}
	for link in links:
		if typeof(link) != TYPE_ARRAY or link.size() < 5 or not raw.has(link[2]):
			continue
		var source: String = Keys.hash_to_string.get(link[2], "")
		if source == "" or source in NOT_STATS or source.begins_with("item_"):
			continue
		# LinkedStats skips a scale the player's effects do not hold.
		if not effects.has(link[2]):
			continue
		var d: float = raw[link[2]] * gain_factor(source, player_index)
		if not now_cache.has(link[2]):
			now_cache[link[2]] = scaled_now(link[2], link[4], player_index)
		var now: float = now_cache[link[2]]
		var with: float = now if owned else now + d
		var without: float = now - d if owned else now
		var gain: int = bonus(link[1], with, link[3]) - bonus(link[1], without, link[3])
		if gain == 0:
			continue
		var key: String = Keys.hash_to_string.get(link[0], "")
		if key == "":
			continue
		if not amounts.has(key):
			keys.append(key)
			amounts[key] = 0.0
		amounts[key] += gain * gain_factor(key, player_index)
	for key in keys:
		var amount: float = amounts[key]
		var cap = stat_cap(key, player_index)
		if cap != null:
			var h: int = Keys.generate_hash(key)
			var now: float = Utils.get_stat(h, player_index)
			# Offered: the item's own lines for the stat go in first.
			var base: float = now - amount if owned else now + all_raw.get(h, 0.0) * gain_factor(key, player_index)
			amount = capped_amount(amount, base, cap)
		if abs(amount) >= 0.005:
			out.append([key, amount])
	return out


# The stat's cap for the player, or null when it has none.
static func stat_cap(key: String, player_index: int):
	if not CAP_KEYS.has(key) or not is_player_valid(player_index):
		return null
	var cap = RunData.get_player_effects(player_index).get(Keys.generate_hash(CAP_KEYS[key]), null)
	if typeof(cap) != TYPE_INT and typeof(cap) != TYPE_REAL:
		return null
	return float(cap)


# The part of amount that counts once the stat is capped, base being the stat
# before amount is added: min(base + amount, cap) - min(base, cap).
static func capped_amount(amount: float, base: float, cap: float) -> float:
	return min(base + amount, cap) - min(base, cap)


# A number with at most two decimals and no trailing zeros: 9, 0.75, -1.5.
static func format_number(value: float) -> String:
	return FIGURES.qfg_dec(value, 2)


# "+20% Damage, +1 Engineering", amounts in the game's sign colours; "" when
# there is nothing. Shown indented under the stat line it comes from.
static func line_text(gains: Array) -> String:
	if gains.empty():
		return ""
	var parts := []
	for g in gains:
		var name: String = TranslationServer.translate(g[0].to_upper())
		var color: String = ProgressData.settings.color_positive if g[1] > 0 else ProgressData.settings.color_negative
		var number: String = ("+" if g[1] > 0 else "") + format_number(g[1])
		parts.append("[color=#" + color + "]" + number + CLOSE + ("" if name.begins_with("%") else " ") + name)
	return PoolStringArray(parts).join(", ")


# Left margin that puts a line's text one step right of the anchor's text: the
# anchor's icon (when shown) and the row's separation, plus INDENT scaled like
# the icon by the game's font size setting.
static func indent_for(anchor) -> int:
	var scale: float = ProgressData.settings.font_size if "font_size" in ProgressData.settings else 1.0
	var x := int(INDENT * scale)
	if anchor != null and anchor.effect_icon != null and anchor.effect_icon.visible:
		x += int(anchor.effect_icon.rect_min_size.x) + 4  # HBoxContainer separation
	return x


# Adds an EffectLine showing text right under anchor, indented. Returns the
# line. The caller passes a live anchor: without one an unlabelled line would
# read as part of whatever line is last.
static func add_indented_line(container: Node, anchor, scene: PackedScene, text: String, meta: String) -> Node:
	var line = scene.instance()
	line.set_meta(meta, true)
	container.add_child(line)
	line._display_special_text(text, null)
	line.add_constant_override("margin_left", indent_for(anchor))
	container.move_child(line, anchor.get_index() + 1)
	return line


# Item counts: "+X for every common item" (Fairy, King, Renegade), "for every
# legendary item" (Fairy, King), "for every different item" and "for every
# duplicate item" (Curious), and "for every <item>". LinkedStats counts these
# in RunData.get_nb_different_items_of_tier (different my_id among the
# player's items of the tier, character items and Tumor left out),
# get_duplicate_items_count (items less different ids) and get_nb_item. An
# item adds to those counts by itself, so it gets a line of its own with each
# source named: Fairy owned, a tier 1 item not yet held shows
# "+1 HP Regeneration (Fairy)"; a second copy of a held item adds nothing to
# a "different" count. Weapons are not items here.


# How many the player's items count for a count scale, items being a list of
# item resources.
static func item_count(source: String, items: Array) -> int:
	if source == "duplicate_item":
		var seen := {}
		var dups := 0
		for it in items:
			if seen.has(it.my_id_hash):
				dups += 1
			seen[it.my_id_hash] = true
		return dups
	if source.begins_with("item_"):
		var n := 0
		for it in items:
			if it.my_id == source:
				n += 1
		return n
	var tier := -1
	if source == "common_item":
		tier = Tier.COMMON
	elif source == "legendary_item":
		tier = Tier.LEGENDARY
	var ids := {}
	for it in items:
		if tier != -1 and it.tier != tier:
			continue
		if it.my_id.begins_with("character_") or it.my_id == "item_tumor":
			continue
		ids[it.my_id_hash] = true
	return ids.size()


static func is_count_scale(source: String) -> bool:
	return source in COUNT_SCALES or source.begins_with("item_")


# [[linked stat key, amount, source name], ...] the item adds by counting
# towards the player's item-count links, zero amounts left out.
static func count_synergy(item, player_index: int, owned: bool, removed: Array = []) -> Array:
	var out := []
	# Only inventory items count: not weapons, level-up upgrades or characters.
	# UpgradeData extends ItemData, so it is ruled out by name.
	if not is_player_valid(player_index) or not item is ItemData or item is CharacterData or item is UpgradeData:
		return out
	var held: Array = RunData.get_player_items_ref(player_index)
	var with: Array = held.duplicate()
	var without: Array = held.duplicate()
	if owned:
		without.erase(item)
	else:
		with.append(item)
	var effects: Dictionary = RunData.get_player_effects(player_index)
	var links := []  # [link, source name]
	for link in effects.get(Keys.stat_links_hash, []):
		links.append([link, ""])
	for own in own_links(item, removed):
		var i := _find_link(links, own)
		if owned and i >= 0:
			links.remove(i)
		elif not owned:
			links.append([own, tr_name(item)])
	var keys := []
	var amounts := {}
	for entry in links:
		var link = entry[0]
		if typeof(link) != TYPE_ARRAY or link.size() < 5:
			continue
		var source: String = Keys.hash_to_string.get(link[2], "")
		if not is_count_scale(source):
			continue
		var gain: int = bonus(link[1], item_count(source, with), link[3])
		gain -= bonus(link[1], item_count(source, without), link[3])
		var key: String = Keys.hash_to_string.get(link[0], "")
		if gain == 0 or key == "":
			continue
		var name: String = entry[1] if entry[1] != "" else link_source_name(link, player_index)
		var id: String = key + "\n" + name
		if not amounts.has(id):
			keys.append(id)
			amounts[id] = 0.0
		amounts[id] += gain * gain_factor(key, player_index)
	# A capped stat: sources go in one after another, so together they never
	# show more than the room under the cap. Owned: the base is the stat less
	# every source's amount; offered: the stat plus the item's own lines.
	var bases := {}
	for id in keys:
		var parts: PoolStringArray = id.split("\n")
		var key: String = parts[0]
		var amount: float = amounts[id]
		var cap = stat_cap(key, player_index)
		if cap != null:
			var h: int = Keys.generate_hash(key)
			if not bases.has(key):
				var now: float = Utils.get_stat(h, player_index)
				if owned:
					for other in keys:
						if other.split("\n")[0] == key:
							now -= amounts[other]
				else:
					now += item_stat_amounts(item, player_index, removed).get(h, 0.0) * gain_factor(key, player_index)
				bases[key] = now
			var base: float = bases[key]
			bases[key] = base + amount
			amount = capped_amount(amount, base, cap)
		if abs(amount) >= 0.005:
			out.append([key, amount, parts[1]])
	return out


static func _find_link(links: Array, link: Array) -> int:
	for i in links.size():
		if links[i][0] == link:
			return i
	return -1


static func tr_name(item) -> String:
	return TranslationServer.translate(item.name) if "name" in item else ""


# The name of the owned item whose effect is this link, else the character's
# (character effects such as Renegade's may not sit in the items list).
static func link_source_name(link: Array, player_index: int) -> String:
	for it in RunData.get_player_items_ref(player_index):
		for e in it.effects:
			if e is GainStatForEveryStatEffect and link_of(e) == link:
				return tr_name(it)
	var character = RunData.get_player_character(player_index)
	return tr_name(character) if character != null else ""


# "+1 HP Regeneration, -2 Max HP": one amount per stat, sources added up;
# "" when there is nothing. Shown indented under the item's last line, as
# fossil_synergy shows its line.
static func count_line_text(gains: Array) -> String:
	var keys := []
	var amounts := {}
	for g in gains:
		if not amounts.has(g[0]):
			keys.append(g[0])
			amounts[g[0]] = 0.0
		amounts[g[0]] += g[1]
	var merged := []
	for key in keys:
		if abs(amounts[key]) >= 0.005:
			merged.append([key, amounts[key]])
	return line_text(merged)


# Snowball: "+1 Elemental Damage for every equipped item with Elemental
# Damage" is a DoubleKeyValueEffect stored under
# gain_stat_for_equipped_item_with_stat as [gain hash, value, item stat hash,
# value2]. RunData.apply_item_effects, for an ItemData that is not an
# UpgradeData, adds value to the gain stat for every effect whose stat key it
# raises (each plain "+x <item stat>" line, x > 0). The gain stays when the
# item is sold, so only an item not yet owned gets it. Returns {gain stat
# hash: raw amount} for the item's lines of only_stat (0: all lines).
static func equipped_gains(item, player_index: int, owned: bool, removed: Array = [], only_stat: int = 0) -> Dictionary:
	var out := {}
	if owned or not is_player_valid(player_index):
		return out
	if not item is ItemData or item is UpgradeData or item is CharacterData:
		return out
	var effects: Dictionary = RunData.get_player_effects(player_index)
	var links = effects.get(Keys.generate_hash("gain_stat_for_equipped_item_with_stat"), [])
	if typeof(links) != TYPE_ARRAY or links.empty():
		return out
	for e in item.effects:
		if e in removed or not is_stat_line(e):
			continue
		var value = e.get_applied_value(player_index)
		if (typeof(value) != TYPE_INT and typeof(value) != TYPE_REAL) or value <= 0:
			continue
		var h: int = Keys.generate_hash(e.key)
		if only_stat != 0 and h != only_stat:
			continue
		for link in links:
			if typeof(link) != TYPE_ARRAY or link.size() < 3 or int(link[2]) != h:
				continue
			out[int(link[0])] = out.get(int(link[0]), 0.0) + float(link[1])
	return out


# [[stat key, amount], ...] shown under the item's stat line for stat_hash:
# Snowball's gains first (after the gain factor and any cap), then what the
# player's "for every" links gain from the line and those gains; one entry per
# stat.
static func stat_line_gains(item, player_index: int, owned: bool, removed: Array, stat_hash: int) -> Array:
	var extra: Dictionary = equipped_gains(item, player_index, owned, removed, stat_hash)
	var keys := []
	var amounts := {}
	var all_raw: Dictionary = item_stat_amounts(item, player_index, removed)
	for h in extra:
		var key: String = Keys.hash_to_string.get(h, "")
		if key == "":
			continue
		var amount: float = extra[h] * gain_factor(key, player_index)
		var cap = stat_cap(key, player_index)
		if cap != null:
			var base: float = Utils.get_stat(h, player_index) + all_raw.get(h, 0.0) * gain_factor(key, player_index)
			amount = capped_amount(amount, base, cap)
		if abs(amount) < 0.005:
			continue
		keys.append(key)
		amounts[key] = amount
	for g in synergy(item, player_index, owned, removed, stat_hash, extra):
		if not amounts.has(g[0]):
			keys.append(g[0])
			amounts[g[0]] = 0.0
		amounts[g[0]] += g[1]
	var out := []
	for key in keys:
		out.append([key, amounts[key]])
	return out
