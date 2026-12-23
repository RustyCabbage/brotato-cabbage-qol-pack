extends Reference

# wave_breakdown_tab, co-op: a page after the stats pages in each player's
# carousel (shop and end-of-wave screen), titled after the wave ("Wave 7"),
# holding the same list as the solo stats panel's wave tab (wave_list.gd), in
# a panel styled like the stats panel. Added last, so the game's focus code,
# which checks the first pages by number, is unchanged. Only while the list
# has anything to show as the page is built (wave_list.gd wbt_counters_on). A
# second page after it, titled "Run", lists the whole run so far; on the
# co-op end-of-run screen the wave page lists the last wave ("Wave 20" after
# a win). Turned off mid-screen, the carousel ends at the stats again
# (wbt_sync); turned on, the pages return.

const WBT_LIST := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_breakdown_tab/wave_list.gd")
const WBT_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WBT_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
const WBT_PAGE_NAME := "QolWavePage"
const WBT_HEADING_NAME := "QolWaveHeading"
const WBT_RUN_PAGE_NAME := "QolRunPage"
const WBT_MARGIN := 20
const WBT_DEFAULT_HEIGHT := 600.0
# Carousel meta: its last page with the pack's pages.
const WBT_MAX_META := WBT_CONTRACTS.QCT_WBT_MAX_META


static func wbt_counters_on() -> bool:
	return WBT_LIST.wbt_counters_on()


# Adds the page to carousel; stats: a stats panel of the same column, for the
# look and size; column: the player's column, read for its player_index.
# run: the whole run's figures; final: at the end of a run (they no longer
# change). Returns the list, or null when nothing was added.
static func wbt_add_page(carousel, stats: Control, column: Object, run := false, final := false):
	if not is_instance_valid(carousel) or not wbt_counters_on():
		return null
	var headings = carousel.get("_headings")
	var content = carousel.get("_content")
	if not headings is Node or not content is Node or headings.get_child_count() == 0:
		return null
	var page_name: String = WBT_RUN_PAGE_NAME if run else WBT_PAGE_NAME
	if content.has_node(page_name):
		return null
	if content.get_child_count() != headings.get_child_count():
		return null
	var heading: Control = headings.get_child(headings.get_child_count() - 1).duplicate()
	heading.name = WBT_HEADING_NAME + ("Run" if run else "")
	heading.set("text", WBT_LIST.wbt_run_text() if run else WBT_LIST.wbt_wave_text(RunData.current_wave))
	headings.add_child(heading)

	var last: Control = content.get_child(content.get_child_count() - 1)
	var page := CenterContainer.new()
	page.name = page_name
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for margin in [MARGIN_LEFT, MARGIN_TOP, MARGIN_RIGHT, MARGIN_BOTTOM]:
		page.set_anchor(margin, last.get_anchor(margin))
		page.set_margin(margin, last.get_margin(margin))
	var panel := PanelContainer.new()
	if is_instance_valid(stats):
		panel.add_stylebox_override("panel", stats.get_stylebox("panel"))
		panel.rect_min_size = stats.rect_min_size
	var inner := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		inner.add_constant_override("margin_" + side, WBT_MARGIN)
	var height: float = WBT_DEFAULT_HEIGHT
	if is_instance_valid(stats) and stats.rect_min_size.y > 2 * WBT_MARGIN:
		height = stats.rect_min_size.y - 2 * WBT_MARGIN
	var list = WBT_LIST.new()
	list.name = "QolWaveList"
	list.wbt_index_from = column
	list.wbt_run = run
	list.wbt_final = final
	# Co-op focus belongs to each player's focus emulator: rows take none.
	list.wbt_rows_focusable = false
	panel.add_child(inner)
	inner.add_child(list)
	page.add_child(panel)
	content.add_child(page)
	list.wbt_setup(height)

	if int(carousel.get("max_index")) >= 0:
		carousel.max_index += 1
	carousel.set_meta(WBT_MAX_META, carousel._get_max_index())
	# Shows only the current page again, the new one included.
	carousel.index = carousel.index
	return list


# Follows the live switch (called each frame by the column): off, the
# carousel's last page is the one before the wave page, so the arrows, the
# triggers and coop_shop_hotkeys' keys stop there, and a pack page on show
# gives way to it; on, the last page is the run page again.
static func wbt_sync(carousel) -> void:
	if not is_instance_valid(carousel) or not carousel.has_meta(WBT_MAX_META):
		return
	var content = carousel.get("_content")
	if not content is Node or not content.has_node(WBT_PAGE_NAME):
		return
	var last: int = carousel.get_meta(WBT_MAX_META)
	if not WBT_SWITCHES.qsw_on("wave_breakdown_tab"):
		last = content.get_node(WBT_PAGE_NAME).get_index() - 1
	if carousel._get_max_index() == last:
		return
	carousel.max_index = last
	var before: int = carousel.index
	# The setter clamps the page and shows only it.
	carousel.index = before
	if carousel.index != before:
		carousel.emit_signal("index_changed", carousel.index)
