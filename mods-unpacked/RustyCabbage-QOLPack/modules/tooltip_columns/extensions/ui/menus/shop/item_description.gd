extends "res://ui/menus/shop/item_description.gd"

# tooltip_columns: in an item pop-up (shop, inventory, co-op pop-ups), an item
# with many short effect lines (a Tumor with many mutations) shows them in two
# columns, filled down the left then the right in the game's order. The pack's
# summary lines at the top (DPS, EHP), lines too wide for half the panel, and
# the pack's lines with no game effect (tracking text, payback, last wave)
# stay full width; full-width lines that came before the last short line sit
# above the columns, the rest below. The panel grows only as far as the two
# columns need, never past the room its pop-up has. Rules in columns.gd.
#
# The pop-up arranges the lines (tcl_arrange) after its display_item_data,
# once every fix has written its lines (inside _generate_description_effects)
# and the game has filled the pop-up's side column, which decides the room.
# Lines are measured at the size they show: character_select_fit (in
# set_item, so before this) may have shrunk the one-column text, and the
# columns keep that size.

const TCL_COLUMNS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/tooltip_columns/columns.gd")

var _tcl_box: Control = null


func set_item(item_data: ItemParentData, player_index: int, item_count := 1) -> void:
	# The game frees the old lines at the end of the frame; the old columns
	# must not hold the panel wide meanwhile.
	if is_instance_valid(_tcl_box):
		_tcl_box.hide()
	_tcl_box = null
	.set_item(item_data, player_index, item_count)


# Puts the short lines in two columns when the item has enough of them,
# room being the widest the effects box may get. Returns the box or null.
func tcl_arrange(room: float) -> Control:
	if is_instance_valid(_tcl_box) or item == null:
		return tcl_get_columns()
	var effects = get_effects()
	if not effects is VBoxContainer:
		return null
	_tcl_box = TCL_COLUMNS.arrange(effects, room)
	return _tcl_box


# The columns box this description shows, or null (smoke checks).
func tcl_get_columns() -> Control:
	return _tcl_box if is_instance_valid(_tcl_box) and not _tcl_box.is_queued_for_deletion() else null
