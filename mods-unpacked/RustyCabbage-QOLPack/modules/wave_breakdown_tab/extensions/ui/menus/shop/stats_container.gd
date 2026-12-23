extends "res://ui/menus/shop/stats_container.gd"

# wave_breakdown_tab: a third tab after Primary and Secondary, named after the
# wave ("Wave 7"), listing this wave's mutations, stats gained and every
# source of damage, healing and materials for the panel's player, as the
# counters last counted them (wave_list.gd, wave_breakdown.gd). Only in stats
# panels that show their tab buttons (solo shop, level-up screen, pause menu,
# end of run), and only while the list has anything to show
# (wave_list.gd wbt_counters_on). A fourth tab, "Run", lists the whole run so far
# (at the end of a run, after the last wave's tab, "Wave 20" after a win).
# The four buttons share the row in a smaller font, smaller still where they
# would widen the panel past its own width (the level-up screen's 384 px panel
# grew to 448 px, 43 px past a 1920 px screen's right edge). A gamepad trigger cycles
# all four. Turned off mid-screen, the added buttons hide and the panel goes
# back to Secondary; turned on again, they return (wbt_sync).

const WBT_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WBT_LIST := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_breakdown_tab/wave_list.gd")
const WBT_TAB_FONT := preload("res://resources/fonts/actual/base/font_22.tres")
const WBT_TAB := 2
const WBT_RUN_TAB := 3
const WBT_TAB_PADDING := 8.0
const WBT_TAB_FONT_MIN := 14
const WBT_REFRESH_S := 0.5
# The lists' height on a 1080 px high screen (shared/hud_fit.gd
# qhf_page_height adds a taller viewport's extra height).
const WBT_LIST_HEIGHT := 600.0
const WBT_HUD_FIT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/hud_fit.gd")
const WBT_END_RUN_SCENE := "/end_run.tscn"
const WBT_SOLO_LEVEL_UP_SCENE := "/ingame/upgrades_ui.tscn"

# Read by coop_shop_hotkeys by name (shared/contracts.gd QCT_WBT_TAB_BUTTON).
var wbt_tab_button: Button = null
var wbt_list: VBoxContainer = null
# On the end-of-run screen (the run figures no longer change there).
var wbt_run := false
var wbt_run_button: Button = null
var wbt_run_list: VBoxContainer = null
var _wbt_scroll: ScrollContainer = null
var _wbt_run_scroll: ScrollContainer = null
var _wbt_player_index := 0
var _wbt_wait := 0.0
# [frame, tab before] of the last tab change, so a trigger press handled by
# both this script and the game's can tell which tab it started from.
var _wbt_change := [-1, 0]
# Whether the added buttons show now (follows the live switch, wbt_sync).
var _wbt_shown := true
# Tab font copies by size, and the tab texts the last fit was made for.
var _wbt_fonts := {}
var _wbt_fit_key := ""


func _ready() -> void:
	if not WBT_SWITCHES.qsw_on("wave_breakdown_tab"):
		return
	if not show_buttons or _buttons_container == null or not wbt_counters_on():
		return
	# solo_wave_layout puts the Wave and Run lists in its own panel beside
	# this one on the solo end-of-wave screen.
	if wbt_solo_layout():
		return
	wbt_run = owner != null and owner.filename.ends_with(WBT_END_RUN_SCENE)
	wbt_tab_button = _wbt_new_button("QolWaveTab")
	wbt_run_button = _wbt_new_button("QolRunTab")
	# Four buttons fit the row only with less space between.
	_buttons_container.add_constant_override("separation", 2)
	for button in wbt_buttons():
		button.add_font_override("font", WBT_TAB_FONT)
		button.rect_min_size.x = 0
		# Each as wide as its text ("Secondary" needs more than a third of the
		# row); a clipped button's minimum width ignores its text.
		button.clip_text = false
		button.size_flags_horizontal = SIZE_FILL
		_wbt_narrow_padding(button)
	wbt_tab_button.connect("pressed", self, "_wbt_on_tab_pressed", [WBT_TAB])
	_wbt_scroll = _wbt_new_list("QolWaveStats", false, _secondary_stats, false)
	wbt_list = _wbt_scroll.wbt_list
	wbt_run_button.connect("pressed", self, "_wbt_on_tab_pressed", [WBT_RUN_TAB])
	_wbt_run_scroll = _wbt_new_list("QolRunStats", true, _wbt_scroll, wbt_run)
	wbt_run_list = _wbt_run_scroll.wbt_list
	wbt_refresh()
	if focused_tab >= WBT_TAB:
		update_tab(focused_tab)


