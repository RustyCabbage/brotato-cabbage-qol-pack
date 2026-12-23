extends "res://ui/menus/shop/coop_shop_player_container.gd"

# coop_shop_hotkeys: in a co-op shop, the number keys (top row or keypad)
# turn the mouse-and-keyboard player's panel to its pages, the carousel pages
# a gamepad player reaches with the triggers: 1 and 2 Shop (it holds the
# inventory), 3 Stats, 4 Secondary Stats, 5 Wave and 6 Run (with
# wave_breakdown_tab). As in the solo shop, 1 also focuses the first offer
# still for sale and 2 the first weapon (else the first item). Keys and
# guards: page_keys.gd. The co-op reroll key
# is coop_reroll_f's.

const CSH_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CSH_KEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/coop_shop_hotkeys/page_keys.gd")
const CSH_RELAY := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/key_relay.gd")

var _csh_relay: Node = null


# The keys are heard by a relay node (shared/key_relay.gd), not by an _input here:
# the shop's focus emulators come after the panels in the scene, get each key
# first and consume it.
# The relay exists only while the switch is on: the panel listens for switch
# changes (shared/switches.gd) and adds or frees it.
func _ready() -> void:
	CSH_SWITCHES.qsw_listen(self)
	call_deferred("csh_sync_relay")


func csh_qsw_changed() -> void:
	csh_sync_relay()


func _exit_tree() -> void:
	CSH_RELAY.qrl_drop(_csh_relay)
	_csh_relay = null


# Adds the relay as the last child of the scene, after its FocusEmulator1..4,
# while the switch is on; frees it while off.
func csh_sync_relay() -> void:
	if not CSH_SWITCHES.qsw_on("coop_shop_hotkeys"):
		CSH_RELAY.qrl_free(_csh_relay)
		_csh_relay = null
		return
	if not is_inside_tree() or CSH_RELAY.qrl_live(_csh_relay):
		return
	var host: Node = Utils.get_scene_node()
	if host == null:
		return
	CSH_RELAY.qrl_free(_csh_relay)
	_csh_relay = CSH_RELAY.qrl_make(host, "CshKeyRelay", self, "csh_handle_input", "", "coop_shop_hotkeys")


# Turns the page a key names, when this is the keyboard player's panel.
# Returns whether the key was used.
func csh_handle_input(event: InputEvent) -> bool:
	var page: int = csh_page_for_event(event)
	if page < 0 or not csh_can_turn() or not CSH_KEYS.has_page(carousel, page):
		return false
	# 1 (the first offer) and 2 (the first weapon) move the focus, as in the
	# solo shop; a weapon's pop-up holding the focus keeps it, as there.
	var key: int = CSH_KEYS.page_for_event(event)
	var moves: bool = key == 0 or key == CSH_KEYS.INVENTORY_KEY
	if moves and csh_focus_in_popup():
		return false
	csh_turn_to(page)
	# After the game's own focus for the page it turned to.
	if moves:
		call_deferred("csh_focus_shop", key)
	get_tree().set_input_as_handled()
	return true


func csh_focus_in_popup() -> bool:
	var focused = Utils.get_player_focused_control(self, player_index)
	return focused != null and (focused == item_popup or item_popup.is_a_parent_of(focused))


func csh_focus_shop(key: int) -> void:
	if not is_inside_tree() or carousel.index != 0:
		return
	var target = null
	if key == CSH_KEYS.INVENTORY_KEY:
		var gear = player_gear_container
		target = CSH_KEYS.first_slot(gear.weapons_container, gear.items_container)
	else:
		shop_items_container.enable_shop_buttons_focus()
		shop_items_container.enable_shop_lock_buttons_focus()
		target = csh_first_offer()
	if target != null:
		Utils.focus_player_control(target, player_index)


# The first offer's price button still for sale, or null.
func csh_first_offer():
	for card in shop_items_container.get_children():
		if card.has_method("get_focus_rows") and card.active and card._button.is_visible_in_tree():
			return card._button
	return null


# Returns the carousel page a key event asks for, or -1.
func csh_page_for_event(event: InputEvent) -> int:
	return CSH_KEYS.shared_page(CSH_KEYS.page_for_event(event))


# True when this panel belongs to the mouse-and-keyboard player and its
# carousel can turn now.
func csh_can_turn() -> bool:
	return CSH_KEYS.can_turn(self, carousel, player_index)


# Shows the page as the carousel's own arrows do, so the vanilla handler
# (remembering the shop focus, closing the dimmed inventory pop-up) runs.
# Returns whether the page changed.
func csh_turn_to(page: int) -> bool:
	if not CSH_KEYS.turn_to(carousel, page):
		return false
	# After the vanilla deferred handler has stored the shop focus.
	call_deferred("csh_focus_arrow")
	return true


func csh_focus_arrow() -> void:
	CSH_KEYS.focus_arrow(self, carousel, player_index)
