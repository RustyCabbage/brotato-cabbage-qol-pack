extends "res://ui/menus/ingame/upgrades_ui_player_container.gd"

# solo_wave_layout: in a solo run, the four level-up cards stand one under
# the other as in a co-op player's column, made from the game's co-op card
# scene (icon beside the text, the whole card a button), instead of side by
# side. The game's own cards stay, hidden; the card members point at the new
# ones, so the game's code and the other fixes fill and read those. The rest
# of the screen: upgrades_ui.gd.

const SWL_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
# Game scene, loaded when the screen is built (a preload of a game file
# at script load can crash the game).
const SWL_CARD_PATH := "res://ui/menus/upgrades/coop_upgrade_ui.tscn"
const SWL_CARD_GAP := 8
# The co-op card's margins are 20 on each side and the co-op column sets the
# bottom to -20, which cuts a last line (income_payback's "+120 by Wave 19")
# in half here; a small top and bottom keep the card short and every line in.
const SWL_CARD_MARGIN_TOP := 12
const SWL_CARD_MARGIN_BOTTOM := 4
const SWL_TEXT_GAP := 4

# The stacked cards, once made.
# Read by other modules by name (shared/contracts.gd QCT_SWL_CARDS).
var swl_cards := []


func _ready() -> void:
	if RunData.is_coop_run or not SWL_SWITCHES.qsw_on("solo_wave_layout"):
		return
	if not is_instance_valid(_upgrade_ui_1) or not is_instance_valid(_upgrades_container):
		return
	# Only the solo screen's container (the co-op screen's containers share
	# this script and are in the main scene in solo runs too).
	if owner == null or owner.get("is_coop_ui") != false:
		return
	var card_scene: PackedScene = load(SWL_CARD_PATH)
	if card_scene == null:
		return
	var row: Control = _upgrade_ui_1.get_parent()
	var column := VBoxContainer.new()
	column.name = "SwlCards"
	column.add_constant_override("separation", SWL_CARD_GAP)
	column.size_flags_vertical = SIZE_EXPAND_FILL
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	row.get_parent().add_child_below_node(row, column)
	row.hide()
	# The cards column fills the screen's height and the width it is given.
	_upgrades_container.size_flags_horizontal = SIZE_EXPAND_FILL
	_upgrades_container.size_flags_vertical = SIZE_EXPAND_FILL
	for i in 4:
		var card = card_scene.instance()
		card.name = "SwlCard%d" % (i + 1)
		card.size_flags_vertical = SIZE_EXPAND_FILL
		card.size_flags_horizontal = SIZE_EXPAND_FILL
		column.add_child(card)
		_swl_fit_card(card)
		var swl_err = card.connect("choose_button_pressed", self, "_on_choose_button_pressed")
		swl_cards.append(card)
	_upgrade_ui_1 = swl_cards[0]
	_upgrade_ui_2 = swl_cards[1]
	_upgrade_ui_3 = swl_cards[2]
	_upgrade_ui_4 = swl_cards[3]
	# Up and down move between the cards, then to Reroll below the last.
	for i in 4:
		var button: Control = swl_cards[i].button
		if i > 0:
			button.focus_neighbour_top = button.get_path_to(swl_cards[i - 1].button)
		if i < 3:
			button.focus_neighbour_bottom = button.get_path_to(swl_cards[i + 1].button)
		else:
			button.focus_neighbour_bottom = button.get_path_to(_reroll_button)
	_reroll_button.focus_neighbour_top = _reroll_button.get_path_to(swl_cards[3].button)


# The game starts on the second card (the middle of its row); in the
# column the first one is on top. Follows the built cards, not the switch:
# the column stays until the next wave builds the screen again.
func get_focus_control() -> Control:
	var control: Control = .get_focus_control()
	if swl_cards.empty():
		return control
	if control == _upgrade_ui_2.button and _upgrade_ui_1.visible:
		return _upgrade_ui_1.button
	return control


# The cards share the column's height. Each card's text box grows with its
# lines instead of scrolling them out of sight (a Harvesting card's
# income_payback line was cut off), so a card is as tall as its text; the
# card's margins are small (SWL_CARD_MARGIN_TOP/BOTTOM) and the
# description's lines sit closer.
func _swl_fit_card(node: Node) -> void:
	if node.name == "MarginContainer" and node.get_parent() is UpgradeUI:
		node.add_constant_override("margin_top", SWL_CARD_MARGIN_TOP)
		node.add_constant_override("margin_bottom", SWL_CARD_MARGIN_BOTTOM)
	if node.name == "UpgradeDescription" and node is BoxContainer:
		node.add_constant_override("separation", SWL_TEXT_GAP)
	for child in node.get_children():
		if child is ScrollContainer:
			child.rect_min_size.y = 0
			child.scroll_vertical_enabled = false
			child.size_flags_vertical = SIZE_EXPAND_FILL
		if child is Control:
			_swl_fit_card(child)
