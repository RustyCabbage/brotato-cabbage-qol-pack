extends Reference

# The pack's reroll keys, one hold and one look on every screen: the level-up
# Reroll (wave_pick_keys), the solo shop's rebound key (shop_pick_keys), the
# co-op shop's F (coop_reroll_f). With the game's
# hold option on and "Reroll on press" (reroll_press) off, a key press starts
# the button's own fill (reroll_button.gd _load_button, as the game's F does
# in solo), the release (or a lost release) ends it
# through the game's cancel_loading, and a full bar presses Reroll. The
# game's _load_button returns at once without its bar (progress_reroll),
# which only the solo scenes have: a co-op button gets a copy first.
#
# The key icon: the solo Reroll shows the game's key picture (AdditionalIcon);
# a co-op Reroll gets the same picture before its text. A key other than the
# game's gets its name drawn over the picture (modules/coop_reroll_f/
# key_cap.gd).

const QRH_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const QRH_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const QRH_KEY_CAP := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/coop_reroll_f/key_cap.gd")
const QRH_BAR := "progress_reroll"
const QRH_SOLO_ICON := "AdditionalIcon"
const QRH_ICON_SIZE := Vector2(44, 44)


# True when a reroll key must be held: the game's hold option on and
# reroll_press off.
static func qrh_holds() -> bool:
	return ProgressData.settings.holding_button and not QRH_SWITCHES.qsw_on("reroll_press")


# Starts the button's fill (adding the bar when it has none). Returns
# whether a fill runs now.
static func qrh_start(button) -> bool:
	if button == null or not is_instance_valid(button) or not button.has_method("_load_button"):
		return false
	if not button.has_node(QRH_BAR):
		qrh_add_bar(button)
	if button.get("_is_loading") != true:
		button._is_loading = true
		button._load_button()
	return button.get("_is_loading") == true


# True while the button's fill runs.
static func qrh_running(button) -> bool:
	return button != null and is_instance_valid(button) and button.get("_is_loading") == true


# Ends a fill without a reroll (the game's cancel_loading empties the bar).
static func qrh_end(button) -> void:
	if not qrh_running(button):
		return
	if button.has_method("cancel_loading"):
		button.cancel_loading()
	else:
		button._is_loading = false


# A copy of the solo scene's fill bar (upgrades_ui_player_container.tscn),
# under the name the game's _load_button looks for. It stays for the
# button's life: empty, it draws nothing, and vanilla co-op never reads it.
static func qrh_add_bar(button: Control) -> void:
	if button.has_node(QRH_BAR):
		return
	var bar := ProgressBar.new()
	bar.name = QRH_BAR
	bar.modulate = QRH_PALETTE.QPL_KEY
	bar.self_modulate = QRH_PALETTE.QPL_KEY_BACK
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.focus_mode = Control.FOCUS_NONE
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.step = 0.001
	bar.value = 0.0
	bar.percent_visible = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color.white
	fill.border_color = Color.transparent
	fill.set_border_width_all(3)
	fill.set_corner_radius_all(12)
	bar.add_stylebox_override("fg", fill)
	bar.add_stylebox_override("bg", StyleBoxEmpty.new())
	button.add_child(bar)
	bar.set_anchors_and_margins_preset(Control.PRESET_WIDE)


# Shows the reroll key on a Reroll button, or takes it away. Solo: the
# scene's own key picture stays, and a rebound key's name (rebound) is drawn
# over it. Co-op: the game's key picture (ui_info, F on a keyboard) goes
# before the text, inside the button's row (HBoxContainer; the button sizes
# itself to that row), named icon_name, with the name drawn over it when
# rebound. The cap is cap_name.
static func qrh_show_key(
	button: Control, player_index: int, show: bool, key_name: String, rebound: bool, icon_name: String, cap_name: String
) -> void:
	if button == null or not is_instance_valid(button):
		return
	var icon = null
	if RunData.is_coop_run:
		icon = qrh_set_icon(button, icon_name, show, player_index)
	else:
		icon = button.get_node_or_null(QRH_SOLO_ICON)
	if icon is TextureRect:
		QRH_KEY_CAP.crf_show_on(icon, cap_name, key_name, show and rebound, button.get_font("font"))


# The co-op key picture in the button's row, after its margin. Hidden, it
# has no size: the button adds up hidden children's widths too. Returns the
# picture, or null.
static func qrh_set_icon(button: Control, icon_name: String, show: bool, player_index: int):
	var row = button.get_node_or_null("HBoxContainer")
	if row == null:
		return null
	var icon = row.get_node_or_null(icon_name)
	if icon == null:
		if not show:
			return null
		icon = TextureRect.new()
		icon.name = icon_name
		icon.expand = true
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		row.move_child(icon, min(1, row.get_child_count() - 1))
	if show:
		icon.texture = CoopService.get_player_key_texture("ui_info", player_index)
		icon.rect_min_size = QRH_ICON_SIZE
	else:
		icon.rect_min_size = Vector2.ZERO
		icon.rect_size = Vector2.ZERO
	icon.visible = show
	return icon
