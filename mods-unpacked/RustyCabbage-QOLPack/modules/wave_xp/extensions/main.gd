extends "res://main.gd"

# wave_xp: during a wave, each player's HUD XP bar shows the XP held and the
# XP the next level needs, with the share done, on the left of the bar:
# "34 / 121 (28%)". The game's "LV. 7" stays on the right (in a right-hand
# co-op corner, where the game mirrors the bar, the figures go right and the
# level left). Same figures as shop_xp (RunData.get_player_xp,
# get_next_level_xp_needed), written as the pack writes whole figures
# (shared/figures.gd). Follows the switch at once: the wave listens for
# switch changes (shared/switches.gd).

const WXP_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WXP_LABEL_NAME := "QolWaveXp"
const WXP_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")


func _on_EntitySpawner_players_spawned(players: Array) -> void:
	._on_EntitySpawner_players_spawned(players)
	WXP_SWITCHES.qsw_listen(self)
	wxp_qsw_changed()


func wxp_qsw_changed() -> void:
	for i in _players_ui.size():
		wxp_refresh(i)


func on_xp_added(current_xp: float, max_xp: float, player_index: int) -> void:
	.on_xp_added(current_xp, max_xp, player_index)
	wxp_refresh(player_index)


func on_levelled_up(player_index: int) -> void:
	.on_levelled_up(player_index)
	wxp_refresh(player_index)


# The label for a player, made on first use; null when the bar is missing.
func wxp_label(player_index: int, make: bool) -> Label:
	if player_index < 0 or player_index >= _players_ui.size():
		return null
	var ui = _players_ui[player_index]
	if ui == null or ui.level_label == null or not is_instance_valid(ui.level_label):
		return null
	var parent = ui.level_label.get_parent()
	if parent == null:
		return null
	var label = parent.get_node_or_null(WXP_LABEL_NAME)
	if label != null or not make:
		return label
	label = Label.new()
	label.name = WXP_LABEL_NAME
	label.add_font_override("font", ui.level_label.get_font("font"))
	# Left of the bar; in a right-hand corner (hud_container shrunk to the
	# end, as wave_damage_bonus tests) the game's level label sits left, so
	# the figures go right.
	var right_corner: bool = (
		ui.get("hud_container") != null
		and ui.hud_container.size_flags_horizontal == Control.SIZE_SHRINK_END
	)
	label.align = Label.ALIGN_RIGHT if right_corner else Label.ALIGN_LEFT
	label.valign = Label.VALIGN_CENTER
	# No minimum width: long figures clip instead of widening the bar.
	label.clip_text = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.set_message_translation(false)
	parent.add_child(label)
	return label


# Shows the figures while wave_xp is on; hides the label once it is off.
func wxp_refresh(player_index: int) -> void:
	var on: bool = WXP_SWITCHES.qsw_on("wave_xp")
	var label = wxp_label(player_index, on)
	if label == null:
		return
	label.visible = on
	if on:
		label.text = wxp_text(player_index)


func wxp_text(player_index: int) -> String:
	if player_index < 0 or player_index >= RunData.players_data.size():
		return ""
	var needed: int = int(ceil(RunData.get_next_level_xp_needed(player_index)))
	if needed <= 0:
		return ""
	# While add_xp levels up more than once, xp can briefly reach needed.
	var xp: int = int(clamp(floor(RunData.get_player_xp(player_index)), 0, needed))
	return wxp_format(xp, needed)


func wxp_format(xp: int, needed: int) -> String:
	if needed <= 0:
		return ""
	return "%s / %s (%d%%)" % [WXP_FIGURES.qfg_int(xp), WXP_FIGURES.qfg_int(needed), int(floor(xp * 100.0 / needed))]
