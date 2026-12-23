extends "res://ui/menus/shop/item_popup.gd"

# tooltip_columns: after the pop-up shows an item, its description puts many
# short lines in two columns (columns.gd), within the room the pop-up has now
# that the game has filled its side column. The pop-up is then fitted again
# through shared/popup_fit.gd, which names the order of the fixes that size
# it (font floor, columns, widen, scale) and calls each through the method it
# registered; this fix registers the columns step.
#
# The lines are arranged at the end of the frame (call_deferred), once every
# extension's display_item_data has run: wave_damage_counter may show the
# last-wave box in the side column after this one's parent call, and the room
# must count it. The Mechanize preview (_display_upgrade_preview and
# _hide_upgrade_preview) sets the description again without
# display_item_data, so it is arranged again after those too.
#
# In the solo Details panel, character_select_fit sizes the text inside
# set_item, against the description view as the last item left it (the
# pop-up is laid out only after display_item_data): after a tall item that
# widened the panel the new text kept a larger font, and fewer of its lines
# fit half the room (16 of 23 in columns instead of 21, 2026-12-20). So a
# description with columns to make is laid out at the panel's own width and
# its font floor runs first, and the lines are measured at that size,
# whatever was shown before (popup_fit.gd qpf_refit).

const TCL_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const TCL_COLUMNS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/tooltip_columns/columns.gd")
const TCL_FIT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/popup_fit.gd")

var _tcl_queued := false
# The description's effects box for the refit under way.
var _tcl_effects: Control = null


# Registers the columns step (shared/popup_fit.gd); the step itself checks
# the switch.
func _ready() -> void:
	TCL_FIT.qpf_register(self, TCL_FIT.QPF_COLUMNS, "tcl_columns_step")
	TCL_FIT.qpf_register(self, TCL_FIT.QPF_COLUMNS_POSSIBLE, "tcl_columns_possible")


func display_item_data(item_data: ItemParentData, attachment: Control, is_inventory_element := false) -> void:
	.display_item_data(item_data, attachment, is_inventory_element)
	if not TCL_SWITCHES.qsw_on("tooltip_columns"):
		return
	tcl_queue()


func _display_upgrade_preview(preview: WeaponData) -> void:
	._display_upgrade_preview(preview)
	if not TCL_SWITCHES.qsw_on("tooltip_columns"):
		return
	tcl_queue()


func _hide_upgrade_preview() -> void:
	._hide_upgrade_preview()
	if not TCL_SWITCHES.qsw_on("tooltip_columns"):
		return
	tcl_queue()


# Arranges the lines at the end of this frame, once.
func tcl_queue() -> void:
	if _tcl_queued:
		return
	_tcl_queued = true
	call_deferred("tcl_arrange_now")


# Puts the description's short lines in two columns now (see columns.gd) and
# fits the pop-up to them (shared/popup_fit.gd). Returns the columns box or
# null.
func tcl_arrange_now() -> Control:
	_tcl_queued = false
	if not TCL_SWITCHES.qsw_on("tooltip_columns") or _panel == null:
		return null
	var description = _panel.get("_item_description")
	if description == null or not is_instance_valid(description) or not description.has_method("tcl_arrange"):
		return null
	if description.tcl_get_columns() != null:
		return description.tcl_get_columns()
	var effects = description.get_effects()
	if not effects is Control:
		return null
	_tcl_effects = effects
	var box = TCL_FIT.qpf_refit(self)
	_tcl_effects = null
	if not box is Control:
		return null
	if not TCL_FIT.qpf_held(self) and visible and is_instance_valid(_attachment):
		# Placed again for its new size, so it stays on screen.
		set_pos_from(_attachment, _panel)
	return box


# The columns step: the lines in two columns within the room the pop-up has.
func tcl_columns_step():
	if _tcl_effects == null or not is_instance_valid(_tcl_effects) or _panel == null:
		return null
	var description = _panel.get("_item_description")
	if description == null or not is_instance_valid(description) or not description.has_method("tcl_arrange"):
		return null
	return description.tcl_arrange(TCL_COLUMNS.room_for(self, _tcl_effects))


func tcl_columns_possible() -> bool:
	return _tcl_effects != null and is_instance_valid(_tcl_effects) and TCL_COLUMNS.could_arrange(_tcl_effects)
