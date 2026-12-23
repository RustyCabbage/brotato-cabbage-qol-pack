extends Control

# run_history: the screen opened by the title menu's "Run History" button.
# Left: one button per saved run, newest first. Right: All runs when the
# screen opens, else the selected run's details, one column per player (two
# columns in co-op), and a Delete button held until its bar fills (with the
# game's hold option off: pressed twice).
# Back or ui_cancel closes it ("closed"). Built in code, under the title
# screen's theme. The list follows focus (run_history_list_scroll.gd); the
# shoulder buttons and the mouse wheel scroll the details. Rows have two lines
# (date and result, then characters, smaller when too wide). Weapon and
# item slots take focus and show the tooltip saved at the end of the run
# (rh_tip_of; older runs: name and marks). The "All runs" button above
# the list shows figures across every saved run instead (run_history_stats.gd):
# filters by character, danger and solo / co-op; runs won and lost, a line per
# danger, records and totals, then tables by character, the weapons and items
# used most and the waves runs were lost on, each sorted by a header press.

signal closed

const RH_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const RH_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_store.gd")
const RH_INDEX := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_index.gd")
const RH_OPEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_open.gd")
const RH_SCROLL_GUARD := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/scroll_guard.gd")
const RH_QSV := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/saved_value.gd")
const RH_TOTALS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_stats.gd")
const RH_TOTALS_VIEW := preload(
	"res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_totals_view.gd"
)
const RH_LIST_SCROLL := preload(
	"res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_list_scroll.gd"
)
const RH_DETAIL_TEXT := preload(
	"res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_detail_text.gd"
)
const RH_BREAKDOWN_VIEW := preload(
	"res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_breakdown_view.gd"
)
const RH_HOLD := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_hold.gd")
const RH_DETAIL_VIEW := preload(
	"res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_detail_view.gd"
)
const RH_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const RH_MENU_BUTTON := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/menu_button.gd")
const RH_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const RH_FILTERS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_filters.gd")
const RH_ROW := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_row.gd")
const RH_STYLE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_style.gd")
const RH_STATS_TEXT := "run_history.all_runs_statistics"
const RH_FONT := "res://resources/fonts/actual/base/font_22.tres"
const RH_SMALL_FONT := "res://resources/fonts/actual/base/font_smallest_text.tres"
const RH_TINY_FONT := "res://resources/fonts/actual/base/font_very_smallest_text.tres"
const RH_COUNT_FONT := "res://resources/fonts/actual/base/font_26_outline.tres"
const RH_COUNT_SIZE := 16
const RH_TITLE_FONT := "res://resources/fonts/actual/base/font_40_outline.tres"
const RH_BACKGROUND := RH_PALETTE.QPL_SCREEN_BACK
const RH_PANEL := RH_PALETTE.QPL_PANEL
const RH_GRAY := RH_PALETTE.QPL_INFO_COLOR
const RH_WON := RH_PALETTE.QPL_GOOD
const RH_LOST := RH_PALETTE.QPL_BAD
const RH_ELEMENT_SCENE := "res://items/global/inventory_element.tscn"
const RH_CURSED := RH_PALETTE.QPL_CURSED
const RH_LIST_WIDTH := 480.0
const RH_ICON := 56.0
const RH_SCROLL_STEP := 240
const RH_DELETE_TEXT := "run_history.delete_run"
const RH_CONFIRM_TEXT := "run_history.press_again"
const RH_HOLD_TEXT := "run_history.hold_to_delete"
const RH_TIP_WIDTH := 440.0
const RH_TIP_GAP := 8.0
# A figure or tooltip the run did not keep (saved before it was kept, or not
# kept for the whole run).
const RH_NOT_KEPT_TEXT := "run_history.not_kept"
# Run list rows built at a time; rows from the last built one that start the next batch.
const RH_ROW_BATCH := 40
const RH_ROW_AHEAD := 10
const RH_EMPTY_TEXT := "run_history.no_runs_yet"
# The history could not be read: said so, never shown as no runs.
const RH_BUSY_TEXT := "run_history.history_busy"
const RH_REBUILT_TEXT := "run_history.history_rebuilt"
const RH_UPDATING_TEXT := "run_history.updating"
const RH_RUN_BUSY_TEXT := "run_history.run_busy"
const RH_RUN_BAD_TEXT := "run_history.run_unreadable"
const RH_RUN_GONE_TEXT := "run_history.run_gone"
# Opening the history: the first piece may take this long before the screen
# says it is busy, then a piece per frame.
const RH_OPEN_FIRST_USEC := 30000
const RH_OPEN_FRAME_USEC := 12000
# All runs over more runs than this is worked out a piece per frame (the list
# shows at once; "Adding up runs..." until the figures are ready).
const RH_TOTALS_STEP_MIN := 400
const RH_TOTALS_CHUNK := 25
const RH_TOTALS_TEXT := "run_history.adding_up"
# The All runs filters and table sorts, kept for the session (Engine meta).
const RH_SESSION_META := "qol_rh_session"

