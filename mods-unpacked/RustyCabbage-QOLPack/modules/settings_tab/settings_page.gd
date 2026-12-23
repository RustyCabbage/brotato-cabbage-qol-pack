extends VBoxContainer

# The QOL Pack page of the Options menu. Built from the pack's config schema
# (manifest.json), so a fix added to the schema shows up with no change here:
# - a boolean property is a switch (CheckButton); with "x-choices" (value:
#   label, for "false" and "true") it is a picker of the two labels instead
#   (lifesteal_sources: Total, Per Row). "x-choices" on an enum names its
#   choices the same way, so every row-or-total picker reads alike;
# - a string property with an "enum" is a picker (OptionButton), indented
#   under its switch and grayed out while that switch is off;
# - a property's switch is its "x-parent" (wave_damage_counter under
#   wave_counters), else the switch whose key prefixes it. A row is indented
#   once per switch above it and grayed out while any of them is off;
#   top-level rows (the sections) get a gap above. "x-hidden" properties get
#   no row: their parent switches them (weapon_dps under details).
# - a picker with "x-switch" (pet_marker_style: pet_marker) starts with an
#   Off choice that turns that hidden switch off; any other choice turns it
#   back on and stores the value, so one row holds both. That switch never
#   grays the row out (else Off could not be undone).
# - an option with "x-read-by" (text_fit_min_size) is usable while any switch
#   listed there is on with every switch above it: every switch that reads
#   the option, also one outside the row's section (solo_shop_layout scales
#   its pop-up by it). scripts/toggles.py (Fixes.bat) reads the same list.
# - a picker with "x-buttons" (poacher_zone_count_parts) is instead a row of
#   on/off buttons, one per part, that mix freely: its enum lists every mix,
#   parts joined by "+" in the x-buttons order ("ring+number"). All buttons
#   off turns its x-switch off and keeps the last stored mix.
# - a picker with "x-preview": "text_scale" (text_fit_min_size) gets a line
#   under it in the game's description font at the chosen share of its size;
#   "counter_size" (wave_damage_counter_text_size) gets a counter's total
#   and one row at the chosen size (counter_preview.gd).
# - a string property with "x-keys" (wave_pick_cards_bind) is a row of key
#   buttons, one per key of its default ("Z,X,C,V"; shared/hotkeys.gd). A
#   press asks for a key: the next key pressed is stored (by physical key),
#   Escape, a click or a pad button cancels. A key that another binding of
#   the same screen or the same row also uses shows red, and the description
#   names the other row (key_rows.gd). Other property types are skipped.
# - Layout (look.gd): the categories down the left
#   with Defaults under them, the rows of one category in the middle, the
#   described row's title, text and default on the right. A section switch with
#   rows under it heads its tab. A mode picker and its keys share one row, and
#   a switch over nothing but one binding holds it on its own row.
# - Rows sit on the sidebar's tabs (QST_TABS, the tab order and the names
#   x-tab uses; same list as scripts/toggles.py TABS). A row goes on the tab its
#   "x-tab" names, else on the tab of the nearest switch above it that has one;
#   every top-level row names its tab (scripts/check.py). A tab taller than the
#   list scrolls. A tab that starts partway down a section
#   (Shop, under Tooltips) indents from there and, while that section is off,
#   says so in the note under the description. A tab with no rows has no button. The
#   page opens on the tab chosen last in this session. "x-group": headings.gd.
# - "x-off-by": [switches] (none at present): the row does nothing
#   while any of those switches is on, so it is grayed out then.
# - "x-applies": "next screen" (solo_shop_layout): the description says the
#   change shows on the next screen, not on one already open.
# - A grayed-out row's description says why (_qst_blocked_reason).
# - Defaults (under the tabs) puts every row of the shown tab, hidden ones
#   and key rows included, back to its schema default in one write. It takes
#   two presses: the first turns its label into "Reset tab?", which goes back
#   when focus leaves the button, the tab changes or the page closes.
# - Reset keys, above Defaults on a tab with key rows (Controls), puts only
#   the key rows back to their default keys, also in two presses.
#
# Every change is written at once to the "user" config
# (user://configs/RustyCabbage-QOLPack/user.json), the file mod_main.gd reads
# at startup and Fixes.bat edits. Modules read options at run time, so a
# picker applies the next time its feature draws. Every module is installed at
# startup and checks its switch when it runs, so after each save the page
# republishes the live switch state (mod_main.gd qol_refresh_switches) and a
# switch applies at once; a screen already open follows it the next time it
# is built. Each time the menu opens, and before each save, the page rereads
# the file, so edits made with Fixes.bat while the game runs are shown and not
# overwritten.

