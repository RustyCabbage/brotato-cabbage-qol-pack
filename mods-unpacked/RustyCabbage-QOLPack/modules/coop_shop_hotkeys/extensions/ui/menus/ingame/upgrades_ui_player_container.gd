extends "res://ui/menus/ingame/upgrades_ui_player_container.gd"

# coop_shop_hotkeys: on the co-op end-of-wave screen (level-up cards and item
# boxes), the number keys turn the mouse-and-keyboard player's carousel as on
# the other screens: 1 the cards or item box, 2 Inventory, 3 Stats, 4
# Secondary Stats, 5 Wave and 6 Run (the pages wave_breakdown_tab adds), so
# a key names the same page on every screen. In solo the screen's stats panel
# turns its tabs itself with 3 to 6 (stats_container.gd); here 2 shows the
# player's weapons and items in place of the cards or item box (the game's
# inventory rows, with their item pop-ups) and 1 brings them back. While the
# inventory shows, the hidden buttons take no keys (wave_pick_keys checks
# what shows). Letter keys that press the buttons: wave_pick_keys.
#
# The scene's focus emulators consume keys before the panels, so the key
# comes through a relay node (shared/key_relay.gd) placed after them, as in the
# co-op shop. Keys and guards: page_keys.gd.
#
# Godot 3 calls the vanilla _ready as well as this one; do not call it here.

const CSH_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CSH_KEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/coop_shop_hotkeys/page_keys.gd")
const CSH_RELAY := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/key_relay.gd")
const CSH_UPG_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
# Game scenes the inventory rows use, loaded on first use, never preloaded:
# a preload runs when ModLoader installs this extension, before the other
# fixes extend the game scripts those scenes carry (item_popup.gd and the
# like), and picking a level-up card then crashed the game natively.
const CSH_GEAR_SCENE := "res://ui/menus/shop/player_gear_container.tscn"
const CSH_POPUP_MANAGER_SCENE := "res://ui/menus/global/popup_manager.tscn"
const CSH_ITEM_POPUP_SCENE := "res://ui/menus/shop/item_popup.tscn"

# Solo: the inventory rows key 2 shows, built on first use, and the
# container (cards or item box) they stand in for while shown.
var csh_gear: Control = null
var _csh_relay: Node = null
var _csh_hidden: Control = null
var _csh_popups: Node = null
var _csh_item_popup: Control = null


# Co-op: the relay exists only while the switch is on; the panel listens for
# switch changes (shared/switches.gd) and adds or frees it.
func _ready() -> void:
	if not RunData.is_coop_run:
		return
	CSH_SWITCHES.qsw_listen(self)
	call_deferred("csh_sync_relay")


func csh_qsw_changed() -> void:
	csh_sync_relay()


func _process(_delta: float) -> void:
	# Turned off mid-screen: the cards come back.
	if _csh_hidden != null and not CSH_SWITCHES.qsw_on("coop_shop_hotkeys"):
		csh_show_cards()


# Solo: 1 and 2 switch between the cards (or item box) and the inventory.
func _unhandled_key_input(event: InputEventKey) -> void:
	if RunData.is_coop_run or not CSH_SWITCHES.qsw_on("coop_shop_hotkeys"):
		return
	# solo_wave_layout's screen has the inventory in its own panel, which
	# takes 1 and 2 (side_panel.gd).
	var csh_stacked = get(CSH_UPG_CONTRACTS.QCT_SWL_CARDS)
	if csh_stacked is Array and not csh_stacked.empty():
		return
	var key: int = CSH_KEYS.page_for_event(event)
	if key != 0 and key != 1:
		return
	if player_index != 0 or not is_visible_in_tree() or get_tree().paused:
		return
	if _is_focus_in_blockers():
		return
	if (
		key == CSH_KEYS.INVENTORY_KEY
		and _csh_hidden == null
		and (_upgrades_container.visible or _items_container.visible)
	):
		csh_show_inventory()
		get_tree().set_input_as_handled()
	elif key == CSH_KEYS.INVENTORY_KEY and _csh_hidden != null:
		csh_focus_first_slot()
		get_tree().set_input_as_handled()
	elif key == 0 and _csh_hidden != null:
		csh_show_cards()
		get_tree().set_input_as_handled()