var rh_runs := []  # rows the filters pass (run_history_index.gd), newest first
var rh_all := []  # every row of the save profile
var rh_filters = null  # run_history_filters.gd
var rh_selected := -1
var rh_list: VBoxContainer = null
var rh_detail: VBoxContainer = null
var rh_detail_scroll: ScrollContainer = null
var rh_list_scroll: ScrollContainer = null
var rh_delete_button: Button = null
var rh_back_button: Button = null
var rh_count_label: Label = null
var rh_status_label: Label = null
var rh_tip: PanelContainer = null
var rh_stats_button: Button = null
var rh_stats_shown := false
# A game menu button the screen's buttons copy (main_menu.gd gives the Codex
# button), for the game's sounds and hover focus; null builds plain buttons.
var rh_button_template = null
# All runs view (run_history_totals_view.gd): the chosen filter
# (run_history_stats.gd rh_filter, the character by id), each table's sort
# ({heading: [column, descending]}) and the filter buttons. The filter and
# sorts last the session (RH_SESSION_META).
var rh_filter := {"character": "", "danger": -1, "mode": 0}
var rh_sort := {}
var rh_filter_buttons := []
var rh_delete_bar = null  # run_history_hold.gd
var _rh_totals = null  # rh_totals of rh_runs, worked out once per reload
# All runs being worked out a piece per frame: {"acc", "at"}, else null.
var _rh_totals_job = null
# Each filter's figures while the screen is open, by to_json(filter).
var _rh_totals_by_filter := {}
var _rh_list_cancel := false
# A ui_cancel press this screen saw: only its release closes the screen, not
# the release of an Esc the game's bug report box closed on (that box takes
# the press first).
var _rh_cancel_down := false
var _rh_confirming := false
var _rh_font: Font = null
var _rh_small_font: Font = null
var _rh_tiny_font: Font = null
var _rh_count_font: Font = null
var _rh_big_font: Font = null
# The slot under the mouse, the slot whose tooltip is shown.
var _rh_hovered: Control = null
var _rh_tip_for: Control = null
# True after mouse input, false after keys or a controller: the mouse shows
# the hovered slot's tooltip, the others the focused slot's.
var _rh_mouse_mode := true
var _rh_fit_pending := false
# The open under way (run_history_index.gd rh_open_begin), or null.
var _rh_job = null
# The selected row and the run its details show (-1 for none); details
# follow focus on the first idle frame after it settles.
var _rh_selected_row: Button = null
var _rh_detail_for := -1
var _rh_detail_due := -1
var _rh_row_serial := 0