func _wbt_new_button(button_name: String) -> Button:
	var button: Button = _secondary_tab.duplicate(DUPLICATE_GROUPS | DUPLICATE_SCRIPTS)
	button.name = button_name
	button.unique_name_in_owner = false
	if button.has_meta("original_flat"):
		button.remove_meta("original_flat")
	_buttons_container.add_child(button)
	return button


func _wbt_new_list(list_name: String, run: bool, after: Node, final: bool) -> ScrollContainer:
	var scroll: ScrollContainer = WBT_LIST.new()
	scroll.name = list_name
	scroll.wbt_run = run
	scroll.wbt_final = final
	scroll.hide()
	after.get_parent().add_child_below_node(after, scroll)
	scroll.wbt_setup(WBT_HUD_FIT.qhf_page_height(self, WBT_LIST_HEIGHT))
	return scroll


# True on the solo end-of-wave screen with solo_wave_layout on.
func wbt_solo_layout() -> bool:
	if RunData.is_coop_run or not WBT_SWITCHES.qsw_on("solo_wave_layout"):
		return false
	return owner != null and owner.filename.ends_with(WBT_SOLO_LEVEL_UP_SCENE)


# The tab buttons, the added ones last. Called by name from coop_shop_hotkeys
# (shared/contracts.gd QCT_WBT_BUTTONS).
func wbt_buttons() -> Array:
	var buttons := [_primary_tab, _secondary_tab, wbt_tab_button]
	if wbt_run_button != null:
		buttons.append(wbt_run_button)
	return buttons


# The last tab this panel has (Secondary without the added tabs or with the
# switch off); read by coop_shop_hotkeys for the number keys
# (shared/contracts.gd QCT_WBT_LAST_TAB).
func wbt_last_tab() -> int:
	if wbt_tab_button == null or not WBT_SWITCHES.qsw_on("wave_breakdown_tab"):
		return Tab.SECONDARY
	return WBT_RUN_TAB if wbt_run_button != null else WBT_TAB


# Whether the tab has anything to list (wave_list.gd wbt_counters_on, live
# switches).
func wbt_counters_on() -> bool:
	return WBT_LIST.wbt_counters_on()


func _process(delta: float) -> void:
	if wbt_tab_button == null:
		return
	wbt_sync()
	if not _wbt_shown:
		return
	wbt_fit_tabs()
	_wbt_wait -= delta
	if _wbt_wait > 0.0 or not is_visible_in_tree():
		return
	_wbt_wait = WBT_REFRESH_S
	# The tab's name follows the wave; the lists refresh themselves while shown.
	wbt_tab_button.text = _wbt_tab_text()
	wbt_fit_tabs()
	_wbt_scroll.wbt_player_index = _wbt_player_index
	if _wbt_run_scroll != null:
		_wbt_run_scroll.wbt_player_index = _wbt_player_index


func _input(event: InputEvent) -> void:
	if (
		wbt_tab_button != null
		and not BugReporter.visible
		and WBT_SWITCHES.qsw_on("wave_breakdown_tab")
		and event is InputEventJoypadButton
		and (event.is_action_pressed("ltrigger") or event.is_action_pressed("rtrigger"))
	):
		# After the game's own handler, which toggles Primary and Secondary.
		call_deferred("_wbt_cycle", Engine.get_idle_frames(), focused_tab)


func _wbt_cycle(frame: int, tab_seen: int) -> void:
	var before: int = _wbt_change[1] if _wbt_change[0] == frame else tab_seen
	var next: int = before + 1 if before < wbt_last_tab() else Tab.PRIMARY
	if focused_tab != next:
		update_tab(next)


