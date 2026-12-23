extends "res://ui/menus/run/character_selection.gd"

# random_pick_key: on character selection, the R key does what confirming the
# Random element does, for the mouse-and-keyboard player (solo: the player;
# co-op: the joined player not on a gamepad). Keys are read by physical
# position, so it is the same key on any layout. In co-op the player's cursor
# first moves to their Random element, as if they had walked there, then the
# game's press runs (so a locked pick behaves as Random does in the game, or
# as coop_select_lock_back makes it when that switch is on).
#
# The key is rebindable (random_pick_key_bind, shared/hotkeys.gd). A relay
# node (shared/key_relay.gd), the screen's last child, hears it before the co-op
# focus emulators, which consume the keyboard player's keys (all but the
# game's own, such as R, its ui_ban). Godot 3 calls the vanilla _ready as
# well as this one; do not call it here.

const RPK_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const RPK_KEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/hotkeys.gd")
const RPK_RELAY := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/key_relay.gd")
const RPK_BIND := "random_pick_key_bind"


# The relay follows the switch the next time the screen is built.
func _ready() -> void:
	if not RPK_SWITCHES.qsw_on("random_pick_key"):
		return
	call_deferred("rpk_add_relay")


func rpk_add_relay() -> void:
	if not is_inside_tree() or has_node("RpkKeyRelay"):
		return
	RPK_RELAY.qrl_make(self, "RpkKeyRelay", self, "rpk_handle_input")


func rpk_handle_input(event: InputEvent) -> void:
	if not RPK_SWITCHES.qsw_on("random_pick_key"):
		return
	if not rpk_is_key(event):
		return
	var player_index: int = RPK_KEYS.qhk_keyboard_player()
	if player_index < 0 or not rpk_can_pick(player_index):
		return
	var element = rpk_random_element(player_index)
	if element == null:
		return
	get_tree().set_input_as_handled()
	rpk_press(element, player_index)


# A first press of the key, with no modifier held.
func rpk_is_key(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo:
		return false
	var code: int = RPK_KEYS.qhk_event_code(event)
	if not RPK_KEYS.qhk_plain(event, code):
		return false
	return code == RPK_KEYS.qhk_code(RPK_BIND)


# Whether the screen takes a pick now: shown, not leaving, no dialog or
# dropdown open, and no pick held (see below).
func rpk_can_pick(player_index: int) -> bool:
	if not is_inside_tree() or not is_visible_in_tree() or get_tree().paused:
		return false
	if __going_back or BugReporter.visible:
		return false
	if player_index >= _has_player_selected.size():
		return false
	if is_instance_valid(_zone_selection_button) and _zone_selection_button.get_popup().visible:
		return false
	if (
		_mode_selection_button != null
		and is_instance_valid(_mode_selection_button)
		and _mode_selection_button.get_popup().visible
	):
		return false
	if not _has_player_selected[player_index]:
		return true
	# Solo moves on at once. In co-op the game's press on Random over a locked
	# pick swaps the held character without showing it, so R waits for the
	# player to unpick, unless coop_select_lock_back handles Random over a pick.
	return RunData.is_coop_run and RPK_SWITCHES.qsw_on("coop_select_lock_back")


# The player's Random element, when it shows.
func rpk_random_element(player_index: int) -> InventoryElement:
	var inventories: Array = _get_inventories()
	if inventories.empty():
		return null
	var inventory = inventories[player_index % inventories.size()]  # qol-check: nonzero
	if inventory == null or not is_instance_valid(inventory):
		return null
	for child in inventory.get_children():
		if child is InventoryElement and child.is_random and child.is_visible_in_tree():
			return child
	return null


# Moves the co-op player's cursor to Random, then presses it as their confirm
# would. In solo the press alone (the game moves on to weapon selection).
func rpk_press(element: InventoryElement, player_index: int) -> void:
	if not RunData.is_coop_run:
		element.emit_signal("pressed")
		return
	var emulator = _get_focus_emulator(player_index)
	if emulator != null and is_instance_valid(emulator) and emulator.focused_control != element:
		emulator.focused_control = element
	FocusEmulatorSignal.emit(element, "pressed", player_index)