func rh_build() -> void:
	name = "QolRunHistory"
	anchor_right = 1.0
	anchor_bottom = 1.0
	mouse_filter = MOUSE_FILTER_STOP
	_rh_font = _rh_load_font(RH_FONT)
	_rh_small_font = _rh_load_font(RH_SMALL_FONT)
	_rh_tiny_font = _rh_load_font(RH_TINY_FONT)
	var count_font = _rh_load_font(RH_COUNT_FONT)
	if count_font is DynamicFont:
		_rh_count_font = count_font.duplicate()
		_rh_count_font.size = RH_COUNT_SIZE
	_rh_big_font = count_font
	_rh_recall_session()

	var background := ColorRect.new()
	background.color = RH_BACKGROUND
	background.anchor_right = 1.0
	background.anchor_bottom = 1.0
	background.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(background)

	var margin := MarginContainer.new()
	margin.anchor_right = 1.0
	margin.anchor_bottom = 1.0
	for side in ["left", "right", "top", "bottom"]:
		margin.add_constant_override("margin_" + side, 40)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_constant_override("separation", 20)
	margin.add_child(column)

	var header := HBoxContainer.new()
	header.add_constant_override("separation", 30)
	column.add_child(header)
	var title := Label.new()
	title.text = RH_TXT.t("run_history.run_history")
	var title_font = _rh_load_font(RH_TITLE_FONT)
	if title_font != null:
		title.add_font_override("font", title_font)
	header.add_child(title)
	rh_count_label = _rh_label("", RH_GRAY)
	rh_count_label.size_flags_horizontal = SIZE_EXPAND_FILL
	rh_count_label.size_flags_vertical = SIZE_SHRINK_CENTER
	header.add_child(rh_count_label)
	rh_back_button = rh_make_button(RH_TXT.t("run_history.back"))
	rh_back_button.name = "QolRunHistoryBack"
	rh_back_button.rect_min_size = Vector2(180, 0)
	RH_STYLE.rhs_button(rh_back_button, _rh_font, 24, 10)
	rh_back_button.connect("pressed", self, "rh_close")
	rh_back_button.connect("focus_entered", self, "_rh_scroll_top")
	rh_delete_button = rh_make_button()
	rh_delete_button.name = "QolRunHistoryDelete"
	rh_delete_button.rect_min_size = Vector2(260, 0)
	RH_STYLE.rhs_button(rh_delete_button, _rh_font, 24, 10)
	rh_delete_button.connect("pressed", self, "rh_on_delete_pressed")
	rh_delete_button.connect("focus_exited", self, "_rh_cancel_confirm")
	rh_delete_button.connect("focus_entered", self, "_rh_scroll_top")
	header.add_child(rh_delete_button)
	header.add_child(rh_back_button)
	# The history could not be read, or was rebuilt: one line under the title.
	rh_status_label = _rh_label("", RH_LOST)
	rh_status_label.name = "QolRunHistoryStatus"
	rh_status_label.hide()
	column.add_child(rh_status_label)

	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_constant_override("separation", 30)
	column.add_child(body)

	var left := VBoxContainer.new()
	left.rect_min_size = Vector2(RH_LIST_WIDTH, 0)
	left.add_constant_override("separation", 10)
	body.add_child(left)
	rh_stats_button = rh_make_button(RH_TXT.t(RH_STATS_TEXT))
	rh_stats_button.name = "QolRunHistoryStats"
	rh_stats_button.toggle_mode = true
	RH_STYLE.rhs_button(rh_stats_button, _rh_font, 14, 10)
	rh_stats_button.connect("pressed", self, "rh_show_stats")
	rh_stats_button.connect("focus_entered", self, "rh_show_stats")
	rh_stats_button.connect("focus_entered", self, "_rh_scroll_top")
	left.add_child(rh_stats_button)
	rh_filters = RH_FILTERS.new()
	left.add_child(rh_filters)
	rh_filters.rhf_build(self)
	rh_list_scroll = RH_LIST_SCROLL.new()
	var list_scroll := rh_list_scroll
	left.add_child(list_scroll)
	list_scroll.get_v_scrollbar().connect("value_changed", self, "_rh_on_list_scrolled")
	rh_list = VBoxContainer.new()
	rh_list.name = "QolRunHistoryList"
	rh_list.size_flags_horizontal = SIZE_EXPAND_FILL
	rh_list.add_constant_override("separation", 6)
	list_scroll.add_child(rh_list)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_constant_override("separation", 12)
	body.add_child(right)
	rh_delete_bar = RH_HOLD.new()
	rh_delete_bar.rh_attach(rh_delete_button)
	rh_delete_bar.connect("rh_filled", self, "rh_delete_selected")
	rh_delete_button.text = _rh_delete_text()
	rh_delete_button.hide()
	rh_detail_scroll = ScrollContainer.new()
	rh_detail_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	rh_detail_scroll.scroll_horizontal_enabled = false
	rh_detail_scroll.follow_focus = true
	rh_detail_scroll.get_v_scrollbar().connect("value_changed", self, "_rh_on_scrolled")
	right.add_child(rh_detail_scroll)
	rh_detail = VBoxContainer.new()
	rh_detail.name = "QolRunHistoryDetail"
	rh_detail.size_flags_horizontal = SIZE_EXPAND_FILL
	rh_detail.add_constant_override("separation", 14)
	rh_detail_scroll.add_child(rh_detail)
	# Wrapped lines: the guard stops a bar that shows and hides forever.
	RH_SCROLL_GUARD.qsg_guard(list_scroll)
	RH_SCROLL_GUARD.qsg_guard(rh_detail_scroll)

	# Above everything else, outside the scroll boxes.
	rh_tip = PanelContainer.new()
	rh_tip.name = "QolRunHistoryTip"
	rh_tip.mouse_filter = MOUSE_FILTER_IGNORE
	rh_tip.hide()
	rh_tip.connect("minimum_size_changed", self, "_rh_fit_tip_later")
	add_child(rh_tip)

	# The history opens in pieces: a long first open (moving the earlier
	# list, a rebuilt index) says so on the screen instead of freezing it.
	_rh_job = RH_OPEN.rh_open_begin()
	if RH_OPEN.rh_open_step(_rh_job, RH_OPEN_FIRST_USEC):
		_rh_opened(-1)
	else:
		_rh_show_updating()
	set_process(true)


# A button with the game's menu sounds and hover focus (shared/menu_button.gd).
func rh_make_button(text := "") -> Button:
	return RH_MENU_BUTTON.qmb_button(rh_button_template, text)


# True while the history is still being opened.
func rh_loading() -> bool:
	return _rh_job != null


func _process(_delta: float) -> void:
	if _rh_job != null:
		if RH_OPEN.rh_open_step(_rh_job, RH_OPEN_FRAME_USEC):
			_rh_opened(-1)
		elif _rh_job.updating:
			_rh_show_updating()
	if _rh_totals_job != null:
		_rh_totals_step()
	if _rh_detail_due >= 0 and Engine.get_idle_frames() >= _rh_detail_due:
		_rh_detail_due = -1
		if rh_selected >= 0 and rh_selected != _rh_detail_for:
			_rh_build_detail(rh_selected)


func _rh_show_updating() -> void:
	if rh_detail.has_node("QolRunHistoryUpdating"):
		return
	rh_count_label.text = RH_TXT.t("run_history.profile") % (RH_STORE.rh_current_profile() + 1)
	rh_stats_button.hide()
	rh_filters.hide()
	_rh_clear_detail()
	var line := _rh_label(RH_TXT.t(RH_UPDATING_TEXT), RH_GRAY)
	line.name = "QolRunHistoryUpdating"
	rh_detail.add_child(line)
	rh_back_button.grab_focus()


