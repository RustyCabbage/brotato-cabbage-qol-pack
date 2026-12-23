extends Reference

# run_history: overall figures across every saved run, shown by the "All
# runs" button of the history screen (run_history_screen.gd). Reads the rows
# of the index (run_history_index.gd rh_row_of); a whole entry passed in is
# read as its row. Nothing is written.
# A run counts as won by run_history_store.gd rh_run_won (won, or endless past
# wave 20). In co-op each player counts toward their own character, weapons
# and items, so one run can count for two characters.

const RH_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const RH_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_store.gd")
const RH_INDEX := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_index.gd")
const RH_STYLE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_style.gd")
const RH_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const RH_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const RH_QSV := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/saved_value.gd")
const RH_LAST_WAVE := 20
const RH_TOP_ROWS := 20
const RH_TOTALS_META := "qol_rh_totals"
# Filter for rh_totals: {"character": character id ("" for all), "danger": danger
# (-1 for all), "mode": RH_MODE_*}. A run matches a character when any of its
# players played it; then only that character's players count toward the
# character, weapon, item and per-player figures.
const RH_MODE_ALL := 0
const RH_MODE_SOLO := 1
const RH_MODE_COOP := 2

# Text of a table or panel heading. Headings stay English ids (node names,
# sort keys); the text shown comes from text/en.txt. A table of runs lost by
# wave is headed RH_LOST_PREFIX + map name (run_history_totals_view.gd).
const RH_LOST_PREFIX := "Lost by wave: "
const RH_HEADING_KEYS := {
	"Maps": "run_history.maps",
	"Characters": "run_history.characters",
	"Top weapons": "run_history.top_weapons",
	"Top items": "run_history.top_items",
	"Records": "run_history.records",
	"Totals": "run_history.totals",
	"Averages": "run_history.averages",
	"Endless": "run_history.endless",
}


# True only for a saved true; a hand-edited 1 or "true" reads as false.
static func rh_flag(value) -> bool:
	return RH_STORE.rh_flag(value)


static func rh_run_won(run: Dictionary) -> bool:
	return RH_STORE.rh_run_won(run)


static func rh_filter(character := "", danger := -1, mode := RH_MODE_ALL) -> Dictionary:
	return {"character": character, "danger": danger, "mode": mode}


# names: unused, kept for callers.
static func rh_matches(run: Dictionary, filter: Dictionary, _names := {}) -> bool:
	var mode: int = filter.get("mode", RH_MODE_ALL)
	var coop: bool = rh_flag(run.get("coop"))
	if (mode == RH_MODE_SOLO and coop) or (mode == RH_MODE_COOP and not coop):
		return false
	var danger: int = filter.get("danger", -1)
	if danger >= 0 and RH_QSV.qsv_int(run.get("danger", 0)) != danger:
		return false
	var character: String = filter.get("character", "")
	if character == "":
		return true
	for player in RH_QSV.qsv_array(run.get("players")):
		if player is Dictionary and str(player.get("character", "")) == character:
			return true
	return false


# The name of an id, looked up once per pass: rh_totals asks for every
# weapon and item of every run (about 150 a run), and the lookup was most of
# its time.
static func rh_name(names: Dictionary, id: String) -> String:
	var name = names.get(id)
	if name == null:
		name = RH_STORE.rh_name_of(id)
		names[id] = name
	return name


# "Well Rounded" or "Well Rounded + Brawler", as RH_STORE.rh_characters_text.
static func rh_team(names: Dictionary, run: Dictionary) -> String:
	var out := []
	for player in RH_QSV.qsv_array(run.get("players")):
		if player is Dictionary:
			out.append(rh_name(names, str(player.get("character", ""))))
	return PoolStringArray(out).join(" + ")


# rh_totals of runs (the current profile's rows, unfiltered), kept in memory
# until the history changes (run_history_index.gd rh_rev), so opening the
# screen again does not work them out again.
static func rh_totals_kept(runs: Array) -> Dictionary:
	var kept = rh_totals_cached(runs)
	if kept != null:
		return kept
	var totals := rh_totals(runs)
	rh_totals_keep(runs, totals)
	return totals


