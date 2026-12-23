extends Reference

# Solo only: the box that holds the damage, healing and materials panels on
# the end-of-wave screen (level up and item boxes), a strip along the bottom
# of the screen, each panel on one line, as many rows as fit, then "+N more".
# Shared by the three counters (whichever adds a panel first makes it). The
# HUD panels hide while it shows, since they would sit over the first upgrade
# card (solo_strip_box.gd). Co-op has none: the game hides the HUD there, and
# the breakdown is a page after the stats in each player's column
# (wave_breakdown_tab). With solo_wave_layout on there is no box: the HUD
# panels stay where they are in the wave, and an empty column at the left of
# the screen's row, as wide as the widest of them, keeps the cards clear of
# them (counter_column.gd).

const WDC_END_BOX_NAME := "QolEndBreakdown"
const WDC_END_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
const WDC_MARGIN := 24.0
const WDC_STRIP_BOX := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/solo_strip_box.gd")
# Rows a solo strip line can hold before the width limit applies.
const WDC_STRIP_MAX_ROWS := 12
# solo_wave_layout's empty column under the HUD panels: its name in the
# screen's row; it sizes itself to the widest panel (counter_column.gd).
const WDC_COLUMN_NAME := "SwlCounters"
const WDC_COLUMN := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/counter_column.gd")


# The box for a player, made on first use; null in co-op or when the screen
# is missing.
static func wdc_end_box(main, player_index: int) -> Control:
	if RunData.is_coop_run or player_index != 0:
		return null
	return _wdc_solo_box(main)


static func _wdc_solo_box(main) -> Control:
	var parent = main.get("_upgrades_ui")
	if not is_instance_valid(parent):
		return null
	var box = parent.get_node_or_null(WDC_END_BOX_NAME)
	if box != null:
		return box
	var row = _wdc_column_row(parent)
	if row != null and _wdc_has_layout(parent):
		# No box: the HUD panels stay in place, the cards keep clear of them.
		if row.get_node_or_null(WDC_COLUMN_NAME) == null:
			var holder: Control = WDC_COLUMN.new()
			holder.name = WDC_COLUMN_NAME
			holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.rect_min_size.x = WDC_COLUMN.WDC_MIN_WIDTH
			row.add_child(holder)
			row.move_child(holder, 0)
		return null
	box = WDC_STRIP_BOX.new()
	box.name = WDC_END_BOX_NAME
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGN_END
	box.add_constant_override("separation", 4)
	box.anchor_right = 1.0
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.margin_left = WDC_MARGIN
	box.margin_right = -WDC_MARGIN
	box.margin_top = -WDC_MARGIN
	box.margin_bottom = -WDC_MARGIN
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	parent.add_child(box)
	return box


# True when solo_wave_layout built this screen (its stacked cards), so the
# column follows the screen, not a switch changed since.
static func _wdc_has_layout(upgrades_ui) -> bool:
	var cards = upgrades_ui.get("_player_container1")
	if not is_instance_valid(cards):
		return false
	var stacked = cards.get(WDC_END_CONTRACTS.QCT_SWL_CARDS)
	return stacked is Array and not stacked.empty()


# The solo screen's row of columns (weapons, cards, stats), or null.
static func _wdc_column_row(upgrades_ui) -> Control:
	var cards = upgrades_ui.get("_player_container1")
	if not cards is Control or not is_instance_valid(cards):
		return null
	return cards.get_parent() as HBoxContainer


# [columns, max rows, share shown, one-line strip, rows at the left] for a
# panel in the strip.
static func wdc_end_layout(_max_rows: int, _box: Node = null) -> Array:
	return [1, WDC_STRIP_MAX_ROWS, true, true, false]


# How many rows of a strip line fit in width, given the total's width and each
# row's (widths); extra: sources with no row; reserve: the width kept for
# "+N more" when not all fit.
static func wdc_strip_fit(total_w: float, widths: Array, extra: int, width: float, sep: float, reserve: float) -> int:
	var all_w := total_w
	for w in widths:
		all_w += sep + w
	if extra == 0 and all_w <= width:
		return widths.size()
	var used := total_w + sep + reserve
	for i in widths.size():
		if used + sep + widths[i] > width:
			return i
		used += sep + widths[i]
	return widths.size()