# Reads the history again (at once) and shows the current save profile's
# runs: All runs when select is below 0 (the screen opens on it), else the run
# at select.
func rh_reload(select := -1) -> void:
	_rh_job = RH_OPEN.rh_open_begin()
	while not RH_OPEN.rh_open_step(_rh_job, 1 << 30):
		pass
	_rh_opened(select)


# The open is done: its rows listed, or the line that says why there are none.
func _rh_opened(select: int) -> void:
	var job: Dictionary = _rh_job
	_rh_job = null
	var rows = job.rows
	rh_all = rows.duplicate() if rows is Array else []
	rh_all.invert()
	_rh_totals = null
	_rh_totals_job = null
	_rh_totals_by_filter = {}
	rh_filters.rhf_fill(rh_all)
	rh_filters.visible = not rh_all.empty()
	_rh_fill_list()
	var status := ""
	if job.status == RH_OPEN.RH_STATUS_BUSY:
		status = RH_TXT.t(RH_BUSY_TEXT)
	elif job.status == RH_OPEN.RH_STATUS_REBUILT:
		status = RH_TXT.t(RH_REBUILT_TEXT)
	rh_status_label.text = status
	rh_status_label.visible = status != "" and rows is Array
	rh_stats_button.visible = not rh_all.empty()
	if not rows is Array:
		rh_count_label.text = RH_TXT.t("run_history.profile") % (RH_STORE.rh_current_profile() + 1)
		_rh_show_none(RH_TXT.t(RH_BUSY_TEXT), RH_LOST)
		return
	if rh_all.empty():
		_rh_show_none(RH_TXT.t(RH_EMPTY_TEXT), RH_GRAY)
		return
	if rh_runs.empty():
		_rh_show_no_match()
		rh_filter_buttons[0].grab_focus()
		return
	if select < 0:
		rh_show_stats()
		rh_stats_button.grab_focus()
		return
	rh_select(int(clamp(select, 0, rh_runs.size() - 1)))
	rh_list.get_child(rh_selected).grab_focus()
	rh_list_scroll.call("rh_show_row_later", rh_list.get_child(rh_selected))


# The list built again from the rows the filters pass, nothing selected.
func _rh_fill_list() -> void:
	rh_runs = RH_FILTERS.rhf_matching(rh_all, rh_filter)
	_rh_selected_row = null
	rh_selected = -1
	rh_delete_button.hide()
	rh_stats_shown = false
	rh_stats_button.pressed = false
	_rh_detail_for = -1
	_rh_detail_due = -1
	RH_SCROLL_GUARD.qsg_release_under(rh_list_scroll)
	for child in rh_list.get_children():
		rh_list.remove_child(child)  # qol-own-node
		child.queue_free()
	rh_list_scroll.scroll_vertical = 0
	_rh_add_rows(RH_ROW_BATCH)
	_rh_count_text()
	rh_filters.rhf_link_focus()


# A filter changed: the list follows; the selected run stays if it still
# passes (else the first is selected), All runs is worked out again.
func rh_apply_filter() -> void:
	if rh_all.empty():
		return
	var was_stats := rh_stats_shown or rh_selected < 0
	var picked: Dictionary = {} if was_stats else rh_runs[rh_selected]
	_rh_cancel_confirm()
	_rh_fill_list()
	if rh_runs.empty():
		_rh_show_no_match()
	elif was_stats:
		rh_show_stats()
	else:
		var at := rh_runs.find(picked)
		rh_select(at if at >= 0 and at < RH_ROW_BATCH else 0)
		rh_list_scroll.call("rh_show_row_later", rh_list.get_child(rh_selected))


# Runs exist but none passes the filters.
func _rh_show_no_match() -> void:
	rh_selected = -1
	rh_stats_shown = false
	rh_stats_button.pressed = false
	_rh_clear_detail()
	var line := _rh_label(RH_TXT.t("run_history.no_runs_match"), RH_GRAY)
	line.name = "QolRunHistoryNoMatch"
	rh_detail.add_child(line)
	rh_delete_button.hide()
	rh_filters.rhf_link_focus()


func _rh_count_text() -> void:
	var count := rh_runs.size()
	if count != rh_all.size():
		rh_count_label.text = (
			RH_TXT.t("run_history.profile_filtered")
			% [RH_STORE.rh_current_profile() + 1, RH_FIGURES.qfg_int(count), RH_FIGURES.qfg_int(rh_all.size())]
		)
		return
	rh_count_label.text = (
		(RH_TXT.t("run_history.profile_run_one") if count == 1 else RH_TXT.t("run_history.profile_run"))
		% [RH_STORE.rh_current_profile() + 1, RH_FIGURES.qfg_int(count)]
	)


# No runs to list: the line that says why, Back focused.
func _rh_show_none(text: String, colour: Color) -> void:
	rh_selected = -1
	rh_stats_shown = false
	rh_stats_button.hide()
	rh_filters.hide()
	_rh_clear_detail()
	var line := _rh_label(text, colour)
	line.name = "QolRunHistoryNone"
	rh_detail.add_child(line)
	rh_delete_button.hide()
	rh_back_button.focus_neighbour_bottom = rh_back_button.get_path()
	rh_back_button.focus_neighbour_left = NodePath()
	rh_back_button.grab_focus()