func show_upgrades_for_level(level: int) -> void:
	.show_upgrades_for_level(level)
	csh_drop_inventory()


func show_item(item_data: ItemParentData) -> void:
	.show_item(item_data)
	csh_drop_inventory()


# Solo: hides the cards or item box and shows the player's weapons and items.
func csh_show_inventory() -> void:
	if not csh_build_gear():
		return
	_csh_hidden = _items_container if _items_container.visible else _upgrades_container
	_csh_hidden.hide()
	csh_gear.set_weapons_data(RunData.get_player_weapons(player_index))
	csh_gear.set_items_data(RunData.get_player_items(player_index))
	# With a crate weapon (Primary Dread) the screen's own weapon column
	# already shows the weapons, and the row has no room for them twice.
	var column = owner.get("_weapons_column") if owner != null else null
	csh_gear.weapons_container.visible = column == null or not column.visible
	csh_gear.show()
	csh_focus_first_slot()


# Solo: the focus on the first weapon of the inventory rows (else the first
# item).
func csh_focus_first_slot() -> void:
	if csh_gear == null or not is_instance_valid(csh_gear):
		return
	var first = CSH_KEYS.first_slot(csh_gear.weapons_container, csh_gear.items_container)
	if first != null:
		first.grab_focus()


# Solo: the cards or item box again, focused as the game does on opening.
func csh_show_cards() -> void:
	if _csh_hidden == null:
		return
	var back: Control = _csh_hidden
	csh_drop_inventory()
	if is_instance_valid(back):
		back.show()
		focus()


# Hides the inventory without showing anything (the game is about to show
# the next card set or item box itself).
func csh_drop_inventory() -> void:
	_csh_hidden = null
	if csh_gear != null and is_instance_valid(csh_gear):
		csh_gear.hide()
	if _csh_item_popup != null and is_instance_valid(_csh_item_popup):
		_csh_item_popup.hide()


# Builds the inventory rows under the cards, with a pop-up manager and an
# item pop-up of their own (no buttons), so the game's weapon pop-up for
# crate weapons is not touched. Returns whether the rows exist.
func csh_build_gear() -> bool:
	if csh_gear != null and is_instance_valid(csh_gear):
		return true
	var screen = owner
	if not screen is Control:
		return false
	csh_gear = load(CSH_GEAR_SCENE).instance()
	csh_gear.name = "CshInventory"
	csh_gear.hide()
	add_child(csh_gear)
	csh_gear.player_index = player_index
	_csh_popups = load(CSH_POPUP_MANAGER_SCENE).instance()
	_csh_popups.name = "CshInventoryPopups"
	screen.add_child(_csh_popups)
	_csh_item_popup = load(CSH_ITEM_POPUP_SCENE).instance()
	_csh_item_popup.name = "CshInventoryItemPopup"
	_csh_item_popup.visible = false
	screen.add_child(_csh_item_popup)
	_csh_item_popup.player_index = player_index
	_csh_popups.add_item_popup(_csh_item_popup, player_index)
	_csh_popups.connect_inventory_container(csh_gear.weapons_container)
	_csh_popups.connect_inventory_container(csh_gear.items_container)
	return true


func _exit_tree() -> void:
	CSH_RELAY.qrl_drop(_csh_relay)
	_csh_relay = null


