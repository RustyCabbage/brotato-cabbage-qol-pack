extends "res://ui/menus/shop/base_shop.gd"

# pad_triggers: in the shop, each controller's left trigger is Go (co-op:
# ready) and its right trigger is Reroll. The shoulder
# buttons still turn the tabs and pages. Pickers as for the shop keys: "on"
# moves the focus to the button first and presses it with the next pull, so a
# stray pull does not start the wave (Go's default); "quick" presses at once
# (Reroll's default). With the game's hold option on (and reroll_press off)
# the right trigger is held while the button's fill runs. Both buttons show
# the trigger's name to a player on a controller.

const PTR_PAD := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/pad_triggers/pad.gd")
const PTR_PAGE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/shop_page.gd")
const PTR_HOLD := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/reroll_hold.gd")

var _ptr_relay: Node = null
# The players whose held right trigger is filling Reroll: {player: key}.
var _ptr_held := {}
# Pulled triggers (pad.gd ptr_read): {key: the pack took the pull}.
var _ptr_pulls := {}
# The hint names each player's buttons now show.
var _ptr_hints := {}


func _ready() -> void:
	PTR_PAD.PTR_SWITCHES.qsw_listen(self)
	var ptr_error = Input.connect("joy_connection_changed", self, "ptr_on_joy_changed")
	# After the scene's focus emulators.
	call_deferred("ptr_sync")


# Nothing is heard while paused or from a pad that left: a pull's release can
# be lost, so the pulls and their fill are dropped.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		ptr_forget()
	elif what == NOTIFICATION_UNPAUSED:
		PTR_PAD.ptr_seed(_ptr_pulls)


func ptr_on_joy_changed(_device: int, _connected: bool) -> void:
	ptr_forget()


func ptr_forget() -> void:
	ptr_end_holds()
	_ptr_pulls.clear()


func ptr_qsw_changed() -> void:
	ptr_sync()


func ptr_sync() -> void:
	ptr_update_hints()
	if not PTR_PAD.PTR_SWITCHES.qsw_on("pad_triggers"):
		ptr_end_holds()
		PTR_PAD.PTR_RELAY.qrl_free(_ptr_relay)
		_ptr_relay = null
		return
	if not is_inside_tree() or PTR_PAD.PTR_RELAY.qrl_live(_ptr_relay):
		return
	PTR_PAD.PTR_RELAY.qrl_free(_ptr_relay)
	PTR_PAD.ptr_seed(_ptr_pulls)
	_ptr_relay = PTR_PAD.ptr_relay(self, "PtrPadRelay", self, "ptr_handle_input")


func ptr_handle_input(event: InputEvent) -> bool:
	var read: Array = PTR_PAD.ptr_read(event, _ptr_pulls)
	if read.empty() or not is_inside_tree():
		return false
	var go: bool = read[0] == JOY_L2
	var key: String = read[2]
	if read[1] < 0:
		if not go:
			for player_index in _ptr_held.keys():
				if _ptr_held[player_index] == key:
					ptr_end_hold(player_index)
		return false
	if get_tree().paused or BugReporter.visible:
		return false
	if read[1] == 0:
		if _ptr_pulls[key]:
			PTR_PAD.ptr_take(self)
		return _ptr_pulls[key]
	var player_index: int = PTR_PAD.ptr_player(event.device, read[0])
	if player_index < 0:
		return false
	var mode: String = PTR_PAD.ptr_mode(PTR_PAD.PTR_GO if go else PTR_PAD.PTR_REROLL)
	if mode == PTR_PAD.PTR_KEYS.QHK_OFF:
		return false
	# Co-op: a ready player's right trigger takes the ready back and does
	# nothing else, as in the game (done here: the game hears only buttons).
	if not go and RunData.is_coop_run and _player_pressed_go_button[player_index]:
		_ptr_pulls[key] = true
		PTR_PAD.ptr_take(self)
		_clear_go_button_pressed(player_index)
		return true
	_ptr_pulls[key] = true
	PTR_PAD.ptr_take(self)
	if not PTR_PAGE.qsp_shows(self, player_index, go):
		return true
	var button = _get_go_button(player_index) if go else _get_reroll_button(player_index)
	if button == null or not is_instance_valid(button) or not button.is_visible_in_tree():
		return true
	if button.disabled:
		return true
	var focused = Utils.get_player_focused_control(button, player_index)
	if mode == PTR_PAD.PTR_KEYS.QHK_ON and focused != button:
		ptr_focus(button, player_index)
		return true
	if go:
		# Co-op: the game clears ready only when Go loses the focus, so a
		# quick pull takes the focus there first.
		if RunData.is_coop_run and focused != button:
			ptr_focus(button, player_index)
	elif PTR_HOLD.qrh_holds():
		if PTR_HOLD.qrh_start(button):
			_ptr_held[player_index] = key
		return true
	button.emit_signal("pressed")
	return true


func ptr_focus(control: Control, player_index: int) -> void:
	if RunData.is_coop_run:
		Utils.focus_player_control(control, player_index)
	else:
		control.grab_focus()


# Ends a player's held Reroll: the fill empties without a reroll.
func ptr_end_hold(player_index: int) -> void:
	if _ptr_held.erase(player_index):
		PTR_HOLD.qrh_end(_get_reroll_button(player_index))


func ptr_end_holds() -> void:
	for player_index in _ptr_held.keys():
		ptr_end_hold(player_index)


func _process(_delta: float) -> void:
	# The trigger let go, or the Shop page gone: the fill must not reroll.
	for player_index in _ptr_held.keys():
		if not _ptr_pulls.has(_ptr_held[player_index]) or not PTR_PAGE.qsp_shows(self, player_index):
			ptr_end_hold(player_index)
	if _ptr_hints.empty() and not PTR_PAD.PTR_SWITCHES.qsw_on("pad_triggers"):
		return
	ptr_update_hints()


# Puts the trigger names on each controller player's Go and Reroll, or takes
# them away. Only a change touches the buttons.
func ptr_update_hints() -> void:
	if not is_inside_tree():
		return
	var count: int = RunData.get_player_count() if RunData.is_coop_run else 1
	for player_index in count:
		var names: Array = PTR_PAD.ptr_names(player_index)
		var go_name: String = ""
		var reroll_name: String = ""
		if not names.empty():
			if PTR_PAD.ptr_mode(PTR_PAD.PTR_GO) != PTR_PAD.PTR_KEYS.QHK_OFF:
				go_name = names[0]
			if PTR_PAD.ptr_mode(PTR_PAD.PTR_REROLL) != PTR_PAD.PTR_KEYS.QHK_OFF:
				reroll_name = names[1]
		var want := [go_name, reroll_name]
		if want == _ptr_hints.get(player_index, ["", ""]):
			continue
		if want == ["", ""]:
			_ptr_hints.erase(player_index)
		else:
			_ptr_hints[player_index] = want
		PTR_PAD.ptr_hint(_get_go_button(player_index), go_name)
		PTR_PAD.ptr_hint(_get_reroll_button(player_index), reroll_name)
