extends "res://main.gd"

# wave_material_counter: counts each player's materials gained this wave by
# what was running when their gold went up: a material pickup
# (on_gold_picked_up; the part Metal Detector or Lootworm doubled, the
# picker's or an ally's, kept apart in wmc_bonus), Harvesting at the end of
# the wave (manage_harvesting), or anything else (Piggy Bank, Bag, Hunting Trophy, crit-kill weapons, steps,
# stat conversions, recycling a crate item). Listens to RunData's gold_changed
# from before the wave's start effects run. Then adds a materials panel to each
# player's HUD corner, after the damage and healing panels there, and one per
# player on the end-of-wave screen (end_breakdown.gd places it). Turned on
# while a wave runs, counting starts and the panels are made at once
# (wmc_qsw_changed); the wave counts as partial in the run figures.
# Also keeps the materials a hit took (wmc_losses): Droid, whose materials are
# its health, and Failsafe Core, which spends materials on a lethal hit. The
# game takes them in player.gd take_damage (Player is a class_name script, so
# it can't be extended); the drop is noted from gold_changed and claimed by
# the player's took_damage signal, which take_damage emits at its end.

const WMC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WMC_PANEL := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_material_counter/material_panel.gd")
const WMC_PANEL_NAME := "WmcMaterialPanel"
const WMC_END := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/end_breakdown.gd")
const WMC_END_PANEL_NAME := "WmcEndMaterial"
const WMC_DETECTOR := "item_metal_detector"
const WMC_LOOTWORM := "item_lootworm"
const WMC_FAILSAFE := "item_failsafe_core"
const WMC_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/wave_breakdown.gd")
# Meta on a material: each drop item's part of its value, in units.
const WMC_DROP_META := "wmc_drop"
const WMC_QCP := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/counter_panel.gd")

# Per player: {"pickup": int, "harvesting": int, "other": int}.
var wmc_gains := []
# Per player: tracked_item_effects as the wave started.
var wmc_tracked_at_start := []
# Per player: the doubled part of pickups by item, as a float so shares of
# 1 material add up: {"item_metal_detector": 1.5, "ally:2:item_lootworm": 2.0}.
# In co-op a pickup is split between all players, so an ally's Metal
# Detector or Lootworm also gives this player materials ("ally:" ids).
var wmc_bonus := []
# Per player: materials a hit took this wave, by id: the character's own id
# (Droid) or "item_failsafe_core".
var wmc_losses := []
var wmc_context := ""
var _wmc_last_gold := []
# Per player: materials gained inside the pickup being handled.
var _wmc_pickup_gains := []
# Per player: Lootworm's tracked figure at the last pickup.
var _wmc_lootworm_seen := []
# Per player: [physics frame, amount] of drops not yet claimed by a hit.
var _wmc_drop := []
# Items that raise every material drop (Gobbler's Hat, gold_drops), this wave:
# [[owner, item id, percent]]. Empty: no drop is tagged.
var _wmc_drop_items := []
# The drop-item part of the gold get_gold_value just valued, for the
# spawn_gold call that follows it: [part per item (same order), 0..1].
var _wmc_drop_pending := []
# The parts of the last drop, for a material made new (no meta yet).
var _wmc_drop_last := []


func _on_EntitySpawner_players_spawned(players: Array) -> void:
	WMC_SWITCHES.qsw_listen(self)
	if not WMC_SWITCHES.qsw_on("wave_material_counter"):
		._on_EntitySpawner_players_spawned(players)
		return
	wmc_start_counting(players.size())
	._on_EntitySpawner_players_spawned(players)
	wmc_listen_hits(players)
	wmc_add_panels()


func wmc_listen_hits(players: Array) -> void:
	for i in players.size():
		if not is_instance_valid(players[i]):
			continue
		if not players[i].is_connected("took_damage", self, "_wmc_on_player_took_damage"):
			if players[i].connect("took_damage", self, "_wmc_on_player_took_damage") != OK:
				push_warning("wave_material_counter: could not listen to took_damage")