# Selects the run at index and shows its details now.
func rh_select(index: int) -> void:
	if not _rh_mark_selected(index):
		return
	_rh_build_detail(index)


# A row took focus: it is selected at once, its details follow on the first
# idle frame after focus stops moving.
func _rh_on_row_focus(row: Button) -> void:
	if not is_instance_valid(row) or row.get_parent() != rh_list:
		return
	if _rh_mark_selected(row.get_index()) and rh_selected != _rh_detail_for:
		_rh_detail_due = Engine.get_idle_frames() + 1


func _rh_on_row_pressed(row: Button) -> void:
	if is_instance_valid(row) and row.get_parent() == rh_list:
		rh_select(row.get_index())


# Marks the run at index as selected (its row, Delete, focus links). False
# when there is no such run.
func _rh_mark_selected(index: int) -> bool:
	if index < 0 or index >= rh_runs.size():
		return false
	# Rows are built up to this one, and the next batch once focus nears the last built row.
	_rh_add_rows(index + 1 - rh_list.get_child_count())
	if index >= rh_list.get_child_count() - RH_ROW_AHEAD:
		_rh_add_rows(RH_ROW_BATCH)
	var from_stats := rh_stats_shown or not rh_delete_button.visible
	rh_selected = index
	rh_stats_shown = false
	rh_stats_button.pressed = false
	rh_delete_button.show()
	_rh_cancel_confirm()
	var row: Button = rh_list.get_child(index)
	if _rh_selected_row != row:
		if _rh_selected_row != null and is_instance_valid(_rh_selected_row):
			_rh_selected_row.pressed = false
		_rh_selected_row = row
	row.pressed = true
	# Right from any row leads to Delete again (All runs leads elsewhere).
	if from_stats:
		var delete_path := rh_delete_button.get_path()
		for other in rh_list.get_children():
			other.focus_neighbour_right = delete_path
	rh_delete_button.focus_neighbour_left = row.get_path()
	rh_delete_button.focus_neighbour_right = rh_back_button.get_path()
	rh_delete_button.focus_neighbour_top = row.get_path()
	rh_stats_button.focus_neighbour_right = rh_delete_button.get_path()
	rh_filters.rhf_link_focus()
	return true


# The run's details from its file (the last few shown are kept in memory).
func _rh_build_detail(index: int) -> void:
	if index < 0 or index >= rh_runs.size():
		return
	_rh_detail_for = index
	_rh_detail_due = -1
	var whole = RH_INDEX.rh_run_of(rh_runs[index])
	if whole is Dictionary:
		_rh_show_detail(whole)
	else:
		_rh_clear_detail()
		var text: String = RH_TXT.t(RH_RUN_BAD_TEXT)
		if whole == RH_INDEX.RH_READ_BUSY:
			text = RH_TXT.t(RH_RUN_BUSY_TEXT)
		elif whole == RH_INDEX.RH_READ_GONE:
			text = RH_TXT.t(RH_RUN_GONE_TEXT)
		rh_detail.add_child(_rh_label(text, RH_LOST))
		if whole != RH_INDEX.RH_READ_BUSY:
			# Later: this can run inside a row's own focus or press signal.
			call_deferred("_rh_take_gone", rh_runs[index], text)
	var slots := []
	_rh_collect_slots(rh_detail, slots)
	rh_delete_button.focus_neighbour_bottom = slots[0].get_path() if not slots.empty() else NodePath()
	RH_DETAIL_VIEW.rhd_link(self, rh_list.get_child(index))
	rh_detail_scroll.scroll_vertical = 0


# Figures across every saved run in place of one run's details. No run is
# selected and Delete hides until a run is picked again.
func rh_show_stats() -> void:
	if rh_runs.empty():
		rh_stats_button.pressed = false
		return
	if rh_stats_shown:
		rh_stats_button.pressed = true
		return
	rh_stats_shown = true
	rh_selected = -1
	_rh_detail_for = -1
	_rh_detail_due = -1
	rh_stats_button.pressed = true
	_rh_cancel_confirm()
	rh_delete_button.hide()
	if _rh_selected_row != null and is_instance_valid(_rh_selected_row):
		_rh_selected_row.pressed = false
	_rh_selected_row = null
	# Delete is hidden and the old run's slots are freed: Right from a row
	# finds the figures' headers.
	for row in rh_list.get_children():
		row.focus_neighbour_right = NodePath()
	rh_stats_button.focus_neighbour_right = NodePath()
	rh_delete_button.focus_neighbour_bottom = NodePath()
	rh_filters.rhf_link_focus()
	_rh_clear_detail()
	if _rh_totals == null:
		_rh_totals = RH_TOTALS.rh_totals_cached(rh_all)
	if _rh_totals == null and rh_all.size() > RH_TOTALS_STEP_MIN:
		if _rh_totals_job == null:
			_rh_totals_job = {"acc": RH_TOTALS.rh_totals_begin(rh_all), "at": 0}
		var line := _rh_label(RH_TXT.t(RH_TOTALS_TEXT), RH_GRAY)
		line.name = "QolRunHistoryAddingUp"
		rh_detail.add_child(line)
		rh_detail_scroll.scroll_vertical = 0
		return
	if _rh_totals == null:
		_rh_totals = RH_TOTALS.rh_totals_kept(rh_all)
	_rh_show_totals(_rh_totals)
	rh_detail_scroll.scroll_vertical = 0


