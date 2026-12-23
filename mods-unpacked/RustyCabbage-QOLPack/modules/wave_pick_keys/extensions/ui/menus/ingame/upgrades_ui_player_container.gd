extends "res://ui/menus/ingame/upgrades_ui_player_container.gd"

# wave_pick_keys: on the end-of-wave screen (level-up cards and item boxes),
# the bottom-row letter keys press its buttons for the mouse-and-keyboard
# player (W A S D scroll there, so they stay the game's):
# - level-up: Z, X, C, V choose the cards left to right; F rerolls in
#   co-op too, as the game's F does in solo (held when the game's hold
#   option is on and reroll_press is off, shared/reroll_hold.gd; the co-op
#   Reroll button gets a copy of the solo fill bar and the solo F key icon);
# - item box: Z Take, X Recycle, and when a Mechanize item asks for a
#   choice, C and V pick the left and right choice.
# The game's own keys stay: F recycles and rerolls in solo, R bans in an
# item box. Keys are read by physical position, so they are the same keys on
# any layout (W X C V on AZERTY). The cards, Take, Recycle and the Mechanize
# choices show their key as a small cap in the button's corner
# (shared/key_hint.gd) while the player uses mouse and keyboard.
# Pickers wave_pick_cards (Z to V) and wave_pick_reroll (F), each Off, On or
# Quick: "on" moves the focus to the
# button with the first press and presses it with a press while it has the
# focus; "quick" presses at once. Both keys are rebindable
# (wave_pick_cards_bind, wave_pick_reroll_bind; shared/hotkeys.gd). In solo
# the game's own F stays the game's in every mode (one press rerolls, as in
# vanilla); another reroll key is the pack's, which fills the solo button's
# bar as the game's F does and follows the picker.
#
# A relay node (shared/key_relay.gd), the last child of the screen, hears
# each key before the panel and the co-op focus emulators (which consume
# every key of the mouse-and-keyboard player).
#
# Godot 3 calls the vanilla _ready, _input and _process as well as these;
# do not call them here.

const WPK_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WPK_RELAY := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/key_relay.gd")
const WPK_KEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/hotkeys.gd")
const WPK_HOLD := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/reroll_hold.gd")
const WPK_HINT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/key_hint.gd")
# Bindings: slots 0 to 3 (cards left to right; item box Take, Recycle, left
# and right Mechanize choice), and Reroll.
const WPK_CARDS := "wave_pick_cards"
const WPK_CARDS_BIND := "wave_pick_cards_bind"
const WPK_REROLL := "wave_pick_reroll"
const WPK_REROLL_BIND := "wave_pick_reroll_bind"
const WPK_KEY_ICON_NAME := "WpkKeyIcon"
const WPK_CAP_NAME := "WpkKeyCap"

var _wpk_relay: Node = null
# Whether the key hints show now; null until first set.
var _wpk_hints_shown = null
# F started a held reroll that its release ends.
var _wpk_reroll_held := false
# The held reroll key's scancode, for a release that never reaches the relay.
var _wpk_reroll_scancode := 0
# shared/hotkeys.gd qhk_rev() when the hints were last set.
var _wpk_keys_rev := -1


# The relay exists only while the switch is on: the panel listens for switch
# changes (shared/switches.gd) and adds or frees it.
func _ready() -> void:
	WPK_SWITCHES.qsw_listen(self)
	call_deferred("wpk_sync_relay")


func wpk_qsw_changed() -> void:
	wpk_sync_relay()


func _exit_tree() -> void:
	WPK_RELAY.qrl_drop(_wpk_relay)
	_wpk_relay = null