# The switch came on while the wave runs: counting starts now and the panels
# are made, so the wave counts as partial.
func wmc_qsw_changed() -> void:
	if not WMC_SWITCHES.qsw_on("wave_material_counter") or _players.empty():
		return
	if not WMC_STORE.wdc_wave_running(self) or get("_wave_timer") == null:
		return
	wmc_start_counting(_players.size())
	wmc_listen_hits(_players)
	for panel in wmc_add_panels():
		WMC_STORE.wdc_mark_partial(panel.wmc_player_index, "material")


func on_gold_picked_up(gold: Node, player_index: int) -> void:
	if not WMC_SWITCHES.qsw_on("wave_material_counter") or _wmc_pickup_gains.empty():
		# Keep Lootworm's seen figure current while off, so a switch turned
		# back on mid-wave does not credit the next pickup to Lootworm.
		if player_index >= 0 and player_index < _wmc_lootworm_seen.size():
			_wmc_lootworm_seen[player_index] = _wmc_figure(player_index, WMC_LOOTWORM)
		# A material picked up while off goes back to the pool untagged.
		if is_instance_valid(gold) and gold.has_meta(WMC_DROP_META):
			gold.remove_meta(WMC_DROP_META)
		.on_gold_picked_up(gold, player_index)
		return
	var before := wmc_context
	# Lootworm adds to its owner's tracked figure, doubles the material, then
	# hands it to this pickup at once; Metal Detector doubles it inside, adding
	# to the picker's figure. (A material's boosted is no sign: last wave's
	# leftover materials set it too.)
	var lootworm_now: int = _wmc_figure(player_index, WMC_LOOTWORM)
	var lootworm := false
	if player_index >= 0 and player_index < _wmc_lootworm_seen.size():
		lootworm = lootworm_now > int(_wmc_lootworm_seen[player_index])
		_wmc_lootworm_seen[player_index] = lootworm_now
	var detector_before: int = _wmc_figure(player_index, WMC_DETECTOR)
	var drop_shares: Array = _wmc_drop_shares(gold)
	for i in _wmc_pickup_gains.size():
		_wmc_pickup_gains[i] = 0
	wmc_context = "pickup"
	.on_gold_picked_up(gold, player_index)
	wmc_context = before
	var detector: bool = _wmc_figure(player_index, WMC_DETECTOR) > detector_before
	if detector or lootworm:
		_wmc_credit_bonus(player_index, detector, lootworm)
	if not drop_shares.empty():
		_wmc_credit_drop(drop_shares, detector, lootworm)


# Gobbler's Hat: the game raises every drop's value by the players' summed
# gold_drops (main.gd get_gold_value; in co-op divided by the player count).
# Each item's part of this value: 1 - value without it / value with it,
# before the effect behaviours, Poacher and distance factors, which scale
# both alike. spawn_gold, called right after, tags the materials it makes.
func get_gold_value(entity_type: int, args: Entity.DieArgs, base_value: float, unit: Unit = null) -> float:
	var value: float = .get_gold_value(entity_type, args, base_value, unit)
	_wmc_drop_pending = []
	if _wmc_drop_items.empty() or wmc_context == "harvesting" or not WMC_SWITCHES.qsw_on("wave_material_counter"):
		return value
	var players: int = int(max(1, RunData.get_player_count()))
	var all_sum: int = int(RunData.sum_all_player_effects(Keys.gold_drops_hash))
	var extra := 0
	if entity_type == EntityType.ENEMY:
		extra = int(RunData.sum_all_player_effects(Keys.enemy_gold_drops_hash)) / players
	elif entity_type == EntityType.NEUTRAL:
		extra = int(RunData.sum_all_player_effects(Keys.neutral_gold_drops_hash)) / players
	var with_all: float = _wmc_drop_factor(all_sum / players + extra)
	if with_all <= 0.0:
		return value
	for entry in _wmc_drop_items:
		var without: float = _wmc_drop_factor((all_sum - int(entry[2])) / players + extra)
		_wmc_drop_pending.append(clamp(1.0 - without / with_all, 0.0, 1.0))
	return value


