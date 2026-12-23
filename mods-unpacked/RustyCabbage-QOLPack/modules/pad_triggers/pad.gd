extends Reference

# pad_triggers: what the shop and the level-up screen share. The game calls
# both the shoulder buttons and the triggers "ltrigger" / "rtrigger" and
# turns tabs and co-op pages with either; the pack takes only the two
# triggers (buttons 6 and 7), so the shoulder buttons still page. A trigger
# is read from its button and from its analog axis: on a PS4 pad
# through Steam no trigger button ever reached the game.

const PTR_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const PTR_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const PTR_KEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/hotkeys.gd")
const PTR_HINT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/key_hint.gd")
const PTR_KEY := "pad_triggers"
const PTR_GO := "pad_triggers_go"
const PTR_REROLL := "pad_triggers_reroll"
const PTR_RELAY := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/key_relay.gd")
const PTR_HINT_NAME := "PtrPadHint"
# The axis value that counts as a pull, and the lower one that ends it.
const PTR_PULL := 0.5
const PTR_LET_GO := 0.3


# A relay that passes pad events too, added as host's last child.
static func ptr_relay(host: Node, relay_name: String, target: Object, method: String) -> Node:
	var relay: Node = PTR_RELAY.qrl_make(host, relay_name, target, method)
	if relay != null:
		relay.qrl_keys_only = false
	return relay


static func ptr_mode(key: String) -> String:
	if not PTR_SWITCHES.qsw_on(PTR_KEY):
		return PTR_KEYS.QHK_OFF
	return PTR_KEYS.qhk_mode(key)


# Reads a trigger event against the caller's state: [button (JOY_L2 or
# JOY_R2), edge, key], edge 1 a new pull, 0 more of the same pull, -1 let go;
# [] for anything else. A pull may arrive as axis motion, as a button, or
# both (the axis first): while the axis has it down, only the axis ends it,
# so one pull acts once.
static func ptr_read(event: InputEvent, state: Dictionary) -> Array:
	var button := -1
	var down := false
	var axis := false
	if event is InputEventJoypadButton:
		if event.button_index != JOY_L2 and event.button_index != JOY_R2:
			return []
		button = event.button_index
		down = event.pressed
	elif event is InputEventJoypadMotion:
		if event.axis != JOY_ANALOG_L2 and event.axis != JOY_ANALOG_R2:
			return []
		button = JOY_L2 if event.axis == JOY_ANALOG_L2 else JOY_R2
		axis = true
	else:
		return []
	var key := "%s:%s" % [event.device, button]
	var was: bool = state.has(key)
	if axis:
		down = event.axis_value >= (PTR_LET_GO if was else PTR_PULL)
		if down:
			state["axis " + key] = true
		else:
			state.erase("axis " + key)
	elif state.has("axis " + key):
		return [button, 0, key] if was else []
	if down:
		if was:
			return [button, 0, key]
		state[key] = false
		return [button, 1, key]
	if not was:
		return []
	state.erase(key)
	return [button, -1, key]


# A trigger already held when a screen starts (or a pause ends) is not a new
# pull there: it has to be let go first.
static func ptr_seed(state: Dictionary) -> void:
	for device in Input.get_connected_joypads():
		for pair in [[JOY_L2, JOY_ANALOG_L2], [JOY_R2, JOY_ANALOG_R2]]:
			if Input.get_joy_axis(device, pair[1]) >= PTR_PULL:
				var key := "%s:%s" % [device, pair[0]]
				state[key] = false
				state["axis " + key] = true


# The player whose trigger this is (solo: player 0), or -1.
static func ptr_player(device_id: int, button: int) -> int:
	if not RunData.is_coop_run:
		return 0
	var side := "ltrigger" if button == JOY_L2 else "rtrigger"
	var probe := InputEventJoypadButton.new()
	probe.device = device_id
	probe.button_index = button
	probe.pressed = true
	for player_index in RunData.get_player_count():
		var device: int = CoopService.get_remapped_player_device(player_index)
		if device < 0 or not CoopService.is_player_using_gamepad(player_index):
			continue
		if Utils.is_maybe_action(probe, "%s_%s" % [side, device]):
			return player_index
	return -1


# The trigger is the pack's: the game (tabs, co-op pages) must not see it.
# InputService does not either, so the switch to gamepad input is made here.
static func ptr_take(node: Node) -> void:
	InputService.using_gamepad = true
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	node.get_tree().set_input_as_handled()


# The kind of controller the player is on, "xbox", "ps" or "switch", or ""
# while that player is not on a controller.
static func ptr_kind(player_index: int) -> String:
	var type := -1
	if RunData.is_coop_run:
		if not CoopService.is_player_using_gamepad(player_index):
			return ""
		type = CoopService.get_player_input_type(player_index)
	elif not InputService.using_gamepad:
		return ""
	var joy: String = "" if RunData.is_coop_run else Input.get_joy_name(0).to_lower()
	if (
		type == CoopService.PlayerType.GAMEPAD_PLAYSTATION
		or "playstation" in joy
		or "ps4" in joy
		or "ps5" in joy
		or "dualsense" in joy
	):
		return "ps"
	if type == CoopService.PlayerType.GAMEPAD_SWITCH or "nintendo" in joy or "switch" in joy:
		return "switch"
	return "xbox"


# The names on the player's triggers, [left, right], or [] while that
# player is not on a controller.
static func ptr_names(player_index: int) -> Array:
	match ptr_kind(player_index):
		"ps":
			return [PTR_TXT.t("pad_triggers.l2"), PTR_TXT.t("pad_triggers.r2")]
		"switch":
			return [PTR_TXT.t("pad_triggers.zl"), PTR_TXT.t("pad_triggers.zr")]
		"xbox":
			return [PTR_TXT.t("pad_triggers.lt"), PTR_TXT.t("pad_triggers.rt")]
	return []


static func ptr_hint(button, key_name: String) -> void:
	PTR_HINT.qkh_set(button, key_name, key_name != "", null, true, PTR_HINT_NAME)