# The kept totals of runs (a copy), or null when none are kept for them.
static func rh_totals_cached(runs: Array):
	if Engine.has_meta(RH_TOTALS_META):
		var kept = Engine.get_meta(RH_TOTALS_META)
		if kept is Array and kept.size() == 2 and kept[0] == _rh_totals_key(runs):
			return kept[1].duplicate(true)
	return null


static func rh_totals_keep(runs: Array, totals: Dictionary) -> void:
	Engine.set_meta(RH_TOTALS_META, [_rh_totals_key(runs), totals.duplicate(true)])


static func _rh_totals_key(runs: Array) -> Array:
	return [
		RH_INDEX.rh_rev(),
		RH_STORE.rh_current_profile(),
		TranslationServer.get_locale(),
		runs.size(),
		ItemService.items.size() + ItemService.weapons.size() + ItemService.characters.size(),
	]


# A saved whole number, or -1 when the run has none (saved before it was kept).
static func rh_opt_int(value) -> int:
	return int(value) if RH_QSV.qsv_is_num(value) and value >= 0 else -1


# {"runs", "won", "lost", "solo", "coop", "endless", "endless_best" (0 when
# none), "best_danger_won" (-1 when none), "damage", "healing", "retries",
# "characters": [[name, runs, won, sum of waves of runs lost, id]], most played
# first, "maps": [[map name, runs, won, sum of waves of runs lost, zone]], most
# played first, "map_lost_waves": {zone: [[wave, runs lost there]]}, most
# first, "figure_runs" (runs with a damage or healing figure kept),
# "damage_players", "healing_players", "material_players" (players saved with
# that figure, for per-player averages),
# "dangers": [[danger, runs, won]], lowest first, "weapons" and "items":
# [[name, runs, won]], most used first, at most `top`,
# "quit" (runs not won ended from the pause menu, inside "lost"),
# "map_quits": {zone: those runs},
# "lost_waves": [[wave, runs lost there]], most first, for runs not won and
# not quit,
# "seconds", "timed_runs", "won_seconds", "timed_wins" (play time, only runs
# saved with it), "lost_wave_sum", "kills", "elites", "bosses", "loot_aliens",
# "kill_runs" (runs saved with those), "materials", "material_runs",
# "records": {key: {"value", "who" (character), "date"}} for fastest_win,
# longest_run, most_damage, most_healing, most_materials (one player),
# most_kills (one run), highest_level, most_items (one player)},
# "spent_players", "reroll_shop", "reroll_level", "spent_all" (materials
# spent, players saved with it), "hazard_losses" (runs lost saved with the
# wave's hazards), "lost_hazards": [[hazard key or "plain", runs]], most
# first, "endless_waves" (sum of endless runs' last waves),
# "endless_records": {key: record} for best_wave, longest_run, most_kills,
# most_damage (whole endless runs).
# An endless run past wave 20 counts as won, with its figures at the end of
# wave 20 ("last_wave"; none when saved without) in the sums, averages and
# records; its whole figures go to the endless ones only.
# A weapon or item counts once per player per run however many copies were
# held; tiers of a weapon count as one (same name). The character's own item
# is left out.
# runs: rows of one profile (they share one id table), or entries.
static func rh_totals(runs: Array, top := RH_TOP_ROWS, filter := {}) -> Dictionary:
	var acc := rh_totals_begin(runs, filter)
	rh_totals_add(acc, runs, 0, runs.size())
	return rh_totals_end(acc, top)


