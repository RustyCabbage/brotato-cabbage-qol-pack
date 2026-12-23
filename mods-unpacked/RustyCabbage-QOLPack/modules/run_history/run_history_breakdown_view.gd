extends Reference

# run_history: a saved run's damage, healing and materials by source, as the
# end-of-run Run tab listed them (player "sources", run_history_store.gd),
# three columns side by side under each player's stats; and the shorter
# "Top damage" line of runs saved before sources were kept.

const RH_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const RH_QSV := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/saved_value.gd")
const RH_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_store.gd")
const RH_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const RH_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const RH_BREAKDOWN := "res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/wave_breakdown.gd"
const RH_LIST := "res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_breakdown_tab/wave_list.gd"
# Weapon material rows merged as the Run tab merges them (option
# wave_material_counter_weapons).
const RH_MATERIALS := "res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_material_counter/material_panel.gd"
# [kind, node name, colour, heading text key]
const RH_COLUMNS := [
	["damage", "Damage", Color.white, "run_history.damage_heading"],
	["heal", "Healed", RH_PALETTE.QPL_GOOD, "run_history.healed_heading"],
	["material", "Materials", RH_PALETTE.QPL_GOLD, "run_history.materials_heading"],
]


# The columns, or null when the run kept no sources for this player.
static func rh_breakdown(player: Dictionary, heading_font: Font) -> Control:
	var saved: Dictionary = RH_QSV.qsv_dict(player.get("sources"))
	if saved.empty() or not ResourceLoader.exists(RH_BREAKDOWN) or not ResourceLoader.exists(RH_LIST):
		return null
	var breakdown = load(RH_BREAKDOWN)
	var list = load(RH_LIST)
	var columns := HBoxContainer.new()
	columns.name = "QolRunHistoryBreakdown"
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_constant_override("separation", 16)
	for column in RH_COLUMNS:
		var figures := []
		for figure in RH_QSV.qsv_array(saved.get(column[0])):
			if figure is Array and figure.size() >= 3:
				figures.append([str(figure[0]), RH_QSV.qsv_int(figure[1]), RH_QSV.qsv_int(figure[2], 1), true])
		var read = breakdown.wdc_sources_of(figures, column[0]) if not figures.empty() else null
		if read == null:
			continue
		var box := VBoxContainer.new()
		box.name = str(column[1])
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_constant_override("separation", 4)
		var title := Label.new()
		title.text = RH_TXT.t(column[3])
		title.add_color_override("font_color", column[2])
		if heading_font != null:
			title.add_font_override("font", heading_font)
		box.add_child(title)
		var field: String = breakdown.WDC_AMOUNT.get(column[0], "")
		var rows: Array = read.sources
		if column[0] == "material" and ResourceLoader.exists(RH_MATERIALS):
			rows = load(RH_MATERIALS).wmc_merge_weapons(rows, field)
		for source in rows:
			box.add_child(list.wbt_source_row(source, int(source[field]), int(read.total), false))
		columns.add_child(box)
	if columns.get_child_count() == 0:
		columns.free()
		return null
	return columns


# "Top damage: Knife 1200, ..." of runs saved before sources were kept, or "".
static func rh_top_damage_text(player: Dictionary) -> String:
	# Runs saved before the run figures combined a weapon's tiers can list a
	# weapon once per tier: rows of the same name are added together.
	var top_names := []
	var top_amounts := {}
	for source in RH_QSV.qsv_array(player.get("top_damage")):
		if source is Array and source.size() >= 2:
			var source_name: String = RH_STORE.rh_name_of(str(source[0]))
			if not top_amounts.has(source_name):
				top_names.append(source_name)
				top_amounts[source_name] = 0
			top_amounts[source_name] += RH_QSV.qsv_int(source[1])
	# Largest first again after adding (insertion sort; five rows at most).
	for i in range(1, top_names.size()):
		var j: int = i
		while j > 0 and top_amounts[top_names[j]] > top_amounts[top_names[j - 1]]:
			var swap: String = top_names[j]
			top_names[j] = top_names[j - 1]
			top_names[j - 1] = swap
			j -= 1
	var top := []
	for source_name in top_names:
		top.append("%s %s" % [source_name, RH_FIGURES.qfg_int(top_amounts[source_name])])
	return "" if top.empty() else RH_TXT.t("run_history.top_damage") + PoolStringArray(top).join(", ")