# Adds the relay after the scene's focus emulators (co-op only) while the
# switch is on; frees it while off.
func csh_sync_relay() -> void:
	if not CSH_SWITCHES.qsw_on("coop_shop_hotkeys") or not RunData.is_coop_run:
		CSH_RELAY.qrl_free(_csh_relay)
		_csh_relay = null
		return
	if not is_inside_tree() or CSH_RELAY.qrl_live(_csh_relay):
		return
	var emulator = get("focus_emulator")
	if emulator == null or not is_instance_valid(emulator):
		emulator = Utils.get_focus_emulator(player_index)
	if emulator == null or not is_instance_valid(emulator):
		return
	var host: Node = emulator.get_parent()
	if host == null:
		return
	CSH_RELAY.qrl_free(_csh_relay)
	_csh_relay = CSH_RELAY.qrl_make(host, "CshLevelUpKeyRelay", self, "csh_handle_input", "", "coop_shop_hotkeys")


# Turns the page a number key names, when this is the keyboard player's
# panel. Returns whether the key was used.
func csh_handle_input(event: InputEvent) -> bool:
	if not CSH_SWITCHES.qsw_on("coop_shop_hotkeys") or not RunData.is_coop_run:
		return false
	# The carousel holds every page in key order.
	var page: int = CSH_KEYS.page_for_event(event)
	if page < 0:
		return false
	var carousel = get("carousel")
	if carousel == null or not is_instance_valid(carousel):
		return false
	if not CSH_KEYS.can_turn(self, carousel, player_index) or not CSH_KEYS.has_page(carousel, page):
		return false
	if csh_choosing_meca():
		return false
	# 2 with the player's weapon pop-up open: the pop-up keeps the focus (the
	# game never lets it leave an open pop-up).
	if page == CSH_KEYS.INVENTORY_KEY and csh_focus_in_blockers():
		return false
	get_tree().set_input_as_handled()
	if CSH_KEYS.turn_to(carousel, page) or page == CSH_KEYS.INVENTORY_KEY:
		call_deferred("csh_after_turn", page)
	return true


# Whether this player's weapon popup (one of the game's focus_blockers,
# upgrades_ui.gd) shows a Mechanize stat choice. The co-op shop locks its
# carousel then (coop_shop_player_container.gd); this screen does not.
func csh_focus_in_blockers() -> bool:
	var emulator = get("focus_emulator")
	if emulator == null or not is_instance_valid(emulator):
		return false
	var focused = emulator.focused_control
	if focused == null or not is_instance_valid(focused):
		return false
	for blocker in focus_blockers:
		if is_instance_valid(blocker) and (blocker == focused or blocker.is_a_parent_of(focused)):
			return true
	return false


func csh_choosing_meca() -> bool:
	for blocker in focus_blockers:
		if blocker != null and is_instance_valid(blocker) and blocker.has_method("is_choosing_meca_upgrade"):
			if blocker.is_choosing_meca_upgrade():
				return true
	return false


# Off the first page, moves the focus to a carousel arrow as a click would,
# so a hidden card cannot keep it. Back on the first page, focuses the cards
# or item box as the game does on opening (its handler returns at once for a
# keyboard player).
func csh_after_turn(page: int) -> void:
	if not is_inside_tree():
		return
	var carousel = get("carousel")
	if carousel == null or carousel.index != page:
		return
	if page == 0:
		if _upgrades_container.visible or _items_container.visible:
			focus()
		return
	# The screen's own emulator: Utils.get_focus_emulator without a root
	# looks in the current scene, not this screen.
	var emulator = get("focus_emulator")
	if emulator == null or not is_instance_valid(emulator):
		return
	# Inventory: the first weapon (else the first item).
	if page == CSH_KEYS.INVENTORY_KEY:
		var gear = get("player_gear_container")
		if gear != null and is_instance_valid(gear):
			var first = CSH_KEYS.first_slot(gear.weapons_container, gear.items_container)
			if first != null:
				Utils.focus_player_control(first, player_index, emulator)
				return
	var arrow = carousel.arrow_left if carousel.arrow_right.disabled else carousel.arrow_right
	Utils.focus_player_control(arrow, player_index, emulator)
