extends Reference

# Credits "enemy takes +X% damage" bonus (Lute, Blowgun, Ice Cube, Bleeding
# Turret, Smelly Rafflesia, Mosquitor, Diver) to the source that applied it.
# The game keeps one PercentDamageTakenEnemyEffectBehavior per enemy holding
# each source's stacks (source_id, total_percent_damage_added); unit.gd
# get_damage_value adds their sum to every hit's bonus percent, whoever hits.
# overlap_behavior.gd notes which weapon, structure or item applied each
# source on an enemy, then splits each hit: amp part = B x A / (100 + A),
# A the enemy's summed amp percent, B the hit without the flat bonuses the
# game adds after the percent, shared by source percent. The part is
# taken off the hitter (overlap_split.gd wdc_take) and added to the source's
# key here (damage_stats.gd amp_key), counted on its row by damage_panel.gd.
# Other bonus percents (vs cursed, above/below HP) are left out of the split
# and B is the damage after armor, so it is an estimate within a few percent.
# A one-shot's damage (Vorpal Sword) is never amp.

# Loaded at call time: damage_stats.gd preloads overlap_split.gd, which
# preloads this file.
const STATS := "res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/damage_stats.gd"
const PANEL := "res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/damage_panel.gd"
# On RunData: whether an amp source exists this wave (set at wave start).
const POSSIBLE_META := "wdc_amp_possible"
# On RunData: {tracking key: row id} for structure hitters, this wave.
const ROWS_META := "wdc_amp_rows"
# On RunData: {"player:kind:row": fraction not yet credited}, this wave.
const FRAC_META := "wdc_amp_frac"


# At wave start: whether the game will give enemies the amp behaviour.
static func wave_start(on: bool) -> void:
	RunData.set_meta(ROWS_META, {})
	RunData.set_meta(FRAC_META, {})
	if not on:
		RunData.set_meta(POSSIBLE_META, false)
		return
	var probe = PercentDamageTakenEnemyEffectBehavior.new()
	var possible: bool = probe.should_add_on_spawn()
	probe.free()
	RunData.set_meta(POSSIBLE_META, possible)


static func possible() -> bool:
	return RunData.has_meta(POSSIBLE_META) and bool(RunData.get_meta(POSSIBLE_META))


# {source hash: percent} active on an enemy now.
static func active(enemy) -> Dictionary:
	var out := {}
	var behaviors = enemy.get("_percent_damage_taken_behaviors")
	if not behaviors is Array:
		return out
	for behavior in behaviors:
		if not is_instance_valid(behavior) or not behavior.get("_active_effects") is Array:
			continue
		for effect in behavior.get("_active_effects"):
			var pct: int = int(effect.total_percent_damage_added)
			if pct > 0:
				out[int(effect.source_id)] = int(out.get(int(effect.source_id), 0)) + pct
	return out


# {source hash: percent per stack} of the sources applied or refreshed on an
# enemy this frame: add_active_effect sets the timer to the full duration, and
# only _process lowers it.
static func refreshed(enemy) -> Dictionary:
	var out := {}
	var behaviors = enemy.get("_percent_damage_taken_behaviors")
	if not behaviors is Array:
		return out
	for behavior in behaviors:
		if not is_instance_valid(behavior) or not behavior.get("_active_effects") is Array:
			continue
		for effect in behavior.get("_active_effects"):
			if float(effect.timer) >= float(effect.duration_secs):
				var pct: int = int(effect.percent_damage)
				out[int(effect.source_id)] = int(max(pct, int(out.get(int(effect.source_id), pct))))
	return out


# The row id an applier credits: a weapon's id; a structure a weapon spawned
# (Crowbar's Bleeding Turret) gives the weapon's id; else the source's own id
# (an item or character).
static func source_row(target: Array, source_id: String) -> String:
	if target.size() != 3:
		return source_id
	if target[1] != null:
		return str(target[1].my_id)
	var key: int = int(target[2])
	if key == Keys.empty_hash:
		return source_id
	var rows: Dictionary = RunData.get_meta(ROWS_META) if RunData.has_meta(ROWS_META) else {}
	if rows.has(key):
		return str(rows[key]) if str(rows[key]) != "" else source_id
	var row := ""
	if load(STATS).is_spawn_copy_key(key):
		var panel = load(PANEL)
		for weapon in RunData.get_player_weapons_ref(int(target[0])):
			if key in panel.wdc_structure_keys(weapon):
				row = str(weapon.my_id)
				break
	rows[key] = row
	RunData.set_meta(ROWS_META, rows)
	return row if row != "" else source_id


# Whether a player holds the weapon tier, item or character a row id names
# (only those rows are shown, so amp for anything else stays on the hitter).
static func held(player_index: int, row_id: String) -> bool:
	if player_index < 0 or player_index >= RunData.get_player_count():
		return false
	for weapon in RunData.get_player_weapons_ref(player_index):
		if weapon.my_id == row_id:
			return true
	for item in RunData.get_player_items_ref(player_index):
		if item.my_id == row_id:
			return true
	return false


# Adds amount to a source's amp key.
static func add(player_index: int, row_id: String, amount: int) -> void:
	if amount <= 0 or player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return
	var tracked: Dictionary = RunData.tracked_item_effects[player_index]
	var stats = load(STATS)
	var key: int = stats.amp_key(row_id)
	tracked[key] = stats.stored_int(tracked.get(key, 0)) + amount


# Amp inside the source's own hits: stays on its row, kept for its line.
static func add_self(player_index: int, row_id: String, amount: int) -> void:
	if amount <= 0 or player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return
	var stats = load(STATS)
	var tracked: Dictionary = RunData.tracked_item_effects[player_index]
	var key: int = stats.amp_self_key(row_id)
	tracked[key] = stats.stored_int(tracked.get(key, 0)) + amount


# Each source's exact share of a hit's amp part: {source hash: float},
# base x pct / (100 + A), base the part of the hit the percent multiplied.
static func shares(base: int, pcts: Dictionary) -> Dictionary:
	var total := 0
	for source in pcts:
		total += int(pcts[source])
	var out := {}
	if base <= 0 or total <= 0:
		return out
	for source in pcts:
		out[source] = base * int(pcts[source]) / (100.0 + total)
	return out


# Whole damage to credit now for one (player, row, kind): the fraction left
# from earlier hits carries over, so small hits and small sources are not
# rounded away. Kept for the wave (dropped at wave start).
static func whole(player_index: int, row_id: String, kind: String, exact: float, most: int) -> int:
	var all: Dictionary = RunData.get_meta(FRAC_META) if RunData.has_meta(FRAC_META) else {}
	var id: String = "%d:%s:%s" % [player_index, kind, row_id]
	var sum: float = float(all.get(id, 0.0)) + exact
	var n: int = int(clamp(floor(sum), 0, max(0, most)))
	all[id] = sum - n
	RunData.set_meta(FRAC_META, all)
	return n
