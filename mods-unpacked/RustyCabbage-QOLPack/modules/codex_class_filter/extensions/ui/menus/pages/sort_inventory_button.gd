extends "res://ui/menus/pages/sort_inventory_button.gd"

# codex_class_filter: the Codex weapons tab gets a class dropdown under its
# sort row: "All classes (N)", then each weapon class with its count, A to Z.
# Picking a class shows only the weapons that have it among any of their
# classes, so a Blade, Medical weapon (Circular Saw) shows under Medical too.
# Vanilla's "sort by category" groups a weapon by its first class only.
# The filter hides element nodes (visible = false); it never removes, adds or
# reorders them, so the game's sort and saved sort preset are untouched and
# other modules that sort (inventory_sort) see every node. While a class is
# picked the elements' focus links are cleared (arrows move by position among
# shown ones); All classes restores the game's links.
# It reapplies after each sort the game runs (opening the Codex refills the
# grid and sorts it). Only the Codex weapons button (save_presset CODEXWEAPON,
# title menu and pause menu) is affected. The pick lasts while the Codex scene
# lives; a new Codex starts at All classes.

const CCF_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const CCF_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CCF_KEY := "codex_class_filter"
const CCF_NODE_NAME := "QolClassFilter"
# The pack's opaque list panel: the game's lets the Codex grid show through.
const CCF_POPUP_STYLE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/popup_style.gd")

var _ccf_filter: OptionButton = null
# Set ids in dropdown order after "All classes" (index 0).
var _ccf_set_ids := []


func _ready():
	if not CCF_SWITCHES.qsw_on(CCF_KEY):
		return
	if save_presset != SavePresset.CODEXWEAPON:
		return
	# The parent row is still being set up during _ready.
	call_deferred("ccf_build")


func _sort_inventory(index: int = -10, _inventory: Inventory = null):
	._sort_inventory(index, _inventory)
	ccf_apply()


func ccf_build() -> void:
	if is_instance_valid(_ccf_filter) or not is_inside_tree():
		return
	var row = get_parent()
	if row == null or row.get_parent() == null:
		return
	var column: Node = row.get_parent()
	_ccf_filter = OptionButton.new()
	_ccf_filter.name = CCF_NODE_NAME
	_ccf_filter.theme = theme
	_ccf_filter.size_flags_horizontal = SIZE_EXPAND_FILL
	CCF_POPUP_STYLE.qps_style_list(_ccf_filter)
	column.add_child(_ccf_filter)
	column.move_child(_ccf_filter, row.get_index() + 1)
	ccf_fill()
	_ccf_filter.connect("item_selected", self, "_ccf_on_selected")
	ccf_apply()


# Dropdown entries from the game's weapon list: one per class any base weapon
# has, with the number of base weapons (the Codex lists tier 1 only, locked
# ones included).
func ccf_fill() -> void:
	var counts := {}
	var names := {}
	var total := 0
	for weapon in ItemService.weapons:
		if weapon.previous_upgrade != null:
			continue
		total += 1
		for weapon_set in weapon.sets:
			if weapon_set == null:
				continue
			if not counts.has(weapon_set.my_id):
				counts[weapon_set.my_id] = 0
				names[weapon_set.my_id] = tr(weapon_set.name)
			counts[weapon_set.my_id] += 1
	var ids: Array = counts.keys()
	var pairs := []
	for id in ids:
		pairs.append([names[id], id])
	pairs.sort_custom(self, "ccf_name_before")
	_ccf_set_ids.clear()
	_ccf_filter.clear()
	_ccf_filter.add_item(CCF_TXT.t("codex_class_filter.all_classes") % total)
	for pair in pairs:
		_ccf_set_ids.append(pair[1])
		_ccf_filter.add_item("%s (%d)" % [pair[0], counts[pair[1]]])
	_ccf_filter.select(0)


static func ccf_name_before(a: Array, b: Array) -> bool:
	return a[0] < b[0]


func _ccf_on_selected(_index: int) -> void:
	ccf_apply()
	var scroll = inventory_to_sort.get_parent() if is_instance_valid(inventory_to_sort) else null
	if scroll is ScrollContainer:
		scroll.scroll_vertical = 0


# The class id the dropdown shows, "" for All classes or when the module is off.
func ccf_selected_set() -> String:
	if not is_instance_valid(_ccf_filter) or not CCF_SWITCHES.qsw_on(CCF_KEY):
		return ""
	var index: int = _ccf_filter.selected - 1
	if index < 0 or index >= _ccf_set_ids.size():
		return ""
	return _ccf_set_ids[index]


func ccf_apply() -> void:
	if not is_instance_valid(_ccf_filter) or not is_instance_valid(inventory_to_sort):
		return
	_ccf_filter.visible = CCF_SWITCHES.qsw_on(CCF_KEY)
	var set_id: String = ccf_selected_set()
	var first_shown: Control = null
	for slot in inventory_to_sort.get_children():
		if not is_instance_valid(slot) or not (slot is Control):
			continue
		slot.visible = set_id == "" or ccf_has_set(slot.get("item"), set_id)
		if slot.visible and first_shown == null:
			first_shown = slot
	if set_id == "":
		# The game's grid wrap links, over every element.
		inventory_to_sort.__set_focus_neighbours()
		return
	# The game's links go by child index and would lead to hidden elements:
	# clear them so the arrows move by position among the shown ones (Up from
	# the top row reaches the class dropdown).
	for slot in inventory_to_sort.get_children():
		if is_instance_valid(slot) and slot is Control:
			for margin in [MARGIN_LEFT, MARGIN_TOP, MARGIN_RIGHT, MARGIN_BOTTOM]:
				slot.set_focus_neighbour(margin, NodePath(""))
	var focused: Control = get_focus_owner()
	if focused != null and not focused.is_visible_in_tree() and first_shown != null:
		if inventory_to_sort.is_a_parent_of(focused):
			first_shown.grab_focus()


static func ccf_has_set(item, set_id: String) -> bool:
	if item == null or item.get("sets") == null:
		return false
	for weapon_set in item.sets:
		if weapon_set != null and weapon_set.my_id == set_id:
			return true
	return false
