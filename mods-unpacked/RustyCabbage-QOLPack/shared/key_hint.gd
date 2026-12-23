extends Reference

# Key hints, one look on every screen: a small key cap in a button's
# top-right corner, inside it, naming the pack key that presses the button
# (level-up cards, item box Take / Recycle / Mechanize choices, shop offers
# and Go). The cap is the game's key picture with the key's name drawn over
# it (modules/coop_reroll_f/key_cap.gd), or a plain cap of the same colours
# where no picture is found. About the height of the button's text line.
# A name longer than one letter ("Shift") gets a wider plain cap, so it stays
# readable. On a small button whose middle is full (a shop offer's price), the
# cap sits centred on the corner instead of inside it (on_corner).
# Each screen decides when its hints show (keyboard in use, switch and picker
# on) and calls qkh_set; a hint that goes is freed, so nothing of the pack
# stays on a button while its switch is off.

const QKH_KEY_CAP := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/coop_reroll_f/key_cap.gd")
const QKH_NAME := "QolKeyHint"
const QKH_CAP_NAME := "QolKeyHintCap"
const QKH_SOLO_ICON := "AdditionalIcon"
# Gap to the button's edges, and the cap's side as a share of the text line.
const QKH_INSET := 4.0
const QKH_SHARE := 0.8
const QKH_MIN_SIDE := 16.0
const QKH_MAX_SIDE := 32.0
# Room around a long name in a wide cap, as a share of the side.
const QKH_WIDE_PAD := 0.5


# Shows key_name's cap on button, or takes it away (show false or no name).
# picture: the game's key picture to draw over (qkh_picture), or null.
# on_corner: centre the cap on the button's corner, half outside.
# node_name: a hint of its own beside another screen's (pad_triggers).
static func qkh_set(
	button, key_name: String, show: bool, picture: Texture = null, on_corner: bool = false, node_name: String = QKH_NAME
) -> void:
	if button == null or not is_instance_valid(button) or not button is Control:
		return
	var hint = button.get_node_or_null(node_name)
	if not show or key_name == "":
		if hint != null:
			button.remove_child(hint)  # qol-own-node
			hint.queue_free()
		return
	if hint == null:
		hint = TextureRect.new()
		hint.name = node_name
		hint.expand = true
		hint.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(hint)
	var side: float = qkh_side(button)
	var width: float = qkh_width(button, key_name, side)
	# The game's key pictures are square: a wide cap is drawn plain.
	hint.texture = picture if width <= side else null
	var shift: float = -QKH_INSET
	if on_corner:
		shift = side / 2.0
	hint.anchor_left = 1.0
	hint.anchor_right = 1.0
	hint.anchor_top = 0.0
	hint.anchor_bottom = 0.0
	hint.margin_left = shift - width
	hint.margin_right = shift
	hint.margin_top = -shift
	hint.margin_bottom = -shift + side
	QKH_KEY_CAP.crf_show_on(hint, QKH_CAP_NAME, key_name, true, button.get_font("font"))
	var cap = hint.get_node_or_null(QKH_CAP_NAME)
	if cap != null and cap.crf_plain != true:
		cap.crf_plain = true
		cap.update()


# The name a button's hint shows, or "" for none.
static func qkh_name(button) -> String:
	if button == null or not is_instance_valid(button):
		return ""
	var cap = button.get_node_or_null(QKH_NAME + "/" + QKH_CAP_NAME)
	return str(cap.crf_letter) if cap != null else ""


# The cap's side: about the button's text line, never taller than the
# button allows.
static func qkh_side(button: Control) -> float:
	var font: Font = button.get_font("font")
	var line: float = font.get_height() if font != null else QKH_MAX_SIDE
	var side: float = clamp(line * QKH_SHARE, QKH_MIN_SIDE, QKH_MAX_SIDE)
	if button.rect_size.y > 0.0:
		side = min(side, max(QKH_MIN_SIDE, button.rect_size.y - 2.0 * QKH_INSET))
	return side


# The cap's width: its side for one letter, wider for a longer name drawn at
# the same letter height.
static func qkh_width(button: Control, key_name: String, side: float) -> float:
	var font: Font = button.get_font("font")
	if key_name.length() <= 1 or font == null:
		return side
	var scale: float = side * QKH_KEY_CAP.CRF_PLAIN_SHARE / max(1.0, font.get_ascent())
	return max(side, font.get_string_size(key_name).x * scale + side * QKH_WIDE_PAD)


# The game's keyboard key picture for the player: co-op asks CoopService (as
# the co-op Reroll icons do); solo takes the picture the scene's Reroll
# button shows (reroll_button, may be null). null when none is found.
static func qkh_picture(reroll_button, player_index: int) -> Texture:
	if RunData.is_coop_run:
		return CoopService.get_player_key_texture("ui_info", player_index)
	if reroll_button == null or not is_instance_valid(reroll_button):
		return null
	var icon = reroll_button.get_node_or_null(QKH_SOLO_ICON)
	if icon is TextureRect:
		return icon.texture
	return null
