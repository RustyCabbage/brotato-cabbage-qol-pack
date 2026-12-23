extends "res://ui/menus/shop/coop_shop_player_container.gd"

# coop_reroll_f: in the co-op shop, the mouse-and-keyboard player rerolls
# with F, as in the solo shop, and hides or shows the item tooltip with G,
# which vanilla co-op puts on F. The player's Reroll button shows the F key
# icon as the solo one does, and the panel's "Press [F] to hide tooltip" hint
# shows G. With the game's hold option on and "Reroll on press" off, F is
# held while the button fills, as in solo (shared/reroll_hold.gd: the button
# gets a copy of the solo fill bar). F inside a focused item pop-up (a
# clicked inventory slot) stays the game's.
# Both keys are rebindable (coop_reroll_f_bind and
# coop_reroll_f_tooltip_bind; shared/hotkeys.gd); the solo shop's Reroll
# picker does not apply. A rebound key's name is drawn over the F icon.
#
# A relay node (shared/key_relay.gd), the last child of the shop, hears each
# key before the focus emulators, which consume the keyboard player's keys,
# and runs the panel's per-frame update. It exists only while the switch is
# on.

const CRF_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CRF_RELAY := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/key_relay.gd")
const CRF_KEY_CAP := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/coop_reroll_f/key_cap.gd")
const CRF_KEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/hotkeys.gd")
const CRF_HOLD := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/reroll_hold.gd")
const CRF_REROLL_BIND := "coop_reroll_f_bind"
const CRF_POPUP_BIND := "coop_reroll_f_tooltip_bind"
const CRF_REROLL_CAP_NAME := "CrfRerollCap"
const CRF_ICON_NAME := "CrfKeyIcon"
const CRF_CAP_NAME := "CrfKeyCap"

var _crf_relay: Node = null
var _crf_down := false
# The held key's scancode: the press is read by physical key, the key state
# (Input.is_key_pressed) by scancode.
var _crf_scancode := 0
# Whether the F icon and G hint show now; null until first set.
var _crf_shown = null
# crf_ui_names() when the icon and cap were last set.
var _crf_names := -1


# The relay exists only while the switch is on: the panel listens for switch
# changes (shared/switches.gd) and adds or frees it, and takes its
# icon and cap away when off. Deferred: after the scene's focus emulators.
func _ready() -> void:
	CRF_SWITCHES.qsw_listen(self)
	call_deferred("crf_sync")


# Leaving the tree (the shop closes): the relay is only freed, as its host
# may be leaving too.
func _exit_tree() -> void:
	CRF_RELAY.qrl_drop(_crf_relay)
	_crf_relay = null


func crf_qsw_changed() -> void:
	crf_sync()


func crf_sync() -> void:
	if not CRF_SWITCHES.qsw_on("coop_reroll_f"):
		CRF_RELAY.qrl_free(_crf_relay)
		_crf_relay = null
		if _crf_down:
			crf_end_hold()
		if _crf_shown == true:
			crf_update_ui(false)
		return
	if not is_inside_tree() or CRF_RELAY.qrl_live(_crf_relay):
		return
	var host: Node = Utils.get_scene_node()
	if host == null:
		return
	CRF_RELAY.qrl_free(_crf_relay)
	_crf_relay = CRF_RELAY.qrl_make(host, "CrfKeyRelay", self, "crf_handle_input", "crf_tick")


# Run by the relay every frame (the panel has no _process of its own, so
# nothing runs while the switch is off): the F icon and G cap follow the
# keyboard player, and a release that never reached the relay (focus lost, a
# pause) must not let the fill reroll. A fill that stopped (full, so Reroll
# was pressed) ends the hold, so the release is not taken, as with C.
func crf_tick() -> void:
	var want: bool = crf_wants_ui()
	if want != _crf_shown or (want and crf_ui_names() != _crf_names):
		crf_update_ui(want)
	if not _crf_down:
		return
	if _crf_scancode == 0 or not Input.is_key_pressed(_crf_scancode):
		crf_end_hold()
	elif not CRF_HOLD.qrh_running(crf_reroll_button()):
		_crf_down = false
		_crf_scancode = 0