const QST_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const QST_MOD_ID := "RustyCabbage-QOLPack"
const QST_CONFIG := "user"
const QST_SCROLL_GUARD := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/scroll_guard.gd")
const QST_LONG_TITLE := 30
const QST_LOOK := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/settings_tab/look.gd")
const QST_INDENT := QST_LOOK.QLK_INDENT
# Width of each on/off button in an x-buttons row.
const QST_PART_WIDTH := 110.0
const QST_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const QST_HEADINGS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/settings_tab/headings.gd")
const QST_NOTE_COLOUR := QST_PALETTE.QPL_NOTICE
const QST_DESC_COLOUR := QST_PALETTE.QPL_BODY
const QST_PICKER_WIDTH := 190.0
const QST_BIND_SUFFIX := "_bind"
const QST_DESC_EMPTY := "settings_tab.select_a_row"
const QST_HINT := "settings_tab.applies_at_once_reopen"
const QST_NEXT_SCREEN := "settings_tab.applies_next_screen"
const QST_DEFAULTS := "settings_tab.defaults"
const QST_DEFAULTS_CONFIRM := "settings_tab.reset_tab"
# Engine meta holding the name of the tab chosen last, for the next build.
const QST_LAST_TAB_META := "qst_last_tab"
const QST_NO_CONFIG := "settings_tab.no_config_file_settings"
const QST_NOT_SAVED := "settings_tab.not_saved_can_t"
const QST_LAYOUT := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/settings_tab/layout.gd")
const QST_MAIN_SCRIPT := "res://mods-unpacked/RustyCabbage-QOLPack/mod_main.gd"
const QST_PREVIEWS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/settings_tab/previews.gd")
const QST_RESET_KEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/settings_tab/reset_keys.gd")
const QST_HOTKEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/hotkeys.gd")
const QST_KEY_ROWS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/settings_tab/key_rows.gd")
# The tabs, in order (scripts/check.py compares it with toggles.py TABS), and
# each one's shown name (text key) in the same order.
const QST_TABS := ["Tooltips", "Shop", "Counters", "Wave UI", "Solo/Co-op", "Controls", "Cheats", "Other"]
const QST_TAB_KEYS := [
	"settings_tab.tab_tooltips",
	"settings_tab.tab_shop",
	"settings_tab.tab_counters",
	"settings_tab.tab_wave_ui",
	"settings_tab.tab_solo_co_op",
	"settings_tab.tab_controls",
	"settings_tab.tab_cheats",
	"settings_tab.tab_other",
]

var qst_switches := {}
var qst_pickers := {}
# Key of an x-preview picker: its preview (a Label, or counter_preview.gd).
var qst_previews := {}
# Key of an x-buttons option: {part: Button}.
var qst_button_rows := {}
# The x-keys rows (key_rows.gd), a child node.
var qst_keys: Node = null
# Reset keys beside Defaults (reset_keys.gd).
var qst_reset_keys: Node = null
var qst_notice: Label = null
var qst_defaults: Button = null
var qst_description: Label = null
var qst_list: ScrollContainer = null
var qst_tab_buttons := []
var qst_tab_pages := []
var qst_current_tab := 0
var qst_desc_title: Label = null
var qst_default_label: Label = null
# Key: the row it is on (several keys can share one).
var qst_row_of := {}
# The columns and rows (layout.gd), a child node.
var qst_layout: Node = null
# The last write of the config file failed (read-only file).
var qst_save_failed := false
var _qst_properties := {}
var _qst_font: Font = null
var _qst_small_font: Font = null
var _qst_rows: VBoxContainer = null
# The row the description shows, so it follows a change of the row's state.
var _qst_described := ""
# Keys the next write sets on purpose (mod_main.gd qol_save_config keeps a
# later version's stored choice for every other key).
var _qst_written := []
# Defaults was pressed once: the next press resets the tab.
var _qst_defaults_armed := false