# rh_totals in pieces, for many runs over several frames: begin, add runs
# [from, to) as often as needed, then end.
static func rh_totals_begin(runs: Array, filter := {}) -> Dictionary:
	var out := {
		"runs": 0,
		"won": 0,
		"lost": 0,
		"quit": 0,
		"map_quits": {},
		"solo": 0,
		"coop": 0,
		"endless": 0,
		"endless_best": 0,
		"best_danger_won": -1,
		"damage": 0,
		"healing": 0,
		"retries": 0,
		"figure_runs": 0,
		"seconds": 0,
		"timed_runs": 0,
		"won_seconds": 0,
		"timed_wins": 0,
		"lost_wave_sum": 0,
		"kills": 0,
		"elites": 0,
		"bosses": 0,
		"loot_aliens": 0,
		"kill_runs": 0,
		"materials": 0,
		"material_runs": 0,
		"damage_players": 0,
		"healing_players": 0,
		"material_players": 0,
		"records": {},
		"spent_players": 0,
		"reroll_shop": 0,
		"reroll_level": 0,
		"spent_all": 0,
		"hazard_losses": 0,
		"endless_waves": 0,
		"endless_records": {},
	}
	var acc := {"out": out, "filter": filter, "stamp": 0}
	acc["hazards"] = {}  # key -> [key, runs]
	acc["only"] = str(filter.get("character", ""))
	acc["characters"] = {}  # id -> [name, runs, won, sum of waves lost, id]
	acc["maps"] = {}  # zone -> [name, runs, won, sum of waves lost, zone]
	acc["map_lost"] = {}  # zone -> {wave -> [wave, runs]}
	acc["dangers"] = {}  # danger -> [danger, runs, won]
	acc["weapons"] = {}  # name -> [name, runs, won]
	# name -> [name, runs, won, the last player counted]
	acc["items"] = {}
	acc["lost_waves"] = {}  # wave -> [wave, runs]
	acc["names"] = {}  # id -> name
	# Weapon names by index in the rows' id table, looked up once; item
	# tallies by index ([] for a character's own item, else the name's).
	var ids: Array = []
	for run in runs:
		if RH_INDEX.rh_is_row(run):
			ids = run.ids
			break
	var lookup := {}
	for i in ids.size():
		lookup[ids[i]] = i
	acc["ids"] = ids
	acc["lookup"] = lookup
	acc["weapon_names"] = {}
	acc["item_tallies"] = {}
	return acc


