extends Node

# settings_tab: the key binding rows of the QOL Pack page (string properties
# with "x-keys"; shared/hotkeys.gd). A row has one button per key of the
# binding's default ("Z,X,C,V"). A press asks for a key: the next key pressed
# is stored by physical key; Escape, a click or a pad button cancels. A key
# that another slot of the row or another usable row of the same screen
# already holds is swapped: that slot gets this slot's old key, unless the
# old key is taken on a screen of that row; then the clash shows red, as
# does one stored some other way (Fixes.bat, an old file), and the
# description names the other row. A key the game itself uses on that
# screen (read from the InputMap) shows in the caution colour, and the
# description says "Game key: <action>". Screens: each row's "x-screen"
# ("shop", "soloshop", "coopshop", "levelup", "charselect", "weaponmenu" or a
# list; "shop" is both shops). A row counts only while it is
# usable: its switch on (settings_page.gd qst_usable, x-off-by included) and
# its mode picker (the key without "_bind") not Off; an unusable row is
# greyed, takes no key and clashes with nothing. Keypad digits and top-row
# digits are one key (shared/hotkeys.gd qhk_slot). A child of the page
# (settings_page.gd). While a row waits, a catcher node (key_catcher.gd) at
# the end of the tree's root hears each event before the menus and hands it
# to qkr_take.

const QST_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const QKR_CATCHER := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/settings_tab/key_catcher.gd")
const QKR_HOTKEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/hotkeys.gd")
const QKR_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const QKR_LOOK := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/settings_tab/look.gd")
const QKR_KEY_WIDTH := 44.0
const QKR_WAIT := "..."
const QKR_CLASH_COLOUR := QKR_PALETTE.QPL_BAD
const QKR_GAME_COLOUR := QKR_PALETTE.QPL_CAUTION
const QKR_PLAIN_COLOUR := Color.white
const QKR_CLASH_TEXT := "settings_tab.same_key"
const QKR_GAME_TEXT := "settings_tab.game_key"
const QKR_SELF := "settings_tab.this_row"
const QKR_COLOUR_NAMES := ["font_color", "font_color_hover", "font_color_focus", "font_color_pressed"]
const QKR_BIND_SUFFIX := "_bind"
# x-screen "shop" stands for both shops.
const QKR_SHOPS := ["soloshop", "coopshop"]
# The game's actions that act on each screen ("x-screen"), with the word the
# description uses (from the game's scripts: the shop locks with ui_select,
# bans or recycles with ui_ban and rerolls with ui_info; co-op level-up bans
# with ui_ban; character select reads none of them). Looked up with
# InputMap.has_action, so a name the game lacks is skipped.
const QKR_COMMON_ACTIONS := ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept", "ui_cancel"]
const QKR_SCREEN_ACTIONS := {
	"soloshop": ["ui_select", "ui_ban", "ui_info"],
	"coopshop": ["ui_select", "ui_ban", "ui_info"],
	"levelup": ["ui_ban", "ui_info"],
	"charselect": [],
	"weaponmenu": [],
}
const QKR_ACTION_WORDS := {
	"ui_up": "settings_tab.action_up",
	"ui_down": "settings_tab.action_down",
	"ui_left": "settings_tab.action_left",
	"ui_right": "settings_tab.action_right",
	"ui_accept": "settings_tab.action_confirm",
	"ui_cancel": "settings_tab.action_back",
	"ui_select": "settings_tab.action_lock",
	"ui_info": "settings_tab.action_reroll_info",
	"ui_ban": "settings_tab.action_ban",
}

# The page (settings_page.gd).
var qkr_page = null
# Binding key: [Button per slot].
var qkr_rows := {}
# The binding and slot waiting for a key press, or [].
var qkr_capture := []
var _qkr_catcher: Node = null
# [action, InputEventKey] pairs of Escape taken out of the input map during a
# wait (the menus poll ui_cancel, which no handled event stops), put back
# when it ends.
var _qkr_muted := []
# The key that ended a wait: its release is swallowed too (the Options menu
# closes on the release of ui_cancel), then the catcher goes.
var _qkr_release := 0


# The key buttons of a binding, in a box the page places on a row.
func qkr_add_row(key: String, prop: Dictionary) -> void:
	var box := HBoxContainer.new()
	box.name = key
	box.add_constant_override("separation", 6)
	var buttons := []
	for slot in QKR_HOTKEYS.qhk_names_in({}, key).size():
		var button := Button.new()
		button.name = "Key%d" % slot
		# At least QKR_KEY_WIDTH; a longer name ("Shift", "Kp Enter") widens
		# the button instead of being cut off.
		button.rect_min_size = Vector2(QKR_KEY_WIDTH, 0)
		var key_font: Font = qkr_page.qst_title_font("")
		if key_font != null:
			button.add_font_override("font", key_font)
		if button.connect("pressed", self, "qkr_start_capture", [key, slot]) != OK:
			push_warning("settings_tab: connect failed")
		qkr_page._qst_watch(button, key)
		QKR_LOOK.qlk_cap(button)
		box.add_child(button)
		buttons.append(button)
	qkr_page.qst_layout.qly_place_keys(key, prop, box)
	qkr_rows[key] = buttons


