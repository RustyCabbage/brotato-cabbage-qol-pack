extends VBoxContainer

# run_history: the "All runs" view of the history screen
# (run_history_screen.gd), figures across the saved runs
# (run_history_stats.gd) for the runs the filters pass (run_history_filters.gd):
# runs won and lost, a line per danger; a Records panel across the width,
# Totals and Averages panels; tables by map and by character (beside them the
# weapons and items used most) and of the waves runs were lost on, one per map.
# A header press sorts its table. The filter and sorts last the session
# (run_history_screen.gd rh_remember_session); each filter's figures are
# worked out once while the screen is open.

const RH_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const RH_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_store.gd")
const RH_DETAIL_TEXT := preload(
	"res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_detail_text.gd"
)
const RH_TOTALS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_stats.gd")
const RH_STYLE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_style.gd")
const RH_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
# Each table's heading, column text keys and formats (run_history_stats.gd rh_table).
# Tables of runs lost by wave are headed RHV_LOST_PREFIX + map name.
const RHV_LOST_PREFIX := "Lost by wave: "
const RHV_TABLE_COLUMNS := {
	"Maps":
	[
		[
			"run_history.col_map",
			"run_history.runs",
			"run_history.won",
			"run_history.col_win_rate",
			"run_history.col_avg_wave_lost"
		],
		["text", "int", "int", "pct", "dec"]
	],
	"Characters":
	[
		[
			"run_history.col_character",
			"run_history.runs",
			"run_history.won",
			"run_history.col_win_rate",
			"run_history.col_avg_wave_lost"
		],
		["text", "int", "int", "pct", "dec"]
	],
	"Top weapons":
	[
		["run_history.col_weapon", "run_history.runs", "run_history.won", "run_history.col_win_rate"],
		["text", "int", "int", "pct"]
	],
	"Top items":
	[
		["run_history.col_item", "run_history.runs", "run_history.won", "run_history.col_win_rate"],
		["text", "int", "int", "pct"]
	],
	"Lost by wave": [["run_history.col_wave", "run_history.runs", "run_history.col_share"], ["int", "int", "pct"]],
}

var rhv_screen = null  # run_history_screen.gd
var rhv_all := {}  # figures for every run, unfiltered
var rhv_totals := {}  # figures shown
var rhv_body: VBoxContainer = null
var rhv_lost_maps := {}  # Lost by wave heading -> [zone, runs lost on it]


func rhv_build(screen: Control, totals: Dictionary) -> void:
	rhv_screen = screen
	rhv_all = totals
	name = "QolRunHistoryAllRuns"
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_constant_override("separation", 14)
	rhv_body = VBoxContainer.new()
	rhv_body.name = "QolRunHistoryStatsBody"
	rhv_body.size_flags_horizontal = SIZE_EXPAND_FILL
	rhv_body.add_constant_override("separation", 14)
	add_child(rhv_body)
	_rhv_fill_totals()


func _rhv_filtered_totals() -> Dictionary:
	var filter: Dictionary = rhv_screen.rh_filter
	if filter.character == "" and filter.danger < 0 and filter.mode == RH_TOTALS.RH_MODE_ALL:
		return rhv_all
	return rhv_screen.rh_totals_for(filter)


