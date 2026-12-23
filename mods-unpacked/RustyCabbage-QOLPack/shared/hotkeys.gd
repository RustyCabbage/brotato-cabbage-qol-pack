extends Reference

# The pack's hotkeys, which the player can rebind (QOL Pack options,
# Controls tab). A binding is a config string of key names,
# one per slot, separated by commas ("Z,X,C,V"; names can hold spaces:
# "Kp 1"); each name is OS.get_scancode_string of a physical key. An unknown
# name falls back to that slot's default, a wrong slot count to the whole
# default (manifest.json, set from defaults.txt). Keys are matched by physical position, so a binding names
# the same keys on any keyboard layout. A keypad digit also matches a binding
# to the top-row digit (page keys 1 to 6 on the keypad).
#
# Modes: the Off/On/Quick pickers. "on" focuses the button with the first
# press and presses it with the next; "quick" presses at once.

const QHK_OPTIONS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/options.gd")
const QHK_OFF := "off"
const QHK_ON := "on"
const QHK_QUICK := "quick"
const QHK_MODES := [QHK_OFF, QHK_ON, QHK_QUICK]
const QHK_SEP := ","
# Changes when a binding or mode is saved (Engine meta), so screens can
# refresh their key labels without reading the config every frame.
const QHK_REV_META := "qol_hotkeys_rev"
# Never bound: Escape ends a key capture in the options.
const QHK_RESERVED := [KEY_ESCAPE]


# The binding's key names, slot by slot, with the default for any bad slot.
static func qhk_names(key: String) -> Array:
	return qhk_names_in({key: QHK_OPTIONS.qop_get(key)}, key)


static func qhk_names_in(data: Dictionary, key: String) -> Array:
	var names: Array = Array(str(QHK_OPTIONS.qop_default(key)).split(QHK_SEP, false))
	var stored = data.get(key)
	if typeof(stored) != TYPE_STRING:
		return names
	var parts: Array = Array(stored.split(QHK_SEP, false))
	if parts.size() != names.size():
		return names
	for i in parts.size():
		if qhk_code_of(parts[i]) != 0:
			names[i] = parts[i]
	return names


# A key name's scancode, or 0 for none (or a reserved key).
static func qhk_code_of(name: String) -> int:
	var code: int = OS.find_scancode_from_string(name)
	if code in QHK_RESERVED:
		return 0
	return code


static func qhk_codes(key: String) -> Array:
	var codes := []
	for name in qhk_names(key):
		codes.append(qhk_code_of(name))
	return codes


# The binding's first (or only) key.
static func qhk_code(key: String) -> int:
	var codes: Array = qhk_codes(key)
	return codes[0] if not codes.empty() else 0


# The name to show for one slot (qhk_shown).
static func qhk_name(key: String, slot: int = 0) -> String:
	var names: Array = qhk_names(key)
	return qhk_shown(str(names[slot])) if slot >= 0 and slot < names.size() else ""


static func qhk_shown_names(key: String) -> Array:
	var out := []
	for name in qhk_names(key):
		out.append(qhk_shown(str(name)))
	return out


# A stored name (a physical key, US names) as the player's layout labels that
# key, for display only; the stored name where Godot cannot tell.
static func qhk_shown(name: String) -> String:
	var code: int = OS.find_scancode_from_string(name)
	if code == 0 or not OS.has_method("keyboard_get_scancode_from_physical"):
		return name
	var local: int = OS.call("keyboard_get_scancode_from_physical", code)
	var shown: String = OS.get_scancode_string(local) if local != 0 else ""
	return shown if shown != "" else name


# The physical key of a key event (its scancode when it has none).
static func qhk_event_code(event: InputEventKey) -> int:
	var code: int = event.physical_scancode
	if code == 0:
		code = event.scancode
	return code


# The slot a key fills in the binding, or -1.
static func qhk_slot(key: String, code: int) -> int:
	var codes: Array = qhk_codes(key)
	var slot: int = codes.find(code)
	if slot < 0 and code >= KEY_KP_0 and code <= KEY_KP_9:
		slot = codes.find(KEY_0 + code - KEY_KP_0)
	return slot


# A key as qhk_slot matches it: a keypad digit is its top-row digit. Two
# bindings whose keys have the same base code answer the same press.
static func qhk_base_code(code: int) -> int:
	if code >= KEY_KP_0 and code <= KEY_KP_9:
		return KEY_0 + code - KEY_KP_0
	return code


# True when no modifier other than the key itself is held (Shift's own press
# carries the shift flag).
static func qhk_plain(event: InputEventKey, code: int) -> bool:
	if event.shift and code != KEY_SHIFT:
		return false
	if event.control and code != KEY_CONTROL:
		return false
	if event.alt and code != KEY_ALT:
		return false
	if event.meta and code != KEY_META:
		return false
	return true


# A mode picker's value: "off", "on" or "quick"; anything else reads as its
# schema default (shared/options.gd), a key the schema lacks as "on".
static func qhk_mode(key: String) -> String:
	var value = QHK_OPTIONS.qop_get(key)
	if typeof(value) != TYPE_STRING or not value in QHK_MODES:
		return QHK_ON
	return value


# The game's own key for an action (the keyboard key of "ui_info": F), or 0.
static func qhk_game_code(action: String) -> int:
	if not InputMap.has_action(action):
		return 0
	for event in InputMap.get_action_list(action):
		if event is InputEventKey:
			return qhk_event_code(event)
	return 0


# Every keyboard key of an action (the game's own keys), as physical codes.
static func qhk_game_codes(action: String) -> Array:
	var codes := []
	if not InputMap.has_action(action):
		return codes
	for event in InputMap.get_action_list(action):
		if event is InputEventKey:
			var code: int = qhk_event_code(event)
			if code != 0 and not code in codes:
				codes.append(code)
	return codes


# The player on mouse and keyboard: 0 in solo; in co-op the first joined
# player not on a gamepad, or -1 when every player is on one. The one answer
# for every pack key (shop, level-up, page keys, character select).
static func qhk_keyboard_player() -> int:
	if not RunData.is_coop_run:
		return 0
	var count: int = RunData.get_player_count()
	for player_index in count:
		if player_index >= CoopService.connected_players.size():
			break
		if not CoopService.is_player_using_gamepad(player_index):
			return player_index
	return -1


static func qhk_rev() -> int:
	return int(Engine.get_meta(QHK_REV_META)) if Engine.has_meta(QHK_REV_META) else 0


static func qhk_bump() -> void:
	Engine.set_meta(QHK_REV_META, qhk_rev() + 1)
