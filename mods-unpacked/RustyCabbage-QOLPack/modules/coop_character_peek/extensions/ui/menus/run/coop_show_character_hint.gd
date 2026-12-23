extends "res://ui/menus/run/coop_show_character_hint.gd"

# coop_character_peek: the "hold <key> to show character" hint in co-op weapon
# selection shows an input icon only for players with weapon slots. This adds
# the icons of players who pick a starting item without weapon slots (Beast
# Master), whose key now works too (weapon_selection.gd in this module).

const CCP_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")


# Runs after the game's own _ready (Godot 3 calls both).
func _ready() -> void:
	if not CCP_SWITCHES.qsw_on("coop_character_peek"):
		return
	if not visible:
		return
	var missing := {}
	var single_joycon := false
	for player_index in RunData.get_player_count():
		if player_index >= CoopService.connected_players.size():
			continue
		if RunData.player_has_weapon_slots(player_index) or not RunData.player_has_starting_items(player_index):
			continue
		var input_type: int = CoopService.get_player_input_type(player_index)
		var icon = ccp_icon_for(input_type)
		if icon != null and not icon.visible:
			missing[input_type] = icon
			if (
				input_type == CoopService.PlayerType.GAMEPAD_SWITCH
				and OS_Seaven.get_controller_style(player_index) >= 4
			):
				single_joycon = true
	if missing.empty():
		return
	for input_type in missing:
		var icon = missing[input_type]
		var texture_index := 3 if input_type == CoopService.PlayerType.GAMEPAD_SWITCH and single_joycon else 0
		icon.texture = CoopService.get_input_type_key_texture(UI_ACTION, input_type, texture_index)
		icon.visible = true
	ccp_rebuild_slashes()


func ccp_icon_for(input_type: int) -> TextureRect:
	match input_type:
		CoopService.PlayerType.KEYBOARD_AND_MOUSE:
			return _keyboard_icon
		CoopService.PlayerType.GAMEPAD_XBOX:
			return _xbox_icon
		CoopService.PlayerType.GAMEPAD_PLAYSTATION:
			return _playstation_icon
		CoopService.PlayerType.GAMEPAD_SWITCH:
			return _switch_icon
	return null


# The game puts a copy of LabelSlash after each shown icon but the last;
# redo that for the new set of icons. The old copies are the game's nodes, so
# they are hidden and freed in place, never taken out of the tree (a pending
# deferred call of theirs would run on a node outside it).
func ccp_rebuild_slashes() -> void:
	var icons := [_keyboard_icon, _xbox_icon, _playstation_icon, _switch_icon]
	for child in get_children():
		if child is Label and not (child in [_label1, _label2, _label_slash]) and not child.is_queued_for_deletion():
			child.hide()
			child.queue_free()
	var shown := []
	for icon in icons:
		if icon.visible:
			shown.append(icon)
	for i in shown.size() - 1:
		var slash = _label_slash.duplicate()
		slash.name = "CcpSlash%d" % i
		slash.show()
		shown[i].get_parent().add_child_below_node(shown[i], slash)