func _rhv_fill_totals() -> void:
	for child in rhv_body.get_children():
		rhv_body.remove_child(child)  # qol-own-node
		child.queue_free()
	rhv_totals = _rhv_filtered_totals()
	var totals: Dictionary = rhv_totals
	var body: VBoxContainer = rhv_body
	var runs: int = totals.runs
	if runs <= 0:
		body.add_child(rhv_screen._rh_label(RH_TXT.t("run_history.no_runs_match"), rhv_screen.RH_GRAY))
		return
	var summary := _rhv_summary(totals)
	body.add_child(summary)
	# Records across the full width: who and when fit beside each figure.
	var records := _rhv_records_panel(totals)
	body.add_child(records)
	var grid := _rhv_grid("QolRunHistoryTotals")
	body.add_child(grid)
	grid.add_child(_rhv_figures_panel(totals))
	grid.add_child(_rhv_averages_panel(totals))
	if totals.endless > 0:
		grid.add_child(_rhv_endless_panel(totals))
	for panel in [summary, records] + grid.get_children():
		RH_STYLE.rhs_focusable(panel)
	# Maps and characters on the left; weapons and items on the right.
	var columns := HBoxContainer.new()
	columns.name = "QolRunHistoryTables"
	columns.size_flags_horizontal = SIZE_EXPAND_FILL
	columns.add_constant_override("separation", 24)
	body.add_child(columns)
	var left := _rhv_column()
	columns.add_child(left)
	left.add_child(_rhv_sort_table("Maps"))
	left.add_child(_rhv_sort_table("Characters"))
	var right := _rhv_column()
	columns.add_child(right)
	right.add_child(_rhv_sort_table("Top weapons"))
	right.add_child(_rhv_sort_table("Top items"))
	# Runs lost on a wave: quit runs (ended from the pause menu) left out.
	if totals.lost > totals.quit:
		var lost := _rhv_grid("QolRunHistoryLost")
		body.add_child(lost)
		rhv_lost_maps = {}
		for row in totals.maps:
			var on_wave: int = int(row[1]) - int(row[2]) - int(totals.map_quits.get(row[4], 0))
			if on_wave > 0:
				var heading: String = RHV_LOST_PREFIX + str(row[0])
				rhv_lost_maps[heading] = [row[4], on_wave]
				lost.add_child(_rhv_sort_table(heading))
	# Paths need every panel in the tree, which add_child has done by now.
	_rhv_link_left()


# Left from the figures' left edge is All runs: the nearest control there is a
# run's row, which would leave the figures.
func _rhv_link_left() -> void:
	var all_runs: NodePath = rhv_screen.rh_stats_button.get_path()
	var edge := [rhv_body.find_node("QolRunHistorySummary", false, false), rhv_body.find_node("Records", false, false)]
	for grid_name in ["QolRunHistoryTotals", "QolRunHistoryLost"]:
		var grid: Node = rhv_body.find_node(grid_name, false, false)
		for i in grid.get_child_count() if grid != null else 0:
			if i % 2 == 0:
				edge.append(grid.get_child(i))
	var tables: Node = rhv_body.find_node("QolRunHistoryTables", false, false)
	if tables != null:
		edge += tables.get_child(0).get_children()
	for panel in edge:
		if panel == null:
			continue
		if panel.focus_mode == FOCUS_ALL:
			panel.focus_neighbour_left = all_runs
		var head: Node = panel.find_node("Sort0", true, false)
		if head is Control:
			head.focus_neighbour_left = all_runs
		var table: Node = panel.find_node("Table", true, false)
		for cell in table.get_children() if table != null else []:
			if cell is Label and cell.focus_mode == FOCUS_ALL:
				cell.focus_neighbour_left = all_runs


func _rhv_grid(grid_name: String) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = grid_name
	grid.columns = 2
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_constant_override("hseparation", 24)
	grid.add_constant_override("vseparation", 24)
	return grid


func _rhv_column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = 1.0
	column.add_constant_override("separation", 24)
	return column


func _rhv_table_rows(heading: String) -> Array:
	var totals: Dictionary = rhv_totals
	var rows := []
	if heading.begins_with(RHV_LOST_PREFIX):
		var entry: Array = rhv_lost_maps.get(heading, [-1, 0])
		for row in totals.map_lost_waves.get(entry[0], []):
			rows.append([row[0], row[1], float(row[1]) / max(1, entry[1])])
		return rows
	match heading:
		"Maps", "Characters":
			for row in totals.maps if heading == "Maps" else totals.characters:
				rows.append([row[0], row[1], row[2], RH_TOTALS.rh_rate(row), RH_TOTALS.rh_avg_lost(row)])
		"Top weapons", "Top items":
			for row in totals.weapons if heading == "Top weapons" else totals.items:
				rows.append([row[0], row[1], row[2], RH_TOTALS.rh_rate(row)])
	return rows


func _rhv_sort_table(heading: String) -> Control:
	var spec: Array = RHV_TABLE_COLUMNS["Lost by wave" if heading.begins_with(RHV_LOST_PREFIX) else heading]
	var rows: Array = _rhv_table_rows(heading)
	var sort: Array = rhv_screen.rh_sort.get(heading, [])
	if sort.size() == 2:
		rows = RH_TOTALS.rh_sorted(rows, sort[0], sort[1])
	return RH_TOTALS.rh_table(rhv_screen, heading, spec[0], rows, spec[1], sort, self)


