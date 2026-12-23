extends "res://ui/menus/run/weapon_selection.gd"

# select_set_bonuses: starting weapon selection shows the focused weapon's set
# bonuses, as the shop's weapon popup does (the game's synergy panels, so
# set_bonus_stats applies): a column right of the weapon panel, narrower the
# more panels share the screen. Four players have no room for it (under the
# weapon's text, two sets pushed the weapon grid off the screen).

const SSB_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const SSB_SCENE := "res://ui/menus/shop/synergy_container.tscn"
const SSB_PANELS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/select_panels.gd")
const SSB_NAME := "QolSelectSets"
const SSB_WIDTH := 260.0
const SSB_MAX_PLAYERS := 3
# Narrowest column that keeps a one-stat bonus line whole, for two players
# with character panels and for three players.
const SSB_WIDTH_TWO := 200.0
const SSB_WIDTH_THREE := 230.0
const SSB_NARROW_MARGIN := 8
const SSB_MARGINS := ["margin_left", "margin_right", "margin_top", "margin_bottom"]

var _ssb_boxes := []


func _ready() -> void:
	if not SSB_SWITCHES.qsw_on("select_set_bonuses") or RunData.get_player_count() > SSB_MAX_PLAYERS:
		return
	var panels: Array = _get_panels()
	var scene: PackedScene = load(SSB_SCENE)
	for player_index in RunData.get_player_count():
		var panel = panels[player_index]
		SSB_PANELS.qsl_steady(panel)
		var box = scene.instance()
		box.name = SSB_NAME + str(player_index)
		box.rect_min_size.x = ssb_width()
		panel.get_parent().add_child(box)
		panel.get_parent().move_child(box, panel.get_index() + 1)
		_ssb_boxes.append(box)
		var error = panel.connect("visibility_changed", self, "ssb_sync", [player_index])
		assert(error == OK)
		ssb_sync(player_index)


func ssb_width() -> float:
	var count: int = RunData.get_player_count()
	if count == 3:
		return SSB_WIDTH_THREE
	if count == 2 and RunData.is_coop_run and SSB_SWITCHES.qsw_on("select_character"):
		return SSB_WIDTH_TWO
	return SSB_WIDTH


func _display_element_panel_data(element: InventoryElement, player_index: int) -> void:
	._display_element_panel_data(element, player_index)
	ssb_sync(player_index)


# Shows the column with the weapon panel, filled for the weapon it describes.
# Items and the random slot leave it empty, so the panels do not move.
func ssb_sync(player_index: int) -> void:
	if player_index >= _ssb_boxes.size() or not is_instance_valid(_ssb_boxes[player_index]):
		return
	var box = _ssb_boxes[player_index]
	box.visible = SSB_SWITCHES.qsw_on("select_set_bonuses") and _get_panels()[player_index].visible
	if not box.visible:
		return
	var element = _displayed_panel_data_element[player_index]
	var data = null
	if is_instance_valid(element) and not element.is_random:
		data = element.item
	box.set_synergies_text(data, player_index)
	# The set boxes share the row's height, one set or three.
	for panel in box.synergy_panels:
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ssb_narrow(box)


# The game widens each set panel to its longest line; in a narrow column the
# lines wrap instead, in the smaller font and margins.
func ssb_narrow(box: Control) -> void:
	var width: float = ssb_width()
	if width >= SSB_WIDTH:
		return
	for panel in box.synergy_panels:
		var margins: Node = panel.get_node("MarginContainer")
		for margin in SSB_MARGINS:
			margins.add_constant_override(margin, SSB_NARROW_MARGIN)
		panel.get_node("MarginContainer/VBoxContainer/SynergyEffects").add_font_override(
			"normal_font", panel.small_font
		)
		panel.rect_min_size.x = width
		panel.rect_size = Vector2.ZERO