# The binding's names as the game reads them (defaults for bad slots).
func qkr_names(key: String) -> Array:
	var config = qkr_page._qst_config()
	return QKR_HOTKEYS.qhk_names_in(config.data if config != null else {}, key)


func qkr_refresh() -> void:
	_qkr_release = 0
	qkr_end_wait()
	qkr_update()


func qkr_disable_all() -> void:
	for key in qkr_rows:
		for button in qkr_rows[key]:
			button.disabled = true


# Greys out the rows that do nothing now (qkr_usable) and redraws the
# colours, which leave those rows out.
func qkr_update_states() -> void:
	for key in qkr_rows:
		var used: bool = qkr_usable(key)
		for button in qkr_rows[key]:
			button.disabled = not used
	qkr_update()


# True while the row's keys do something: the page's own test (its switch,
# x-read-by, x-off-by), and its mode picker (the key without "_bind", where
# there is one) not Off.
func qkr_usable(key: String) -> bool:
	if qkr_page == null or not qkr_page.qst_usable(key):
		return false
	var props: Dictionary = qkr_page._qst_properties
	var off_by = props.get(key, {}).get("x-off-by")
	if off_by is Array:
		for switch_key in off_by:
			if props.has(switch_key) and qkr_page.qst_chain_on(switch_key):
				return false
	if key.ends_with(QKR_BIND_SUFFIX):
		var picker: String = key.substr(0, key.length() - QKR_BIND_SUFFIX.length())
		var prop = props.get(picker)
		if prop is Dictionary and prop.get("enum") is Array:
			if str(qkr_page.qst_picker_value(picker)) == QKR_HOTKEYS.QHK_OFF:
				return false
	return true


# The screens a row acts on (its "x-screen": one name or a list); "shop" is
# the solo and the co-op shop.
func _qkr_screens_of(key: String) -> Array:
	var screens = qkr_page._qst_properties.get(key, {}).get("x-screen") if qkr_page != null else null
	var names := []
	if screens is String:
		names = [screens]
	elif screens is Array:
		names = screens
	var out := []
	for screen in names:
		var ones: Array = QKR_SHOPS if screen == "shop" else [screen]
		for one in ones:
			if not one in out:
				out.append(one)
	return out


# Writes each key button's text: red where its key clashes, the caution
# colour where the game uses it on that screen.
func qkr_update() -> void:
	for key in qkr_rows:
		var names: Array = qkr_names(key)
		var clashing: Array = qkr_clashing_names(key)
		var game: Array = _qkr_game_names(key)
		for slot in qkr_rows[key].size():
			var button: Button = qkr_rows[key][slot]
			var waiting: bool = qkr_capture.size() == 2 and qkr_capture[0] == key and qkr_capture[1] == slot
			button.text = QKR_WAIT if waiting else QKR_HOTKEYS.qhk_shown(str(names[slot]))
			var colour: Color = QKR_PLAIN_COLOUR
			if not waiting and str(names[slot]) in clashing:
				colour = QKR_CLASH_COLOUR
			elif not waiting and str(names[slot]) in game:
				colour = QKR_GAME_COLOUR
			for colour_name in QKR_COLOUR_NAMES:
				button.add_color_override(colour_name, colour)


# A key name as one key: keypad digits are their top-row digit.
static func _qkr_base(name: String) -> int:
	return QKR_HOTKEYS.qhk_base_code(QKR_HOTKEYS.qhk_code_of(name))


static func _qkr_find(names: Array, base: int, skip := -1) -> int:
	for i in names.size():
		if i != skip and base != 0 and _qkr_base(str(names[i])) == base:
			return i
	return -1


# Names in key's binding that another slot of it, or another usable row of
# a screen it is on, also uses. None while the row is not usable.
func qkr_clashing_names(key: String) -> Array:
	var out := []
	if not qkr_usable(key):
		return out
	var names: Array = qkr_names(key)
	for i in names.size():
		if _qkr_find(names, _qkr_base(str(names[i])), i) >= 0 and not names[i] in out:
			out.append(names[i])
	for other in qkr_screen_mates(key):
		var others: Array = qkr_names(other)
		for name in names:
			if _qkr_find(others, _qkr_base(str(name))) >= 0 and not name in out:
				out.append(name)
	return out