# True while All runs is being worked out (a piece per frame).
func rh_totals_busy() -> bool:
	return _rh_totals_job != null


# A piece of All runs; once done, shown if All runs is still the view.
func _rh_totals_step() -> void:
	var job: Dictionary = _rh_totals_job
	var start := OS.get_ticks_usec()
	while job.at < rh_all.size() and OS.get_ticks_usec() - start < RH_OPEN_FRAME_USEC:
		RH_TOTALS.rh_totals_add(job.acc, rh_all, job.at, job.at + RH_TOTALS_CHUNK)
		job.at += RH_TOTALS_CHUNK
	if job.at < rh_all.size():
		return
	_rh_totals_job = null
	_rh_totals = RH_TOTALS.rh_totals_end(job.acc)
	RH_TOTALS.rh_totals_keep(rh_all, _rh_totals)
	if rh_stats_shown:
		_rh_clear_detail()
		_rh_show_totals(_rh_totals)
		rh_detail_scroll.scroll_vertical = 0


func _rh_show_totals(totals: Dictionary) -> void:
	var view = RH_TOTALS_VIEW.new()
	rh_detail.add_child(view)
	view.rhv_build(self, totals)


# The figures for a filter, worked out once while the screen is open.
func rh_totals_for(filter: Dictionary) -> Dictionary:
	var key := to_json(filter)
	if not _rh_totals_by_filter.has(key):
		_rh_totals_by_filter[key] = RH_TOTALS.rh_totals(rh_all, RH_TOTALS.RH_TOP_ROWS, filter)
	return _rh_totals_by_filter[key]


# The All runs filter and sorts, as last left this session.
func _rh_recall_session() -> void:
	if not Engine.has_meta(RH_SESSION_META):
		return
	var kept = Engine.get_meta(RH_SESSION_META)
	if not kept is Dictionary:
		return
	if kept.get("filter") is Dictionary:
		for key in rh_filter:
			var value = kept.filter.get(key)
			if typeof(value) == typeof(rh_filter[key]):
				rh_filter[key] = value
	if kept.get("sort") is Dictionary:
		rh_sort = kept.sort.duplicate(true)


func rh_remember_session() -> void:
	Engine.set_meta(RH_SESSION_META, {"filter": rh_filter.duplicate(), "sort": rh_sort.duplicate(true)})


func _rh_delete_text() -> String:
	return RH_TXT.t(RH_HOLD_TEXT) if RH_HOLD.rh_applies() else RH_TXT.t(RH_DELETE_TEXT)


# Without the hold, the first press asks and the second deletes.
func rh_on_delete_pressed() -> void:
	if rh_delete_bar.rh_take_press():
		return
	if rh_selected < 0:
		return
	if not _rh_confirming:
		_rh_confirming = true
		rh_delete_button.text = RH_TXT.t(RH_CONFIRM_TEXT)
		return
	rh_delete_selected()


# Deletes the selected run: its row alone goes, the next run (or the one
# before, at the end) is selected.
func rh_delete_selected() -> void:
	if rh_selected < 0 or rh_selected >= rh_runs.size():
		return
	var at := rh_selected
	var uid := str(rh_runs[at].get("uid", ""))
	_rh_confirming = false
	if not RH_STORE.rh_delete(uid):
		RH_INDEX.rh_log("run_history: run %s not deleted" % uid)
		_rh_cancel_confirm()
		rh_status_label.text = RH_TXT.t(RH_BUSY_TEXT)
		rh_status_label.show()
		return
	_rh_take_row(at)


# A run whose file proved bad or gone has left the history: its row goes too,
# the line saying why stays above the list.
func _rh_take_gone(run: Dictionary, why: String) -> void:
	if rh_selected < 0 or rh_selected >= rh_runs.size():
		return
	if str(rh_runs[rh_selected].get("uid", "")) != str(run.get("uid", "")):
		return
	rh_status_label.text = why
	rh_status_label.show()
	_rh_take_row(rh_selected)


