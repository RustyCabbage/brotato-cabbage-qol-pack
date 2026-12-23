extends Reference

# Starting weapon selection with the pack's parts: every box in the panel row
# keeps one height whatever is focused, so the screen does not jump from weapon
# to weapon, and the unused height goes to the weapon grid. Used by
# select_set_bonuses, select_tiers and select_character; calling it again for
# the same panel does nothing.

const QSL_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
# Height of the panel row: a two-set weapon with the tier line, in two player
# co-op, needs about this much, and leaves the grid room for three rows.
const QSL_HEIGHT := 560.0
# Added to the description view's minimum (265), so text is sized for the room
# the view has from the first frame. Header, view and tier line still fit the
# row under a two line weapon name.
const QSL_VIEW_EXTRA := 20.0


static func qsl_steady(panel: Control) -> void:
	# The row holding the panels, so the locked panel has the same height.
	var row: Control = panel.get_parent().get_parent()
	row.rect_min_size.y = max(row.rect_min_size.y, QSL_HEIGHT)
	# The grid takes all the height left over, which the game splits above and
	# below the screen's contents, and the spacer above it goes.
	var column: Node = row.get_parent()
	column.get_node("VBoxContainerEmptySpace3").hide()
	column.get_node("Inventories").size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.rect_min_size.y = QSL_HEIGHT
	var description = panel.get_node("MarginContainer/VBoxContainer/ItemDescription")
	description.reduce_scroll_min_height(-QSL_VIEW_EXTRA)
	# tooltip_fit grows the view to its text; here long text shrinks or
	# scrolls inside the fixed box.
	if description.has_method(QSL_CONTRACTS.QCT_TTF_WATCHER):
		var watcher = description.call(QSL_CONTRACTS.QCT_TTF_WATCHER)
		if watcher != null and is_instance_valid(watcher):
			watcher.queue_free()