static func rh_totals_add(acc: Dictionary, runs: Array, from: int, to: int) -> void:
	var out: Dictionary = acc.out
	var filter: Dictionary = acc.filter
	var hazards: Dictionary = acc.hazards
	var only: String = acc.only
	var characters: Dictionary = acc.characters
	var maps: Dictionary = acc.maps
	var map_lost: Dictionary = acc.map_lost
	var dangers: Dictionary = acc.dangers
	var weapons: Dictionary = acc.weapons
	var items: Dictionary = acc.items
	var lost_waves: Dictionary = acc.lost_waves
	var names: Dictionary = acc.names
	var ids: Array = acc.ids
	var lookup: Dictionary = acc.lookup
	var weapon_names: Dictionary = acc.weapon_names
	var item_tallies: Dictionary = acc.item_tallies
	var count_bits: int = RH_INDEX.RH_COUNT_BITS
	var count_max: int = RH_INDEX.RH_COUNT_MAX
	var stamp: int = acc.stamp
	for n in range(from, int(min(to, runs.size()))):
		var whole = runs[n]
		if not whole is Dictionary:
			continue
		var run: Dictionary = whole
		if not RH_INDEX.rh_is_row(run):
			run = RH_INDEX.rh_row_of(run, str(run.get("uid", "")), 0, ids, lookup)
		run = RH_INDEX.rh_full(run)
		if not rh_matches(run, filter):
			continue
		var won: bool = rh_run_won(run)
		var danger: int = RH_QSV.qsv_int(run.get("danger", 0))
		var wave: int = RH_QSV.qsv_int(run.get("wave", 0))
		var date: String = str(run.get("date", ""))
		# Runs saved without a map read as the first one, as the list does.
		var zone: int = RH_QSV.qsv_int(run.get("zone", 0))
		if not maps.has(zone):
			maps[zone] = [RH_STORE.rh_zone_name(zone), 0, 0, 0, zone]
			map_lost[zone] = {}
		_rh_add(maps[zone], won)
		out.runs += 1
		out.won += 1 if won else 0
		out.lost += 0 if won else 1
		# Ended from the pause menu: lost for the win rate and the average
		# wave lost, but not lost on that wave (Lost by wave, Lost on).
		var quit: bool = not won and RH_STORE.rh_quit(run)
		if quit:
			out.quit += 1
			out.map_quits[zone] = int(out.map_quits.get(zone, 0)) + 1
		if not won:
			out.lost_wave_sum += wave
			maps[zone][3] += wave
		if not won and not quit:
			if not lost_waves.has(wave):
				lost_waves[wave] = [wave, 0]
			lost_waves[wave][1] += 1
			if not map_lost[zone].has(wave):
				map_lost[zone][wave] = [wave, 0]
			map_lost[zone][wave][1] += 1
		if rh_flag(run.get("coop")):
			out.coop += 1
		else:
			out.solo += 1
		var team: String = rh_team(names, run)
		if rh_flag(run.get("endless")):
			out.endless += 1
			out.endless_best = int(max(out.endless_best, wave))
			out.endless_waves += wave
			_rh_add_endless(out.endless_records, run, team, date, only, names)
		if not won and not quit and run.get("hazards") is Array:
			out.hazard_losses += 1
			var keys: Array = run.hazards if not run.hazards.empty() else ["plain"]
			for key in keys:
				if not hazards.has(str(key)):
					hazards[str(key)] = [str(key), 0]
				hazards[str(key)][1] += 1
		# Figures up to wave 20 (an endless run's note), else the run's own.
		var past: bool = rh_flag(run.get("endless")) and wave > RH_LAST_WAVE
		var counted: Dictionary = RH_QSV.qsv_dict(run.get("last_wave")) if past else run
		var counted_players: Array = RH_QSV.qsv_array(counted.get("players"))
		if won:
			out.best_danger_won = int(max(out.best_danger_won, danger))
		out.retries += RH_QSV.qsv_int(run.get("retries", 0))
		if not dangers.has(danger):
			dangers[danger] = [danger, 0, 0]
		_rh_add(dangers[danger], won)
		var seconds: int = rh_opt_int(counted.get("seconds"))
		if seconds >= 0:
			out.seconds += seconds
			out.timed_runs += 1
			_rh_record(out.records, "longest_run", seconds, team, date, true)
			if won:
				out.won_seconds += seconds
				out.timed_wins += 1
				_rh_record(out.records, "fastest_win", seconds, team, date, false)
		var kills: int = rh_opt_int(counted.get("kills"))
		if kills >= 0:
			out.kills += kills
			out.elites += int(max(0, rh_opt_int(counted.get("elites"))))
			out.bosses += int(max(0, rh_opt_int(counted.get("bosses"))))
			out.loot_aliens += int(max(0, rh_opt_int(counted.get("loot_aliens"))))
			out.kill_runs += 1
			_rh_record(out.records, "most_kills", kills, team, date, true)
		var figures := false
		var materials := false
		# A character counts once per run, even when co-op players share it.
		var run_characters := {}
		var players: Array = RH_QSV.qsv_array(run.get("players"))
		for p in players.size():
			var player = players[p]
			if not player is Dictionary:
				continue
			var character_id: String = str(player.get("character", ""))
			var character_name: String = rh_name(names, character_id)
			if only != "" and character_id != only:
				continue
			var sums: Dictionary = player
			if past:
				sums = RH_QSV.qsv_dict(counted_players[p]) if p < counted_players.size() else {}
			if RH_QSV.qsv_is_num(sums.get("damage")):
				out.damage += int(sums.damage)
				out.damage_players += 1
				figures = true
				_rh_record(out.records, "most_damage", int(sums.damage), character_name, date, true)
			if RH_QSV.qsv_is_num(sums.get("healing")):
				out.healing += int(sums.healing)
				out.healing_players += 1
				figures = true
				_rh_record(out.records, "most_healing", int(sums.healing), character_name, date, true)
			if RH_QSV.qsv_is_num(sums.get("materials")):
				out.materials += int(sums.materials)
				out.material_players += 1
				materials = true
				_rh_record(out.records, "most_materials", int(sums.materials), character_name, date, true)
			if RH_QSV.qsv_is_num(sums.get("level")):
				_rh_record(out.records, "highest_level", int(sums.level), character_name, date, true)
			_rh_add_spent(out, RH_QSV.qsv_array(sums.get("spent")))
			if not run_characters.has(character_id):
				run_characters[character_id] = true
				if not characters.has(character_id):
					characters[character_id] = [character_name, 0, 0, 0, character_id]
				_rh_add(characters[character_id], won)
				if not won:
					characters[character_id][3] += wave
			# Tiers of a weapon share a name and count once.
			var seen := {}
			for key in player.w:
				var weapon_name = weapon_names.get(key)
				if weapon_name == null:
					weapon_name = rh_name(names, str(ids[key]) if key < ids.size() else "")
					weapon_names[key] = weapon_name
				seen[weapon_name] = true
			for weapon_name in seen:
				if not weapons.has(weapon_name):
					weapons[weapon_name] = [weapon_name, 0, 0]
				_rh_add(weapons[weapon_name], won)
			# Each item once per player: a name's tally keeps the last player
			# that counted it (two ids of one name count once).
			stamp += 1
			var held := 0
			var own: int = lookup.get(character_id, -1)
			for value in player.i:
				var key: int = value >> count_bits
				var tally = item_tallies.get(key)
				if tally == null:
					tally = _rh_item_tally(key, ids, names, items)
					item_tallies[key] = tally
				if tally.empty() or key == own:
					continue
				held += value & count_max
				if tally[3] != stamp:
					tally[3] = stamp
					tally[1] += 1
					if won:
						tally[2] += 1
			if not past:
				_rh_record(out.records, "most_items", held, character_name, date, true)
		if figures:
			out.figure_runs += 1
		if materials:
			out.material_runs += 1
	acc.stamp = stamp