func _process(_delta: float) -> void:
	# The pack's co-op fill never completes on a panel whose cards went away
	# (finished, item box, hidden screen).
	if _wpk_reroll_held and not (is_visible_in_tree() and _upgrades_container.is_visible_in_tree()):
		wpk_cancel_fill()
	elif _wpk_reroll_held and _wpk_reroll_scancode != 0 and not Input.is_key_pressed(_wpk_reroll_scancode):
		wpk_handle_reroll(false, false)
	# Off and no hint left to take away: nothing to do.
	if _wpk_hints_shown != true and not WPK_SWITCHES.qsw_on("wave_pick_keys"):
		return
	if not is_visible_in_tree():
		return
	# A key or picker saved in the Options (pause menu) redraws the hints.
	if wpk_wants_hints() != _wpk_hints_shown or WPK_KEYS.qhk_rev() != _wpk_keys_rev:
		wpk_update_hints()


func show_upgrades_for_level(level: int) -> void:
	.show_upgrades_for_level(level)
	if _wpk_hints_shown == true or WPK_SWITCHES.qsw_on("wave_pick_keys"):
		wpk_update_hints()


func show_item(item_data: ItemParentData) -> void:
	.show_item(item_data)
	if _wpk_hints_shown == true or WPK_SWITCHES.qsw_on("wave_pick_keys"):
		wpk_update_hints()


# Adds the relay as the last child of the screen (the panel's scene owner:
# upgrades_ui.tscn or coop_upgrades_ui.tscn), after the co-op focus emulators,
# while the switch is on. Turned off, the relay goes, so a held F's
# release would not reach the panel: the pack's fill ends here instead.
func wpk_sync_relay() -> void:
	if not WPK_SWITCHES.qsw_on("wave_pick_keys"):
		if _wpk_reroll_held:
			wpk_cancel_fill()
		WPK_RELAY.qrl_free(_wpk_relay)
		_wpk_relay = null
		return
	if not is_inside_tree() or WPK_RELAY.qrl_live(_wpk_relay):
		return
	var host: Node = owner
	if host == null or not is_instance_valid(host) or not host.is_a_parent_of(self):
		host = get_parent()
	if host == null:
		return
	WPK_RELAY.qrl_free(_wpk_relay)
	_wpk_relay = WPK_RELAY.qrl_make(host, "WpkKeyRelay", self, "wpk_handle_input")


# Presses the button a letter key names, when this is the keyboard player's
# panel and its cards or item box show. While they show, Z to V are used
# even when they press nothing (a fourth card that is not there, C on an
# item without a choice, the short wait after a press). Returns whether the
# key was used.
func wpk_handle_input(event: InputEvent) -> bool:
	if not event is InputEventKey or event.echo:
		return false
	var code: int = WPK_KEYS.qhk_event_code(event)
	var reroll_mode: String = WPK_KEYS.qhk_mode(WPK_REROLL)
	var is_reroll: bool = reroll_mode != WPK_KEYS.QHK_OFF and code == WPK_KEYS.qhk_code(WPK_REROLL_BIND)
	# The release of a held reroll key always ends the hold (even with a
	# modifier down or the switch turned off meanwhile), or the fill would
	# reroll.
	if not event.pressed and _wpk_reroll_held:
		if code == WPK_KEYS.qhk_code(WPK_REROLL_BIND) or event.scancode == _wpk_reroll_scancode:
			return wpk_handle_reroll(false, false)
	if not WPK_SWITCHES.qsw_on("wave_pick_keys"):
		return false
	if not WPK_KEYS.qhk_plain(event, code):
		return false
	if is_reroll:
		# The game's own reroll key in solo (ui_info, F) stays the game's in
		# every mode: its press rerolls (or starts the game's fill) as in
		# vanilla, never only moves the focus. Only a pack key focuses first.
		if not RunData.is_coop_run and InputMap.event_is_action(event, "ui_info"):
			return false
		if event.pressed and reroll_mode != WPK_KEYS.QHK_QUICK and wpk_pan_to_reroll():
			return true
		if event.pressed:
			_wpk_reroll_scancode = event.scancode if event.scancode != 0 else code
		return wpk_handle_reroll(event.pressed, true)
	if not event.pressed:
		return false
	var cards_mode: String = WPK_KEYS.qhk_mode(WPK_CARDS)
	if cards_mode == WPK_KEYS.QHK_OFF:
		return false
	var slot: int = WPK_KEYS.qhk_slot(WPK_CARDS_BIND, code)
	if slot < 0 or not wpk_owns_keys():
		return false
	get_tree().set_input_as_handled()
	if _button_pressed:
		return true
	var button = wpk_button_for_slot(slot)
	if button == null:
		return true
	if cards_mode == WPK_KEYS.QHK_QUICK or wpk_focused_control() == button:
		# A Reroll fill still running (F held) would end after this pick and
		# reroll the next cards, or show cards again after the last pick.
		wpk_cancel_fill()
		button.emit_signal("pressed")
	else:
		wpk_focus(button)
	return true


