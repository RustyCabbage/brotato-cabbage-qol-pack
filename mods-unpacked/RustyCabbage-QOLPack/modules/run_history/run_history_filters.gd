extends VBoxContainer

# run_history: the character, danger and solo / co-op filters between All
# runs and the run list. They narrow the list and All runs alike (run_history_screen.gd
# rh_apply_filter; the choice lasts the session). The character filter opens a
# grid picker: one entry per character played runs past a single column.

const RH_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const RH_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_store.gd")
const RH_INDEX := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_index.gd")
const RH_TOTALS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_stats.gd")
const RH_STYLE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_style.gd")
const RH_POPUP_STYLE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/popup_style.gd")
const RH_MENU_BUTTON := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/menu_button.gd")
const RH_QSV := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/saved_value.gd")
const RH_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const RH_KEYS := ["character", "danger", "mode"]

var rhf_screen = null  # run_history_screen.gd
# Runs per character id and per danger, so a delete need not read them all.
var _rhf_characters := {}
var _rhf_dangers := {}


func rhf_build(screen: Control) -> void:
	rhf_screen = screen
	name = "QolRunHistoryFilters"
	add_constant_override("separation", 8)
	var second := RH_STYLE.rhs_row(8)
	screen.rh_filter_buttons = []
	for key in RH_KEYS:
		var button := OptionButton.new()
		button.name = "Filter_" + key
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.clip_text = true
		RH_STYLE.rhs_button(button, screen._rh_small_font, 12, 6)
		button.connect("item_selected", self, "_rhf_on_filter", [key, button])
		RH_MENU_BUTTON.qmb_hover_focus(button)
		# The game's popup panel lets the list behind show through.
		RH_POPUP_STYLE.qps_style_list(button)
		if key == "character":
			button.connect("pressed", self, "_rhf_open_picker", [key, button])
			add_child(button)
			add_child(second)
		else:
			second.add_child(button)
		screen.rh_filter_buttons.append(button)


# Fills the choices from the runs (characters most played first, dangers
# lowest first). A filter no run matches any more goes back to all; returns
# true when one did.
func rhf_fill(runs: Array) -> bool:
	_rhf_characters = {}
	_rhf_dangers = {}
	for row in runs:
		var run := rhf_facts(row)
		var danger: int = RH_QSV.qsv_int(run.get("danger", 0))
		_rhf_dangers[danger] = _rhf_dangers.get(danger, 0) + 1
		for id in _rhf_ids(run):
			_rhf_characters[id] = _rhf_characters.get(id, 0) + 1
	var characters := {}  # id -> [name, runs, runs, id]
	for id in _rhf_characters:
		characters[id] = [RH_STORE.rh_name_of(id), _rhf_characters[id], 0, id]
	var ordered: Array = characters.values()
	ordered.sort_custom(RH_TOTALS.RhOrder.new(), "rh_more_runs")
	var lists := [[[RH_TXT.t("run_history.all_characters"), ""]], [[RH_TXT.t("run_history.all_dangers"), -1]]]
	for entry in ordered:
		lists[0].append([entry[0], entry[3]])
	var levels: Array = _rhf_dangers.keys()
	levels.sort()
	for danger in levels:
		lists[1].append([RH_STORE.rh_danger_text(danger), danger])
	lists.append(
		[
			[RH_TXT.t("run_history.solo_and_co_op"), RH_TOTALS.RH_MODE_ALL],
			[RH_TXT.t("run_history.solo"), RH_TOTALS.RH_MODE_SOLO],
			[RH_TXT.t("run_history.co_op"), RH_TOTALS.RH_MODE_COOP],
		]
	)
	var reset := false
	for i in RH_KEYS.size():
		var button: OptionButton = rhf_screen.rh_filter_buttons[i]
		button.clear()
		var chosen := 0
		for j in lists[i].size():
			button.add_item(lists[i][j][0], j)
			button.set_item_metadata(j, lists[i][j][1])
			if lists[i][j][1] == rhf_screen.rh_filter.get(RH_KEYS[i]):
				chosen = j
		button.select(chosen)
		if rhf_screen.rh_filter[RH_KEYS[i]] != lists[i][chosen][1]:
			rhf_screen.rh_filter[RH_KEYS[i]] = lists[i][chosen][1]
			reset = true
	return reset