# The drop value factor for a summed percent, with the game's floor.
func _wmc_drop_factor(pct: int) -> float:
	return max(1.0 + pct / 100.0, MIN_GOLD_CHANCE)


# Tags the materials a drop made (new ones, and old ones the 50-material cap
# raised instead) with each drop item's part in material units, meta
# WMC_DROP_META [units per item]. A material the game makes new (its pool was
# empty) joins the field only after its ready, past this call: it has no meta
# and is read with the last drop's parts (_wmc_drop_shares).
func spawn_gold(value: float, pos: Vector2, spread: int) -> void:
	var parts: Array = _wmc_drop_pending
	_wmc_drop_pending = []
	if _wmc_drop_items.empty() or not WMC_SWITCHES.qsw_on("wave_material_counter"):
		.spawn_gold(value, pos, spread)
		return
	_wmc_drop_last = parts
	var seen := {}
	for gold in _active_golds:
		if is_instance_valid(gold):
			seen[gold] = int(gold.value)
	.spawn_gold(value, pos, spread)
	_wmc_tag_drops(seen, parts)


func _wmc_tag_drops(seen: Dictionary, parts: Array) -> void:
	for gold in _active_golds:
		if not is_instance_valid(gold):
			continue
		if not seen.has(gold):
			# A new material: one unit from this drop (the rest is last
			# wave's leftover, RunData.bonus_gold).
			var units := []
			for part in parts:
				units.append(float(part) * Gold.INITIAL_VALUE)
			gold.set_meta(WMC_DROP_META, units)
		elif int(gold.value) > int(seen[gold]):
			# The cap raised an old one by this drop's units.
			var grown: float = float(int(gold.value) - int(seen[gold]))
			var units: Array = gold.get_meta(WMC_DROP_META) if gold.has_meta(WMC_DROP_META) else []
			while units.size() < parts.size():
				units.append(0.0)
			for i in parts.size():
				units[i] = float(units[i]) + float(parts[i]) * grown
			gold.set_meta(WMC_DROP_META, units)
		seen[gold] = int(gold.value)


# Each drop item's part of a material being picked up, 0..1 of its value.
# Clears the meta: the game pools the material for its next drop.
func _wmc_drop_shares(gold: Node) -> Array:
	var out := []
	if _wmc_drop_items.empty() or not is_instance_valid(gold):
		return out
	var units = []
	if gold.has_meta(WMC_DROP_META):
		units = gold.get_meta(WMC_DROP_META)
		gold.remove_meta(WMC_DROP_META)
	else:
		for part in _wmc_drop_last:
			units.append(float(part) * Gold.INITIAL_VALUE)
	var value := float(max(1, int(gold.value)))
	if not units is Array:
		return out
	for i in min(units.size(), _wmc_drop_items.size()):
		out.append(clamp(float(units[i]) / value, 0.0, 1.0))
	return out


# The game calls this inside on_gold_picked_up (damage on pickup: Lucky, Baby
# Elephant) and on a heal (Cute Monkey's pickup heal), before the pickup's
# gold is handed out. Gold a kill adds there (a cursed enemy with Black Flag)
# is not the pickup's: count it as "other", out of the Metal Detector and
# Lootworm split.
func handle_stat_damages(stat_damages: Array, player_index: int) -> Array:
	if not WMC_SWITCHES.qsw_on("wave_material_counter"):
		return .handle_stat_damages(stat_damages, player_index)
	var before := wmc_context
	if before == "pickup":
		wmc_context = ""
	var result: Array = .handle_stat_damages(stat_damages, player_index)
	wmc_context = before
	return result


func manage_harvesting() -> void:
	var before := wmc_context
	wmc_context = "harvesting"
	.manage_harvesting()
	wmc_context = before


