extends VBoxContainer

# settings_tab: the preview under a picker with "x-preview": "counter_size"
# (previews.gd; wave_damage_counter_text_size): a counter's total line and
# one row (a Pistol icon and a figure) drawn as the HUD draws them, at the
# chosen size (modules/wave_damage_counter/text_size.gd,
# shared/counter_panel.gd). Its height is that of the largest size, so rows
# below do not jump.

const QCV_TEXT_SIZE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/text_size.gd")
const QCV_QCP := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/counter_panel.gd")
const QCV_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const QCV_FONT := preload("res://resources/fonts/actual/base/font_35_outline.tres")
const QCV_LARGE := "large"
const QCV_TOTAL := 1234
const QCV_ROW := 567
const QCV_ICON_DATA := "res://weapons/ranged/pistol/1/pistol_data.tres"

var _qcv_total_font: DynamicFont = null
var _qcv_row_font: DynamicFont = null
var _qcv_total: Label = null
# shared/counter_panel.gd qcp_make_row's [row, icon, label, tier_bg, ...].
var _qcv_row := []


func qcv_build() -> void:
	name = "CounterPreview"
	mouse_filter = MOUSE_FILTER_IGNORE
	add_constant_override("separation", 0)
	_qcv_total_font = QCV_FONT.duplicate()
	_qcv_row_font = QCV_FONT.duplicate()
	_qcv_total = Label.new()
	_qcv_total.mouse_filter = MOUSE_FILTER_IGNORE
	_qcv_total.add_font_override("font", _qcv_total_font)
	_qcv_total.text = Text.text("DAMAGE_DEALT", [QCV_FIGURES.qfg_int(QCV_TOTAL)])
	add_child(_qcv_total)
	var holder := HBoxContainer.new()
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(holder)
	_qcv_row = QCV_QCP.qcp_make_row(holder, _qcv_row_font, 0.0, true)
	_qcv_row[1].texture = qcv_icon()
	_qcv_row[2].text = QCV_FIGURES.qfg_int(QCV_ROW)
	QCV_QCP.qcp_set_tier(_qcv_row[3], 0)
	_qcv_row[0].show()


# Sizes for `size_name` (small, medium or large; anything else reads medium).
func qcv_show(size_name: String) -> void:
	if _qcv_total == null:
		return
	var sizes: Dictionary = QCV_TEXT_SIZE.WDC_SIZES.get(size_name, QCV_TEXT_SIZE.WDC_SIZES[QCV_TEXT_SIZE.WDC_DEFAULT])
	_qcv_total_font.size = sizes.total
	_qcv_row_font.size = sizes.row
	QCV_QCP.qcp_resize_rows([_qcv_row], float(sizes.icon))
	var large: Dictionary = QCV_TEXT_SIZE.WDC_SIZES[QCV_LARGE]
	var probe: DynamicFont = QCV_FONT.duplicate()
	probe.size = large.total
	var tallest: float = probe.get_height()
	probe.size = large.row
	tallest += max(probe.get_height(), float(large.icon))
	rect_min_size.y = tallest


# The Pistol's icon (tier 1), or null when the game lacks it.
static func qcv_icon() -> Texture:
	if not ResourceLoader.exists(QCV_ICON_DATA):
		return null
	var data = load(QCV_ICON_DATA)
	if data == null:
		return null
	var icon = data.get("icon")
	if not icon is Texture:
		return null
	return icon
