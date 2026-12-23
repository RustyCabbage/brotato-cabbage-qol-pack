extends "res://main.gd"

# wave_damage_counter: once the wave's players exist, adds a damage panel to
# each player's HUD corner (life, XP and materials). Top corners get it below
# the HUD, bottom corners above it, so the life bar stays in the corner.
# The solo end-of-wave screen gets a second panel with the same figures, a
# strip along the bottom that replaces the HUD panel there (end_breakdown.gd).
# Co-op shows the breakdown on a page after the stats (wave_breakdown_tab).
# When the wave's timer ends, each player's wave and run totals and each
# weapon family's run total are kept for the shop tooltip. Turned on while a
# wave runs, the panels are made at once (wdc_qsw_changed) and the wave
# counts as partial in the run figures; turned off, they hide themselves.

const WDC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WDC_PANEL := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/damage_panel.gd")
const WDC_SPLIT := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/overlap_split.gd")
const WDC_STATS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/damage_stats.gd")
const WDC_PANEL_NAME := "WdcDamagePanel"
const WDC_END := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/end_breakdown.gd")
const WDC_END_PANEL_NAME := "WdcEndDamage"
const WDC_QCP := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/counter_panel.gd")
const WDC_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/wave_breakdown.gd")


func _on_EntitySpawner_players_spawned(players: Array) -> void:
	# Before the parent, which picks the wave's enemy behaviours: last wave's
	# Belt/Greek Fire/Sausage split is dropped and its behaviour offered.
	WDC_SPLIT.wdc_wave_start(WDC_SWITCHES.qsw_on("wave_damage_counter"))
	._on_EntitySpawner_players_spawned(players)
	WDC_SWITCHES.qsw_listen(self)
	if not WDC_SWITCHES.qsw_on("wave_damage_counter"):
		return
	wdc_start(players.size())


func _on_EntitySpawner_neutral_spawned(neutral: Neutral) -> void:
	._on_EntitySpawner_neutral_spawned(neutral)
	if WDC_SWITCHES.qsw_on("wave_damage_counter"):
		WDC_SPLIT.wdc_watch_tree(neutral)


func _on_EntitySpawner_neutral_respawned(neutral: Neutral) -> void:
	._on_EntitySpawner_neutral_respawned(neutral)
	if WDC_SWITCHES.qsw_on("wave_damage_counter"):
		WDC_SPLIT.wdc_watch_tree(neutral)


# The switch came on while the wave runs: the panels it lacks, their figures
# from now on, so the wave counts as partial.
func wdc_qsw_changed() -> void:
	if not WDC_SWITCHES.qsw_on("wave_damage_counter") or _players.empty():
		return
	if not WDC_STORE.wdc_wave_running(self) or get("_wave_timer") == null:
		return
	for panel in wdc_start(_players.size()):
		panel.wdc_mark_run_partial(true)


# Panels made, as an Array.
func wdc_start(player_count: int) -> Array:
	# Each player's last charm source (charm_enemy_effect_behavior.gd) is for
	# one run. The run carries a random number in its saved tracked effects
	# (an int under an int key, which the game's resume conversion keeps), and
	# the source is dropped when that number is not the last one seen.
	var wdc_uid := wdc_run_uid()
	var wdc_seen: int = (
		int(RunData.get_meta(WDC_STATS.CHARM_RUN_META))
		if RunData.has_meta(WDC_STATS.CHARM_RUN_META)
		else 0
	)
	if wdc_uid != wdc_seen and RunData.has_meta(WDC_STATS.CHARM_LAST_META):
		RunData.remove_meta(WDC_STATS.CHARM_LAST_META)
	RunData.set_meta(WDC_STATS.CHARM_RUN_META, wdc_uid)
	return wdc_add_panels(player_count)


# This run's number, made on its first wave start with the fix on and saved
# with the run. 0 when the tracked effects are not there to hold it.
func wdc_run_uid() -> int:
	if RunData.tracked_item_effects.empty() or not RunData.tracked_item_effects[0] is Dictionary:
		return 0
	var wdc_marks: Dictionary = RunData.tracked_item_effects[0]
	var wdc_key: int = Keys.generate_hash(WDC_STATS.CHARM_RUN_KEY)
	var wdc_value = wdc_marks.get(wdc_key)
	if (wdc_value is int or wdc_value is float) and int(wdc_value) > 0:
		return int(wdc_value)
	# Its own generator: the game's random sequence is left as it is.
	var wdc_rng := RandomNumberGenerator.new()
	wdc_rng.randomize()
	var wdc_new: int = wdc_rng.randi_range(1, 2000000000)
	wdc_marks[wdc_key] = wdc_new
	return wdc_new