func qst_build(font: Font, small_font: Font) -> void:
	_qst_font = QST_LOOK.qlk_font(font, QST_LOOK.QLK_ROW_SIZE)
	_qst_small_font = small_font
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	if connect("visibility_changed", self, "_qst_on_visibility_changed") != OK:
		push_warning("settings_tab: connect failed")

	qst_layout = QST_LAYOUT.new()
	qst_layout.name = "Layout"
	qst_layout.qly_page = self
	add_child(qst_layout)
	var sidebar: VBoxContainer = qst_layout.qly_build()

	qst_keys = QST_KEY_ROWS.new()
	qst_keys.name = "KeyRows"
	qst_keys.qkr_page = self
	add_child(qst_keys)
	qst_reset_keys = QST_RESET_KEYS.new()
	qst_reset_keys.name = "KeyReset"
	qst_reset_keys.qrk_page = self
	add_child(qst_reset_keys)
	qst_reset_keys.qrk_add_button(sidebar, _qst_font)
	var schema: Dictionary = ModLoaderConfig.get_config_schema(QST_MOD_ID)
	_qst_properties = schema.get("properties", {})
	qst_layout.qly_plan_rows()
	for key in _qst_properties:
		var prop = _qst_properties[key]
		if not prop is Dictionary or prop.get("x-hidden", false) == true:
			continue
		_qst_rows = qst_tab_pages[qst_tab_of(key)]
		QST_HEADINGS.qhd_add(_qst_rows, prop, _qst_font)
		if prop.get("type") == "boolean":
			if prop.get("x-choices") is Dictionary:
				_qst_add_picker(key, prop)
			else:
				_qst_add_switch(key, prop)
		elif prop.get("type") == "string" and prop.get("enum") is Array and not prop["enum"].empty():
			if prop.get("x-buttons") is Array:
				_qst_add_buttons(key, prop)
			else:
				_qst_add_picker(key, prop)
		elif prop.get("type") == "string" and prop.get("x-keys", false) == true:
			qst_keys.qkr_add_row(key, prop)
	for rows in qst_tab_pages:
		qst_layout.qly_add_lines(rows)
	for i in qst_tab_pages.size():
		qst_tab_buttons[i].visible = qst_tab_pages[i].get_child_count() > 0
	qst_select_tab(QST_TABS.find(str(Engine.get_meta(QST_LAST_TAB_META)) if Engine.has_meta(QST_LAST_TAB_META) else ""))
	qst_refresh()


# Shows tab `index` (or the first tab with rows when it has none), and
# remembers it for the next Options menu of this session.
func qst_select_tab(index: int) -> void:
	if index < 0 or index >= qst_tab_pages.size() or not qst_tab_buttons[index].visible:
		index = 0
		for i in qst_tab_buttons.size():
			if qst_tab_buttons[i].visible:
				index = i
				break
	qst_current_tab = index
	qst_disarm_defaults()
	qst_reset_keys.qrk_show(index)
	Engine.set_meta(QST_LAST_TAB_META, QST_TABS[index])
	# A row that hides takes focus with it; a controller would be left with
	# nothing focused, so the shown tab's button takes it.
	var focused := get_focus_owner()
	var hand_focus := false
	for i in qst_tab_pages.size():
		if i != index and focused != null and qst_tab_pages[i].is_a_parent_of(focused):
			hand_focus = true
	for i in qst_tab_pages.size():
		qst_tab_pages[i].visible = i == index
		qst_tab_buttons[i].set_pressed_no_signal(i == index)
	qst_list.scroll_vertical = 0
	QST_SCROLL_GUARD.qsg_release_under(qst_list)
	QST_SCROLL_GUARD.qsg_release_under(qst_description.get_parent())
	_qst_show_nothing()
	if hand_focus:
		qst_tab_buttons[index].grab_focus()
	if qst_notice != null:
		qst_notice.text = qst_note_text(index)
	qst_layout.call_deferred("qly_link")


# The tab a row goes on: the one its anchor's "x-tab" names. A tab name not
# in QST_TABS, or no x-tab up the chain, gives the last tab (Other);
# scripts/check.py refuses both, so no row lands there by accident.
func qst_tab_of(key: String) -> int:
	var anchor := _qst_tab_anchor(key)
	var at := QST_TABS.find(str(_qst_properties.get(anchor, {}).get("x-tab", "")))
	return at if at >= 0 else QST_TABS.size() - 1


# The key a row's tab is chosen by: itself or the nearest switch above it
# with an "x-tab", else its top-level switch.
func _qst_tab_anchor(key: String) -> String:
	var at := key
	for _i in _qst_properties.size() + 1:
		var prop = _qst_properties.get(at, {})
		if prop is Dictionary and str(prop.get("x-tab", "")) != "":
			return at
		var above := _qst_owner_of(at)
		if above == "":
			return at
		at = above
	return at


# Every key whose row (or, for a hidden key, whose switch's row) sits on tab
# `index`, in manifest order.
func _qst_tab_keys(index: int) -> Array:
	var keys := []
	for key in _qst_properties:
		if _qst_properties[key] is Dictionary and qst_tab_of(key) == index:
			keys.append(key)
	return keys


# Indent of a row on its tab: switches above it on the same tab.
func _qst_indent_of(key: String) -> float:
	return QST_INDENT * qst_layout.qly_level(key)


