extends PanelContainer

# solo_wave_layout: the panel right of the stats on the solo end-of-wave
# screen, with tabs Inventory (weapons and items, the game's inventory
# grids, pop-ups on hover as in the shop), Wave and Run (wave_breakdown_tab's
# lists, while that fix is on and the lists have anything to show). Keys 2, 5 and 6 turn to them
# and 1 goes back to the cards, the numbers the co-op pages use
# (coop_shop_hotkeys' page_keys.gd), while "Page hotkeys" is on.

const SWL_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const SWL_KEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/coop_shop_hotkeys/page_keys.gd")
const SWL_LIST := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_breakdown_tab/wave_list.gd")
# Game scene, loaded on first use (no preload of game files).
const SWL_INVENTORY_PATH := "res://ui/menus/shop/inventory_container.tscn"
const SWL_TAB_FONT := preload("res://resources/fonts/actual/base/font_22.tres")
const SWL_INVENTORY_TAB := 0
const SWL_WAVE_TAB := 1
const SWL_RUN_TAB := 2
# Keys (0 for key 1) and what they do here.
const SWL_CARDS_KEY := 0
const SWL_KEY_TABS := {1: SWL_INVENTORY_TAB, 4: SWL_WAVE_TAB, 5: SWL_RUN_TAB}
# Height of a tab's page: the panel's room on a 1080 px high screen below its
# 100 px top margin and the tabs; a taller viewport adds its extra height
# (shared/hud_fit.gd qhf_page_height). Pages scroll past it, so the panel
# never makes the screen's row taller.
const SWL_PAGE_HEIGHT := 760.0
const SWL_HUD_FIT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/hud_fit.gd")
# Inventory grid columns: three slots fit the panel's 400 px.
const SWL_COLUMNS := 3
const SWL_REFRESH_S := 0.5

var swl_tab := SWL_INVENTORY_TAB
var swl_buttons := []
var swl_pages := []
var swl_weapons = null
var swl_items = null
# The cards' player container, for key 1.
var swl_cards_panel: Control = null
var _swl_stamp := ""
var _swl_wait := 0.0


# stats: the stats panel beside, whose look and tab buttons this copies.
func swl_setup(stats: Control, cards_panel: Control) -> void:
	swl_cards_panel = cards_panel
	name = "SwlSidePanel"
	pause_mode = PAUSE_MODE_PROCESS
	var style = stats.get_stylebox("panel")
	if style != null:
		add_stylebox_override("panel", style)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_constant_override("margin_" + side, 16)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_constant_override("separation", 12)
	margin.add_child(box)
	var tabs := HBoxContainer.new()
	tabs.add_constant_override("separation", 2)
	box.add_child(tabs)
	var model = stats.get("_primary_tab")
	var titles := [tr("INVENTORY"), SWL_LIST.wbt_wave_text(RunData.current_wave), SWL_LIST.wbt_run_text()]
	var lists_on := swl_lists_on()
	for i in titles.size():
		# The game's tab script and groups, not its signals (Primary's).
		var button: Button = model.duplicate(DUPLICATE_SCRIPTS | DUPLICATE_GROUPS) if model is Button else Button.new()
		button.name = "SwlTab%d" % i
		button.text = titles[i]
		button.rect_min_size.x = 0
		button.clip_text = false
		button.add_font_override("font", SWL_TAB_FONT)
		button.visible = i == SWL_INVENTORY_TAB or lists_on
		var swl_err = button.connect("pressed", self, "swl_show_tab", [i])
		tabs.add_child(button)
		swl_buttons.append(button)
	var page := ScrollContainer.new()
	page.name = "SwlInventory"
	var swl_height: float = SWL_HUD_FIT.qhf_page_height(stats, SWL_PAGE_HEIGHT)
	page.rect_min_size.y = swl_height
	page.scroll_horizontal_enabled = false
	box.add_child(page)
	var inventory := VBoxContainer.new()
	inventory.add_constant_override("separation", 12)
	inventory.size_flags_horizontal = SIZE_EXPAND_FILL
	page.add_child(inventory)
	swl_weapons = _swl_new_grid(inventory, SWL_COLUMNS, 2)
	swl_items = _swl_new_grid(inventory, SWL_COLUMNS, 4)
	swl_pages.append(page)
	for run in [false, true]:
		var list: ScrollContainer = SWL_LIST.new()
		list.name = "SwlRunList" if run else "SwlWaveList"
		list.wbt_run = run
		list.hide()
		box.add_child(list)
		list.wbt_setup(swl_height)
		swl_pages.append(list)
	swl_refresh_inventory()
	swl_show_tab(SWL_INVENTORY_TAB)