func _on_WaveTimer_timeout() -> void:
	._on_WaveTimer_timeout()
	if not WDC_SWITCHES.qsw_on("wave_damage_counter"):
		wdc_mark_run_partial()
		return
	wdc_record_wave_end()


# A wave ended with the counter off adds nothing to the run totals, so a run
# total kept so far no longer covers the whole run: its start wave becomes -1
# (damage_stats.gd run_total_is_whole), and the shop leaves out "This run".
func wdc_mark_run_partial() -> void:
	for i in RunData.get_player_count():
		if i >= RunData.tracked_item_effects.size():
			break
		var tracked: Dictionary = RunData.tracked_item_effects[i]
		if tracked.has(WDC_STATS.run_total_start_key()):
			tracked[WDC_STATS.run_total_start_key()] = -1


# When the wave's timer runs out, keeps figures in the run's tracked values
# (saved with the run) for the shop's weapon tooltips: each player's wave and
# run totals (and the wave the run total started), each weapon's structure
# charmed-enemy, damage-amp and overkill damage, and each weapon family's
# damage so far this run.
func wdc_record_wave_end() -> void:
	for i in RunData.get_player_count():
		var container = get_node_or_null("%%LifeContainerP%s" % str(i + 1))
		var panel = container.get_node_or_null(WDC_PANEL_NAME) if container != null else null
		if panel == null:
			continue
		panel.wdc_refresh()
		var tracked: Dictionary = RunData.tracked_item_effects[i]
		tracked[WDC_STATS.wave_total_key()] = panel.wdc_total
		tracked[WDC_STATS.wave_number_key()] = RunData.current_wave
		var run_total_key: int = WDC_STATS.run_total_key()
		tracked[run_total_key] = WDC_STATS.stored_int(tracked.get(run_total_key, 0)) + panel.wdc_total
		if not tracked.has(WDC_STATS.run_total_start_key()):
			tracked[WDC_STATS.run_total_start_key()] = RunData.current_wave
		# Copies held of each weapon id at wave end: stored with each
		# per-id figure, so selling or combining one copy later does not move
		# its share onto the copies that stay.
		var weapon_ids := {}
		for weapon in RunData.get_player_weapons_ref(i):
			weapon_ids[weapon.my_id] = int(weapon_ids.get(weapon.my_id, 0)) + 1
		# Weapons that broke in the wave: on their row, with no copy to show it
		# in the shop.
		var wdc_broken_ok := {}
		for lost in WDC_STATS.broken(i):
			wdc_broken_ok[lost.my_id] = int(wdc_broken_ok.get(lost.my_id, 0)) + int(lost.overkill)
		var sources: Array = panel.wdc_sources()
		# Weapons: the damage of the structures they spawned and of the
		# enemies they charmed this wave, then
		# each family's run total with it.
		for source in sources:
			if weapon_ids.has(source.id):
				var wdc_copies: int = weapon_ids[source.id]
				tracked[WDC_STATS.weapon_structure_key(source.id)] = [
					RunData.current_wave, source.structures, wdc_copies
				]
				tracked[WDC_STATS.weapon_charm_key(source.id)] = [RunData.current_wave, source.charmed, wdc_copies]
				tracked[WDC_STATS.weapon_amp_key(source.id)] = [RunData.current_wave, source.amp, wdc_copies]
				tracked[WDC_STATS.weapon_amp_self_key(source.id)] = [RunData.current_wave, source.amp_self, wdc_copies]
		# Giant Belt, Greek Fire and Scared Sausage damage taken off each
		# weapon id (overlap_split.gd), kept for a run resumed in the shop.
		var wdc_taken := {}
		for weapon in RunData.get_player_weapons_ref(i):
			wdc_taken[weapon.my_id] = int(wdc_taken.get(weapon.my_id, 0)) + WDC_SPLIT.wdc_weapon_taken(weapon)
		for id in wdc_taken:
			tracked[WDC_STATS.weapon_overlap_key(id)] = [
				RunData.current_wave, wdc_taken[id], int(weapon_ids.get(id, 1))
			]
		# Damage past each kill on each weapon id's row (wave_overkill, kept
		# apart from its damage), for the shop's own line; survives a Continue.
		# Keyed by my_id like the figures above: a Mechanize upgrade keeps the
		# id and the figure; a combine makes the next tier's id, which reads 0,
		# or a share of a copy of that tier held at wave end.
		for weapon in RunData.get_player_weapons_ref(i):
			tracked[WDC_STATS.weapon_overkill_key(weapon.my_id)] = [
				RunData.current_wave, 0, int(weapon_ids.get(weapon.my_id, 1))
			]
		for source in sources:
			if weapon_ids.has(source.id):
				tracked[WDC_STATS.weapon_overkill_key(source.id)] = [
					RunData.current_wave,
					int(source.get("overkill", 0)) - int(wdc_broken_ok.get(source.id, 0)),
					weapon_ids[source.id]
				]
		for weapon in RunData.get_player_weapons_ref(i):
			var key: int = WDC_STATS.run_key(weapon)
			tracked[key] = WDC_STATS.stored_int(tracked.get(key, 0)) + WDC_STATS.weapon_wave_damage(weapon, i)
		for lost in WDC_STATS.broken(i):
			var lost_key: int = WDC_STATS.run_key(lost)
			tracked[lost_key] = WDC_STATS.stored_int(tracked.get(lost_key, 0)) + int(lost.damage)
		# Items and characters: this wave's damage and their run total.
		for source in sources:
			if weapon_ids.has(source.id) or wdc_broken_ok.has(source.id):
				continue
			tracked[WDC_STATS.item_wave_key(source.id)] = [
				RunData.current_wave, source.damage, int(source.get("overkill", 0))
			]
			var run_key: int = WDC_STATS.item_run_key(source.id)
			tracked[run_key] = WDC_STATS.stored_int(tracked.get(run_key, 0)) + source.damage