static func rh_totals_end(acc: Dictionary, top := RH_TOP_ROWS) -> Dictionary:
	var out: Dictionary = acc.out
	var characters: Dictionary = acc.characters
	var maps: Dictionary = acc.maps
	var map_lost: Dictionary = acc.map_lost
	var items := []
	for tally in acc.items.values():
		items.append(tally.slice(0, 2))
	var order := RhOrder.new()
	out["characters"] = characters.values()
	out.characters.sort_custom(order, "rh_more_runs")
	out["dangers"] = acc.dangers.values()
	out.dangers.sort_custom(order, "rh_lower_first")
	out["weapons"] = _rh_top(acc.weapons.values(), order, top)
	out["items"] = _rh_top(items, order, top)
	out["lost_hazards"] = rh_sorted(acc.hazards.values(), 1, true)
	out["lost_waves"] = acc.lost_waves.values()
	out["lost_waves"] = rh_sorted(out.lost_waves, 1, true)
	out["maps"] = maps.values()
	out.maps.sort_custom(order, "rh_more_runs")
	out["map_lost_waves"] = {}
	for zone in maps:
		out.map_lost_waves[zone] = rh_sorted(map_lost[zone].values(), 1, true)
	return out


# A player's [shop rerolls, level-up rerolls, shop] spending added to the sums.
static func _rh_add_spent(out: Dictionary, spent: Array) -> void:
	if spent.size() < 3:
		return
	var shop := RH_QSV.qsv_int(spent[0])
	var level := RH_QSV.qsv_int(spent[1])
	out.spent_players += 1
	out.reroll_shop += shop
	out.reroll_level += level
	out.spent_all += shop + level + RH_QSV.qsv_int(spent[2])


# An endless run's whole figures in the endless records.
# With a character filter (only), only that character's players count for
# the most damage, as in the main Records.
static func _rh_add_endless(
	records: Dictionary, run: Dictionary, team: String, date: String, only: String, names: Dictionary
) -> void:
	_rh_record(records, "best_wave", RH_QSV.qsv_int(run.get("wave", 0)), team, date, true)
	_rh_record(records, "longest_run", rh_opt_int(run.get("seconds")), team, date, true)
	_rh_record(records, "most_kills", rh_opt_int(run.get("kills")), team, date, true)
	for player in RH_QSV.qsv_array(run.get("players")):
		if player is Dictionary and RH_QSV.qsv_is_num(player.get("damage")):
			var who: String = rh_name(names, str(player.get("character", "")))
			if only != "" and str(player.get("character", "")) != only:
				continue
			_rh_record(records, "most_damage", int(player.damage), who, date, true)


# Average wave of the runs lost in a [name, runs, won, sum of waves lost]
# row, or -1 with none lost.
static func rh_avg_lost(row: Array) -> float:
	var lost: int = int(row[1]) - int(row[2])
	return -1.0 if lost <= 0 else float(row[3]) / lost