# The game's actions on key's screens that share a key with the row, as
# {name in the row: [action words]}. A row's "x-game-key" action (the
# reroll rows' F, the game's own reroll key by design) is left out.
func qkr_game_uses(key: String) -> Dictionary:
	var out := {}
	if not qkr_usable(key):
		return out
	var allowed = qkr_page._qst_properties.get(key, {}).get("x-game-key", "")
	var actions := []
	for screen in _qkr_screens_of(key):
		for action in QKR_COMMON_ACTIONS + QKR_SCREEN_ACTIONS.get(screen, []):
			if action != allowed and not action in actions and InputMap.has_action(action):
				actions.append(action)
	var names: Array = qkr_names(key)
	for action in actions:
		var codes: Array = QKR_HOTKEYS.qhk_game_codes(action)
		for name in names:
			var code: int = QKR_HOTKEYS.qhk_code_of(str(name))
			if code == 0 or not (code in codes or _qkr_base(str(name)) in codes):
				continue
			var words: Array = out.get(name, [])
			var word: String = QST_TXT.t(QKR_ACTION_WORDS[action]) if QKR_ACTION_WORDS.has(action) else str(action)
			if not word in words:
				words.append(word)
			out[name] = words
	return out


func _qkr_game_names(key: String) -> Array:
	return qkr_game_uses(key).keys()


# Who shares a key with key on one screen: "this row" for a key used twice
# in it, else "<switch>: <row>" per other binding.
func qkr_clashes(key: String) -> Array:
	if not qkr_rows.has(key) or not qkr_usable(key):
		return []
	var names: Array = qkr_names(key)
	var out := []
	for i in names.size():
		if _qkr_find(names, _qkr_base(str(names[i])), i) >= 0 and not QST_TXT.t(QKR_SELF) in out:
			out.append(QST_TXT.t(QKR_SELF))
	for other in qkr_screen_mates(key):
		var others: Array = qkr_names(other)
		for name in names:
			if _qkr_find(others, _qkr_base(str(name))) >= 0:
				out.append(qkr_page._qst_title(qkr_page._qst_owner_of(other)) + ": " + qkr_page._qst_title(other))
				break
	return out


# The description's note: "Same key: <rows>." and "Game key: <actions>.".
func qkr_clash_text(key: String) -> String:
	if not qkr_rows.has(key):
		return ""
	var text := ""
	var clashes: Array = qkr_clashes(key)
	if not clashes.empty():
		text += QST_TXT.t(QKR_CLASH_TEXT) % PoolStringArray(clashes).join(", ")
	var uses: Dictionary = qkr_game_uses(key)
	var parts := []
	for name in uses:
		parts.append("%s %s" % [QKR_HOTKEYS.qhk_shown(str(name)), PoolStringArray(uses[name]).join("/")])
	if not parts.empty():
		text += QST_TXT.t(QKR_GAME_TEXT) % PoolStringArray(parts).join(", ")
	return text


# The other usable rows that act on a screen key acts on.
func qkr_screen_mates(key: String) -> Array:
	var mates := []
	var screens: Array = _qkr_screens_of(key)
	for other in qkr_rows:
		if other == key or not qkr_usable(other):
			continue
		for screen in _qkr_screens_of(other):
			if screen in screens:
				mates.append(other)
				break
	return mates


# A key button's press: the next key press is its new key.
func qkr_start_capture(key: String, slot: int) -> void:
	qkr_capture = [key, slot]
	if _qkr_catcher == null or not is_instance_valid(_qkr_catcher):
		_qkr_catcher = QKR_CATCHER.new()
		_qkr_catcher.name = "QolKeyCatcher"
		_qkr_catcher.qkc_rows = weakref(self)
		get_tree().root.add_child(_qkr_catcher)
	_qkr_mute_escape()
	qkr_update()


# Takes Escape out of every action, so a menu that polls ui_cancel does not
# close the Options while a row waits; Escape then only cancels the wait.
func _qkr_mute_escape() -> void:
	if not _qkr_muted.empty():
		return
	for action in InputMap.get_actions():
		for event in InputMap.get_action_list(action):
			if event is InputEventKey and (event.scancode == KEY_ESCAPE or event.physical_scancode == KEY_ESCAPE):
				_qkr_muted.append([action, event])
	for pair in _qkr_muted:
		InputMap.action_erase_event(pair[0], pair[1])


func qkr_unmute_escape() -> void:
	for pair in _qkr_muted:
		if InputMap.has_action(pair[0]) and not InputMap.action_has_event(pair[0], pair[1]):
			InputMap.action_add_event(pair[0], pair[1])
	_qkr_muted = []