# A run leaves the history: true when it was the last of a character or a
# danger, so the choices must be filled again.
func rhf_forget(row: Dictionary) -> bool:
	var run := rhf_facts(row)
	var danger: int = RH_QSV.qsv_int(run.get("danger", 0))
	_rhf_dangers[danger] = _rhf_dangers.get(danger, 0) - 1
	var emptied: bool = _rhf_dangers[danger] <= 0
	for id in _rhf_ids(run):
		_rhf_characters[id] = _rhf_characters.get(id, 0) - 1
		emptied = emptied or _rhf_characters[id] <= 0
	return emptied


# The run's characters, each once.
static func _rhf_ids(run: Dictionary) -> Array:
	var ids := []
	for player in run.players:
		var id: String = player.character
		if id != "" and not id in ids:
			ids.append(id)
	return ids


# Focus links of All runs, the filters, the first row and the header buttons.
func rhf_link_focus() -> void:
	var screen: Control = rhf_screen
	var stats: Control = screen.rh_stats_button
	var back: Control = screen.rh_back_button
	var delete: Control = screen.rh_delete_button
	var character: Control = screen.rh_filter_buttons[0]
	var danger: Control = screen.rh_filter_buttons[1]
	var mode: Control = screen.rh_filter_buttons[2]
	var list: Control = screen.rh_list
	var first: Control = list.get_child(0) if list.get_child_count() > 0 else null
	var shown: bool = delete.visible and screen.rh_selected >= 0
	stats.focus_neighbour_top = back.get_path()
	stats.focus_neighbour_bottom = character.get_path()
	character.focus_neighbour_top = stats.get_path()
	character.focus_neighbour_bottom = danger.get_path()
	for button in [danger, mode]:
		button.focus_neighbour_top = character.get_path()
		button.focus_neighbour_bottom = first.get_path() if first != null else button.get_path()
	danger.focus_neighbour_right = mode.get_path()
	mode.focus_neighbour_left = danger.get_path()
	if first != null:
		first.focus_neighbour_top = danger.get_path()
	back.focus_neighbour_left = delete.get_path() if shown else NodePath()
	back.focus_neighbour_bottom = delete.get_path() if shown else stats.get_path()


# The part of a row the filters read, without decoding the whole row.
static func rhf_facts(row: Dictionary) -> Dictionary:
	var out := {"players": []}
	var record = row.get(RH_INDEX.RH_Z)
	if row.has("players") or not RH_INDEX.rh_is_record(record):
		for key in ["coop", "danger"]:
			if row.get(key) != null:
				out[key] = row[key]
		var players = row.get("players")
		for player in players if players is Array else []:
			if player is Dictionary:
				out.players.append({"character": str(player.get("character", ""))})
		return out
	for key in ["coop", "danger"]:
		var at: int = RH_INDEX.RH_ROW_RUN.find(key)
		if at < record[1].size() and record[1][at] != null:
			out[key] = record[1][at]
	for packed in record[2]:
		if packed is Array and not packed.empty():
			var id: int = packed[0] if packed[0] is int else -1
			out.players.append({"character": str(row.ids[id]) if id >= 0 and id < row.ids.size() else ""})
	return out


# The rows that pass the filter.
static func rhf_matching(runs: Array, filter: Dictionary) -> Array:
	if filter.character == "" and filter.danger < 0 and filter.mode == RH_TOTALS.RH_MODE_ALL:
		return runs.duplicate()
	var out := []
	for row in runs:
		if RH_TOTALS.rh_matches(rhf_facts(row), filter):
			out.append(row)
	return out


