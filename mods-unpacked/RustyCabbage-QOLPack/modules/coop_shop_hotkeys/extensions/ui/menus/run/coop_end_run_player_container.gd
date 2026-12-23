extends "res://ui/menus/run/coop_end_run_player_container.gd"

# coop_shop_hotkeys: on the co-op end-of-run screen, the number keys (top row
# or keypad) turn the mouse-and-keyboard player's panel as in the co-op shop:
# 1 and 2 Items, 3 Stats, 4 Secondary Stats, 5 the last wave and 6 Run (with
# wave_breakdown_tab). Keys and guards: page_keys.gd.

const CSH_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CSH_KEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/coop_shop_hotkeys/page_keys.gd")
const CSH_RELAY := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/key_relay.gd")

var _csh_relay: Node = null


# The keys are heard by a relay node (shared/key_relay.gd), not by an _input here:
# the scene's focus emulators come after the panels, get each key first and
# consume it.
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
	csh_turn_to(page)
	# 2 (Inventory, on the first page): the first weapon, after the game's
	# own focus for the page.
	if CSH_KEYS.page_for_event(event) == CSH_KEYS.INVENTORY_KEY:
		call_deferred("csh_focus_first_slot")
	get_tree().set_input_as_handled()
	return true


func csh_focus_first_slot() -> void:
	if not is_inside_tree() or carousel.index != 0:
		return
	var first = CSH_KEYS.first_slot(weapons_container, items_container)
	if first != null:
		Utils.focus_player_control(first, player_index)


# Returns the carousel page a key event asks for, or -1.
func csh_page_for_event(event: InputEvent) -> int:
	return CSH_KEYS.shared_page(CSH_KEYS.page_for_event(event))


# True when this panel belongs to the mouse-and-keyboard player and its
# carousel can turn now.
func csh_can_turn() -> bool:
	return CSH_KEYS.can_turn(self, carousel, player_index)


# Shows the page as the carousel's own arrows do and emits its index_changed
# (vanilla's handler returns at once for a keyboard player), then moves the
# focus to an arrow as a click on it would, so a hidden Items control cannot
# keep it. Returns whether the page changed.
func csh_turn_to(page: int) -> bool:
	if not CSH_KEYS.turn_to(carousel, page):
		return false
	call_deferred("csh_focus_arrow")
	return true


func csh_focus_arrow() -> void:
	CSH_KEYS.focus_arrow(self, carousel, player_index)