# Each player's HUD panel, in its rank's place in the corner
# (shared/counter_panel.gd). Returns the panels made.
func wdc_add_panels(player_count: int) -> Array:
	var wdc_made := []
	for i in player_count:
		var container = get_node_or_null("%%LifeContainerP%s" % str(i + 1))
		if container == null or container.has_node(WDC_PANEL_NAME):
			continue
		var panel = WDC_PANEL.new()
		panel.name = WDC_PANEL_NAME
		WDC_QCP.qcp_place(container, panel, WDC_QCP.QCP_RANK_DAMAGE, i <= 1)
		panel.wdc_setup(i, i == 0 or i == 2)
		_wdc_add_end_panel(i)
		wdc_made.append(panel)
	return wdc_made


# The same figures on the end-of-wave screen. Made with the
# HUD panel, so it reads the same wave start; it shows when its screen does.
func _wdc_add_end_panel(player_index: int) -> void:
	var box = WDC_END.wdc_end_box(self, player_index)
	if box == null or box.has_node(WDC_END_PANEL_NAME):
		return
	var layout: Array = WDC_END.wdc_end_layout(WDC_PANEL.WDC_MAX_ROWS, box)
	var panel = WDC_PANEL.new()
	panel.name = WDC_END_PANEL_NAME
	panel.wdc_show_share = layout[2]
	box.add_child(panel)
	box.move_child(panel, 0)
	panel.wdc_setup(player_index, layout[4], layout[0], layout[1], layout[3])


# Pocket Factory's turrets spawn here with the Turret item's own effect, so
# the game tracks them under item_turret, the key of the Turret item's turrets
# and Wrench turrets too; with one of those held, the Turret row took them.
# The requests this call adds get a copy of the effect tracked under the
# pack's own key (damage_stats.gd pocket_factory_key).
func _on_neutral_died(neutral: Neutral, args: Entity.DieArgs) -> void:
	var wdc_on: bool = WDC_SWITCHES.qsw_on("wave_damage_counter") and turret_effect != null
	var wdc_sizes := []
	if wdc_on:
		for queue in _entity_spawner.queues_to_spawn_structures:
			wdc_sizes.append(queue.size())
	._on_neutral_died(neutral, args)
	if not wdc_on:
		return
	var wdc_copy = null
	var wdc_key: int = WDC_STATS.pocket_factory_key()
	for i in wdc_sizes.size():
		var queue: Array = _entity_spawner.queues_to_spawn_structures[i]
		for j in range(wdc_sizes[i], queue.size()):
			if queue[j].data != turret_effect:
				continue
			if wdc_copy == null:
				wdc_copy = _wdc_factory_effect(wdc_key)
			queue[j].data = wdc_copy
			if i < RunData.tracked_item_effects.size():
				var tracked: Dictionary = RunData.tracked_item_effects[i]
				var stored = tracked.get(wdc_key)
				if typeof(stored) != TYPE_INT and typeof(stored) != TYPE_REAL:
					tracked[wdc_key] = 0


# One copy of the turret effect for the whole wave.
func _wdc_factory_effect(key: int) -> Resource:
	if has_meta("wdc_factory_effect"):
		return get_meta("wdc_factory_effect")
	var copy: Resource = turret_effect.duplicate()
	copy.tracking_key = WDC_STATS.POCKET_FACTORY_TURRET_ID
	copy.tracking_key_hash = key
	# Not exported, so duplicate() leaves it at its default.
	copy.is_cursed = turret_effect.is_cursed
	set_meta("wdc_factory_effect", copy)
	return copy
