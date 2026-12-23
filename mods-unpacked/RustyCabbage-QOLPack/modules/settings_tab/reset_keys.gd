extends Node

# settings_tab: Reset keys, a button above Defaults on a
# tab with key rows ("x-keys"; the Controls tab). It puts only that tab's key
# rows back to their default keys, in one write; switches and pickers stay.
# Two presses, as Defaults: the first turns its label into "Reset keys?",
# which goes back when focus leaves the button, the tab changes or the page
# closes (settings_page.gd qst_disarm_defaults). A child of the page.

const QRK_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const QRK_LABEL := "settings_tab.reset_keys"
const QRK_CONFIRM := "settings_tab.reset_keys_confirm"
const QRK_WIDTH := 262.0

# The page (settings_page.gd).
var qrk_page = null
var qrk_button: Button = null
var _qrk_armed := false


# Adds the button to side, before its last child (Defaults).
func qrk_add_button(side: Container, font: Font) -> void:
	qrk_button = Button.new()
	qrk_button.name = "ResetKeys"
	qrk_button.text = QRK_TXT.t(QRK_LABEL)
	qrk_button.rect_min_size = Vector2(QRK_WIDTH, 0)
	qrk_button.rect_min_size.y = 56
	qrk_button.hide()
	if font != null:
		qrk_button.add_font_override("font", font)
	if qrk_button.connect("pressed", self, "_qrk_on_pressed") != OK:
		push_warning("settings_tab: connect failed")
	if qrk_button.connect("focus_exited", self, "qrk_disarm") != OK:
		push_warning("settings_tab: connect failed")
	side.add_child(qrk_button)
	side.move_child(qrk_button, max(0, side.get_child_count() - 2))


# The key rows of tab `index`.
func qrk_rows(index: int) -> Array:
	var out := []
	for key in qrk_page._qst_tab_keys(index):
		if qrk_page._qst_properties[key].get("x-keys") == true:
			out.append(key)
	return out


# Shown only on a tab with key rows.
func qrk_show(index: int) -> void:
	if qrk_button != null:
		qrk_button.visible = not qrk_rows(index).empty()


func qrk_disarm() -> void:
	_qrk_armed = false
	if qrk_button != null:
		qrk_button.text = QRK_TXT.t(QRK_LABEL)


# First press: "Reset keys?"; the second resets the shown tab's keys.
func _qrk_on_pressed() -> void:
	if not _qrk_armed:
		_qrk_armed = true
		qrk_button.text = QRK_TXT.t(QRK_CONFIRM)
		return
	qrk_disarm()
	qrk_reset(qrk_page.qst_current_tab)


# Puts every key row of tab `index` back to its default keys in one write.
# Returns false when it failed.
func qrk_reset(index: int) -> bool:
	return qrk_page._qst_reset_tab(index, true)
