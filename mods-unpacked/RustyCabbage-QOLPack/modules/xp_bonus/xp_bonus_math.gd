extends Reference

# xp_bonus: the extra XP each XP Gain source (items such as Diploma, Black
# Belt, Bean Teacher; the character) gave this run. The game adds
# value x (1 + XP Gain / 100) per pickup (run_data.gd add_xp), so each XP
# gained is split into the base (gained / (1 + XP Gain / 100)) and the part
# each source's own XP Gain lines added (base x its lines x the character's
# XP Gain modifier / 100). Kept per source id in the player's tracked values
# (saved with the run), under hashed keys so a resumed run reads them back.

const XPB_KEY_PREFIX := "qol_xpb_"
const XPB_STAT := "xp_gain"
const XPB_GAIN := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/character_stat_gains/gain_text.gd")


static func xpb_valid(player_index) -> bool:
	return (
		typeof(player_index) == TYPE_INT
		and player_index >= 0
		and player_index < RunData.get_player_count()
		and player_index < RunData.tracked_item_effects.size()
	)


# The XP Gain the source's plain lines give (raw, before the modifier).
static func xpb_lines(source) -> float:
	if source == null or not "effects" in source:
		return 0.0
	var total := 0.0
	for effect in source.effects:
		if not effect is Object or not XPB_GAIN.is_plain(effect):
			continue
		if str(effect.key) != XPB_STAT or str(effect.custom_key) != "":
			continue
		if effect.storage_method != Effect.StorageMethod.SUM:
			continue
		total += float(effect.value)
	return total


# Splits `gained` XP (what the player's XP rose by) between the sources.
static func xpb_credit(player_index: int, gained: float) -> void:
	if not xpb_valid(player_index) or gained <= 0.0:
		return
	var stat: float = Utils.get_stat(Keys.xp_gain_hash, player_index)
	var factor: float = 1.0 + stat / 100.0
	if factor <= 0.0:
		return
	var base: float = gained / factor
	var modifier: float = RunData.get_stat_gain(Keys.xp_gain_hash, player_index)
	var sources: Array = []
	var character = RunData.get_player_character(player_index)
	if character != null:
		sources.append(character)
	sources += RunData.players_data[player_index].items
	var tracked: Dictionary = RunData.tracked_item_effects[player_index]
	for source in sources:
		var lines: float = xpb_lines(source)
		if lines <= 0.0 or not "my_id" in source:
			continue
		var key: int = Keys.generate_hash(XPB_KEY_PREFIX + str(source.my_id))
		var before = tracked.get(key, 0.0)
		if typeof(before) != TYPE_INT and typeof(before) != TYPE_REAL:
			before = 0.0
		tracked[key] = float(before) + base * lines * modifier / 100.0


# The extra XP the source id gave this run (all copies), or 0.
static func xpb_amount(player_index, my_id: String) -> float:
	if not xpb_valid(player_index):
		return 0.0
	var value = RunData.tracked_item_effects[player_index].get(Keys.generate_hash(XPB_KEY_PREFIX + my_id), 0.0)
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_REAL:
		return 0.0
	return float(value)