func update_player_stats(player_index: int) -> void:
	.update_player_stats(player_index)
	_wbt_player_index = player_index
	if wbt_list != null and WBT_SWITCHES.qsw_on("wave_breakdown_tab"):
		wbt_refresh()


func update_tab(tab: int) -> void:
	if _wbt_change[0] != Engine.get_idle_frames():
		_wbt_change = [Engine.get_idle_frames(), focused_tab]
	if wbt_tab_button == null:
		.update_tab(tab)
		return
	if tab > wbt_last_tab():
		tab = Tab.PRIMARY
	# A hidden control drops the focus: a row of a list about to hide hands it
	# to the new tab's button, as vanilla does for the stats rows.
	var wbt_focus = get_focus_owner()
	for list in [_wbt_scroll, _wbt_run_scroll]:
		if (
			list != null
			and list.visible
			and wbt_focus != null
			and (wbt_focus == list or list.is_a_parent_of(wbt_focus))
		):
			if list != wbt_tab_list(tab):
				wbt_buttons()[tab].grab_focus()
	.update_tab(Tab.SECONDARY if tab >= WBT_TAB else tab)
	_set_flat(wbt_tab_button, tab == WBT_TAB)
	_wbt_scroll.visible = tab == WBT_TAB
	if wbt_run_button != null:
		_set_flat(wbt_run_button, tab == WBT_RUN_TAB)
		_wbt_run_scroll.visible = tab == WBT_RUN_TAB
	if tab >= WBT_TAB:
		focused_tab = tab
		var focus = get_focus_owner()
		if focus != null and focus.get_parent() == _secondary_stats:
			wbt_buttons()[tab].grab_focus()
		_set_flat(_secondary_tab, false)
		_secondary_stats.hide()
		wbt_refresh()


# The list a tab shows, or null for Primary and Secondary.
func wbt_tab_list(tab: int) -> ScrollContainer:
	if tab == WBT_TAB:
		return _wbt_scroll
	if tab == WBT_RUN_TAB:
		return _wbt_run_scroll
	return null


# Follows the live switch: off, the added buttons hide and a pack tab gives
# way to Secondary (the focus on a hidden button goes to Secondary's); on
# again, the buttons return.
func wbt_sync() -> void:
	var on: bool = WBT_SWITCHES.qsw_on("wave_breakdown_tab")
	if on == _wbt_shown:
		return
	_wbt_shown = on
	var focus = get_focus_owner()
	var buttons := wbt_buttons()
	if not on and focus != null and buttons.find(focus) >= WBT_TAB:
		_secondary_tab.grab_focus()
	if not on and focused_tab >= WBT_TAB:
		update_tab(Tab.SECONDARY)
	for i in range(WBT_TAB, buttons.size()):
		buttons[i].visible = on
	wbt_fit_tabs()
	set_focus_neighbours()
	if on:
		wbt_refresh()


func set_focus_neighbours() -> void:
	.set_focus_neighbours()
	if wbt_tab_button == null or not WBT_SWITCHES.qsw_on("wave_breakdown_tab"):
		return
	_secondary_tab.focus_neighbour_right = _secondary_tab.get_path_to(wbt_tab_button)
	wbt_tab_button.focus_neighbour_left = wbt_tab_button.get_path_to(_secondary_tab)
	wbt_tab_button.focus_neighbour_top = _secondary_tab.focus_neighbour_top
	var last: Button = wbt_tab_button
	if wbt_run_button != null:
		wbt_tab_button.focus_neighbour_right = wbt_tab_button.get_path_to(wbt_run_button)
		wbt_run_button.focus_neighbour_left = wbt_run_button.get_path_to(wbt_tab_button)
		wbt_run_button.focus_neighbour_top = _secondary_tab.focus_neighbour_top
		last = wbt_run_button
	if focus_neighbour_right:
		last.focus_neighbour_right = last.get_path_to(get_node(focus_neighbour_right))