# Shows the stored values (a Fixes.bat edit included, which then applies too);
# call when the menu opens.
func qst_refresh() -> void:
	var config = _qst_config()
	if config != null:
		qst_reload_from_disk(config)
		load(QST_MAIN_SCRIPT).qol_refresh_switches()
	# With no config the rows show the defaults the game runs, grayed out.
	for key in qst_switches:
		qst_switches[key].set_pressed_no_signal(qst_value(key) == true)
	for key in qst_pickers:
		var picker: OptionButton = qst_pickers[key]
		var values: Array = qst_picker_values(key)
		var at := values.find(qst_picker_value(key))
		picker.select(at if at >= 0 else max(values.find(_qst_properties[key].get("default")), 0))
	for key in qst_previews:
		qst_update_preview(key)
	for key in qst_button_rows:
		var shown: Array = qst_parts_shown(key)
		for part in qst_button_rows[key]:
			qst_button_rows[key][part].set_pressed_no_signal(part in shown)
	qst_keys.qkr_refresh()
	if config == null:
		for control in qst_switches.values() + qst_pickers.values():
			control.disabled = true
		for key in qst_button_rows:
			for part in qst_button_rows[key]:
				qst_button_rows[key][part].disabled = true
		qst_keys.qkr_disable_all()
		qst_defaults.disabled = true
		qst_reset_keys.qrk_button.disabled = true
		qst_notice.text = qst_note_text(qst_current_tab)
		return
	_qst_update_states()


# The parts an x-buttons row shows pressed: none while its x-switch is off,
# else the stored mix split at "+".
func qst_parts_shown(key: String) -> Array:
	var value = qst_picker_value(key)
	if typeof(value) != TYPE_STRING or value == "off":
		return []
	return Array(value.split("+"))


# The choices a picker lists: its enum, after "off" when it has an x-switch.
func qst_picker_values(key: String) -> Array:
	var prop: Dictionary = _qst_properties.get(key, {})
	var values: Array = prop.get("enum", []).duplicate()
	if prop.get("type") == "boolean":
		values = [false, true]
	if str(prop.get("x-switch", "")) != "":
		values.push_front("off")
	return values


# The choice a picker shows: "off" while its x-switch is off, else the value.
func qst_picker_value(key: String):
	var switch_key := str(_qst_properties.get(key, {}).get("x-switch", ""))
	if switch_key != "" and qst_value(switch_key) != true:
		return "off"
	return qst_value(key)


# The stored value of a key, or the schema default when the file lacks it.
func qst_value(key: String):
	var config = _qst_config()
	var prop: Dictionary = _qst_properties.get(key, {})
	if config != null and config.data.has(key):
		var value = config.data[key]
		if prop.get("type") == "boolean" and typeof(value) == TYPE_BOOL:
			return value
		if prop.get("type") == "string" and typeof(value) == TYPE_STRING and value in prop.get("enum", []):
			return value
		if prop.get("x-keys", false) == true and typeof(value) == TYPE_STRING:
			return value
	return prop.get("default")


# Copies values of the right type from the file on disk into the loaded
# config, so a change made outside the game is not overwritten. The values
# read first go through the game's launch chain (mod_main.gd
# qol_normalize_config), so an old file that could not be rewritten (read
# only) reads as the game runs it. A string
# outside its option's list (a later version's choice) is left out, so saving
# the config still passes the schema. Keys the schema does not have (another
# version's) are copied as they are, so saving does not drop them.
func qst_reload_from_disk(config) -> void:
	var file := File.new()
	if file.open(config.save_path, File.READ) != OK:
		return
	var parsed := JSON.parse(file.get_as_text())
	file.close()
	if parsed.error != OK or not parsed.result is Dictionary:
		return
	var disk: Dictionary = parsed.result
	load(QST_MAIN_SCRIPT).qol_normalize_config(disk, _qst_properties)
	for key in disk:
		var value = disk[key]
		if not _qst_properties.has(key):
			config.data[key] = value
			continue
		var prop = _qst_properties[key]
		if not prop is Dictionary or typeof(value) != _qst_type_of(prop):
			continue
		if prop.get("enum") is Array and not value in prop["enum"]:
			continue
		config.data[key] = value


# Writes one value to the user config file. Returns false when it failed.
func qst_set(key: String, value) -> bool:
	var config = _qst_config()
	if config == null:
		return false
	# Picks up a Fixes.bat save made while the page was open, so writing the
	# whole config does not undo it.
	qst_reload_from_disk(config)
	return _qst_set_many({key: value})


# Puts every row of tab `index` back to its schema default: switches,
# pickers, key rows and the hidden switches under them, in one write; with
# keys_only, only the key rows (Reset keys, reset_keys.gd). Returns false
# when it failed.
func _qst_reset_tab(index: int, keys_only := false) -> bool:
	var config = _qst_config()
	if config == null:
		return false
	qst_reload_from_disk(config)
	var values := {}
	for key in _qst_tab_keys(index):
		var prop: Dictionary = _qst_properties[key]
		if keys_only and prop.get("x-keys") != true:
			continue
		if prop.has("default") and _qst_type_of(prop) != TYPE_NIL:
			values[key] = prop["default"]
	var ok := _qst_set_many(values)
	qst_refresh()
	return ok