func _swl_new_grid(parent: Control, columns: int, rows: int):
	var grid = load(SWL_INVENTORY_PATH).instance()
	grid.authorize_sorting = false
	grid.reserve_column_count = columns
	grid.reserve_row_count = rows
	parent.add_child(grid)
	return grid


# True when the Wave and Run tabs have something to list.
func swl_lists_on() -> bool:
	return SWL_SWITCHES.qsw_on("wave_breakdown_tab") and SWL_LIST.wbt_counters_on()


func swl_show_tab(tab: int) -> void:
	if tab < 0 or tab >= swl_pages.size() or not swl_buttons[tab].visible:
		return
	swl_tab = tab
	# A key press leaves the focus on the tab clicked last, which keeps its
	# lit look: the focus moves to the shown tab, as the game's stats panel
	# moves it to Secondary.
	var focus = get_focus_owner()
	if focus != null and swl_buttons.has(focus) and focus != swl_buttons[tab]:
		swl_buttons[tab].grab_focus()
	for i in swl_pages.size():
		swl_pages[i].visible = i == tab
		_swl_set_flat(swl_buttons[i], i == tab)
	if tab != SWL_INVENTORY_TAB:
		swl_pages[tab].wbt_refresh()


# The game's tabs: the shown one is flat. While the focus emulator holds a
# button's look it keeps the real value in a meta (stats_container.gd
# _set_flat does the same).
static func _swl_set_flat(button: Button, value: bool) -> void:
	if button.has_meta("original_flat"):
		button.set_meta("original_flat", value)
		return
	button.flat = value


# Weapons and items as held now; read again only when they changed.
func swl_refresh_inventory() -> void:
	if swl_weapons == null:
		return
	var weapons: Array = RunData.get_player_weapons(0)
	var items: Array = RunData.get_player_items(0)
	var stamp: String = "%d:%d:%d" % [weapons.size(), items.size(), RunData.get_player_effect(Keys.weapon_slot_hash, 0)]
	for weapon in weapons:
		stamp += ":" + str(weapon.my_id_hash)
	if stamp == _swl_stamp:
		return
	_swl_stamp = stamp
	swl_weapons.set_data("", Category.WEAPON, weapons)
	var slots: int = RunData.get_player_effect(Keys.weapon_slot_hash, 0)
	swl_weapons.set_label(tr("WEAPONS") + " (%d/%d)" % [weapons.size(), slots])
	swl_items.set_data("ITEMS", Category.ITEM, items, true, true)


# The panel exists only once built and stays until the screen is built
# again (next wave), whatever the switch, so it reads no switch of its own.
func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_swl_wait -= delta
	if _swl_wait > 0.0:
		return
	_swl_wait = SWL_REFRESH_S
	if swl_tab == SWL_INVENTORY_TAB:
		swl_refresh_inventory()


# Unhandled, so a key the screen's other parts use first stays theirs.
func _unhandled_key_input(event: InputEventKey) -> void:
	if not SWL_SWITCHES.qsw_on("coop_shop_hotkeys"):
		return
	if not is_visible_in_tree() or get_tree().paused:
		return
	var key: int = SWL_KEYS.page_for_event(event)
	if key == SWL_CARDS_KEY:
		if is_instance_valid(swl_cards_panel) and swl_cards_panel.is_visible_in_tree():
			swl_cards_panel.focus()
			get_tree().set_input_as_handled()
		return
	if not SWL_KEY_TABS.has(key) or not swl_buttons[SWL_KEY_TABS[key]].visible:
		return
	swl_show_tab(SWL_KEY_TABS[key])
	if SWL_KEY_TABS[key] == SWL_INVENTORY_TAB:
		swl_focus_first_slot()
	get_tree().set_input_as_handled()


# The focus on the Inventory tab's first weapon (else its first item), as
# key 2 does on the other end-of-wave and end-of-run screens.
func swl_focus_first_slot() -> void:
	swl_refresh_inventory()
	var first = SWL_KEYS.first_slot(swl_weapons, swl_items)
	if first != null:
		first.grab_focus()