# The run at `at` out of the list, the one after it (or before) selected.
func _rh_take_row(at: int) -> void:
	var emptied: bool = rh_filters.rhf_forget(rh_runs[at])
	rh_all.erase(rh_runs[at])
	rh_runs.remove(at)
	_rh_totals = null
	_rh_totals_job = null
	_rh_totals_by_filter = {}
	var row: Node = rh_list.get_child(at) if at < rh_list.get_child_count() else null
	if row != null:
		if row == _rh_selected_row:
			_rh_selected_row = null
		rh_list.remove_child(row)  # qol-own-node
		row.queue_free()
	_rh_count_text()
	_rh_detail_for = -1
	if rh_all.empty():
		_rh_show_none(RH_TXT.t(RH_EMPTY_TEXT), RH_GRAY)
		return
	# The run was the last of its character or danger: that filter is off.
	if emptied and rh_filters.rhf_fill(rh_all):
		rh_remember_session()
		rh_selected = -1
		rh_apply_filter()
		rh_stats_button.grab_focus()
		return
	if rh_runs.empty():
		_rh_show_no_match()
		rh_filter_buttons[0].grab_focus()
		return
	at = int(min(at, rh_runs.size() - 1))
	# Its details follow on the next frame, as for a focus move.
	_rh_mark_selected(at)
	_rh_detail_due = Engine.get_idle_frames() + 1
	rh_list.get_child(at).grab_focus()
	rh_list_scroll.call("rh_show_row_later", rh_list.get_child(at))


func rh_close() -> void:
	emit_signal("closed")


func _input(event: InputEvent) -> void:
	# The game's bug report box, open over this screen, takes every key.
	if not is_visible_in_tree() or BugReporter.visible:
		return
	# A real move or click, not a motion event the window sends on its own.
	var mouse: bool = (
		event is InputEventMouseButton
		or (event is InputEventMouseMotion and event.relative.length() > 2.0)
	)
	var other: bool = (
		event is InputEventKey
		or event is InputEventJoypadButton
		or (event is InputEventJoypadMotion and abs(event.axis_value) >= 0.5)
	)
	if (mouse and not _rh_mouse_mode) or (other and _rh_mouse_mode):
		_rh_mouse_mode = mouse
		_rh_update_tip()
	if event.is_action_pressed("ui_cancel"):
		_rh_cancel_down = true
		_rh_list_cancel = false
		for button in rh_filter_buttons:
			if is_instance_valid(button) and button.get_popup().visible:
				_rh_list_cancel = true
			var picker = (
				button.get_meta("rh_picker")
				if is_instance_valid(button) and button.has_meta("rh_picker")
				else null
			)
			if picker != null and is_instance_valid(picker) and picker is Popup and picker.visible:
				picker.hide()
				button.grab_focus()
				_rh_list_cancel = true
	if event.is_action_released("ui_cancel"):
		var down := _rh_cancel_down
		_rh_cancel_down = false
		# An open filter list closes on its own press, not the whole screen.
		if _rh_list_cancel or not down:
			_rh_list_cancel = false
			return
		get_tree().set_input_as_handled()
		rh_close()
	elif event.is_action_pressed("rtrigger"):
		rh_detail_scroll.scroll_vertical += RH_SCROLL_STEP
	elif event.is_action_pressed("ltrigger"):
		rh_detail_scroll.scroll_vertical -= RH_SCROLL_STEP


func _rh_cancel_confirm() -> void:
	_rh_confirming = false
	if rh_delete_bar != null:
		rh_delete_bar.rh_stop()
	if rh_delete_button != null:
		rh_delete_button.text = _rh_delete_text()


# Adds up to count more rows after the built ones (about 1 ms a row, measured 2026-12-15).
func _rh_add_rows(count: int) -> void:
	var start := rh_list.get_child_count()
	var right: NodePath = rh_list.get_child(0).focus_neighbour_right if start > 0 else NodePath()
	for i in range(start, int(min(start + count, rh_runs.size()))):
		var row := _rh_row(i)
		rh_list.add_child(row)
		row.focus_neighbour_right = right


# Scrolled near the end of the built rows (mouse wheel, scroll bar): the next batch is added.
func _rh_on_list_scrolled(value: float) -> void:
	var bar := rh_list_scroll.get_v_scrollbar()
	if value + bar.page >= bar.max_value - RH_ROW_AHEAD * 60:
		_rh_add_rows(RH_ROW_BATCH)


# A row of the list; it finds its run by its place in the list, so a delete
# frees one row and leaves the others as they are.
func _rh_row(index: int) -> Button:
	var row: Button = RH_ROW.rhr_build(self, RH_INDEX.rh_full(rh_runs[index]))
	_rh_row_serial += 1
	row.name = "Run%d" % _rh_row_serial
	return row


func _rh_clear_detail() -> void:
	_rh_hovered = null
	_rh_show_tip(null)
	RH_SCROLL_GUARD.qsg_release_under(rh_detail_scroll)
	for child in rh_detail.get_children():
		rh_detail.remove_child(child)  # qol-own-node
		child.queue_free()


# One run's details (run_history_detail_view.gd).
func _rh_show_detail(run: Dictionary) -> void:
	RH_DETAIL_VIEW._rh_show_detail(self, run)


static func _rh_team_damage(players: Array) -> int:
	return RH_DETAIL_VIEW._rh_team_damage(players)


func _rh_player_box(player: Dictionary, index: int, coop: bool, icon_columns: int, team := 0) -> Control:
	return RH_DETAIL_VIEW._rh_player_box(self, player, index, coop, icon_columns, team)


func _rh_tip_body(id: String, cursed: bool, meca, tip) -> Control:
	return RH_DETAIL_VIEW._rh_tip_body(self, id, cursed, meca, tip)


