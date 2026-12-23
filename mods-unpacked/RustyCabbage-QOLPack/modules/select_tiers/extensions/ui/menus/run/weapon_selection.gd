extends "res://ui/menus/run/weapon_selection.gd"

# select_tiers: starting weapon selection can show the focused weapon at its
# higher tiers, green and red against tier I. RB / LB on a pad (next and
# previous), the Upgrades key of the weapon menu keys on the keyboard, or a
# click on the line under the weapon's text. Only the panel changes: the pick
# stays the tier I weapon.

const STV_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const STV_HOTKEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/hotkeys.gd")
const STV_RELAY := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/key_relay.gd")
const STV_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const STV_PANELS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/select_panels.gd")
const STV_PAD := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/pad_triggers/pad.gd")
const STV_KEY_CAP := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/coop_reroll_f/key_cap.gd")
const STV_NAME := "QolSelectTier"
const STV_CAP_NAME := "StvKeyCap"
# The game's button pictures, [previous, next], by controller kind.
const STV_PICTURES := {
	"xbox": ["res://ui/menus/global/key_xbox_lb.png", "res://ui/menus/global/key_xbox_rb.png"],
	"ps": ["res://ui/menus/global/key_ps_l1.png", "res://ui/menus/global/key_ps_r1.png"],
	"switch": ["res://ui/menus/global/key_switch_l.png", "res://ui/menus/global/key_switch_r.png"],
}
# The game's key picture the keyboard cap is drawn over.
const STV_KEY_PICTURE := "res://ui/menus/global/key_f.png"
const STV_ICON_SIDE := 56.0
const STV_KEY := "weapon_menu_pick_bind"
const STV_FONT := "res://resources/fonts/actual/base/font_smallest_text.tres"
const STV_NUMERALS := ["I", "II", "III", "IV", "V", "VI"]

var _stv_lines := []
# The two button pictures after each line.
var _stv_icons := []
# Tiers above the weapon's own that each player's panel shows.
var _stv_steps := [0, 0, 0, 0]
# The controller kind each line shows, "" for the keyboard key.
var _stv_pad := ["", "", "", ""]


func _ready() -> void:
	if not STV_SWITCHES.qsw_on("select_tiers"):
		return
	var panels: Array = _get_panels()
	for player_index in RunData.get_player_count():
		STV_PANELS.qsl_steady(panels[player_index])
		var line := Button.new()
		line.name = STV_NAME + str(player_index)
		line.flat = true
		line.focus_mode = Control.FOCUS_NONE
		line.add_font_override("font", load(STV_FONT))
		line.visible = false
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGN_CENTER
		row.add_child(line)
		var icons := []
		for i in 2:
			var icon := TextureRect.new()
			icon.expand = true
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.rect_min_size = Vector2(STV_ICON_SIDE, STV_ICON_SIDE)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(icon)
			icons.append(icon)
		_stv_icons.append(icons)
		panels[player_index].get_node("MarginContainer/VBoxContainer").add_child(row)
		var error = line.connect("pressed", self, "stv_cycle", [player_index, 1])
		assert(error == OK)
		_stv_lines.append(line)
		stv_sync(player_index)
	# After the co-op focus emulators, which consume the keyboard player's keys.
	var relay = STV_RELAY.qrl_make(self, "StvKeyRelay", self, "stv_input", "stv_tick", "select_tiers")
	relay.qrl_keys_only = false


func _display_element_panel_data(element: InventoryElement, player_index: int) -> void:
	._display_element_panel_data(element, player_index)
	_stv_steps[player_index] = 0
	stv_sync(player_index)


# The focused starting weapon of a player, or null.
func stv_weapon(player_index: int) -> WeaponData:
	var element = _displayed_panel_data_element[player_index]
	if not is_instance_valid(element) or element.is_random or element.is_special:
		return null
	return element.item as WeaponData


func stv_max_steps(weapon: WeaponData, player_index: int) -> int:
	if weapon == null:
		return 0
	var top = RunData.get_player_effect(Keys.max_weapon_tier_hash, player_index)
	var steps := 0
	while weapon.upgrades_into != null and weapon.tier < top:
		steps += 1
		weapon = weapon.upgrades_into
	return steps


