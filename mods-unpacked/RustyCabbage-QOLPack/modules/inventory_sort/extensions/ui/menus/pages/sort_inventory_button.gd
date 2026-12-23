extends "res://ui/menus/pages/sort_inventory_button.gd"

# inventory_sort (co-op only): each co-op player's Items inventory in the shop
# shows in the inventory_sort_order option's order instead of the fixed tier
# order (lowest first). Solo is left alone: its Items button has a saved preset
# (save_presset), with which the game restores the player's own dropdown choice
# (sort and reverse) each time the shop shows, so it needs nothing.
# The game already sorts every inventory through this button on each change
# ("need_to_sort_inventory": set_elements, a purchase, a mutation), moving the
# element nodes only, so stacked duplicates, cursed and locked elements and
# focus neighbours stay as vanilla keeps them, and RunData is never touched.
# Each time the shop shows the inventory the game resets the selection; this
# module picks the option's entry at the next sort:
# - rarity: "sort by tier", highest tier first, then translated name (vanilla
#   puts the lowest tier first).
# - name: "sort by name" (translated names, A to Z).
# - newest: "sort by when obtained" with the reverse button pressed (most
#   recently obtained first; a stack sits where its first copy was obtained).
# - stats: "sort by tier", then re-placed in shared/stats_order.gd's order:
#   items whose tooltip tracks a figure (damage dealt, materials gained, HP
#   healed...) first, each group highest tier first, then name.
# Only item inventories whose button has no saved preset (co-op) and that sit
# in the shop scene or the co-op end-of-run screen are affected: solo,
# weapons, the pause menu, the codex and the co-op Continue screen keep
# vanilla behaviour.

const IVS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const IVS_STATS_ORDER := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/stats_order.gd")
const IVS_SORT_ORDER := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/inventory_sort/sort_order.gd")
const IVS_NAME := IVS_SORT_ORDER.IVS_NAME
const IVS_NEWEST := IVS_SORT_ORDER.IVS_NEWEST
const IVS_STATS := IVS_SORT_ORDER.IVS_STATS
const IVS_SHOP_SCRIPT := "res://ui/menus/shop/base_shop.gd"
const IVS_COOP_END_RUN_SCRIPT := "res://ui/menus/run/coop_end_run.gd"
# Set on an ancestor by the smoke check, which builds the inventory outside a
# shop scene.
const IVS_SHOP_META := "qol_ivs_shop"

# Set each time the game resets the selection; the option's entry is picked
# at the next sort the game triggers, once the inventory has its category
# (set_data sets it after _ready).
var _ivs_pending := false


func _apply_saved_selection() -> void:
	._apply_saved_selection()
	if not IVS_SWITCHES.qsw_on("inventory_sort"):
		return
	_ivs_pending = true


func _sort_inventory(index: int = -10, _inventory: Inventory = null):
	if _ivs_pending and ivs_applies():
		_ivs_pending = false
		if index == -10:
			ivs_select()
	._sort_inventory(index, _inventory)
	if index == -10:
		index = selected
	if get_item_id(index) != SortingType.BYTIERS or not ivs_applies():
		return
	if ivs_order() == IVS_STATS:
		ivs_place(IVS_STATS_ORDER.qso_ordered(inventory_to_sort.get_children(), reverse_order, locked_elements_last))
	else:
		ivs_sort_by_tier_high_first()


func ivs_select() -> void:
	var order: String = ivs_order()
	var sort_id: int = SortingType.BYTIERS
	if order == IVS_NAME:
		sort_id = SortingType.BYNAME
	elif order == IVS_NEWEST:
		sort_id = SortingType.BYTIMEADDITIONTOINVENTORY
	var item_index: int = get_item_index(sort_id)
	if item_index == -1:
		return
	select(item_index)
	reverse_order = order == IVS_NEWEST
	if is_instance_valid(reverse_order_button):
		reverse_order_button.set_pressed_no_signal(reverse_order)


# The option from the pack's user config (sort_order.gd).
static func ivs_order() -> String:
	return IVS_SORT_ORDER.ivs_order()


func ivs_applies() -> bool:
	if not IVS_SWITCHES.qsw_on("inventory_sort"):
		return false
	# Solo (and the pause menu and codex): a saved preset means the game
	# restores the player's own choice, so the module stays out of the way.
	if save_presset != SavePresset.NONE:
		return false
	if inventory_to_sort == null or not is_instance_valid(inventory_to_sort):
		return false
	if inventory_to_sort.get("category") != Category.ITEM:
		return false
	return ivs_in_shop()


func ivs_in_shop() -> bool:
	var node: Node = get_parent()
	while node != null:
		if node.has_meta(IVS_SHOP_META) or ivs_is_shop_script(node.get_script()):
			return true
		node = node.get_parent()
	return false


# The shop, or the co-op end-of-run screen (each player's Items there use the
# same order as in the shop).
static func ivs_is_shop_script(script) -> bool:
	while script != null:
		if script.resource_path in [IVS_SHOP_SCRIPT, IVS_COOP_END_RUN_SCRIPT]:
			return true
		script = script.get_base_script()
	return false


# Vanilla has just placed the elements by tier (lowest first, or highest first
# with the reverse button): re-place them highest first, or lowest first when
# reversed, with names A to Z inside a tier. Characters and tumours stay
# pinned first and locked elements last, as vanilla places them. Slots queued
# for deletion or with no item go after all of them, so the sorted ones take
# the first indexes.
func ivs_sort_by_tier_high_first() -> void:
	var pinned := []
	var others := []
	var locked := []
	var rest := []
	for slot in inventory_to_sort.get_children():
		if not is_instance_valid(slot):
			continue
		var item = slot.get("item")
		if slot.is_queued_for_deletion() or item == null:
			rest.append(slot)
		elif item is CharacterData or item.my_id == "item_tumor":
			pinned.append(slot)
		elif locked_elements_last and item.is_locked:
			locked.append(slot)
		else:
			others.append(slot)
	others.sort_custom(self, "ivs_before")
	ivs_place(pinned + others + locked + rest)


func ivs_place(ordered: Array) -> void:
	for i in ordered.size():
		inventory_to_sort.move_child(ordered[i], i)
	inventory_to_sort.__set_focus_neighbours()


func ivs_before(a, b) -> bool:
	var item_a = a.get("item")
	var item_b = b.get("item")
	if item_a.tier != item_b.tier:
		return (item_a.tier > item_b.tier) != reverse_order
	return TranslationServer.translate(item_a.name) < TranslationServer.translate(item_b.name)
