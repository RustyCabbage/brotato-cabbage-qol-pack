extends "res://ui/menus/ingame/upgrades_ui_player_container.gd"

# pad_triggers: on the level-up cards the player's right trigger is Reroll,
# as in the shop (../shop/base_shop.gd, same picker). The shoulder buttons
# still turn the tabs. Item boxes have no Reroll and are left alone.

const PTR_PAD := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/pad_triggers/pad.gd")
const PTR_HOLD := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/reroll_hold.gd")

var _ptr_relay: Node = null
# The trigger key of the held Reroll, or "".
var _ptr_holding := ""
# Pulled triggers (pad.gd ptr_read): {key: the pack took the pull}.
var _ptr_pulls := {}
var _ptr_hint := ""


func _ready() -> void:
	PTR_PAD.PTR_SWITCHES.qsw_listen(self)
	var ptr_error = Input.connect("joy_connection_changed", self, "ptr_on_joy_changed")
	# After the screen's focus emulators.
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
	ptr_end_hold()
	_ptr_pulls.clear()


func ptr_qsw_changed() -> void:
	ptr_sync()


func _exit_tree() -> void:
	PTR_PAD.PTR_RELAY.qrl_drop(_ptr_relay)
	_ptr_relay = null


func ptr_sync() -> void:
	ptr_update_hint()
	if not PTR_PAD.PTR_SWITCHES.qsw_on("pad_triggers"):
		ptr_end_hold()
		PTR_PAD.PTR_RELAY.qrl_free(_ptr_relay)
		_ptr_relay = null
		return
	if not is_inside_tree() or PTR_PAD.PTR_RELAY.qrl_live(_ptr_relay):
		return
	PTR_PAD.PTR_RELAY.qrl_free(_ptr_relay)
	var host: Node = owner if owner != null else self
	PTR_PAD.ptr_seed(_ptr_pulls)
	_ptr_relay = PTR_PAD.ptr_relay(host, "PtrPadRelay", self, "ptr_handle_input")


func ptr_handle_input(event: InputEvent) -> bool:
	var read: Array = PTR_PAD.ptr_read(event, _ptr_pulls)
	if read.empty() or read[0] != JOY_R2 or not is_inside_tree():
		return false
	var key: String = read[2]
	if read[1] < 0:
		if key == _ptr_holding:
			ptr_end_hold()
		return false
	if get_tree().paused or BugReporter.visible:
		return false
	if read[1] == 0:
		if _ptr_pulls[key]:
			PTR_PAD.ptr_take(self)
		return _ptr_pulls[key]
	var player: int = PTR_PAD.ptr_player(event.device, JOY_R2)
	if player != (player_index if RunData.is_coop_run else 0):
		return false
	var mode: String = PTR_PAD.ptr_mode(PTR_PAD.PTR_REROLL)
	if mode == PTR_PAD.PTR_KEYS.QHK_OFF or not _upgrades_container.is_visible_in_tree():
		return false
	var button = _reroll_button
	if not is_instance_valid(button) or not button.is_visible_in_tree():
		return false
	# A weapon list or pop-up with the focus: the game keeps its own keys out
	# of there too.
	if ptr_in_blockers():
		return false
	_ptr_pulls[key] = true
	PTR_PAD.ptr_take(self)
	if _button_pressed or button.disabled:
		return true
	if mode == PTR_PAD.PTR_KEYS.QHK_ON and ptr_focused() != button:
		var emulator = get("focus_emulator")
		if not RunData.is_coop_run:
			button.grab_focus()
		elif emulator != null and is_instance_valid(emulator):
			emulator.focused_control = button
		return true
	if PTR_HOLD.qrh_holds():
		if _ptr_holding == "" and PTR_HOLD.qrh_start(button):
			_ptr_holding = key
		return true
	button.emit_signal("pressed")
	return true


# The control with this player's focus, or null. Co-op: the panel's own
# emulator (a search from the button may find the wave scene's).
func ptr_focused():
	if not RunData.is_coop_run:
		return get_focus_owner()
	var emulator = get("focus_emulator")
	if emulator == null or not is_instance_valid(emulator):
		return null
	return emulator.focused_control


func ptr_in_blockers() -> bool:
	var focused = ptr_focused()
	if focused == null or not is_instance_valid(focused):
		return false
	for blocker in focus_blockers:
		if is_instance_valid(blocker) and (blocker == focused or blocker.is_a_parent_of(focused)):
			return true
	return false


func ptr_end_hold() -> void:
	if _ptr_holding == "":
		return
	_ptr_holding = ""
	PTR_HOLD.qrh_end(_reroll_button)


func _process(_delta: float) -> void:
	# The trigger let go, or the cards gone (a pick): no reroll from the fill.
	if _ptr_holding != "":
		if not _ptr_pulls.has(_ptr_holding) or _button_pressed or not _upgrades_container.is_visible_in_tree():
			ptr_end_hold()
	if _ptr_hint == "" and not PTR_PAD.PTR_SWITCHES.qsw_on("pad_triggers"):
		return
	ptr_update_hint()


func ptr_update_hint() -> void:
	if not is_inside_tree() or not is_instance_valid(_reroll_button):
		return
	var want := ""
	var player: int = player_index if RunData.is_coop_run else 0
	if is_visible_in_tree() and PTR_PAD.ptr_mode(PTR_PAD.PTR_REROLL) != PTR_PAD.PTR_KEYS.QHK_OFF:
		var names: Array = PTR_PAD.ptr_names(player)
		if not names.empty():
			want = names[1]
	if want == _ptr_hint:
		return
	_ptr_hint = want
	PTR_PAD.ptr_hint(_reroll_button, want)
