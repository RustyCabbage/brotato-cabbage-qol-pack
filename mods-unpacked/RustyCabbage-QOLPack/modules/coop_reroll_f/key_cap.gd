extends Control

# coop_reroll_f: a key cap with a letter, drawn over a game key icon
# (TextureRect) that shows another letter. The game has key pictures only for
# the keys it binds (F, E, R, Space, Enter); this draws its F cap with the
# letter area painted in the cap's face colour and crf_letter on top, so G
# (or a rebound key, shared/hotkeys.gd) looks like the game's own keys. A
# long name ("Shift") shrinks to the letter area's width. Fills its parent;
# draws nothing while the parent has no texture, unless crf_plain is set: it
# then draws a plain cap of its own (a key hint where no game key picture is
# found). Also used by shared/reroll_hold.gd and shared/key_hint.gd
# (crf_show_on).

# Letter area of the game's 100 px key pictures, as fractions of the size.
const CRF_LETTER_RECT := Rect2(0.33, 0.29, 0.36, 0.42)
const CRF_FACE_POINT := Vector2(0.27, 0.5)
const CRF_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
# A plain cap: its letter area, as fractions of the size.
const CRF_PLAIN_RECT := Rect2(0.12, 0.12, 0.76, 0.76)
# Letter height as a share of the cap's side: over a key picture, on a plain cap.
const CRF_PICTURE_SHARE := 0.4
const CRF_PLAIN_SHARE := 0.6

var crf_letter := "G"
var crf_font: Font = null
# Draw a plain cap when the parent has no key picture.
var crf_plain := false
var _crf_face := CRF_PALETTE.QPL_KEY_FACE
var _crf_face_texture: Texture = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_margins_preset(Control.PRESET_WIDE)


func _draw() -> void:
	var icon = get_parent()
	var pictured: bool = icon is TextureRect and icon.texture != null
	if not pictured and not crf_plain:
		return
	var side: float = min(rect_size.x, rect_size.y)
	var origin := (rect_size - Vector2(side, side)) / 2.0
	var cover := Rect2(origin + CRF_LETTER_RECT.position * side, CRF_LETTER_RECT.size * side)
	if pictured:
		var texture: Texture = icon.texture
		if texture != _crf_face_texture:
			_crf_face_texture = texture
			_crf_face = crf_face_color(texture)
		draw_rect(cover, _crf_face)
	else:
		# A plain cap fills its rect, which is wider than tall for a long name.
		var edge: float = side * 0.06
		var pad: float = side * CRF_PLAIN_RECT.position.x
		draw_rect(Rect2(Vector2.ZERO, rect_size), CRF_PALETTE.QPL_KEY_LETTER)
		draw_rect(Rect2(Vector2(edge, edge), rect_size - Vector2(edge, edge) * 2.0), CRF_PALETTE.QPL_KEY_FACE)
		cover = Rect2(Vector2(pad, pad), rect_size - Vector2(pad, pad) * 2.0)
		origin = (rect_size - Vector2(side, side)) / 2.0
	var font: Font = crf_font if crf_font != null else get_font("font")
	if font == null:
		return
	var text_size: Vector2 = font.get_string_size(crf_letter)
	# Scale the font's letter to about 40% of a pictured cap (60% of a plain
	# one), less for a long name.
	var share: float = CRF_PICTURE_SHARE if pictured else CRF_PLAIN_SHARE
	var scale: float = side * share / max(1.0, font.get_ascent())
	scale = min(scale, cover.size.x * 1.1 / max(1.0, text_size.x))
	var at: Vector2 = origin + Vector2(side, side) / 2.0
	draw_set_transform(at, 0.0, Vector2(scale, scale))
	var base := Vector2(-text_size.x / 2.0, font.get_ascent() / 2.0 - font.get_descent() / 4.0)
	draw_string(font, base, crf_letter, CRF_PALETTE.QPL_KEY_LETTER)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# The cap's face colour, read from the picture left of its letter.
static func crf_face_color(texture: Texture) -> Color:
	var image: Image = texture.get_data()
	if image == null or image.is_empty():
		return CRF_PALETTE.QPL_KEY_FACE
	if image.is_compressed() and image.decompress() != OK:
		return CRF_PALETTE.QPL_KEY_FACE
	var point := Vector2(CRF_FACE_POINT.x * image.get_width(), CRF_FACE_POINT.y * image.get_height())
	image.lock()
	var color: Color = image.get_pixelv(point)
	image.unlock()
	return color


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		update()


# Shows a cap named cap_name with letter over icon, or hides it. font: the
# letter's font (the first call's stays).
static func crf_show_on(icon: TextureRect, cap_name: String, letter: String, show: bool, font: Font) -> void:
	var cap = icon.get_node_or_null(cap_name)
	if cap == null:
		if not show:
			return
		cap = load("res://mods-unpacked/RustyCabbage-QOLPack/modules/coop_reroll_f/key_cap.gd").new()
		cap.name = cap_name
		cap.crf_font = font
		icon.add_child(cap)
	if cap.crf_letter != letter:
		cap.crf_letter = letter
	cap.visible = show
	cap.update()
