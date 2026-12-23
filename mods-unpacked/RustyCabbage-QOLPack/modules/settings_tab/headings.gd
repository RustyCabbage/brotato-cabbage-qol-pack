extends Reference

# Sub-headings inside a tab of the QOL Pack options page (Controls: Toggles,
# Keyboard, Controller). A top-level row names its group with "x-group"; the
# rows of one group are next to each other in the manifest (scripts/check.py),
# and a heading goes above the first one shown. A heading takes no focus.

const QHD_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const QHD_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const QHD_META := "qhd_group"
const QHD_GAP := 16.0
const QHD_TEXT := {
	"toggles": "settings_tab.group_toggles",
	"keyboard": "settings_tab.group_keyboard",
	"controller": "settings_tab.group_controller",
}


static func qhd_add(rows: Container, prop: Dictionary, font: Font) -> void:
	var group := str(prop.get("x-group", ""))
	if not QHD_TEXT.has(group) or (rows.has_meta(QHD_META) and rows.get_meta(QHD_META) == group):
		return
	rows.set_meta(QHD_META, group)
	if rows.get_child_count() > 0:
		var gap := Control.new()
		gap.rect_min_size = Vector2(0, QHD_GAP)
		rows.add_child(gap)
	var heading := Label.new()
	heading.name = "Heading_" + group
	heading.text = QHD_TXT.t(QHD_TEXT[group])
	heading.add_color_override("font_color", QHD_PALETTE.QPL_NOTICE)
	if font != null:
		heading.add_font_override("font", font)
	rows.add_child(heading)
