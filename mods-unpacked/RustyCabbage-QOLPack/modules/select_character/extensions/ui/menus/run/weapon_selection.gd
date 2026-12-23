extends "res://ui/menus/run/weapon_selection.gd"

# select_character: in one and two player co-op, starting weapon selection
# shows each player's character in a panel of its own beside the weapon panel,
# so no button needs holding to read it. Three and four players have no room
# for it and keep the game's hold. Where the panel shows, the hold is off, so
# the character never shows twice.

const SCH_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const SCH_SCENE := "res://ui/menus/ingame/item_panel_ui.tscn"
const SCH_PANELS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/select_panels.gd")
const SCH_RELAY := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/key_relay.gd")
const SCH_NAME := "QolSelectCharacter"
const SCH_MAX_PLAYERS := 2
# Least width of the name in a character panel (the game's is 210), which
# makes that panel the narrower one, and the space the two players get instead.
const SCH_NAME_WIDTH := 165.0
const SCH_GAP := 64.0
const SCH_NAME_PATH := "HBoxContainer/ScrollContainer/VBoxContainer/Name"
# The weapon panels' own description settings (weapon_selection.tscn).
const SCH_COPIED := ["allow_scroll_when_crowded", "expand_indefinitely", "max_lines_before_scroll"]

# Players whose character has its own panel.
var _sch_shown := []
# Players whose press the relay took, so only their release is taken too (a
# press typed into the bug report box reaches the game, and so must its end).
var _sch_taken := {}


func _ready() -> void:
	var count: int = RunData.get_player_count()
	if not SCH_SWITCHES.qsw_on("select_character") or not RunData.is_coop_run or count > SCH_MAX_PLAYERS:
		return
	var panels: Array = _get_panels()
	var scene: PackedScene = load(SCH_SCENE)
	for player_index in count:
		# Without weapon slots or starting items the weapon panel already
		# shows the character.
		if not RunData.player_has_weapon_slots(player_index) and not RunData.player_has_starting_items(player_index):
			continue
		sch_add_panel(panels[player_index], scene, player_index)
	if count == SCH_MAX_PLAYERS and not _sch_shown.empty():
		sch_add_gap(panels[0].get_parent())
	# Every character is on screen: nothing left to hold the button for.
	var hint = find_node("CoopShowCharacterHint", true, false)
	if hint != null:
		hint.hide()
	# Added last, so it hears the button before the screen's own handling.
	var relay = SCH_RELAY.qrl_make(self, "SchKeyRelay", self, "sch_input")
	relay.qrl_keys_only = false


# Takes the show-character button of a player whose character already shows,
# press and release, so the game's hold does not swap the weapon panel.
func sch_input(event: InputEvent) -> void:
	if not SCH_SWITCHES.qsw_on("select_character"):
		return
	for player_index in _sch_shown:
		if Utils.is_player_action_pressed(event, player_index, CoopShowCharacterHint.UI_ACTION):
			_sch_taken[player_index] = true
			get_tree().set_input_as_handled()
			return
		if Utils.is_player_action_released(event, player_index, CoopShowCharacterHint.UI_ACTION):
			if _sch_taken.erase(player_index):
				get_tree().set_input_as_handled()
			return


# A word wider than the narrower name column would break mid-word: the name
# gets a smaller copy of its font until every word, with the space the label
# counts after it, fits.
func sch_fit_name(label: Label) -> void:
	var font: DynamicFont = label.get_font("font").duplicate()
	var words: PoolStringArray = tr(label.text).split(" ")
	for word in words:
		while font.size > 1 and font.get_string_size(word + " ").x > SCH_NAME_WIDTH:
			font.size -= 1
	label.add_font_override("font", font)


# Space between the first player's panels and the second's.
func sch_add_gap(row: Node) -> void:
	var gap := Control.new()
	gap.name = SCH_NAME + "Gap"
	gap.rect_min_size.x = SCH_GAP
	row.add_child(gap)
	row.move_child(gap, row.get_node("LockedPanel1").get_index() + 1)


# The character's own panel, before the player's weapon panel.
func sch_add_panel(source: Control, scene: PackedScene, player_index: int) -> void:
	var panel = scene.instance()
	panel.name = SCH_NAME + str(player_index)
	panel.rect_min_size = source.rect_min_size
	var description = panel.get_node("MarginContainer/VBoxContainer/ItemDescription")
	var copied = source.get_node("MarginContainer/VBoxContainer/ItemDescription")
	for property in SCH_COPIED:
		description.set(property, copied.get(property))
	description.get_node(SCH_NAME_PATH).rect_min_size.x = SCH_NAME_WIDTH
	source.get_parent().add_child(panel)
	source.get_parent().move_child(panel, source.get_index())
	panel.player_color_index = source.player_color_index
	panel.set_data(RunData.get_player_character(player_index), player_index)
	panel.show()
	sch_fit_name(description.get_node(SCH_NAME_PATH))
	SCH_PANELS.qsl_steady(panel)
	SCH_PANELS.qsl_steady(source)
	_sch_shown.append(player_index)
