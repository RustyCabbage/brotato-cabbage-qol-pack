extends "res://main.gd"

# wave_heal_counter: once the wave's players exist, adds a healing panel to
# each player's HUD corner, after the other panels there (below them in the
# top corners, above them in the bottom ones). Marks a heal without a tracking
# key that comes through RunData's healing_effect signal (a consumable) as a
# consumable heal. The end-of-wave screen gets a second panel per player, after
# the damage one (end_breakdown.gd places it; in solo it replaces the HUD panel there).
# Turned on while a wave runs, the panels are made at once (whc_qsw_changed)
# and the wave counts as partial in the run figures.

const WHC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WHC_PANEL := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_heal_counter/heal_panel.gd")
const WHC_PANEL_NAME := "WhcHealPanel"
const WHC_END := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/end_breakdown.gd")
const WHC_END_PANEL_NAME := "WhcEndHeal"
const WHC_QCP := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/counter_panel.gd")
const WHC_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/wave_breakdown.gd")


func _on_EntitySpawner_players_spawned(players: Array) -> void:
	._on_EntitySpawner_players_spawned(players)
	WHC_SWITCHES.qsw_listen(self)
	if not WHC_SWITCHES.qsw_on("wave_heal_counter"):
		return
	whc_add_panels()


# The switch came on while the wave runs: the panels it lacks, counting from
# now on, so the wave counts as partial.
func whc_qsw_changed() -> void:
	if not WHC_SWITCHES.qsw_on("wave_heal_counter") or _players.empty():
		return
	if not WHC_STORE.wdc_wave_running(self) or get("_wave_timer") == null:
		return
	for panel in whc_add_panels():
		WHC_STORE.wdc_mark_partial(panel.whc_player_index, "heal")


func on_healing_effect(value: int, player_index: int, tracking_key: int = Keys.empty_hash) -> void:
	var player = _players[player_index] if player_index < _players.size() else null
	var marked := false
	if (
		tracking_key == Keys.empty_hash
		and is_instance_valid(player)
		and player.get("whc_context") is String
		and player.whc_context == ""
	):
		player.whc_context = "consumable"
		marked = true
	.on_healing_effect(value, player_index, tracking_key)
	if marked and is_instance_valid(player):
		player.whc_context = ""


# Each player's HUD panel, in its rank's place in the corner
# (shared/counter_panel.gd). Returns the panels made.
func whc_add_panels() -> Array:
	var whc_made := []
	for i in _players.size():
		var container = get_node_or_null("%%LifeContainerP%s" % str(i + 1))
		if container == null or container.has_node(WHC_PANEL_NAME) or not is_instance_valid(_players[i]):
			continue
		var panel = WHC_PANEL.new()
		panel.name = WHC_PANEL_NAME
		WHC_QCP.qcp_place(container, panel, WHC_QCP.QCP_RANK_HEAL, i <= 1)
		panel.whc_setup(i, i == 0 or i == 2, _players[i])
		_whc_add_end_panel(i)
		whc_made.append(panel)
	return whc_made


func _whc_add_end_panel(player_index: int) -> void:
	var box = WHC_END.wdc_end_box(self, player_index)
	if box == null or box.has_node(WHC_END_PANEL_NAME):
		return
	var layout: Array = WHC_END.wdc_end_layout(WHC_PANEL.WHC_MAX_ROWS, box)
	var panel = WHC_PANEL.new()
	panel.name = WHC_END_PANEL_NAME
	panel.whc_show_share = layout[2]
	box.add_child(panel)
	panel.whc_setup(player_index, layout[4], _players[player_index], layout[0], layout[1], layout[3])