# First press: asks "Reset tab?"; the second resets the shown tab.
func _qst_on_defaults() -> void:
	if not _qst_defaults_armed:
		_qst_defaults_armed = true
		qst_defaults.text = QST_TXT.t(QST_DEFAULTS_CONFIRM)
		return
	qst_disarm_defaults()
	_qst_reset_tab(qst_current_tab)


# Defaults and Reset keys (reset_keys.gd) back to their first-press labels.
func qst_disarm_defaults() -> void:
	_qst_defaults_armed = false
	if qst_defaults != null:
		qst_defaults.text = QST_TXT.t(QST_DEFAULTS)
	if qst_reset_keys != null:
		qst_reset_keys.qrk_disarm()


# The page hides when the menu closes or another Options tab shows.
func _qst_on_visibility_changed() -> void:
	if not is_visible_in_tree():
		qst_disarm_defaults()
	else:
		qst_layout.call_deferred("qly_link")


# Writes `values` ({key: value}) into the loaded config and the file in one
# save; on a failed save the loaded config keeps its earlier values.
func _qst_set_many(values: Dictionary) -> bool:
	var config = _qst_config()
	if config == null:
		return false
	var before := {}
	for key in values:
		before[key] = config.data.get(key)
		config.data[key] = values[key]
	_qst_written = values.keys()
	var saved := _qst_write(config)
	_qst_written = []
	if not saved:
		for key in before:
			if before[key] == null:
				config.data.erase(key)
			else:
				config.data[key] = before[key]
		qst_save_failed = true
		if qst_notice != null:
			qst_notice.text = qst_note_text(qst_current_tab)
		return false
	qst_save_failed = false
	load(QST_MAIN_SCRIPT).qol_refresh_switches()
	# Key labels (hints, caps) on open screens follow a saved key or mode.
	QST_HOTKEYS.qhk_bump()
	return true


func _qst_add_switch(key: String, prop: Dictionary) -> void:
	var row: HBoxContainer = qst_layout.qly_new_row(key, key + "_row")
	var button := CheckButton.new()
	button.name = key
	button.text = str(prop.get("title", key))
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	var heading: bool = qst_layout.qly_is_heading(key)
	var font: Font = qst_layout.qly_heading_font if heading else qst_title_font(button.text)
	if font != null:
		button.add_font_override("font", font)
	QST_LOOK.qlk_plain_switch(button, self)
	if heading:
		button.set_meta("qst_heading", true)
		QST_LOOK.qlk_ink(button, QST_NOTE_COLOUR)
	if button.connect("toggled", self, "_qst_on_toggled", [key]) != OK:
		push_warning("settings_tab: connect failed")
	_qst_watch(button, key)
	row.add_child(button)
	var pill := QST_LOOK.QlkPill.new()
	pill.name = "Pill"
	pill.qlk_bind(button, QST_LOOK.qlk_font(_qst_small_font, QST_LOOK.QLK_SMALL_SIZE))
	if pill.connect("mouse_entered", self, "_qst_describe", [key]) != OK:
		push_warning("settings_tab: connect failed")
	row.add_child(pill)
	qst_switches[key] = button
	qst_row_of[key] = row


# Every row's title (switch, picker or buttons row) uses the same font: the
# normal one, or the small one for a title too long for the row.
func qst_title_font(text: String) -> Font:
	return _qst_small_font if text.length() > QST_LONG_TITLE else _qst_font


# A gap as wide as a switch's inner left margin, so a picker or buttons row's
# title lines up with the switch titles above and below it.
func qst_title_pad() -> Control:
	var pad := Control.new()
	pad.name = "TitlePad"
	pad.mouse_filter = MOUSE_FILTER_IGNORE
	# Less the label's own left margin, which the theme also draws.
	var box: StyleBox = get_stylebox("normal", "CheckButton")
	var label_box: StyleBox = get_stylebox("normal", "Label")
	var width := 0.0
	if box != null:
		width = box.get_margin(MARGIN_LEFT)
	if label_box != null:
		width -= label_box.get_margin(MARGIN_LEFT)
	# A row's own separation already stands before the title; a hidden pad
	# takes none.
	width -= QST_LOOK.QLK_ROW_GAP
	pad.rect_min_size = Vector2(max(0.0, width), 0)
	pad.visible = width > 0.0
	return pad


