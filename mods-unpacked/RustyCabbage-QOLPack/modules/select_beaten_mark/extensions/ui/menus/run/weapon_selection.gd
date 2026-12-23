extends "res://ui/menus/run/weapon_selection.gd"

# select_beaten_mark: in solo, starting weapon selection marks the character
# the way co-op's panel reads. The name takes the colour of the highest Danger
# the character has beaten on the selected map (co-op's name colour), and a
# character that has beaten Nightmare there also gets a bolder border over the
# game's thin one.

const SBM_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const SBM_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const SBM_NAME := "QolBeatenBorder"
const SBM_WIDTH := 6
const SBM_RADIUS := 10


func _ready() -> void:
	if not SBM_SWITCHES.qsw_on("select_beaten_mark") or RunData.is_coop_run:
		return
	var character = RunData.players_data[0].current_character
	if character == null:
		return
	_character_panel._characterName.modulate = ItemService.get_color_from_tier(character.tier)
	if character.tier >= ItemParentData.Tier.NIGHTMARE:
		sbm_add_border(_character_panel)


func sbm_add_border(panel: Control) -> void:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = SBM_PALETTE.QPL_BEATEN
	style.set_border_width_all(SBM_WIDTH)
	style.set_corner_radius_all(SBM_RADIUS)
	var border := Panel.new()
	border.name = SBM_NAME
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	border.add_stylebox_override("panel", style)
	panel.add_child(border)
	# Under the panel's item popup, which hangs from the "Control" child.
	panel.move_child(border, panel.get_node("Control").get_index())
