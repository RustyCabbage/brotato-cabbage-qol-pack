extends "res://ui/menus/shop/item_popup.gd"

# weapon_menu_keys: in a weapon's pop-up with buttons (shop and end-of-wave
# screen, solo and co-op; coop_item_popup.gd extends this script), keys press
# its buttons for the mouse-and-keyboard player:
# Z Upgrades (combine_preview), X Combine, C Mechanize (the game's Upgrade
# button, Primal Dread), V Recycle. While Mechanize shows its two stat
# choices, C and V pick the left and right choice, as on the level-up item
# box (the game puts the focus on the left choice when they show, so with
# "on" the next C picks it). Cancel stays on the game's cancel key (Escape). The pop-up shows at
# most five buttons (Upgrades, Combine, Mechanize, Recycle, Cancel), and the
# number keys already turn pages, so the letter row is used.
# Picker weapon_menu_pick (Off, On, Quick) and rebindable keys
# (weapon_menu_pick_bind, shared/hotkeys.gd), as the shop and level-up keys:
# "on" moves the focus to the button with the first press and presses it with
# a press while it has the focus; "quick" presses at once. With the game's
# hold option on, Recycle by key fills the game's bar while the key is held,
# as Enter on the button does. Keys are read by physical position.
# The keys act only while this pop-up holds the player's focus (opened with
# its buttons); the shop and level-up keys leave such a pop-up alone. The
# buttons show their key as a small cap (shared/key_hint.gd) while the
# keyboard is in use.
#
# A relay node (shared/key_relay.gd), the scene's last child, hears each key
# before the co-op focus emulators. It exists only while the switch is on.

const WMK_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WMK_RELAY := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/key_relay.gd")
const WMK_KEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/hotkeys.gd")
const WMK_HINT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/key_hint.gd")
const WMK_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
const WMK_KEY := "weapon_menu_keys"
const WMK_PICK := "weapon_menu_pick"
const WMK_BIND := "weapon_menu_pick_bind"

var _wmk_relay: Node = null
# The key holding a Recycle fill: its scancode and physical code, or 0.
var _wmk_hold_scancode := 0
var _wmk_hold_code := 0


# On every entry to the tree (a moved ancestor takes the relay away in
# _exit_tree). Deferred: after the scene's focus emulators.
func _enter_tree() -> void:
	WMK_SWITCHES.qsw_listen(self)
	call_deferred("wmk_sync")


func wmk_qsw_changed() -> void:
	wmk_sync()


func _exit_tree() -> void:
	WMK_RELAY.qrl_drop(_wmk_relay)
	_wmk_relay = null


# Adds the relay while the switch is on, frees it while off.
func wmk_sync() -> void:
	if not is_instance_valid(self):
		return
	wmk_update_hints()
	if not WMK_SWITCHES.qsw_on(WMK_KEY):
		wmk_end_hold()
		WMK_RELAY.qrl_free(_wmk_relay)
		_wmk_relay = null
		return
	if not is_inside_tree() or WMK_RELAY.qrl_live(_wmk_relay):
		return
	var host: Node = get_tree().current_scene
	if host == null:
		return
	WMK_RELAY.qrl_free(_wmk_relay)
	_wmk_relay = WMK_RELAY.qrl_make(host, "WmkKeyRelay", self, "wmk_handle_input")


func focus() -> void:
	.focus()
	wmk_update_hints()


func hide(_player_index := -1) -> void:
	.hide(_player_index)
	wmk_update_hints()


# Presses (or focuses) the button a key names. Returns whether the key was
# used. While the pop-up holds the keyboard player's focus, the four keys are
# used even when they name no button (no Upgrades or Mechanize shown).
func wmk_handle_input(event: InputEvent) -> bool:
	if not event is InputEventKey or event.echo:
		return false
	var code: int = WMK_KEYS.qhk_event_code(event)
	# The release of the key holding a Recycle fill always ends it.
	if not event.pressed:
		if _wmk_hold_scancode != 0 and (event.scancode == _wmk_hold_scancode or code == _wmk_hold_code):
			wmk_end_hold()
			get_tree().set_input_as_handled()
			return true
		return false
	if not WMK_SWITCHES.qsw_on(WMK_KEY):
		return false
	var mode: String = WMK_KEYS.qhk_mode(WMK_PICK)
	if mode == WMK_KEYS.QHK_OFF:
		return false
	var slot: int = WMK_KEYS.qhk_slot(WMK_BIND, code)
	if slot < 0 or not WMK_KEYS.qhk_plain(event, code) or not wmk_owns_keys():
		return false
	get_tree().set_input_as_handled()
	var button = wmk_button_for_slot(slot)
	if button == null:
		return true
	if mode == WMK_KEYS.QHK_QUICK or Utils.get_player_focused_control(self, player_index) == button:
		wmk_press(button, event, code)
	else:
		Utils.focus_player_control(button, player_index)
	return true