static func rh_heading_text(heading: String) -> String:
	if heading.begins_with(RH_LOST_PREFIX):
		return RH_TXT.t("run_history.lost_by_wave_map") % heading.substr(RH_LOST_PREFIX.length())
	return RH_TXT.t(RH_HEADING_KEYS[heading]) if RH_HEADING_KEYS.has(heading) else heading


# A node name from a heading: no spaces, none of the characters Godot
# refuses in names (a map name comes from the game's translations).
static func rh_node_name(heading: String) -> String:
	var out := heading.replace(" ", "")
	for bad in [".", ":", "@", "/", '"', "%"]:
		out = out.replace(bad, "")
	return out


# Keeps the highest (or lowest) value of a record; the first run wins a tie.
static func _rh_record(records: Dictionary, key: String, value: int, who: String, date: String, highest: bool) -> void:
	if value <= 0:
		return
	if records.has(key):
		var old: int = records[key].value
		if (highest and value <= old) or (not highest and value >= old):
			return
	records[key] = {"value": value, "who": who, "date": date}


# "1:05:09" or "26:34".
static func rh_time_text(seconds: int) -> String:
	seconds = int(max(0, seconds))
	var hours: int = seconds / 3600
	var minutes: int = (seconds / 60) % 60
	if hours > 0:
		return "%d:%02d:%02d" % [hours, minutes, seconds % 60]
	return "%d:%02d" % [minutes, seconds % 60]


# Rows of a table, sorted by one column: text columns A to Z, number columns
# highest first; descending false flips both (a second press on a header). Ties: most runs (column 1),
# then by name. Rows keep their own values; the win rate column is
# rh_rate(row).
static func rh_sorted(rows: Array, column: int, descending: bool) -> Array:
	var out := rows.duplicate()
	var order := RhSort.new()
	order.column = column
	order.descending = descending
	out.sort_custom(order, "rh_before")
	return out


# Win rate of a [name, runs, won, ...] row, 0 to 1, or -1 with no runs.
static func rh_rate(row: Array) -> float:
	if row.size() < 3 or float(row[1]) <= 0:
		return -1.0
	return float(row[2]) / float(row[1])


# "64%", or "-" with no runs.
static func rh_rate_text(runs: int, won: int) -> String:
	if runs <= 0:
		return "-"
	return "%d%%" % int(round(100.0 * won / runs))


# For the history screen (screen: run_history_screen.gd, for its fonts and
# colours): a panel with a heading and a table. rows: one array of values per
# row, in column order; formats: per column "text", "int", "pct" (0 to 1, or
# -1 for none), "dec" (one decimal, -1 for none) or "danger" (-1 for none). sort: [column, descending] marks that
# header; with a sorter each header is a flat button calling its
# rhv_on_sort(heading, column).
static func rh_table(
	screen: Control, heading: String, columns: Array, rows: Array, formats := [], sort := [], sorter: Object = null
) -> Control:
	var panel := PanelContainer.new()
	panel.name = rh_node_name(heading)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_stylebox_override("panel", rh_panel_style(screen))
	var box := VBoxContainer.new()
	box.add_constant_override("separation", 8)
	panel.add_child(box)
	box.add_child(RH_STYLE.rhs_title(screen, rh_heading_text(heading), screen._rh_font))
	if rows.empty():
		box.add_child(screen._rh_label(RH_TXT.t("run_history.none"), screen.RH_GRAY, false))
		return panel
	var table := GridContainer.new()
	table.name = "Table"
	table.columns = columns.size()
	table.add_constant_override("hseparation", 18)
	box.add_child(table)
	for i in columns.size():
		var text: String = RH_TXT.t(columns[i])
		var marked: bool = sort.size() == 2 and sort[0] == i
		if marked:
			text += " ▼" if sort[1] else " ▲"
		var head: Control
		if sorter != null:
			head = _rh_head_button(screen, text, marked, i > 0)
			head.name = "Sort%d" % i
			head.connect("pressed", sorter, "rhv_on_sort", [heading, i])
		else:
			head = screen._rh_label(text, screen.RH_GRAY, false)
			if i > 0:
				head.align = Label.ALIGN_RIGHT
		if i == 0:
			head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		table.add_child(head)
	for row in rows:
		for i in columns.size():
			var value = row[i] if i < row.size() else ""
			var format: String = formats[i] if i < formats.size() else ("text" if i == 0 else "int")
			var cell: Label = screen._rh_label(rh_cell_text(value, format), Color.white, false)
			if i > 0:
				cell.align = Label.ALIGN_RIGHT
			else:
				cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				cell.clip_text = true
				RH_STYLE.rhs_focusable_row(cell)
			table.add_child(cell)
	return panel