# A panel of the filter's choices in as many columns as it takes to fit the
# screen, under the button (moved up when it would run past the bottom).
# Kept as the button's "rh_picker" meta so Cancel can close it
# (run_history_screen.gd).
func _rhf_open_picker(key: String, button: OptionButton) -> void:
	button.get_popup().hide()
	var picker: PopupPanel = button.get_meta("rh_picker") if button.has_meta("rh_picker") else null
	if picker == null or not is_instance_valid(picker):
		picker = PopupPanel.new()
		picker.name = "QolRunHistoryPicker_" + key
		picker.add_stylebox_override("panel", RH_POPUP_STYLE.qps_panel())
		# On the screen: inside a box of its own it was laid out with it.
		rhf_screen.add_child(picker)
		button.set_meta("rh_picker", picker)
	for child in picker.get_children():
		picker.remove_child(child)  # qol-own-node
		child.queue_free()
	var view: Vector2 = get_viewport_rect().size
	var count: int = button.get_item_count()
	# Row height from a real cell: the game's button theme adds margins.
	var probe: Button = _rhf_picker_cell(button.get_item_text(0), false)
	var row_height: float = max(1.0, probe.get_combined_minimum_size().y)
	probe.free()
	var rows: int = int(max(1, floor((view.y - 80.0) / row_height)))
	var grid := GridContainer.new()
	grid.name = "Choices"
	grid.columns = int(ceil(float(count) / rows))
	grid.add_constant_override("hseparation", 6)
	grid.add_constant_override("vseparation", 0)
	picker.add_child(grid)
	# Fill down each column first, as the list did.
	var per_column: int = int(ceil(float(count) / grid.columns))
	var chosen_cell: Button = null
	for row in per_column:
		for column in grid.columns:
			var index: int = column * per_column + row
			if index >= count:
				var gap := Control.new()
				gap.mouse_filter = MOUSE_FILTER_IGNORE
				grid.add_child(gap)
				continue
			var cell: Button = _rhf_picker_cell(button.get_item_text(index), index == button.selected)
			cell.name = "Choice%d" % index
			cell.connect("pressed", self, "_rhf_on_pick", [index, key, button, picker])
			grid.add_child(cell)
			if index == button.selected:
				chosen_cell = cell
	var size: Vector2 = picker.get_combined_minimum_size()
	var at: Vector2 = button.rect_global_position + Vector2(0, button.rect_size.y)
	at.x = clamp(at.x, 0.0, max(0.0, view.x - size.x))
	at.y = clamp(at.y, 0.0, max(0.0, view.y - size.y))
	picker.popup(Rect2(at, size))
	if chosen_cell != null:
		chosen_cell.grab_focus()


# One choice of the picker: no button frame, a light bar on hover and focus,
# the chosen one in white.
func _rhf_picker_cell(text: String, chosen: bool) -> Button:
	var cell: Button = rhf_screen.rh_make_button(text)
	cell.align = Button.ALIGN_LEFT
	cell.focus_mode = FOCUS_ALL
	if rhf_screen._rh_small_font != null:
		cell.add_font_override("font", rhf_screen._rh_small_font)
	var line := StyleBoxFlat.new()
	line.bg_color = RH_PALETTE.QPL_HIGHLIGHT
	line.set_corner_radius_all(4)
	var empty := StyleBoxEmpty.new()
	for style in [line, empty]:
		style.set_default_margin(MARGIN_LEFT, 8)
		style.set_default_margin(MARGIN_RIGHT, 8)
		style.set_default_margin(MARGIN_TOP, 2)
		style.set_default_margin(MARGIN_BOTTOM, 2)
	for state in ["normal", "pressed", "disabled"]:
		cell.add_stylebox_override(state, empty)
	cell.add_stylebox_override("hover", line)
	cell.add_stylebox_override("focus", line)
	cell.add_color_override("font_color", Color.white if chosen else rhf_screen.RH_GRAY)
	for state in ["font_color_hover", "font_color_focus", "font_color_pressed"]:
		cell.add_color_override(state, Color.white)
	return cell


func _rhf_on_pick(index: int, key: String, button: OptionButton, picker: PopupPanel) -> void:
	picker.hide()
	button.select(index)
	_rhf_on_filter(index, key, button)
	button.grab_focus()


func _rhf_on_filter(index: int, key: String, button: OptionButton) -> void:
	rhf_screen.rh_filter[key] = button.get_item_metadata(index)
	rhf_screen.rh_remember_session()
	rhf_screen.rh_apply_filter()