func wmc_start_counting(player_count: int) -> void:
	if not wmc_gains.empty():
		return
	_wmc_find_drop_items(player_count)
	for i in player_count:
		wmc_gains.append({"pickup": 0, "harvesting": 0, "other": 0})
		wmc_bonus.append({})
		wmc_losses.append({})
		_wmc_drop.append([-1, 0])
		_wmc_pickup_gains.append(0)
		_wmc_lootworm_seen.append(_wmc_figure(i, WMC_LOOTWORM))
		wmc_tracked_at_start.append(RunData.tracked_item_effects[i].duplicate(true))
		_wmc_last_gold.append(RunData.get_player_gold(i))
	if not RunData.is_connected("gold_changed", self, "_wmc_on_gold_changed"):
		if RunData.connect("gold_changed", self, "_wmc_on_gold_changed") != OK:
			push_warning("wave_material_counter: could not listen to gold_changed")


# Gains count by what was running; a drop counts only once a hit claims it
# (_wmc_on_player_took_damage); spending and negative Harvesting do not.
func _wmc_on_gold_changed(new_value: int, player_index: int) -> void:
	if player_index < 0 or player_index >= _wmc_last_gold.size():
		return
	var delta: int = new_value - int(_wmc_last_gold[player_index])
	_wmc_last_gold[player_index] = new_value
	# Off (switched in pause > Options): nothing is counted.
	if delta == 0 or not WMC_SWITCHES.qsw_on("wave_material_counter"):
		return
	if delta < 0:
		if wmc_context == "" and player_index < _wmc_drop.size():
			var frame := Engine.get_physics_frames()
			var drop: Array = _wmc_drop[player_index]
			if drop[0] != frame:
				drop[0] = frame
				drop[1] = 0
			drop[1] += -delta
		return
	var kind: String = wmc_context if wmc_context != "" else "other"
	wmc_gains[player_index][kind] += delta
	if kind == "pickup":
		_wmc_pickup_gains[player_index] += delta


# take_damage emits took_damage after taking the materials (Droid) and after
# Failsafe Core spends them on a lethal hit; a drop in the same physics frame
# is that hit's.
func _wmc_on_player_took_damage(
	unit, _value, _knockback, _crit, _dodge, _protected, _armor, _args, _hit_type, _one_shot
) -> void:
	if not is_instance_valid(unit) or not unit.get("player_index") is int:
		return
	var player_index: int = unit.player_index
	if player_index < 0 or player_index >= _wmc_drop.size() or player_index >= wmc_losses.size():
		return
	var drop: Array = _wmc_drop[player_index]
	if drop[0] != Engine.get_physics_frames() or int(drop[1]) <= 0:
		return
	var lost: int = int(drop[1])
	drop[1] = 0
	var id := ""
	if RunData.get_player_effect(Keys.materials_as_health_hash, player_index) > 0:
		var character = RunData.get_player_character(player_index)
		id = str(character.my_id) if character != null else ""
	elif RunData.get_player_effect(Keys.damage_taken_on_materials_hash, player_index) > 0:
		id = WMC_FAILSAFE
	if id == "":
		return
	var losses: Dictionary = wmc_losses[player_index]
	losses[id] = int(losses.get(id, 0)) + lost


func _wmc_figure(player_index: int, id: String) -> int:
	if player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return 0
	var value = RunData.tracked_item_effects[player_index].get(Keys.generate_hash(id), 0)
	return int(value) if value is int or value is float else 0