func _qst_add_picker(key: String, prop: Dictionary) -> void:
	var row: Control = null
	var hosted: bool = qst_layout.qly_host.has(key)
	if hosted:
		row = qst_row_of[qst_layout.qly_host[key]]
	else:
		row = qst_layout.qly_new_row(key, key)
		row.add_child(qst_title_pad())
		var label := Label.new()
		label.text = str(prop.get("title", key))
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		var font := qst_title_font(label.text)
		if font != null:
			label.add_font_override("font", font)
		row.add_child(label)
	var picker := OptionButton.new()
	picker.name = "Picker"
	picker.rect_min_size = Vector2(QST_PICKER_WIDTH, 0)
	picker.size_flags_vertical = SIZE_SHRINK_CENTER
	picker.add_stylebox_override("normal", QST_LOOK.qlk_box(QST_PALETTE.QPL_BOX, 8, 14, 2))
	if _qst_font != null:
		picker.add_font_override("font", _qst_font)
	var choices: Dictionary = prop.get("x-choices", {})
	for value in qst_picker_values(key):
		var id := str(value).to_lower()
		picker.add_item(str(choices.get(id, id.capitalize())))
	if picker.connect("item_selected", self, "_qst_on_selected", [key]) != OK:
		push_warning("settings_tab: connect failed")
	_qst_watch(picker, key)
	row.add_child(picker)
	if hosted:
		row.move_child(picker, row.get_child_count() - 2)
	elif _qst_properties.has(key + QST_BIND_SUFFIX):
		row.add_child(qst_layout.qly_key_room())
		row.add_child(qst_layout.qly_gap())
	qst_pickers[key] = picker
	qst_row_of[key] = row
	var preview: Control = QST_PREVIEWS.qpv_add(
		_qst_rows, key, str(prop.get("x-preview", "")), _qst_indent_of(key) + QST_INDENT, QST_DESC_COLOUR
	)
	if preview != null:
		qst_previews[key] = preview


# The preview row follows the picker's stored choice (previews.gd).
func qst_update_preview(key: String) -> void:
	QST_PREVIEWS.qpv_show(qst_previews.get(key), qst_value(key))


func _qst_add_buttons(key: String, prop: Dictionary) -> void:
	var row: HBoxContainer = qst_layout.qly_new_row(key, key)
	var label := Label.new()
	label.text = str(prop.get("title", key))
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(qst_title_pad())
	var font := qst_title_font(label.text)
	if font != null:
		label.add_font_override("font", font)
	row.add_child(label)
	var buttons := {}
	for part in prop["x-buttons"]:
		var button := Button.new()
		button.name = str(part).capitalize()
		button.text = str(part).capitalize()
		button.toggle_mode = true
		button.rect_min_size = Vector2(QST_PART_WIDTH, 0)
		if _qst_font != null:
			button.add_font_override("font", _qst_font)
		if button.connect("toggled", self, "_qst_on_part_toggled", [key]) != OK:
			push_warning("settings_tab: connect failed")
		button.size_flags_vertical = SIZE_SHRINK_CENTER
		QST_LOOK.qlk_cap(button)
		_qst_watch(button, key)
		row.add_child(button)
		buttons[part] = button
	qst_button_rows[key] = buttons
	qst_row_of[key] = row


func _qst_watch(control: Control, key: String) -> void:
	if control.connect("focus_entered", self, "_qst_describe", [key]) != OK:
		push_warning("settings_tab: connect failed")
	if control.connect("mouse_entered", self, "_qst_describe", [key]) != OK:
		push_warning("settings_tab: connect failed")


func _qst_on_toggled(pressed: bool, key: String) -> void:
	if not qst_set(key, pressed):
		qst_switches[key].set_pressed_no_signal(not pressed)
	_qst_update_states()


func _qst_on_selected(index: int, key: String) -> void:
	var values: Array = qst_picker_values(key)
	if index < 0 or index >= values.size():
		qst_refresh()
		return
	var switch_key := str(_qst_properties[key].get("x-switch", ""))
	var ok := true
	var off: bool = str(values[index]) == "off"
	if switch_key != "":
		ok = qst_set(switch_key, not off)
	if ok and not off:
		ok = qst_set(key, values[index])
	if not ok:
		qst_refresh()
	qst_update_preview(key)
	_qst_update_states()


# Stores the mix of pressed buttons, in x-buttons order; none pressed turns
# the x-switch off and keeps the stored mix.
func _qst_on_part_toggled(_pressed: bool, key: String) -> void:
	var prop: Dictionary = _qst_properties[key]
	var parts := []
	for part in prop["x-buttons"]:
		if qst_button_rows[key][part].pressed:
			parts.append(part)
	var value := PoolStringArray(parts).join("+")
	var switch_key := str(prop.get("x-switch", ""))
	var ok := true
	if parts.empty():
		ok = switch_key != "" and qst_set(switch_key, false)
	elif not value in prop.get("enum", []):
		ok = false
	else:
		if switch_key != "":
			ok = qst_set(switch_key, true)
		ok = ok and qst_set(key, value)
	if not ok:
		qst_refresh()
	_qst_update_states()


