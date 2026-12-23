extends "res://ui/menus/shop/stats_container.gd"

# coop_shop_hotkeys: a stats panel that shows its tab buttons (solo shop,
# level-up and end of run; the pause menu, solo and co-op) turns to its tabs
# with the keys that name the same pages in a co-op panel: 3 Stats (Primary), 4 Secondary
# Stats, 5 the wave tab wave_breakdown_tab adds (the last wave at the end of
# a run) and 6 its Run tab. 1 and 2 (the co-op cards or Shop and Inventory
# pages) do nothing here; on the solo end-of-wave screen the cards panel
# takes them (upgrades_ui_player_container.gd). Keys and guards:
# page_keys.gd. Gamepad triggers stay the game's.

const CSH_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CSH_STATS_KEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/coop_shop_hotkeys/page_keys.gd")
const CSH_STATS_RELAY := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/key_relay.gd")
const CSH_STATS_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")

# The pause menu holding this panel, or null. The shop and the level-up
# screen keep processing while paused, so a paused tree keys only this one.
var csh_pause_menu: WeakRef = null
var _csh_stats_relay: Node = null


func _ready() -> void:
	var node = get_parent()
	while node != null:
		if node.has_method("unpause") and node.has_method("manage_back"):
			csh_pause_menu = weakref(node)
			# The relay exists only while the switch is on: this panel
			# listens for switch changes and adds or frees it.
			CSH_SWITCHES.qsw_listen(self)
			call_deferred("csh_sync_pause_relay")
			break
		node = node.get_parent()


func _exit_tree() -> void:
	CSH_STATS_RELAY.qrl_drop(_csh_stats_relay)
	_csh_stats_relay = null


func csh_qsw_changed() -> void:
	csh_sync_pause_relay()


# The pause menu's FocusEmulator comes after its menus and, in co-op,
# consumes the keyboard player's keys: a relay after it hears them first.
func csh_sync_pause_relay() -> void:
	if not CSH_SWITCHES.qsw_on("coop_shop_hotkeys"):
		CSH_STATS_RELAY.qrl_free(_csh_stats_relay)
		_csh_stats_relay = null
		return
	var menu = csh_pause_menu.get_ref() if csh_pause_menu != null else null
	if menu == null or not is_inside_tree() or CSH_STATS_RELAY.qrl_live(_csh_stats_relay):
		return
	CSH_STATS_RELAY.qrl_free(_csh_stats_relay)
	_csh_stats_relay = CSH_STATS_RELAY.qrl_make(
		menu, "CshStatsKeyRelay", self, "csh_handle_input", "", "coop_shop_hotkeys"
	)


# Called by the pause menu's relay. Returns whether the key was used.
func csh_handle_input(event: InputEvent) -> bool:
	var tab: int = csh_tab_for_event(event)
	if tab < 0:
		return false
	csh_show_tab(tab)
	get_tree().set_input_as_handled()
	return true


# Unhandled key input, not _input: the game turns this panel's input
# processing off in _ready and back on only when its visibility changes.
func _unhandled_key_input(event: InputEventKey) -> void:
	if not CSH_SWITCHES.qsw_on("coop_shop_hotkeys"):
		return
	var tab: int = csh_tab_for_event(event)
	if tab < 0:
		return
	csh_show_tab(tab)
	get_tree().set_input_as_handled()


# Shows the tab. A key leaves the focus on the tab button clicked last,
# which keeps its lit look: the focus moves to the shown tab, as the game
# moves it to Secondary from a stats row.
func csh_show_tab(tab: int) -> void:
	if tab != focused_tab:
		update_tab(tab)
	var buttons: Array = (
		call(CSH_STATS_CONTRACTS.QCT_WBT_BUTTONS)
		if has_method(CSH_STATS_CONTRACTS.QCT_WBT_BUTTONS)
		else [_primary_tab, _secondary_tab]
	)
	if tab >= buttons.size():
		return
	var shown = buttons[tab]
	if shown == null or not shown.is_visible_in_tree():
		return
	var focus = get_focus_owner()
	if focus != null and buttons.has(focus) and focus != shown:
		shown.grab_focus()
	# The pause menu's focus emulator draws its own lit look on the control
	# it holds (co-op): it moves to the shown tab too.
	var menu = csh_pause_menu.get_ref() if csh_pause_menu != null else null
	var emulator = menu.get("_focus_emulator") if menu != null else null
	if emulator == null or not is_instance_valid(emulator):
		return
	var held = emulator.get("focused_control")
	if held != null and buttons.has(held) and held != shown:
		Utils.focus_player_control(shown, emulator.player_index, emulator)


# Returns the tab a key press names in this panel now, or -1.
func csh_tab_for_event(event: InputEvent) -> int:
	# Digits typed into the game's bug report box, open over the pause menu.
	if BugReporter.visible:
		return -1
	if not show_buttons or not is_inside_tree() or not is_visible_in_tree():
		return -1
	var menu = csh_pause_menu.get_ref() if csh_pause_menu != null else null
	if get_tree().paused != (menu != null):
		return -1
	# Co-op: only in the pause menu, opened by the mouse-and-keyboard player.
	if RunData.is_coop_run and (menu == null or not csh_keyboard_paused(menu)):
		return -1
	var key: int = CSH_STATS_KEYS.page_for_event(event)
	if key < 0:
		return -1
	var tab: int = key - CSH_STATS_KEYS.STATS_KEY
	if tab < 0:
		return -1
	if tab > csh_last_tab():
		return -1
	return tab


# True when wave_breakdown_tab added its tab to this panel.
func csh_has_third_tab() -> bool:
	var button = get(CSH_STATS_CONTRACTS.QCT_WBT_TAB_BUTTON)
	return button != null and is_instance_valid(button)


# The last tab a key can name: wave_breakdown_tab's last tab, or Secondary
# without it (a build without that module).
func csh_last_tab() -> int:
	if has_method(CSH_STATS_CONTRACTS.QCT_WBT_LAST_TAB):
		return call(CSH_STATS_CONTRACTS.QCT_WBT_LAST_TAB)
	return Tab.SECONDARY


# True when the player who opened the pause menu uses mouse and keyboard.
func csh_keyboard_paused(menu: Node) -> bool:
	var index = menu.get("_player_index")
	if typeof(index) != TYPE_INT or index < 0 or index >= CoopService.connected_players.size():
		return false
	return not CoopService.is_player_using_gamepad(index)
