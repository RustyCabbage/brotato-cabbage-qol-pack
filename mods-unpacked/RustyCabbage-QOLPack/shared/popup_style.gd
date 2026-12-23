extends Reference

# One look for the drop-down lists the pack adds or uses (OptionButton
# popups, pickers): the game's popup panel is see-through, so what is behind
# it shows through the choices. Used by run_history (filters, character
# picker) and codex_class_filter (class list).

const QPS_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")


static func qps_panel() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = QPS_PALETTE.QPL_POPUP_BACK
	style.border_color = QPS_PALETTE.QPL_POPUP_BORDER
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style


# Gives an OptionButton's list the opaque panel.
static func qps_style_list(button: OptionButton) -> void:
	if button != null and is_instance_valid(button):
		button.get_popup().add_stylebox_override("panel", qps_panel())