# Less side padding, so four buttons fit the row without clipping their text.
func _wbt_narrow_padding(button: Button) -> void:
	for style_name in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style: StyleBox = button.get_stylebox(style_name)
		if style == null:
			continue
		style = style.duplicate()
		style.content_margin_left = min(style.get_margin(MARGIN_LEFT), WBT_TAB_PADDING)
		style.content_margin_right = min(style.get_margin(MARGIN_RIGHT), WBT_TAB_PADDING)
		button.add_stylebox_override(style_name, style)


func _wbt_tab_text() -> String:
	return wbt_wave_text(RunData.current_wave)


static func wbt_wave_text(wave: int) -> String:
	return WBT_LIST.wbt_wave_text(wave)


func _wbt_on_tab_pressed(tab: int) -> void:
	update_tab(tab)


# Rebuilds the list: per kind, the total line, then each source with its icon
# on its rarity colour, its amount and share.
# The list's own refresh runs while it shows; this one also renames the tab.
func wbt_refresh() -> void:
	if _wbt_scroll == null:
		return
	wbt_tab_button.text = _wbt_tab_text()
	_wbt_scroll.wbt_player_index = _wbt_player_index
	_wbt_scroll.wbt_refresh()
	if _wbt_run_scroll != null:
		wbt_run_button.text = WBT_LIST.wbt_run_text()
	wbt_fit_tabs()
	if _wbt_run_scroll != null:
		_wbt_run_scroll.wbt_player_index = _wbt_player_index
		# Hidden, it refreshes itself once shown (wave_list.gd _process).
		if _wbt_run_scroll.visible:
			_wbt_run_scroll.wbt_refresh()


# Steps the tab font down (to WBT_TAB_FONT_MIN) until the row of tab buttons
# fits the panel's own width (its minimum width, 384 px on the level-up
# screen, 400 elsewhere, less the margins around the row). Measured only
# while the panel shows (fonts come from the theme in the tree); runs again
# when a tab text or the buttons shown change.
func wbt_fit_tabs() -> void:
	if wbt_tab_button == null or rect_min_size.x <= 0.0 or not is_visible_in_tree():
		return
	var key := ""
	for button in wbt_buttons():
		key += "%s:%s|" % [button.text, button.visible]
	if key == _wbt_fit_key:
		return
	_wbt_fit_key = key
	var room: float = rect_min_size.x - _wbt_row_margins()
	var size: int = WBT_TAB_FONT.size
	while size > WBT_TAB_FONT_MIN and _wbt_row_width(_wbt_tab_font(size)) > room + 0.5:
		size -= 1
	var font := _wbt_tab_font(size)
	for button in wbt_buttons():
		button.add_font_override("font", font)


# The row's width with the buttons in that font, worked out from the texts
# and the button style (a container's cached minimum size updates only after
# the frame).
func _wbt_row_width(font: Font) -> float:
	var width := 0.0
	var shown := 0
	for button in wbt_buttons():
		if not button.visible:
			continue
		shown += 1
		var style: StyleBox = button.get_stylebox("normal")
		var pad: float = style.get_minimum_size().x if style != null else 0.0
		width += font.get_string_size(tr(button.text)).x + pad
	width += max(0, shown - 1) * _buttons_container.get_constant("separation")
	return width


# The width the containers between the panel and the tab row take from it.
func _wbt_row_margins() -> float:
	var total := 0.0
	var node: Node = _buttons_container.get_parent()
	while node != null:
		if node is MarginContainer:
			total += node.get_constant("margin_left") + node.get_constant("margin_right")
		elif node is PanelContainer:
			var style: StyleBox = node.get_stylebox("panel")
			if style != null:
				total += style.get_minimum_size().x
		if node == self:
			break
		node = node.get_parent()
	return total


func _wbt_tab_font(size: int) -> DynamicFont:
	if size == WBT_TAB_FONT.size:
		return WBT_TAB_FONT
	var font: DynamicFont = _wbt_fonts.get(size)
	if font == null:
		font = WBT_TAB_FONT.duplicate()
		font.size = size
		_wbt_fonts[size] = font
	return font