func _qst_describe(key: String) -> void:
	QST_SCROLL_GUARD.qsg_release_under(qst_description.get_parent())
	_qst_described = key
	qst_description.text = _qst_description_of(key)
	qst_desc_title.text = _qst_title(key)
	qst_desc_title.show()
	qst_default_label.text = QST_TXT.t(qst_layout.QLY_DEFAULT_TEXT) % qst_layout.qly_default_text(key)
	qst_default_label.show()
	qst_layout.qly_light(qst_row_of.get(key))


func _qst_show_nothing() -> void:
	_qst_described = ""
	qst_description.text = QST_TXT.t(QST_DESC_EMPTY)
	qst_desc_title.hide()
	qst_default_label.hide()
	qst_layout.qly_light(null)


# A row's description: the manifest's, then "Applies on the next screen."
# for an "x-applies" row, then why the row is grayed out, then its key
# clashes.
func _qst_description_of(key: String) -> String:
	var prop: Dictionary = _qst_properties.get(key, {})
	var text := str(prop.get("description", ""))
	if str(prop.get("x-applies", "")) == "next screen":
		text += "\n" + QST_TXT.t(QST_NEXT_SCREEN)
	var reason := _qst_blocked_reason(key).strip_edges()
	if reason != "" and _qst_config() != null:
		text += "\n" + reason
	if qst_keys != null:
		text += qst_keys.qkr_clash_text(key)
	return text


func _qst_update_states() -> void:
	for key in qst_switches:
		var owner_key := _qst_owner_of(key)
		qst_switches[key].disabled = (
			(owner_key != "" and not qst_chain_on(owner_key))
			or not _qst_off_by_on(key).empty()
		)
	for key in qst_pickers:
		var used := qst_usable(key)
		qst_pickers[key].disabled = not used
		if qst_previews.has(key) and is_instance_valid(qst_previews[key]):
			qst_previews[key].modulate.a = 1.0 if used else 0.5
	for key in qst_button_rows:
		var used := qst_usable(key)
		for part in qst_button_rows[key]:
			qst_button_rows[key][part].disabled = not used
	qst_keys.qkr_update_states()
	qst_defaults.disabled = false
	qst_reset_keys.qrk_button.disabled = false
	qst_notice.text = qst_note_text(qst_current_tab)
	if _qst_described != "":
		qst_description.text = _qst_description_of(_qst_described)


# True while a picker or button row does something: no gate, or a gate on
# with every switch above it; and none of its "x-off-by" switches on.
func qst_usable(key: String) -> bool:
	if not _qst_off_by_on(key).empty():
		return false
	var gates := qst_gates_of(key)
	if gates.empty():
		return true
	for gate in gates:
		if qst_chain_on(gate):
			return true
	return false


# The row's "x-off-by" switches that are on with every switch above them
# (the row does nothing while any is on), in the manifest's order.
func _qst_off_by_on(key: String) -> Array:
	var out := []
	var off_by = _qst_properties.get(key, {}).get("x-off-by")
	if off_by is Array:
		for switch_key in off_by:
			if _qst_properties.has(switch_key) and qst_chain_on(switch_key):
				out.append(switch_key)
	return out


# The switches that make an option row usable: its "x-read-by" readers, else
# its owner. A row's own x-switch is never its gate: the row's Off choice
# writes that switch, and a row grayed out by it could not be turned back on
# (Level-up keys, Shop keys). The x-switch's own owner gates it instead.
func qst_gates_of(key: String) -> Array:
	var readers = _qst_properties.get(key, {}).get("x-read-by")
	if readers is Array:
		var known := []
		for reader in readers:
			if _qst_properties.has(reader):
				known.append(reader)
		if not known.empty():
			return known
	var owner_key := _qst_owner_of(key)
	var switch_key := str(_qst_properties.get(key, {}).get("x-switch", ""))
	if owner_key != "" and owner_key == switch_key:
		owner_key = _qst_owner_of(owner_key)
	return [] if owner_key == "" else [owner_key]


# The note under the rows: the hint, or why nothing saves, then the tab's
# grayed-out note.
func qst_note_text(index: int) -> String:
	if _qst_config() == null:
		return QST_TXT.t(QST_NO_CONFIG)
	return (QST_TXT.t(QST_NOT_SAVED) if qst_save_failed else QST_TXT.t(QST_HINT)) + qst_blocked_note(index)


# A note for the first grayed-out row a tab starts with (Shop under
# Tooltips: the rows whose own "x-tab" names this tab); "" otherwise.
func qst_blocked_note(index: int) -> String:
	if index < 0 or index >= QST_TABS.size():
		return ""
	for key in _qst_properties:
		var prop = _qst_properties[key]
		if not prop is Dictionary or str(prop.get("x-tab", "")) != QST_TABS[index]:
			continue
		var note := _qst_blocked_reason(key)
		if note != "":
			return note
	return ""


