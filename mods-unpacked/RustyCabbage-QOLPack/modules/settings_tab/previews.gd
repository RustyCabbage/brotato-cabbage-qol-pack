extends Reference

# settings_tab: the preview row under a picker with "x-preview":
# - "text_scale" (text_fit_min_size): a line in the game's description font
#   at the chosen share of its size (shared/text_floor.gd).
# - "counter_size" (wave_damage_counter_text_size): a counter's total and one
#   row at the chosen size (counter_preview.gd).
# The row's height stays that of the largest choice, so rows below do not
# jump.

const QPV_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const QPV_FLOOR := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text_floor.gd")
const QPV_COUNTER := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/settings_tab/counter_preview.gd")
const QPV_FONT := "res://resources/fonts/actual/base/font_smallest_text.tres"
const QPV_TEXT := "settings_tab.preview_16_melee_damage"
const QPV_TEXT_SCALE := "text_scale"
const QPV_COUNTER_SIZE := "counter_size"


# Adds the preview row of `kind` under rows, indented by indent px, and
# returns the preview (a Label or counter_preview.gd), or null for no kind.
static func qpv_add(rows: Container, key: String, kind: String, indent: float, colour: Color) -> Control:
	if kind != QPV_TEXT_SCALE and kind != QPV_COUNTER_SIZE:
		return null
	var row := HBoxContainer.new()
	row.name = key + "_preview"
	var gap := Control.new()
	gap.rect_min_size = Vector2(indent, 0)
	row.add_child(gap)
	var preview: Control = null
	if kind == QPV_COUNTER_SIZE:
		preview = QPV_COUNTER.new()
		preview.qcv_build()
	else:
		var label := Label.new()
		label.name = "Preview"
		label.text = QPV_TXT.t(QPV_TEXT) % []
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_color_override("font_color", colour)
		preview = label
	row.add_child(preview)
	rows.add_child(row)
	return preview


# Shows `value` (the picker's stored choice) in the preview.
static func qpv_show(preview, value) -> void:
	if preview == null or not is_instance_valid(preview):
		return
	if preview.has_method("qcv_show"):
		preview.qcv_show(str(value))
		return
	var base = load(QPV_FONT)
	if not base is DynamicFont or not preview is Label:
		return
	var ratio: float = QPV_FLOOR.tfl_ratio_of(str(value))
	var font: DynamicFont = base.duplicate()
	font.size = int(max(1, round(base.size * ratio)))
	preview.add_font_override("font", font)
	preview.rect_min_size.y = base.get_height()