# The pack's reroll key ("on") with focus off Reroll on the level-up cards
# moves the focus to Reroll and uses the key; with the focus on it, the key
# goes on to wpk_handle_reroll. Never for the game's own solo F. Returns
# whether the key was used.
func wpk_pan_to_reroll() -> bool:
	if not wpk_owns_keys() or not _upgrades_container.is_visible_in_tree():
		return false
	var button = _reroll_button
	if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		return false
	if _button_pressed or wpk_focused_control() == button:
		return false
	wpk_focus(button)
	get_tree().set_input_as_handled()
	return true


# The control that has this player's focus, or null.
func wpk_focused_control():
	if not RunData.is_coop_run:
		return get_focus_owner()
	var emulator = get("focus_emulator")
	if emulator == null or not is_instance_valid(emulator):
		return null
	var focused = emulator.focused_control
	return focused if focused != null and is_instance_valid(focused) else null


# Moves this player's focus to control, as the arrow keys would.
func wpk_focus(control: Control) -> void:
	if not RunData.is_coop_run:
		control.grab_focus()
		return
	var emulator = get("focus_emulator")
	if emulator != null and is_instance_valid(emulator):
		emulator.focused_control = control


# The reroll key on the level-up cards presses Reroll; with the game's hold
# option on (and reroll_press off), a press starts the button's own fill and
# the release stops it, as F does in vanilla solo. In solo the game's own F
# (reroll_button.gd) does this itself and never gets here. In an item box the
# key passes on (vanilla solo F Recycles; nothing in co-op). handled: the
# release is this key's (not a lost one found by _process).
func wpk_handle_reroll(pressed: bool, handled: bool = true) -> bool:
	var button = _reroll_button
	if not pressed:
		if not _wpk_reroll_held:
			return false
		_wpk_reroll_held = false
		_wpk_reroll_scancode = 0
		WPK_HOLD.qrh_end(button)
		if handled:
			get_tree().set_input_as_handled()
		return true
	if not wpk_owns_keys() or not _upgrades_container.is_visible_in_tree():
		return false
	get_tree().set_input_as_handled()
	if _button_pressed or not is_instance_valid(button):
		return true
	if not button.is_visible_in_tree() or button.disabled:
		return true
	# The co-op button gets a copy of the solo fill bar (shared/reroll_hold.gd),
	# so F is held there too, as in solo.
	if WPK_HOLD.qrh_holds():
		if not WPK_HOLD.qrh_running(button):
			_wpk_reroll_held = WPK_HOLD.qrh_start(button)
	else:
		button.emit_signal("pressed")
	return true


# Ends a Reroll fill still running on this panel: the game's own (solo F) or
# the pack's.
func wpk_cancel_fill() -> void:
	_wpk_reroll_held = false
	_wpk_reroll_scancode = 0
	WPK_HOLD.qrh_end(_reroll_button)


# A pick by any means (mouse, Enter, a pad) ends the pack's co-op fill, which
# vanilla co-op does not have; the game's own solo fill is left as vanilla
# has it (only the pack's keys end it, in wpk_handle_input).
func _on_choose_button_pressed(upgrade: UpgradeData) -> void:
	if _wpk_reroll_held:
		wpk_cancel_fill()
	._on_choose_button_pressed(upgrade)


func _on_TakeButton_pressed():
	if _wpk_reroll_held:
		wpk_cancel_fill()
	._on_TakeButton_pressed()