# Each player's share of a doubled pickup goes to the item that doubled it:
# Metal Detector half of it; Lootworm half, or a quarter when both doubled.
# The picker's own item; for the other players "ally:<picker's number>:<item>".
func _wmc_credit_bonus(picker: int, detector: bool, lootworm: bool) -> void:
	var detector_part := 0.5 if detector else 0.0
	var lootworm_part := (0.25 if detector else 0.5) if lootworm else 0.0
	for i in min(_wmc_pickup_gains.size(), wmc_bonus.size()):
		var gained := float(_wmc_pickup_gains[i])
		if gained <= 0.0:
			continue
		var bonus: Dictionary = wmc_bonus[i]
		if detector_part > 0.0:
			var id: String = _wmc_bonus_id(i, picker, WMC_DETECTOR)
			bonus[id] = float(bonus.get(id, 0.0)) + gained * detector_part
		if lootworm_part > 0.0:
			var id: String = _wmc_bonus_id(i, picker, WMC_LOOTWORM)
			bonus[id] = float(bonus.get(id, 0.0)) + gained * lootworm_part


# Gobbler's Hat: its part of each player's share of the pickup, after the
# doubled part Metal Detector and Lootworm took. On the holder's own row, or
# an ally's row on the other players' panels.
func _wmc_credit_drop(shares: Array, detector: bool, _lootworm: bool) -> void:
	# Metal Detector doubles inside the pickup, after the shares were read;
	# Lootworm doubled the material's value before, so its shares already
	# count half (lootworm is unused here for that reason).
	var plain := 0.5 if detector else 1.0
	for i in min(_wmc_pickup_gains.size(), wmc_bonus.size()):
		var gained := float(_wmc_pickup_gains[i]) * plain
		if gained <= 0.0:
			continue
		var bonus: Dictionary = wmc_bonus[i]
		for k in shares.size():
			var part: float = gained * float(shares[k])
			if part <= 0.0:
				continue
			var entry: Array = _wmc_drop_items[k]
			var id: String = _wmc_bonus_id(i, int(entry[0]), str(entry[1]))
			bonus[id] = float(bonus.get(id, 0.0)) + part


# Held items with a gold_drops effect (Gobbler's Hat), each copy's percent.
# The character is left out: Jack's +200% is on every drop
# of the run, so it stays in the pickups row.
func _wmc_find_drop_items(player_count: int) -> void:
	_wmc_drop_items = []
	for p in player_count:
		for item in RunData.get_player_items_ref(p):
			if item == null or item is WeaponData or item is CharacterData:
				continue
			var pct := 0
			for effect in item.effects:
				if effect != null and effect.get("key_hash") == Keys.gold_drops_hash:
					pct += int(effect.value)
			if pct > 0:
				_wmc_drop_items.append([p, str(item.my_id), pct])


# The picker's own item id, or for another player the ally id with the
# picker's number (wave_breakdown.gd wdc_ally_id).
func _wmc_bonus_id(player_index: int, picker: int, item_id: String) -> String:
	if player_index == picker:
		return item_id
	return WMC_STORE.wdc_ally_id(picker, item_id)


# Each player's HUD panel, in its rank's place in the corner
# (shared/counter_panel.gd). Returns the panels made.
func wmc_add_panels() -> Array:
	var wmc_made := []
	for i in wmc_gains.size():
		var container = get_node_or_null("%%LifeContainerP%s" % str(i + 1))
		if container == null or container.has_node(WMC_PANEL_NAME):
			continue
		var panel = WMC_PANEL.new()
		panel.name = WMC_PANEL_NAME
		WMC_QCP.qcp_place(container, panel, WMC_QCP.QCP_RANK_MATERIAL, i <= 1)
		panel.wmc_setup(i, i == 0 or i == 2, self)
		_wmc_add_end_panel(i)
		wmc_made.append(panel)
	return wmc_made


func _wmc_add_end_panel(player_index: int) -> void:
	var box = WMC_END.wdc_end_box(self, player_index)
	if box == null or box.has_node(WMC_END_PANEL_NAME):
		return
	var layout: Array = WMC_END.wdc_end_layout(WMC_PANEL.WMC_MAX_ROWS, box)
	var panel = WMC_PANEL.new()
	panel.name = WMC_END_PANEL_NAME
	panel.wmc_show_share = layout[2]
	box.add_child(panel)
	panel.wmc_setup(player_index, layout[4], self, layout[0], layout[1], layout[3])