# True when this pop-up shows its buttons with the keyboard player's focus in
# it, outside the pause menu.
func wmk_owns_keys() -> bool:
	if not is_inside_tree() or not is_visible_in_tree() or get_tree().paused:
		return false
	if not _focused or not buttons_enabled or not _item_data is WeaponData:
		return false
	return player_index >= 0 and player_index == WMK_KEYS.qhk_keyboard_player()


# The button for a key slot now (0 Upgrades, 1 Combine, 2 Mechanize, 3
# Recycle; with the Mechanize choices shown, 2 and 3 are the left and right
# choice), or null when it is hidden or disabled.
func wmk_button_for_slot(slot: int):
	var button = null
	if _pending_upgrade != null:
		if slot == 2:
			button = _effect_button_0
		elif slot == 3:
			button = _effect_button_1
	else:
		match slot:
			0:
				button = get(WMK_CONTRACTS.QCT_COMBINE_PREVIEW_BUTTON)
			1:
				button = _combine_button
			2:
				button = _upgrade_button
			3:
				button = _discard_button
	if button == null or not is_instance_valid(button) or not button is BaseButton:
		return null
	if not button.is_visible_in_tree() or button.disabled:
		return null
	return button


# Presses the button as a click would. Recycle with the game's hold option
# starts the game's own fill, which the key's release ends.
func wmk_press(button: BaseButton, event: InputEventKey, code: int) -> void:
	if button == _discard_button and _requires_recycle_hold():
		if _wmk_hold_scancode == 0:
			_wmk_hold_scancode = event.scancode if event.scancode != 0 else code
			_wmk_hold_code = code
			_start_recycle_hold()
		return
	button.emit_signal("pressed")


# Ends a Recycle fill the key started: the game's loop then empties the bar
# without recycling.
func wmk_end_hold() -> void:
	if _wmk_hold_scancode == 0:
		return
	_wmk_hold_scancode = 0
	_wmk_hold_code = 0
	_recycle_button_held = false


func wmk_wants_hints() -> bool:
	if not WMK_SWITCHES.qsw_on(WMK_KEY) or WMK_KEYS.qhk_mode(WMK_PICK) == WMK_KEYS.QHK_OFF:
		return false
	if not _focused or not buttons_enabled or player_index < 0 or player_index != WMK_KEYS.qhk_keyboard_player():
		return false
	return not Utils.is_player_using_gamepad(player_index)


# Puts each key's cap on its button (Mechanize choices too) while the pop-up
# holds the focus, or takes them away (shared/key_hint.gd). Set when the
# pop-up takes or loses the focus and when a switch changes.
func wmk_update_hints() -> void:
	if not is_inside_tree():
		return
	var show: bool = wmk_wants_hints()
	var names: Array = WMK_KEYS.qhk_shown_names(WMK_BIND)
	var picture: Texture = wmk_key_picture() if show else null
	var buttons := [get(WMK_CONTRACTS.QCT_COMBINE_PREVIEW_BUTTON), _combine_button, _upgrade_button, _discard_button]
	for slot in buttons.size():
		var key_name: String = str(names[slot]) if slot < names.size() else ""
		WMK_HINT.qkh_set(buttons[slot], key_name, show, picture)
	var choices := [_effect_button_0, _effect_button_1]
	for i in choices.size():
		var slot: int = 2 + i
		var key_name: String = str(names[slot]) if slot < names.size() else ""
		WMK_HINT.qkh_set(choices[i], key_name, show, picture)


# The game's key picture for the caps: co-op from CoopService, solo the one
# the scene's Reroll button shows (shop), else none (plain caps).
func wmk_key_picture() -> Texture:
	var reroll = null
	var scene: Node = get_tree().current_scene if is_inside_tree() else null
	if not RunData.is_coop_run and scene != null and scene.has_method("_get_reroll_button"):
		reroll = scene.call("_get_reroll_button", 0)
	return WMK_HINT.qkh_picture(reroll, player_index)