# F rerolls and G toggles the tooltip for the keyboard player's panel.
# Returns whether the key was used.
func crf_handle_input(event: InputEvent) -> bool:
	if not event is InputEventKey or event.echo:
		return false
	var code: int = CRF_KEYS.qhk_event_code(event)
	var reroll_code: int = CRF_KEYS.qhk_code(CRF_REROLL_BIND)
	if not event.pressed:
		if not _crf_down or (code != reroll_code and event.scancode != _crf_scancode):
			return false
		crf_end_hold()
		get_tree().set_input_as_handled()
		return true
	if not CRF_SWITCHES.qsw_on("coop_reroll_f"):
		return false
	var is_reroll: bool = code == reroll_code
	if not is_reroll and code != CRF_KEYS.qhk_code(CRF_POPUP_BIND):
		return false
	if not CRF_KEYS.qhk_plain(event, code):
		return false
	if not crf_is_keyboard_panel():
		return false
	if not is_reroll:
		if not crf_toggle_popup():
			return false
		get_tree().set_input_as_handled()
		return true
	# The key in a focused pop-up (a clicked inventory slot) stays the game's.
	if is_instance_valid(item_popup) and item_popup.get("_focused") == true:
		return false
	get_tree().set_input_as_handled()
	if not crf_reroll_ready():
		return true
	var button = crf_reroll_button()
	if CRF_HOLD.qrh_holds():
		# The game's _load_button fills the bar and presses at the end.
		if not CRF_HOLD.qrh_running(button) and CRF_HOLD.qrh_start(button):
			_crf_down = true
			_crf_scancode = event.scancode if event.scancode != 0 else code
		return true
	crf_press_reroll()
	return true


# Ends a held F: the fill empties without a reroll.
func crf_end_hold() -> void:
	_crf_down = false
	_crf_scancode = 0
	CRF_HOLD.qrh_end(crf_reroll_button())


# Hides or shows the item tooltip as the game's F does (coop_item_popup.gd
# _input). Returns whether it toggled.
func crf_toggle_popup() -> bool:
	if not is_instance_valid(item_popup):
		return false
	if item_popup.get("_active") != true or item_popup.get("_focused") == true:
		return false
	var hide_popup: bool = not item_popup._hide_popup
	item_popup._hide_popup = hide_popup
	item_popup.visible = not item_popup.visible
	item_popup.emit_signal("popup_toggled", hide_popup, player_index)
	return true


# True when this co-op panel belongs to the mouse-and-keyboard player and
# shows now.
func crf_is_keyboard_panel() -> bool:
	if not RunData.is_coop_run or not is_inside_tree() or not is_visible_in_tree():
		return false
	if get_tree().paused:
		return false
	return player_index >= 0 and player_index == CRF_KEYS.qhk_keyboard_player()


func crf_reroll_button():
	var node: Node = get_parent()
	while node != null:
		if node.has_method("_get_reroll_button"):
			return node._get_reroll_button(player_index)
		node = node.get_parent()
	return null


func crf_reroll_ready() -> bool:
	if not crf_is_keyboard_panel():
		return false
	var button = crf_reroll_button()
	return button != null and is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled


func crf_press_reroll() -> bool:
	if not crf_reroll_ready():
		return false
	crf_reroll_button().emit_signal("pressed")
	return true


func crf_wants_ui() -> bool:
	return CRF_SWITCHES.qsw_on("coop_reroll_f") and crf_is_keyboard_panel()


# Changes when a key or picker is saved (shared/hotkeys.gd); a change redraws
# the icon and caps.
static func crf_ui_names() -> int:
	return CRF_KEYS.qhk_rev()


# Shows the F icon on Reroll and the G cap on the tooltip hint, or takes
# them away.
func crf_update_ui(show: bool) -> void:
	_crf_shown = show
	_crf_names = crf_ui_names()
	var button = crf_reroll_button()
	if button != null and is_instance_valid(button):
		var reroll: bool = show
		var rebound: bool = CRF_KEYS.qhk_code(CRF_REROLL_BIND) != CRF_KEYS.qhk_game_code("ui_info")
		CRF_HOLD.qrh_show_key(
			button,
			player_index,
			reroll,
			CRF_KEYS.qhk_name(CRF_REROLL_BIND),
			rebound,
			CRF_ICON_NAME,
			CRF_REROLL_CAP_NAME
		)
	if is_instance_valid(_toggle_popup_hint):
		var icon = _toggle_popup_hint.get("_key_icon")
		if icon is TextureRect:
			crf_set_cap(icon, show)


# The hint's key icon (F for ui_info) gets a G cap drawn over it.
func crf_set_cap(icon: TextureRect, show: bool) -> void:
	var cap = icon.get_node_or_null(CRF_CAP_NAME)
	if cap == null:
		if not show:
			return
		cap = CRF_KEY_CAP.new()
		cap.name = CRF_CAP_NAME
		var label = _toggle_popup_hint.get("_label1")
		if label is Control:
			cap.crf_font = label.get_font("font")
		icon.add_child(cap)
	cap.crf_letter = CRF_KEYS.qhk_name(CRF_POPUP_BIND)
	cap.visible = show
	cap.update()
