extends Reference

# tree_spawn_rate: tree figures and the tooltip line, with no node state, so
# the smoke checks can call them directly.
#
# From the game 1.2.0.5 wave data: every zone has one neutral group
# (zones/*/000_all/group_1.tres, jungle 0000_all) that spawns at 10 s and
# repeats every 10 s for the whole wave. Each spawn rolls 1 to 2 trees, adds
# the sum of every player's "trees" effect, and multiplies by the unit's
# spawn chance 0.33, rounding the remainder by chance
# (entity_spawner.gd on_group_spawn_timing_reached). So one point of "trees"
# adds 0.33 trees per spawn, about 2 a minute, and the base is about 3 a
# minute. "trees_start_wave" moves the first spawn to the wave start but does
# not add one.

const TSR_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const BASE_ROLL := 1.5
const SPAWN_CHANCE := 0.33
const SPAWNS_PER_MINUTE := 6.0
const TREE_ITEM := "item_tree"
const PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")


# Expected trees a minute for a total "trees" effect of all players.
static func per_minute(trees: float) -> float:
	return max(0.0, BASE_ROLL + trees) * SPAWN_CHANCE * SPAWNS_PER_MINUTE


# Change in trees a minute for one effect value.
static func change_per_minute(value: float) -> float:
	return per_minute(value) - per_minute(0.0)


# Sum of every player's "trees" effect, which the spawner uses.
static func total_trees() -> int:
	if RunData.get_player_count() <= 0:
		return 0
	return RunData.sum_all_player_effects(Keys.trees_hash)


# True in a wave or a shop, where the players' effects are the run's.
static func in_run() -> bool:
	return SCREEN.qsc_in_run()


# The line for one effect, or "" for an effect that is not "trees":
# "[tree icon]/min: +2, now 5". The players' current rate is added when
# show_total is true.
static func get_line(effect, player_index: int, show_total: bool) -> String:
	if effect == null or not "key_hash" in effect or effect.key_hash != Keys.trees_hash:
		return ""
	var value: float = float(_value(effect, player_index))
	if value == 0.0:
		return ""
	var color: String = ProgressData.settings.color_positive if value > 0 else ProgressData.settings.color_negative
	var text: String = icon() + PALETTE.qpl_wrap(PALETTE.QPL_LABEL, TSR_TXT.t("tree_spawn_rate.per_min")) + ": "
	text += PALETTE.qpl_wrap("#" + color, _signed(change_per_minute(value)))
	if show_total:
		text += PALETTE.qpl_wrap(
			PALETTE.QPL_NOTE, TSR_TXT.t("tree_spawn_rate.now") % FIGURES.qfg_dec(per_minute(total_trees()), 1)
		)
	return text


# The Tree item's icon inline at the size item descriptions use, or "Trees"
# when the item is missing.
static func icon() -> String:
	var path: String = tree_icon_path()
	if path == "":
		return PALETTE.qpl_wrap(PALETTE.QPL_LABEL, TSR_TXT.t("tree_spawn_rate.trees"))
	return FIGURES.qfg_icon(path)


static func tree_icon_path() -> String:
	var items = ItemService.get("items")
	if not items is Array:
		return ""
	for data in items:
		if data == null or data.my_id != TREE_ITEM:
			continue
		var texture = data.get_icon() if data.has_method("get_icon") else data.get("icon")
		if texture is Texture and texture.resource_path != "":
			return texture.resource_path
	return ""


static func _value(effect, player_index: int) -> int:
	if player_index >= 0 and player_index < RunData.get_player_count() and effect.has_method("get_applied_value"):
		return effect.get_applied_value(player_index)
	return effect.value


static func _signed(x: float) -> String:
	return FIGURES.qfg_signed(FIGURES.qfg_dec(x, 1))
