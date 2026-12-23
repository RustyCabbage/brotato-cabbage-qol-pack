extends Reference

# Where a tooltip is shown and for whom, one rule for every fix that adds a
# figure to it: figures that depend on the current player's stats are not
# shown in the Codex (it shows items for player 0, even between runs).
# - qsc_context(node): CODEX when a node above (or the node) runs one of the
#   game's codex menu scripts, ITEM_SETS for the game's item sets page,
#   OTHER elsewhere. Matched by script path, the pack's own extensions
#   skipped (their base scripts are still read).
# - qsc_codex_render(): true while a description in the Codex renders its
#   item (menu_codex.gd always calls set_item(item, 0), player 0, on a
#   description already in the tree). Whether each effect line is in the
#   tree when its _display_effect runs is not known, so effect lines and
#   weapon texts never walk up from themselves: the Codex description's
#   set_item marks the render instead (an Engine meta depth counter,
#   qsc_codex_begin / qsc_codex_end). The mark is set by the built-in
#   freeze_guard's item_description.gd extension, which every build has.
# - qsc_player(node, index): for an effect line's own figures (item and
#   turret DPS, pierce, area, Carbon Bow odds): -1 (no player, base figures)
#   while the Codex mark is set or the node sits in the Codex, in a run or
#   not (the item_description fixes hide their player figures in the Codex
#   at all times too); else the index unchanged. weapon_dps and
#   cooldown_breakpoints read qsc_codex_render() for weapon texts.
# - qsc_player_valid(index): a player of the current run.

const QSC_OTHER := 0
const QSC_CODEX := 1
const QSC_ITEM_SETS := 2
const QSC_PACK := "res://mods-unpacked/RustyCabbage-QOLPack/"
# Engine meta: how many Codex descriptions are inside set_item now.
const QSC_CODEX_META := "qsc_codex_render"
# A wave or a shop, where the players' effects are the run's.
const QSC_RUN_SCENES := [
	"res://main.tscn",
	"res://ui/menus/shop/shop.tscn",
	"res://ui/menus/shop/coop_shop.tscn",
]


static func qsc_context(node: Node) -> int:
	var sets := false
	while node != null:
		var script = node.get_script()
		while script is Script:
			var path: String = script.resource_path
			if not path.begins_with(QSC_PACK):
				if path.find("codex") >= 0:
					return QSC_CODEX
				if path.find("menu_item_sets") >= 0:
					sets = true
			script = script.get_base_script()
		node = node.get_parent()
	return QSC_ITEM_SETS if sets else QSC_OTHER


static func qsc_in_codex(node: Node) -> bool:
	return qsc_context(node) == QSC_CODEX


static func qsc_scene() -> String:
	var tree = Engine.get_main_loop()
	if not tree is SceneTree or tree.current_scene == null:
		return ""
	return tree.current_scene.filename


static func qsc_in_run() -> bool:
	return qsc_scene() in QSC_RUN_SCENES


# Marks a Codex render around a description's set_item when description is
# in the Codex. Returns whether it marked; pass that to qsc_codex_end.
static func qsc_codex_begin(description: Node) -> bool:
	if not qsc_in_codex(description):
		return false
	Engine.set_meta(QSC_CODEX_META, qsc_codex_depth() + 1)
	return true


static func qsc_codex_end(marked: bool) -> void:
	if marked:
		Engine.set_meta(QSC_CODEX_META, int(max(0, qsc_codex_depth() - 1)))


static func qsc_codex_depth() -> int:
	return int(Engine.get_meta(QSC_CODEX_META)) if Engine.has_meta(QSC_CODEX_META) else 0


static func qsc_codex_render() -> bool:
	return qsc_codex_depth() > 0


static func qsc_player(node: Node, player_index: int) -> int:
	if qsc_codex_render() or qsc_in_codex(node):
		return -1
	return player_index


static func qsc_player_valid(player_index) -> bool:
	return typeof(player_index) == TYPE_INT and player_index >= 0 and player_index < RunData.players_data.size()