# A header press: sort that table by the column, highest first (text A to
# Z); pressing the same header again flips it. Only that table is rebuilt,
# and the pressed header keeps focus.
func rhv_on_sort(heading: String, column: int) -> void:
	var sort: Array = rhv_screen.rh_sort.get(heading, [])
	var descending := true
	if sort.size() == 2 and sort[0] == column:
		descending = not sort[1]
	rhv_screen.rh_sort[heading] = [column, descending]
	rhv_screen.rh_remember_session()
	var old: Node = rhv_body.find_node(RH_TOTALS.rh_node_name(heading), true, false)
	if old == null:
		return
	var holder: Node = old.get_parent()
	var index: int = old.get_index()
	var table: Control = _rhv_sort_table(heading)
	holder.remove_child(old)  # qol-own-node
	old.queue_free()
	holder.add_child(table)
	holder.move_child(table, index)
	_rhv_link_left()
	var head: Node = table.find_node("Sort%d" % column, true, false)
	if head is Control:
		head.grab_focus()


# The card at the top: runs, wins, losses and win rate in large type, then
# solo and co-op, the best danger won, each danger and the lost waves' hazards.
func _rhv_summary(totals: Dictionary) -> Control:
	var runs: int = totals.runs
	var won: int = totals.won
	var panel := RH_STYLE.rhs_panel()
	panel.name = "QolRunHistorySummary"
	var box := RH_STYLE.rhs_column(10)
	panel.add_child(box)
	box.add_child(RH_STYLE.rhs_title(rhv_screen, RH_TXT.t("run_history.all_runs"), rhv_screen._rh_font))
	var tiles := RH_STYLE.rhs_row(8)
	tiles.name = "QolRunHistoryTiles"
	for tile in [
		[RH_FIGURES.qfg_int(runs), "run_history.runs", Color.white],
		[RH_FIGURES.qfg_int(won), "run_history.won", rhv_screen.RH_WON],
		[RH_FIGURES.qfg_int(totals.lost), "run_history.lost", rhv_screen.RH_LOST],
		[RH_TOTALS.rh_rate_text(runs, won), "run_history.col_win_rate", Color.white],
	]:
		tiles.add_child(RH_STYLE.rhs_tile(rhv_screen, tile[0], RH_TXT.t(tile[1]), "", tile[2]))
	box.add_child(tiles)
	var parts := [
		RH_TXT.t("run_history.solo_2") % RH_FIGURES.qfg_int(totals.solo),
		RH_TXT.t("run_history.co_op_2") % RH_FIGURES.qfg_int(totals.coop)
	]
	if totals.best_danger_won >= 0:
		parts.append(RH_TXT.t("run_history.best_danger_won") + RH_STORE.rh_danger_text(totals.best_danger_won))
	box.add_child(rhv_screen._rh_label(PoolStringArray(parts).join("  ·  "), rhv_screen.RH_GRAY))
	# Danger folded into one line instead of a table of its own.
	parts = []
	for row in totals.dangers:
		parts.append(
			(
				(RH_TXT.t("run_history.run_won_one") if row[1] == 1 else RH_TXT.t("run_history.run_won"))
				% [
					RH_STORE.rh_danger_text(row[0]),
					RH_FIGURES.qfg_int(row[1]),
					RH_FIGURES.qfg_int(row[2]),
					RH_TOTALS.rh_rate_text(row[1], row[2])
				]
			)
		)
	var danger_line: Label = rhv_screen._rh_label(PoolStringArray(parts).join("  ·  "), rhv_screen.RH_GRAY)
	danger_line.name = "QolRunHistoryDangers"
	box.add_child(danger_line)
	# Runs lost, by the lost wave's hazards (runs saved with them).
	if totals.hazard_losses > 0:
		var hazard_line: Control = RH_DETAIL_TEXT.rh_hazard_row(
			rhv_screen._rh_label(RH_TXT.t("run_history.lost_on"), rhv_screen.RH_GRAY, false), totals.lost_hazards
		)
		hazard_line.name = "QolRunHistoryHazards"
		box.add_child(hazard_line)
	return panel


