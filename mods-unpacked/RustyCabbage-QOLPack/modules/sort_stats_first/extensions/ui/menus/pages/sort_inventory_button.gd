extends "res://ui/menus/pages/sort_inventory_button.gd"

# sort_stats_first: the item sort dropdown of the solo shop and the pause
# menu (buttons whose save_presset is a PLAYERn_ITEM preset) gets one more
# entry, "Stats first": items whose tooltip tracks a figure during the run
# (damage dealt, materials gained, HP healed...) first, then the rest, each
# group highest tier first, then name (shared/stats_order.gd). The reverse
# button inverts it. The game saves the entry's id in its own sort preset,
# so the choice is kept between shops and sessions; when the entry is
# missing (switch off when the screen was built, pack removed) the game
# finds no entry with the saved id and falls back to its default sort.
# The game's _sort_inventory has no case for this id (it would sort by an
# empty method name), so the module sorts that id itself, whatever the
# switch: an entry already in an open dropdown keeps working.
# The solo end-of-run screen's Items dropdown has no preset of its own
# (vanilla starts it at "when obtained" every time): with the switch on it
# takes the solo shop's preset (PLAYER0_ITEM), so the end of run opens in the
# order picked in the shop, Stats first included, and a pick there is saved
# for the shop too.

const SSF_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const SSF_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const SSF_STATS_ORDER := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/stats_order.gd")
const SSF_IDS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/sort_stats_first/stats_first_id.gd")
const SSF_ID := SSF_IDS.SSF_ID
const SSF_TEXT := "sort_stats_first.stats_first"
const SSF_END_RUN_SCRIPT := "res://ui/menus/run/end_run.gd"
const SSF_ITEMS_CONTAINER := "ItemsContainer"


# Runs after the game's _ready, which built the entries and restored the
# saved one: add the entry, then restore again so a saved "Stats first"
# is picked.
func _ready() -> void:
	if not SSF_SWITCHES.qsw_on("sort_stats_first"):
		return
	if save_presset == SavePresset.NONE and ssf_in_solo_end_run_items():
		save_presset = SavePresset.PLAYER0_ITEM
	if not ssf_item_preset() or get_item_index(SSF_ID) != -1:
		return
	add_item(SSF_TXT.t(SSF_TEXT) + " ", SSF_ID)
	_apply_saved_selection()
	if get_item_id(selected) == SSF_ID and is_instance_valid(inventory_to_sort):
		_sort_inventory()


# A func, not a const: the game's enum is not a constant expression in an
# extension (the script fails to parse and the fix never loads).
func ssf_item_preset() -> bool:
	return (
		save_presset
		in [SavePresset.PLAYER0_ITEM, SavePresset.PLAYER1_ITEM, SavePresset.PLAYER2_ITEM, SavePresset.PLAYER3_ITEM]
	)


# Runs before the end-of-run screen's own _ready (children are ready first),
# so the items category is not set yet: the button is found by place. The
# button sits in HBoxContainer under the inventory container node, which
# end_run.tscn names ItemsContainer (the weapons one is WeaponsContainer).
func ssf_in_solo_end_run_items() -> bool:
	var row: Node = get_parent()
	var container: Node = row.get_parent() if row != null else null
	if container == null or container.name != SSF_ITEMS_CONTAINER:
		return false
	var node: Node = container.get_parent()
	while node != null:
		var script = node.get_script()
		while script != null:
			if script.resource_path == SSF_END_RUN_SCRIPT:
				return true
			script = script.get_base_script()
		node = node.get_parent()
	return false


func _sort_inventory(index: int = -10, _inventory: Inventory = null):
	var at: int = selected if index == -10 else index
	if at < 0 or get_item_id(at) != SSF_ID or not is_instance_valid(inventory_to_sort):
		._sort_inventory(index, _inventory)
		return
	var ordered: Array = SSF_STATS_ORDER.qso_ordered(
		inventory_to_sort.get_children(), reverse_order, locked_elements_last
	)
	for i in ordered.size():
		inventory_to_sort.move_child(ordered[i], i)
	inventory_to_sort.__set_focus_neighbours()


func ssf_has_entry() -> bool:
	return get_item_index(SSF_ID) != -1