static func rh_cell_text(value, format: String) -> String:
	match format:
		"pct":
			return "-" if float(value) < 0 else "%d%%" % int(round(100.0 * float(value)))
		"dec":
			return "-" if float(value) < 0 else "%.1f" % float(value)
		"danger":
			return "-" if int(value) < 0 else RH_STORE.rh_danger_text(int(value))
		"int":
			return RH_FIGURES.qfg_int(value)
	return str(value)


static func rh_panel_style(_screen: Control) -> StyleBoxFlat:
	return RH_STYLE.rhs_card()


# A header that sorts its table: flat, gray text (white on the sorted
# column), takes focus for keys and controllers.
static func _rh_head_button(screen: Control, text: String, marked: bool, right: bool) -> Button:
	var button: Button = screen.rh_make_button(text)
	button.flat = true
	button.align = Button.ALIGN_RIGHT if right else Button.ALIGN_LEFT
	button.focus_mode = Control.FOCUS_ALL
	var colour: Color = Color.white if marked else screen.RH_GRAY
	for state in ["font_color", "font_color_pressed"]:
		button.add_color_override(state, colour)
	button.add_color_override("font_color_hover", Color.white)
	button.add_color_override("font_color_focus", Color.white)
	if screen._rh_small_font != null:
		button.add_font_override("font", screen._rh_small_font)
	var empty := StyleBoxEmpty.new()
	for box in ["normal", "pressed", "disabled"]:
		button.add_stylebox_override(box, empty)
	var line := StyleBoxFlat.new()
	line.bg_color = RH_PALETTE.QPL_HIGHLIGHT
	line.set_corner_radius_all(4)
	button.add_stylebox_override("hover", line)
	button.add_stylebox_override("focus", line)
	return button


# The tally an item id counts into: [] for a character's own item or an
# unknown one, else its name's [name, runs, won, last player counted].
static func _rh_item_tally(key: int, ids: Array, names: Dictionary, items: Dictionary) -> Array:
	var item_id: String = str(ids[key]) if key >= 0 and key < ids.size() else ""
	if item_id.begins_with("character_"):
		return []
	var item_name: String = rh_name(names, item_id)
	if item_name == "":
		return []
	if not items.has(item_name):
		items[item_name] = [item_name, 0, 0, 0]
	return items[item_name]


static func _rh_add(row: Array, won: bool) -> void:
	row[1] += 1
	if won:
		row[2] += 1


static func _rh_top(rows: Array, order, top: int) -> Array:
	rows.sort_custom(order, "rh_more_runs")
	if rows.size() > top:
		rows.resize(top)
	return rows


class RhSort:
	var column := 0
	var descending := true

	func rh_before(a: Array, b: Array) -> bool:
		var x = a[column] if column < a.size() else null
		var y = b[column] if column < b.size() else null
		if typeof(x) == TYPE_STRING or typeof(y) == TYPE_STRING:
			if str(x).nocasecmp_to(str(y)) != 0:
				return (str(x).nocasecmp_to(str(y)) < 0) == descending
		elif x != y:
			return (float(x) > float(y)) == descending
		if a.size() > 1 and b.size() > 1 and a[1] != b[1]:
			return a[1] > b[1]
		if typeof(a[0]) != TYPE_STRING and typeof(b[0]) != TYPE_STRING:
			return float(a[0]) < float(b[0])
		return str(a[0]).nocasecmp_to(str(b[0])) < 0


class RhOrder:
	# Most runs first, then most wins, then by name.
	func rh_more_runs(a: Array, b: Array) -> bool:
		if a[1] != b[1]:
			return a[1] > b[1]
		if a[2] != b[2]:
			return a[2] > b[2]
		return str(a[0]) < str(b[0])

	func rh_lower_first(a: Array, b: Array) -> bool:
		return a[0] < b[0]
