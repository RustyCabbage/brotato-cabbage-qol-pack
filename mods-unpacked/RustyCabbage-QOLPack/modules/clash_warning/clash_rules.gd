extends Reference

# clash_warning rules: pairs of items (or an item and the character) where one
# undoes the other. HP drain (lose_hp_per_second: Bloody Hand, Blood Donation,
# Magma Boots, Sick) is a take_damage call that cannot be dodged, so its first
# tick each second uses up a hit_protection block (Tardigrade) before any enemy
# hit does (player.gd get_damage_value). Effects that need full health when a
# consumable is picked up (consumable_stats_while_max: Extra Stomach, Farmer,
# Glutton; temp_consumable_stats_while_max: Penguin) are checked before the
# consumable heals (main.gd on_consumable_picked_up), and the drain keeps the
# player below max between regeneration ticks. Crystal's attack speed per
# second (temp_stats_per_interval with reset_on_hit) is taken away by any hit
# that does damage, the drain tick included, so it never builds up.

const SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")
const CLW_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const DRAIN := "drain"
const BLOCK := "block"
const AT_MAX := "at_max"
const RESET := "reset"
const DRAIN_KEY := "lose_hp_per_second"
const BLOCK_KEY := "hit_protection"
const AT_MAX_KEYS := ["consumable_stats_while_max", "temp_consumable_stats_while_max"]
const RESET_KEY := "temp_stats_per_interval"
# Which roles undo which: an item with the first role clashes with held
# sources of the second.
const PAIRS := [
	["block", "drain"],
	["at_max", "drain"],
	["reset", "drain"],
	["drain", "block"],
	["drain", "at_max"],
	["drain", "reset"]
]


# A player of the current run (shared/screen.gd).
static func is_player_valid(player_index) -> bool:
	return SCREEN.qsc_player_valid(player_index)


# The clash role of one effect, or "".
static func role_of(effect) -> String:
	if not effect is Object or not "key" in effect:
		return ""
	var custom: String = str(effect.get("custom_key")) if "custom_key" in effect else ""
	if custom in AT_MAX_KEYS:
		return AT_MAX
	if custom == RESET_KEY and "reset_on_hit" in effect and effect.reset_on_hit is bool and effect.reset_on_hit:
		return RESET
	var value = effect.get("value")
	var positive: bool = typeof(value) in [TYPE_INT, TYPE_REAL] and value > 0
	if str(effect.key) == DRAIN_KEY and positive:
		return DRAIN
	if str(effect.key) == BLOCK_KEY and positive:
		return BLOCK
	return ""


# The roles of an item's effects, less any a mutation removed.
static func roles_of(effects: Array, removed: Array = []) -> Array:
	var roles := []
	for effect in effects:
		if effect in removed:
			continue
		var role: String = role_of(effect)
		if role != "" and not role in roles:
			roles.append(role)
	return roles


# Whether the player's summed effects hold the role now (a mutation may have
# removed a held item's drain).
static func player_has(role: String, player_index: int) -> bool:
	if role == DRAIN:
		return RunData.get_player_effect(Keys.lose_hp_per_second_hash, player_index) > 0
	if role == BLOCK:
		return RunData.get_player_effect(Keys.hit_protection_hash, player_index) > 0
	if role == AT_MAX:
		return (
			not RunData.get_player_effect(Keys.consumable_stats_while_max_hash, player_index).empty()
			or not RunData.get_player_effect(Keys.temp_consumable_stats_while_max_hash, player_index).empty()
		)
	if role == RESET:
		for entry in RunData.get_player_effect(Keys.temp_stats_per_interval_hash, player_index):
			if entry is Array and entry.size() > 3 and entry[3] is bool and entry[3]:
				return true
	return false


# The character, held items and held weapons (Scythe IV drains HP) with the
# role, the described item left out.
# Empty when the player's effects do not hold the role.
static func holders(role: String, player_index: int, skip = null) -> Array:
	var found := []
	if not is_player_valid(player_index) or not player_has(role, player_index):
		return found
	var sources := []
	var character = RunData.get_player_character(player_index)
	if character != null:
		sources.append(character)
	sources += RunData.get_player_items_ref(player_index)
	sources += RunData.get_player_weapons_ref(player_index)
	for source in sources:
		if source == null or source == skip or not "effects" in source:
			continue
		if role in roles_of(source.effects) and not has_same(found, source):
			found.append(source)
	return found


# Whether a source with the same id is listed already (two copies of one item).
static func has_same(sources: Array, source) -> bool:
	for other in sources:
		if other == source or ("my_id" in other and "my_id" in source and other.my_id == source.my_id):
			return true
	return false


# The held sources an item clashes with, in rule order, each once.
static func clashing(item, player_index: int, removed: Array = []) -> Array:
	var out := []
	if item == null or not "effects" in item or not is_player_valid(player_index):
		return out
	var roles: Array = roles_of(item.effects, removed)
	if roles.empty():
		return out
	for pair in PAIRS:
		if not pair[0] in roles:
			continue
		for source in holders(pair[1], player_index, item):
			if not has_same(out, source):
				out.append(source)
	return out


# The warning line for an item shown to a player: "Clash:" and the icons of
# the clashing sources, or [] when none.
static func lines(item, player_index: int, removed: Array = []) -> Array:
	var sources: Array = clashing(item, player_index, removed)
	if sources.empty():
		return []
	var text := CLW_TXT.t("clash_warning.clash")
	for source in sources:
		text += " " + icon_of(source)
	return [text]


# A source's icon as inline BBCode, or its name when it has none.
static func icon_of(source) -> String:
	var icon = source.get("icon") if source is Object else null
	if icon is Texture and icon.resource_path != "":
		var w := int(36 * ProgressData.settings.font_size)
		return "[img=%dx%d]%s[/img]" % [w, w, icon.resource_path]
	return TranslationServer.translate(source.name) if "name" in source else "?"


static func colored(text: String) -> String:
	return "[color=#%s]%s[/color]" % [ProgressData.settings.color_negative, text]