# Returns true when the event was a tier key, so the relay keeps its release.
func stv_input(event: InputEvent) -> bool:
	if not event.is_pressed() or event.is_echo():
		return false
	for player_index in _stv_lines.size():
		var step := 0
		if event is InputEventKey:
			var code: int = STV_HOTKEYS.qhk_event_code(event)
			if player_index != STV_HOTKEYS.qhk_keyboard_player() or code != STV_HOTKEYS.qhk_code(STV_KEY):
				continue
			if not STV_HOTKEYS.qhk_plain(event, code):
				continue
			step = 1
		elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
			if Utils.is_player_action_pressed(event, player_index, "rtrigger"):
				step = 1
			elif Utils.is_player_action_pressed(event, player_index, "ltrigger"):
				step = -1
		if step != 0 and _stv_lines[player_index].is_visible_in_tree():
			stv_cycle(player_index, step)
			# The press is the pack's: a key also bound to a game action must
			# not act twice.
			get_tree().set_input_as_handled()
			return true
	return false


func stv_cycle(player_index: int, step: int) -> void:
	if not STV_SWITCHES.qsw_on("select_tiers") or _has_player_selected[player_index]:
		return
	if not _get_panels()[player_index].item_data is WeaponData:
		return
	var weapon: WeaponData = stv_weapon(player_index)
	var most: int = stv_max_steps(weapon, player_index)
	if most == 0:
		return
	_stv_steps[player_index] = posmod(_stv_steps[player_index] + step, most + 1)
	var panel = _get_panels()[player_index]
	var shown = weapon
	for i in _stv_steps[player_index]:
		shown = shown.upgrades_into
	if shown != weapon:
		shown = shown.duplicate()
		shown.stats_compare_to = weapon
	panel.set_data(shown, player_index)
	stv_sync(player_index)


# The line under the weapon's text: the tier shown and the input that moves it.
func stv_sync(player_index: int) -> void:
	if player_index >= _stv_lines.size():
		return
	var line: Button = _stv_lines[player_index]
	var weapon: WeaponData = stv_weapon(player_index)
	var most: int = stv_max_steps(weapon, player_index)
	# The game's show-character hold puts the character on the panel.
	var on_weapon: bool = _get_panels()[player_index].item_data is WeaponData
	line.visible = most > 0 and on_weapon and STV_SWITCHES.qsw_on("select_tiers")
	line.get_parent().visible = line.visible
	if not line.visible:
		return
	if not line.visible:
		return
	var tier: int = int(clamp(weapon.tier + _stv_steps[player_index], 0, STV_NUMERALS.size() - 1))
	var last: int = int(clamp(weapon.tier + most, 0, STV_NUMERALS.size() - 1))
	line.text = STV_TXT.t("select_tiers.line") % [STV_NUMERALS[tier], STV_NUMERALS[last]]
	stv_show_input(player_index)


# The button pictures of the input in use: both shoulder buttons on a
# controller, the key on the game's key picture on the keyboard.
func stv_show_input(player_index: int) -> void:
	var kind: String = STV_PAD.ptr_kind(player_index)
	_stv_pad[player_index] = kind
	var icons: Array = _stv_icons[player_index]
	for i in icons.size():
		if kind != "":
			icons[i].texture = load(STV_PICTURES[kind][i])
		else:
			icons[i].texture = load(STV_KEY_PICTURE)
		icons[i].visible = kind != "" or i == 0
	var key: String = STV_HOTKEYS.qhk_name(STV_KEY, 0)
	STV_KEY_CAP.crf_show_on(icons[0], STV_CAP_NAME, key, kind == "", _stv_lines[player_index].get_font("font"))


# The line follows the input in use, and goes while the panel shows the
# character.
func stv_tick() -> void:
	for player_index in _stv_lines.size():
		var line: Button = _stv_lines[player_index]
		var on_weapon: bool = _get_panels()[player_index].item_data is WeaponData
		var stale: bool = line.visible and _stv_pad[player_index] != STV_PAD.ptr_kind(player_index)
		if stale or line.visible != (on_weapon and stv_max_steps(stv_weapon(player_index), player_index) > 0):
			stv_sync(player_index)


# A pick is always tier I, so the picked panel goes back to it.
func _on_element_pressed(element: InventoryElement, inventory_player_index: int) -> void:
	._on_element_pressed(element, inventory_player_index)
	if _stv_steps[inventory_player_index] > 0 and STV_SWITCHES.qsw_on("select_tiers"):
		_stv_steps[inventory_player_index] = 0
		_get_panels()[inventory_player_index].set_data(stv_weapon(inventory_player_index), inventory_player_index)
		stv_sync(inventory_player_index)