# Ends a wait and frees the catcher.
func qkr_end_wait() -> void:
	qkr_capture = []
	if _qkr_release != 0:
		return
	# Next frame: the Escape that ends the wait must not reach a menu that
	# polls ui_cancel this frame.
	if not _qkr_muted.empty():
		call_deferred("qkr_unmute_escape")
	if _qkr_catcher != null and is_instance_valid(_qkr_catcher):
		_qkr_catcher.queue_free()
	_qkr_catcher = null


func _exit_tree() -> void:
	_qkr_release = 0
	qkr_end_wait()
	qkr_unmute_escape()


# An event heard by the catcher while a row waits.
func qkr_take(event: InputEvent) -> void:
	if qkr_capture.size() != 2:
		if event is InputEventKey and not event.pressed and event.scancode == _qkr_release:
			get_tree().set_input_as_handled()
			_qkr_release = 0
			qkr_end_wait()
		elif event is InputEventKey and event.echo and event.scancode == _qkr_release:
			# The captured key still held.
			get_tree().set_input_as_handled()
		elif event is InputEventKey and event.pressed:
			# Another key before the release: stop waiting for it.
			_qkr_release = 0
			qkr_end_wait()
		elif _qkr_release == 0:
			qkr_end_wait()
		return
	if event is InputEventMouseButton and event.pressed:
		qkr_cancel()
		return
	if event is InputEventJoypadButton and event.pressed:
		get_tree().set_input_as_handled()
		qkr_cancel()
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if not qkr_page.is_visible_in_tree():
		qkr_cancel()
		return
	get_tree().set_input_as_handled()
	var code: int = QKR_HOTKEYS.qhk_event_code(event)
	_qkr_release = event.scancode if event.scancode != 0 else code
	if event.scancode == KEY_ESCAPE or code == KEY_ESCAPE:
		qkr_cancel()
		return
	qkr_bind(code)


# Stores code as the waiting slot's key. A key another slot of the row, or
# another usable row of the same screen, already holds is swapped when it can
# be: that slot gets this slot's old key, in the same save. No swap when the
# old key is taken on a screen of that other row (or in its other slots): the
# key is stored alone and the clash shows red. Returns whether it was stored.
func qkr_bind(code: int) -> bool:
	if qkr_capture.size() != 2:
		return false
	var key: String = qkr_capture[0]
	var slot: int = qkr_capture[1]
	qkr_end_wait()
	var name: String = OS.get_scancode_string(code)
	var config = qkr_page._qst_config()
	if config != null:
		# A Fixes.bat save made while the page was open is read first.
		qkr_page.qst_reload_from_disk(config)
	var names: Array = qkr_names(key)
	var ok := false
	var values := {}
	if QKR_HOTKEYS.qhk_code_of(name) != 0 and slot < names.size():
		values = _qkr_swap_out(key, slot, name, names)
		names[slot] = name
		values[key] = PoolStringArray(names).join(QKR_HOTKEYS.QHK_SEP)
		ok = qkr_page._qst_set_many(values)
	qkr_update()
	# The description is built when a row is shown, so the other row's
	# reads the swap the next time it shows.
	qkr_page._qst_describe(key)
	return ok


# The swap for name going into key's slot: edits names in place when another
# slot of the row holds name; returns {other row: its new names} when the
# first other usable row of key's screens that holds name can take the old
# key (_qkr_takes), else {}.
func _qkr_swap_out(key: String, slot: int, name: String, names: Array) -> Dictionary:
	var old: String = str(names[slot])
	var base: int = _qkr_base(name)
	if base == _qkr_base(old):
		return {}
	var mine: int = _qkr_find(names, base, slot)
	if mine >= 0:
		names[mine] = old
		return {}
	var after: Array = names.duplicate()
	after[slot] = name
	for other in qkr_screen_mates(key):
		var others: Array = qkr_names(other)
		var at: int = _qkr_find(others, base)
		if at < 0:
			continue
		if not _qkr_takes(other, at, old, key, after):
			return {}
		others[at] = old
		return {other: PoolStringArray(others).join(QKR_HOTKEYS.QHK_SEP)}
	return {}


# True when slot `at` of row other can take old without a new clash: no other
# slot of it holds old, and no usable row of any of its screens does (key's
# row read as key_names, its names after the press).
func _qkr_takes(other: String, at: int, old: String, key: String, key_names: Array) -> bool:
	var base: int = _qkr_base(old)
	if base == 0 or _qkr_find(qkr_names(other), base, at) >= 0:
		return false
	for mate in qkr_screen_mates(other):
		var mate_names: Array = key_names if mate == key else qkr_names(mate)
		if _qkr_find(mate_names, base) >= 0:
			return false
	return true


func qkr_cancel() -> void:
	qkr_end_wait()
	qkr_update()