# Best single figures: label, value, then who and when in gray.
func _rhv_records_panel(totals: Dictionary) -> Control:
	var rows := []
	var records: Dictionary = totals.records
	var time := ["fastest_win", "longest_run"]
	for entry in [
		["fastest_win", RH_TXT.t("run_history.fastest_win")],
		["longest_run", RH_TXT.t("run_history.longest_run")],
		["most_damage", RH_TXT.t("run_history.most_damage")],
		["most_healing", RH_TXT.t("run_history.most_healing")],
		["most_kills", RH_TXT.t("run_history.most_kills")],
		["most_materials", RH_TXT.t("run_history.most_materials")],
		["highest_level", RH_TXT.t("run_history.highest_level")],
		["most_items", RH_TXT.t("run_history.most_items_held")],
	]:
		if not records.has(entry[0]):
			continue
		var record: Dictionary = records[entry[0]]
		var value: String = (
			RH_TOTALS.rh_time_text(record.value)
			if entry[0] in time
			else RH_FIGURES.qfg_int(record.value)
		)
		rows.append([entry[1], value, "%s, %s" % [record.who, str(record.date).left(10)]])
	return _rhv_pairs_panel("Records", rows, true)


# Sums, with how many runs a figure comes from when older runs lack it.
func _rhv_figures_panel(totals: Dictionary) -> Control:
	var runs: int = totals.runs
	var rows := []
	if totals.timed_runs > 0:
		rows.append(
			[
				RH_TXT.t("run_history.play_time"),
				RH_TOTALS.rh_time_text(totals.seconds),
				_rhv_of_runs(totals.timed_runs, runs)
			]
		)
	if totals.kill_runs > 0:
		var note := _rhv_of_runs(totals.kill_runs, runs)
		rows.append([RH_TXT.t("run_history.kills_2"), RH_FIGURES.qfg_int(totals.kills), note])
		rows.append([RH_TXT.t("run_history.elites_bosses"), RH_FIGURES.qfg_int(totals.elites + totals.bosses), note])
		rows.append([RH_TXT.t("run_history.loot_aliens"), RH_FIGURES.qfg_int(totals.loot_aliens), note])
	if totals.material_runs > 0:
		rows.append(
			[
				RH_TXT.t("run_history.materials_heading"),
				RH_FIGURES.qfg_int(totals.materials),
				_rhv_of_runs(totals.material_runs, runs)
			]
		)
	if totals.figure_runs > 0:
		var note := _rhv_of_runs(totals.figure_runs, runs)
		rows.append([RH_TXT.t("run_history.damage_heading"), RH_FIGURES.qfg_int(totals.damage), note])
		rows.append([RH_TXT.t("run_history.healed_heading"), RH_FIGURES.qfg_int(totals.healing), note])
	if totals.retries > 0:
		rows.append([RH_TXT.t("run_history.wave_retries"), RH_FIGURES.qfg_int(totals.retries), ""])
	return _rhv_pairs_panel("Totals", rows)


# Averages over the runs (or players) saved with the figure.
func _rhv_averages_panel(totals: Dictionary) -> Control:
	var rows := []
	if totals.timed_runs > 0:
		rows.append(
			[RH_TXT.t("run_history.run_time_2"), RH_TOTALS.rh_time_text(totals.seconds / totals.timed_runs), ""]
		)
	if totals.timed_wins > 0:
		rows.append(
			[RH_TXT.t("run_history.win_time"), RH_TOTALS.rh_time_text(totals.won_seconds / totals.timed_wins), ""]
		)
	if totals.lost > 0:
		rows.append([RH_TXT.t("run_history.wave_lost"), "%.1f" % (float(totals.lost_wave_sum) / totals.lost), ""])
	if totals.kill_runs > 0:
		rows.append(
			[
				RH_TXT.t("run_history.kills_2"),
				RH_FIGURES.qfg_int(totals.kills / totals.kill_runs),
				RH_TXT.t("run_history.per_run")
			]
		)
	if totals.material_players > 0:
		rows.append(
			[
				RH_TXT.t("run_history.materials_heading"),
				RH_FIGURES.qfg_int(totals.materials / totals.material_players),
				RH_TXT.t("run_history.per_player")
			]
		)
	if totals.damage_players > 0:
		rows.append(
			[
				RH_TXT.t("run_history.damage_heading"),
				RH_FIGURES.qfg_int(totals.damage / totals.damage_players),
				RH_TXT.t("run_history.per_player")
			]
		)
	if totals.healing_players > 0:
		rows.append(
			[
				RH_TXT.t("run_history.healed_heading"),
				RH_FIGURES.qfg_int(totals.healing / totals.healing_players),
				RH_TXT.t("run_history.per_player")
			]
		)
	if totals.spent_all > 0:
		var rerolls: int = totals.reroll_shop + totals.reroll_level
		rows.append(
			[
				RH_TXT.t("run_history.rerolls"),
				"%d%%" % int(round(100.0 * rerolls / totals.spent_all)),
				(
					RH_TXT.t("run_history.of_spent_shop_pct")
					% [
						int(round(100.0 * totals.reroll_shop / totals.spent_all)),
						int(round(100.0 * totals.reroll_level / totals.spent_all))
					]
				)
			]
		)
	return _rhv_pairs_panel("Averages", rows)