func _rh_tip_line(text: String, icon_path: String, removed: bool, indent := 0, tint := "") -> Control:
	return RH_DETAIL_VIEW._rh_tip_line(self, text, icon_path, removed, indent, tint)


func _rh_fill_element(element: Control, data: ItemParentData, count: int) -> void:
	element.set_element(data)
	if count > 1:
		element.add_to_number(count - 1)
	var number = element.get("_number_label")
	if number is Label:
		_rh_badge(number)


# A count label as a small badge in the slot's bottom right corner.
func _rh_badge(label: Label) -> void:
	if _rh_count_font != null:
		label.add_font_override("font", _rh_count_font)
	label.align = Label.ALIGN_RIGHT
	label.valign = Label.VALIGN_BOTTOM
	label.anchor_left = 1.0
	label.anchor_right = 1.0
	label.anchor_top = 1.0
	label.anchor_bottom = 1.0
	label.grow_horizontal = GROW_DIRECTION_BEGIN
	label.grow_vertical = GROW_DIRECTION_BEGIN
	label.margin_left = 0
	label.margin_top = 0
	label.margin_right = -3
	label.margin_bottom = -1
	label.rect_size = label.get_combined_minimum_size()


func _rh_collect_slots(node: Node, out: Array) -> void:
	for child in node.get_children():
		if child is Control and child.has_meta("rh_tip"):
			out.append(child)
		else:
			_rh_collect_slots(child, out)


func _rh_on_slot_hover(slot: Control, entered: bool) -> void:
	if entered:
		_rh_hovered = slot
	elif _rh_hovered == slot:
		_rh_hovered = null
	_rh_update_tip()


# With the mouse, the slot under it shows its tooltip; with keys or a
# controller, the focused slot.
func _rh_update_tip() -> void:
	var slot: Control = null
	if _rh_mouse_mode:
		if _rh_hovered != null and is_instance_valid(_rh_hovered):
			slot = _rh_hovered
	else:
		var focused := get_focus_owner()
		if focused != null and focused.has_meta("rh_tip") and is_a_parent_of(focused):
			slot = focused
	_rh_show_tip(slot)


func _rh_show_tip(slot: Control) -> void:
	if rh_tip == null:
		return
	if slot == _rh_tip_for and (slot == null) != rh_tip.visible:
		return
	_rh_tip_for = slot
	for child in rh_tip.get_children():
		rh_tip.remove_child(child)  # qol-own-node
		child.queue_free()
	if slot == null:
		rh_tip.hide()
		return
	var saved: Array = slot.get_meta("rh_tip")
	rh_tip.add_child(_rh_tip_body(saved[0], saved[1], saved[2], saved[3]))
	rh_tip.show()
	_rh_fit_tip()
	_rh_fit_tip_later()


# Wrapped lines report their height only once their width is known, so the
# panel shrinks to its content again a frame later (a Control outside a
# container grows to its minimum size but never shrinks by itself).
func _rh_fit_tip_later() -> void:
	if not _rh_fit_pending:
		_rh_fit_pending = true
		call_deferred("_rh_fit_tip")


func _rh_fit_tip() -> void:
	_rh_fit_pending = false
	if rh_tip == null or not rh_tip.visible:
		return
	rh_tip.rect_size = Vector2.ZERO
	_rh_place_tip()


# Beside its slot, on the side with room, inside the screen.
func _rh_place_tip() -> void:
	if rh_tip == null or not rh_tip.visible:
		return
	if _rh_tip_for == null or not is_instance_valid(_rh_tip_for) or not _rh_tip_for.is_visible_in_tree():
		_rh_show_tip(null)
		return
	var view := get_viewport_rect().size
	var slot := _rh_tip_for.get_global_rect()
	# Scrolled out of the details: no tooltip pinned to the edge.
	if not rh_detail_scroll.get_global_rect().intersects(slot):
		_rh_show_tip(null)
		return
	var tip_size := rh_tip.rect_size
	var x := slot.end.x + RH_TIP_GAP
	if x + tip_size.x > view.x - RH_TIP_GAP:
		x = slot.position.x - RH_TIP_GAP - tip_size.x
	var y: float = clamp(slot.position.y, RH_TIP_GAP, max(RH_TIP_GAP, view.y - tip_size.y - RH_TIP_GAP))
	rh_tip.rect_global_position = Vector2(max(RH_TIP_GAP, x), y)


# Above the first control nothing else takes focus: back to the top with it.
func _rh_scroll_top() -> void:
	if rh_detail_scroll != null:
		rh_detail_scroll.scroll_vertical = 0


# Following focus scrolls after the slot took it: show it again once in view.
func _rh_on_scrolled(_value: float) -> void:
	_rh_update_tip()
	_rh_place_tip()


func _rh_label(text: String, colour: Color, wrap := true) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap = wrap
	if wrap:
		label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_color_override("font_color", colour)
	if _rh_small_font != null:
		label.add_font_override("font", _rh_small_font)
	return label


static func _rh_load_font(path: String) -> Font:
	if not ResourceLoader.exists(path):
		return null
	var font = load(path)
	return font if font is Font else null
