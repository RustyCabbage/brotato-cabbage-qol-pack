extends Reference

# Text of one run's details on the Run History screen: the facts under the
# result, the reroll spending and the lost wave's hazards. Run time, kills and
# materials show only for runs saved with them (run_clock.gd, the wave
# counters); a figure the run did not keep is left out.

const RH_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const RH_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_store.gd")
const RH_QSV := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/saved_value.gd")
const RH_TOTALS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_stats.gd")
const RH_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")

# The game's timeline icon for each saved hazard key (ui_timeline.gd).
const RH_HAZARD_ICONS := {
	"elite": "icon_elite",
	"horde": "icon_horde",
	"fog": "icon_fog_of_war",
	"projectiles": "icon_bullet_hell",
	"boss": "icon_boss",
	"two_bosses": "icon_two_bosses",
}


static func rh_summary_parts(run: Dictionary) -> Array:
	var parts := [
		str(run.get("date", "")),
		RH_STORE.rh_zone_name(RH_QSV.qsv_int(run.get("zone", 0))),
		RH_STORE.rh_danger_text(RH_QSV.qsv_int(run.get("danger", 0))),
		(
			RH_TXT.t("run_history.co_op_p") % RH_QSV.qsv_array(run.get("players")).size()
			if run.get("coop", false)
			else RH_TXT.t("run_history.solo")
		),
	]
	var retries := RH_QSV.qsv_int(run.get("retries", 0))
	if retries > 0:
		parts.append(
			(RH_TXT.t("run_history.wave_retr_one") if retries == 1 else RH_TXT.t("run_history.wave_retr")) % retries
		)
	if RH_QSV.qsv_is_num(run.get("seconds")):
		parts.append(RH_TXT.t("run_history.run_time") + RH_TOTALS.rh_time_text(int(run.seconds)))
	if RH_QSV.qsv_is_num(run.get("kills")):
		parts.append(RH_TXT.t("run_history.kills") % RH_FIGURES.qfg_int(run.kills))
	return parts


# The lost wave's hazard keys; [] for a plain wave or a run saved without.
static func rh_hazard_keys(run: Dictionary) -> Array:
	var keys := []
	for key in RH_QSV.qsv_array(run.get("hazards")):
		if RH_STORE.RH_HAZARD_NAMES.has(str(key)):
			keys.append(str(key))
	return keys


# label, then for each entry [key, count] the hazard's game icon (named on
# hover) and the count when it is 0 or more. A key with no icon ("plain")
# shows its name instead. Returns label alone when entries is empty.
static func rh_hazard_row(label: Label, entries: Array) -> Control:
	if entries.empty():
		return label
	var row := HBoxContainer.new()
	row.add_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_horizontal = 0
	label.autowrap = false
	row.add_child(label)
	var size: float = round(label.get_font("font").get_height() * 1.3)
	for entry in entries:
		var key := str(entry[0])
		var name: String = RH_TXT.t(RH_STORE.RH_HAZARD_NAMES.get(key, "run_history.plain_wave"))
		var icon: Texture = null
		if RH_HAZARD_ICONS.has(key):
			icon = ItemService.get_icon(Keys.generate_hash(RH_HAZARD_ICONS[key]))
		var text := "" if entry[1] < 0 else str(entry[1])
		if icon != null:
			var rect := TextureRect.new()
			rect.name = "QolHazard_" + key
			rect.texture = icon
			rect.expand = true
			rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			rect.rect_min_size = Vector2(size, size)
			rect.hint_tooltip = name
			# The game draws this icon red through a shader (ui_timeline.gd,
			# killed_by_container.gd); the texture alone is gray.
			if key == "projectiles":
				rect.material = UIService.projectile_material
			rect.mouse_filter = Control.MOUSE_FILTER_PASS
			row.add_child(rect)
		else:
			text = name + (" " + text if text != "" else "")
		if text != "":
			var count: Label = label.duplicate()
			count.text = text + "   "
			row.add_child(count)
	return row


# [rerolls spent, "23% of spent\nshop 300 · level-up 112"], or [] when the
# run kept no spending or nothing was spent.
static func rh_spent_figures(player: Dictionary) -> Array:
	var spent: Array = RH_QSV.qsv_array(player.get("spent"))
	if spent.size() < 3:
		return []
	var shop := RH_QSV.qsv_int(spent[0])
	var level := RH_QSV.qsv_int(spent[1])
	var all: int = shop + level + RH_QSV.qsv_int(spent[2])
	if all <= 0:
		return []
	var note: String = (
		RH_TXT.t("run_history.pct_of_spent_split")
		% [int(round(100.0 * (shop + level) / all)), RH_FIGURES.qfg_int(shop), RH_FIGURES.qfg_int(level)]
	)
	return [RH_FIGURES.qfg_int(shop + level), note]