func _on_DiscardButton_pressed():
	if _wpk_reroll_held:
		wpk_cancel_fill()
	._on_DiscardButton_pressed()


# True when this panel shows its cards or item box for the mouse-and-keyboard
# player and the player's focus is not in a weapon pop-up. The game pauses
# the tree only for its pause menu, where these keys do nothing.
func wpk_owns_keys() -> bool:
	if not is_inside_tree() or not is_visible_in_tree() or get_tree().paused:
		return false
	if not _upgrades_container.is_visible_in_tree() and not _items_container.is_visible_in_tree():
		return false
	if not wpk_is_keyboard_player():
		return false
	return not wpk_focus_in_blockers()


func wpk_is_keyboard_player() -> bool:
	return player_index >= 0 and player_index == WPK_KEYS.qhk_keyboard_player()


# True while the player's focus is in a weapon pop-up or the weapon list
# (combine, Mechanize upgrade): keys there belong to the pop-up.
func wpk_focus_in_blockers() -> bool:
	if not RunData.is_coop_run:
		return _is_focus_in_blockers()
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


# The button the key for slot presses now, or null.
func wpk_button_for_slot(slot: int) -> Button:
	var button: Button = null
	if _items_container.visible:
		match slot:
			0:
				button = _take_button
			1:
				button = _discard_button
			2:
				button = _meca_effect_button_0
			3:
				button = _meca_effect_button_1
	elif _upgrades_container.visible:
		var uis: Array = _get_upgrade_uis()
		if slot < uis.size() and uis[slot].visible:
			button = uis[slot].button
	if button == null or not is_instance_valid(button):
		return null
	if not button.is_visible_in_tree() or button.disabled:
		return null
	return button


func wpk_wants_hints() -> bool:
	if not WPK_SWITCHES.qsw_on("wave_pick_keys") or not wpk_is_keyboard_player():
		return false
	return not Utils.is_player_using_gamepad(player_index)


# Puts the bound key's cap on the cards (co-op Choose too), Take, Recycle
# and the Mechanize choice buttons, or takes it off (shared/key_hint.gd), and
# shows the reroll key icon on the co-op keyboard player's Reroll. A rebound
# reroll key gets a cap with its name over the key icon (solo: the scene's
# own, where the game's F still works too). Picker Off takes that key's
# hints away.
func wpk_update_hints() -> void:
	var show: bool = wpk_wants_hints()
	_wpk_hints_shown = show
	_wpk_keys_rev = WPK_KEYS.qhk_rev()
	var cards: bool = show and WPK_KEYS.qhk_mode(WPK_CARDS) != WPK_KEYS.QHK_OFF
	var names: Array = WPK_KEYS.qhk_shown_names(WPK_CARDS_BIND)
	var picture: Texture = WPK_HINT.qkh_picture(_reroll_button, player_index) if cards else null
	var uis: Array = _get_upgrade_uis()
	for i in uis.size():
		if is_instance_valid(uis[i]) and i < names.size():
			WPK_HINT.qkh_set(uis[i].get("button"), names[i], cards, picture)
	var box_buttons := [_take_button, _discard_button, _meca_effect_button_0, _meca_effect_button_1]
	for i in box_buttons.size():
		if i < names.size():
			WPK_HINT.qkh_set(box_buttons[i], names[i], cards, picture)
	if is_instance_valid(_reroll_button):
		var reroll: bool = show and WPK_KEYS.qhk_mode(WPK_REROLL) != WPK_KEYS.QHK_OFF
		var rebound: bool = WPK_KEYS.qhk_code(WPK_REROLL_BIND) != WPK_KEYS.qhk_game_code("ui_info")
		WPK_HOLD.qrh_show_key(
			_reroll_button,
			player_index,
			reroll,
			WPK_KEYS.qhk_name(WPK_REROLL_BIND),
			rebound,
			WPK_KEY_ICON_NAME,
			WPK_CAP_NAME
		)