# Endless runs on their own: whole runs, past wave 20 too.
func _rhv_endless_panel(totals: Dictionary) -> Control:
	var rows := []
	var runs: int = totals.endless
	rows.append([RH_TXT.t("run_history.runs"), RH_FIGURES.qfg_int(runs), ""])
	rows.append([RH_TXT.t("run_history.average_wave"), "%.1f" % (float(totals.endless_waves) / max(1, runs)), ""])
	var records: Dictionary = totals.endless_records
	for entry in [
		["best_wave", RH_TXT.t("run_history.best_wave")],
		["longest_run", RH_TXT.t("run_history.longest_run")],
		["most_kills", RH_TXT.t("run_history.most_kills")],
		["most_damage", RH_TXT.t("run_history.most_damage")],
	]:
		if records.has(entry[0]):
			var record: Dictionary = records[entry[0]]
			var value: String = (
				RH_TOTALS.rh_time_text(record.value)
				if entry[0] == "longest_run"
				else RH_FIGURES.qfg_int(record.value)
			)
			rows.append([entry[1], value, "%s, %s" % [record.who, str(record.date).left(10)]])
	return _rhv_pairs_panel("Endless", rows, true)


# How many of the runs kept a figure ("N of M runs"), "" when all did.
static func _rhv_of_runs(some: int, runs: int) -> String:
	return (
		""
		if some >= runs
		else RH_TXT.t("run_history.of_runs") % [RH_FIGURES.qfg_int(some), RH_FIGURES.qfg_int(runs)]
	)


# Notes are cut at the panel's edge, or with wrap_notes (Records, whose
# notes name characters) wrapped onto a second line, so a long note never
# widens the page.
func _rhv_pairs_panel(heading: String, rows: Array, wrap_notes := false) -> Control:
	var panel := PanelContainer.new()
	panel.name = RH_TOTALS.rh_node_name(heading)
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.add_stylebox_override("panel", RH_TOTALS.rh_panel_style(rhv_screen))
	var box := VBoxContainer.new()
	box.add_constant_override("separation", 8)
	panel.add_child(box)
	box.add_child(RH_STYLE.rhs_title(rhv_screen, RH_TOTALS.rh_heading_text(heading), rhv_screen._rh_font))
	if rows.empty():
		box.add_child(rhv_screen._rh_label(RH_TXT.t(rhv_screen.RH_NOT_KEPT_TEXT), rhv_screen.RH_GRAY))
		return panel
	var table := GridContainer.new()
	table.name = "Table"
	table.columns = 3
	table.add_constant_override("hseparation", 18)
	box.add_child(table)
	for row in rows:
		var name_label: Label = rhv_screen._rh_label(row[0], rhv_screen.RH_GRAY, false)
		table.add_child(name_label)
		var value: Label = rhv_screen._rh_label(row[1], Color.white, false)
		value.align = Label.ALIGN_RIGHT
		table.add_child(value)
		var note: Label = rhv_screen._rh_label(row[2], rhv_screen.RH_GRAY, false)
		note.size_flags_horizontal = SIZE_EXPAND_FILL
		note.autowrap = wrap_notes
		note.clip_text = not wrap_notes
		if rhv_screen._rh_tiny_font != null:
			note.add_font_override("font", rhv_screen._rh_tiny_font)
		table.add_child(note)
	return panel