# Why one row is grayed out, "" when it is usable. A gate off: the switches
# to turn on (_qst_blockers); one: " Grayed out: Damage is off (Counters
# tab)."; several: " Grayed out: needs Damage, Healing or Materials (Counters
# tab).". An "x-off-by" switch on: " Off while Shop keys is on."
func _qst_blocked_reason(key: String) -> String:
	var out := ""
	var blockers := _qst_blockers(key)
	if blockers.size() == 1:
		var only: String = blockers[0]
		out = QST_TXT.t("settings_tab.greyed_out_is_off") % [_qst_title(only), _qst_tab_name(only)]
	elif blockers.size() > 1:
		var parts := []
		for i in blockers.size():
			var text := _qst_title(blockers[i])
			var tab := _qst_tab_name(blockers[i])
			if i == blockers.size() - 1 or _qst_tab_name(blockers[i + 1]) != tab:
				text += QST_TXT.t("settings_tab.tab_note") % tab
			parts.append(text)
		var last: String = parts.pop_back()
		out = QST_TXT.t("settings_tab.greyed_out_needs_or") % [", ".join(PoolStringArray(parts)), last]
	var on_now := _qst_off_by_on(key)
	if not on_now.empty():
		var titles := []
		for switch_key in on_now:
			titles.append(_qst_title(switch_key))
		var last_title: String = titles.pop_back()
		if titles.empty():
			out += QST_TXT.t("settings_tab.off_while_on") % last_title
		else:
			out += QST_TXT.t("settings_tab.off_while_both_on") % [", ".join(PoolStringArray(titles)), last_title]
	return out


# The switches that gray a row out, one per way to un-gray it: for each gate
# (qst_gates_of; a switch row's owner) whose chain is off, the highest switch
# in that chain that is off. [] when the row is usable.
func _qst_blockers(key: String) -> Array:
	var gates := []
	if _qst_properties.get(key, {}).get("type") == "boolean":
		var owner_key := _qst_owner_of(key)
		if owner_key != "":
			gates = [owner_key]
	else:
		gates = qst_gates_of(key)
	var out := []
	for gate in gates:
		if qst_chain_on(gate):
			return []
		var off := ""
		var at: String = gate
		for _i in _qst_properties.size() + 1:
			if at == "":
				break
			if qst_value(at) != true:
				off = at
			at = _qst_owner_of(at)
		if off != "" and not out.has(off):
			out.append(off)
	return out


func _qst_title(key: String) -> String:
	return str(_qst_properties.get(key, {}).get("title", key))


func _qst_tab_name(key: String) -> String:
	return QST_TXT.t(QST_TAB_KEYS[qst_tab_of(key)])


# True when the switch `key` and every switch above it are stored on.
func qst_chain_on(key: String) -> bool:
	var at := key
	for _i in _qst_properties.size() + 1:
		if at == "":
			return true
		if qst_value(at) != true:
			return false
		at = _qst_owner_of(at)
	return false


# How many switches a row sits under (pet_marker_style: wave_ui).
func qst_depth(key: String) -> int:
	var depth := 0
	var at := _qst_owner_of(key)
	while at != "" and depth <= _qst_properties.size():
		depth += 1
		at = _qst_owner_of(at)
	return depth


# The switch a row belongs to: its "x-parent", else the longest boolean key
# that prefixes a picker's key; "" for none.
func _qst_owner_of(key: String) -> String:
	var prop = _qst_properties.get(key, {})
	var parent = prop.get("x-parent", "") if prop is Dictionary else ""
	if parent is String and parent != "":
		return parent
	if not prop is Dictionary or prop.get("type") == "boolean":
		return ""
	var best := ""
	for other in _qst_properties:
		var other_prop = _qst_properties[other]
		if other_prop is Dictionary and other_prop.get("type") == "boolean" and key.begins_with(other + "_"):
			if other.length() > best.length():
				best = other
	return best


func _qst_label(text: String, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap = true
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.add_color_override("font_color", colour)
	if _qst_small_font != null:
		label.add_font_override("font", _qst_small_font)
	return label


func _qst_config():
	return ModLoaderConfig.get_config(QST_MOD_ID, QST_CONFIG)


# Saves the config to user.json; false when ModLoader did not (a read-only
# file, or values the schema refuses). A later version's choice stored in
# the file stays there unless this save sets that key (_qst_written).
func _qst_write(config) -> bool:
	return load(QST_MAIN_SCRIPT).qol_save_config(config, _qst_written)


static func _qst_type_of(prop: Dictionary) -> int:
	if prop.get("type") == "boolean":
		return TYPE_BOOL
	if prop.get("type") == "string":
		return TYPE_STRING
	return TYPE_NIL
