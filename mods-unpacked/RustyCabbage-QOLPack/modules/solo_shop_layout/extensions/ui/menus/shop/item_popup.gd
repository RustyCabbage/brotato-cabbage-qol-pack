extends "res://ui/menus/shop/item_popup.gd"

# solo_shop_layout: in the solo shop the item pop-up stays in the Details
# panel (shop_layout.gd puts the panel in meta "ssl_pin") instead of opening
# beside the hovered card or slot. A pop-up taller than the panel (which
# ends above the items strip; a mechanized weapon with many lines, a Tumor
# with many mutations) first gets a wider item panel, up to the room the
# panel has beside the pop-up's side column (set bonus, tags, last-wave
# box), so its lines wrap less. Only if it is still too tall is it scaled
# down to fit, to the "Smallest text" option at most (shared/text_floor.gd,
# 70% by default; 60% before 2026-12-20). The item panel is widened for the
# scale it gets, so the scaled pop-up still fills the panel's width (vNEXT:
# before, a scaled pop-up left a strip of the panel empty on its right).
# Text still too tall at the smallest scale scrolls inside the panel (the
# game's mouse wheel and right stick scrolling): the pop-up's meta
# QCT_SSL_MAX_HEIGHT_META caps its description's scroll view, which
# tooltip_fit's watcher would otherwise grow past the panel's bottom, over
# the items strip.

const SSL_PIN_META := "ssl_pin"
const SSL_PAD := 12.0
const SSL_FLOOR := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text_floor.gd")
const SSL_POPUP_FIT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/popup_fit.gd")
const SSL_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
# Steps of the search for the largest scale that fits once the panel is widened.
const SSL_SCALE_STEPS := 6
# A RichTextLabel's font slots that _ssl_smooth_text gives filtered copies.
# Meta on a label (+ slot name): the slot had no font override before the
# filtered copy; going back clears the override.
const SSL_PLAIN_META := "ssl_plain_font_"
const SSL_TEXT_FIT_BASE: String = SSL_CONTRACTS.QCT_TEXT_FIT_BASE_META
const SSL_RICH_FONT_SLOTS := ["normal_font", "bold_font", "italics_font", "bold_italics_font", "mono_font"]

var ssl_wide := false
# The scale the widened pop-up was fitted to (1 until widened).
var ssl_wide_scale := 1.0
# Details' height the widened pop-up was fitted to: a new height (the items
# strip going to one row for a meca offer) fits it again.
var _ssl_fill_room := -1.0
# The text height the widened pop-up was fitted for, and the heights that
# caused a new fit since the item was shown: each refits once, so a fit cannot
# repeat for ever.
var _ssl_fill_need := -1.0
var _ssl_refit_needs := []
# The side column was hidden here because none of its boxes showed
# anything (the game keeps an empty tags box 350 px wide beside the panel).
var _ssl_side_hidden := false
# Boxes of the side column hidden here while empty.
var _ssl_hidden_boxes := []
# The item panel's own minimum width (the scene's), taken before widening.
var _ssl_base_width := -1.0
# A new item was set: lay it out at once before deciding, so it does not
# show narrow for a frame and then widen.
var _ssl_fresh := false
# Inside the game's display_item_data: the old item's lines may still be in
# the description, so the pop-up is not widened until it returns.
var _ssl_in_display := false
# Labels draw filtered copies of their fonts (the pop-up is scaled down).
var _ssl_smoothed := false
# Instance id of a font -> its filtered copy, and the copy's id -> the font.
var _ssl_smooth_copies := {}
var _ssl_smooth_originals := {}


# The widen and scale steps of the pop-up's refit (shared/popup_fit.gd) and
# their helpers; each follows the meta, so they do nothing outside the
# co-op style solo shop.
func _ready() -> void:
	SSL_POPUP_FIT.qpf_register(self, SSL_POPUP_FIT.QPF_WIDEN, "ssl_fit")
	SSL_POPUP_FIT.qpf_register(self, SSL_POPUP_FIT.QPF_SCALE, "ssl_fit")
	SSL_POPUP_FIT.qpf_register(self, SSL_POPUP_FIT.QPF_NARROW, "ssl_narrow")
	SSL_POPUP_FIT.qpf_register(self, SSL_POPUP_FIT.QPF_LAYOUT, "ssl_layout_now")
	SSL_POPUP_FIT.qpf_register(self, SSL_POPUP_FIT.QPF_HELD, "ssl_held")
	SSL_POPUP_FIT.qpf_register(self, SSL_POPUP_FIT.QPF_ROOM, "ssl_room")


func ssl_held() -> bool:
	return has_meta(SSL_PIN_META)


func ssl_narrow() -> void:
	ssl_set_wide(false)


# The widest the item panel may get over the Details panel, or -1 when the
# pop-up is not held over a shown panel.
func ssl_room() -> float:
	if not has_meta(SSL_PIN_META):
		return -1.0
	var pin = get_meta(SSL_PIN_META)
	if not is_instance_valid(pin) or not pin is Control:
		return -1.0
	return ssl_wide_width(pin)


func display_item_data(item_data: ItemParentData, attachment: Control, is_inventory_element := false) -> void:
	if not has_meta(SSL_PIN_META):
		.display_item_data(item_data, attachment, is_inventory_element)
		return
	ssl_set_wide(false)
	_ssl_fresh = true
	_ssl_refit_needs = []
	_ssl_in_display = true
	.display_item_data(item_data, attachment, is_inventory_element)
	_ssl_in_display = false
	# A new item starts at the top of its text, not where the last one was
	# scrolled to.
	var scroll = ssl_scroll_view()
	if scroll != null:
		scroll.scroll_vertical = 0
	ssl_fit()


# A preview changes the text without display_item_data: fit it again, once,
# from the narrow width.
func _display_upgrade_preview(preview: WeaponData) -> void:
	ssl_unfit()
	._display_upgrade_preview(preview)
	ssl_refit()


func _hide_upgrade_preview() -> void:
	ssl_unfit()
	._hide_upgrade_preview()
	ssl_refit()


func ssl_unfit() -> void:
	if has_meta(SSL_PIN_META) and not _ssl_in_display:
		ssl_set_wide(false)


func ssl_refit() -> void:
	if has_meta(SSL_PIN_META) and not _ssl_in_display:
		_ssl_fresh = true
		_ssl_refit_needs = []
		ssl_fit()


func _reposition() -> void:
	._reposition()
	ssl_fit()


# Also called each frame by shop_layout.gd: the text's height is known only
# after the game placed the pop-up for a new item.
func ssl_fit() -> void:
	# The layout sets the meta only with the switch on and stays until the
	# shop closes, so the pop-up follows the meta.
	if not has_meta(SSL_PIN_META):
		return
	var pin = get_meta(SSL_PIN_META)
	if not is_instance_valid(pin) or not pin is Control or not pin.is_visible_in_tree():
		ssl_set_wide(false)
		ssl_set_scale(1.0)
		_ssl_set_max_height(-1.0)
		var side: Control = _ssl_side()
		if side != null and _ssl_side_hidden:
			side.visible = true
			_ssl_side_hidden = false
		for box in _ssl_hidden_boxes:
			if is_instance_valid(box):
				box.visible = true
		_ssl_hidden_boxes.clear()
		return
	rect_global_position = pin.rect_global_position + Vector2(SSL_PAD, SSL_PAD)
	var bottom: float = min(pin.get_global_rect().end.y, Utils.project_height)
	var room: float = bottom - rect_global_position.y
	if _ssl_fresh and not _ssl_in_display and is_visible_in_tree():
		_ssl_fresh = false
		ssl_layout_now()
	var height: float = get_combined_minimum_size().y
	# Hidden, the pop-up still holds the last item's height.
	var shown := is_visible_in_tree()
	if shown and not _ssl_in_display and _ssl_fit_side():
		ssl_set_wide(false)
		ssl_layout_now()
	if ssl_wide and shown and not _ssl_in_display and (abs(room - _ssl_fill_room) > 1.0 or _ssl_text_changed()):
		ssl_set_wide(false)
		ssl_layout_now()
	if shown and not _ssl_in_display and not ssl_wide and ssl_text_height() > room:
		_ssl_fill(pin, room)
		height = get_combined_minimum_size().y
	var fit := 1.0
	if ssl_wide:
		fit = ssl_wide_scale
	elif height > room and height > 0.0:
		fit = max(SSL_FLOOR.tfl_ratio(), room / height)
	ssl_set_scale(fit)
	# Whatever does not fit at this scale scrolls inside the panel.
	_ssl_set_max_height(floor(room / fit) if room > 0.0 else -1.0)


# Widens the item panel and finds the largest scale, from 1 down to the
# "Smallest text" floor, at which the whole text fits the panel's height
# with the scaled pop-up filling the panel's width (a smaller scale gives a
# wider panel, so fewer wrapped lines). Laid out at once for each try.
# When even the floor is too tall, the floor is kept and the rest scrolls.
func _ssl_fill(pin: Control, room: float) -> void:
	_ssl_fill_room = room
	# Unscaled, the pop-up cannot be taller than the screen (tooltip_fit's
	# watcher stops its view there), so a scale under room / screen height
	# would leave it short of Details' bottom ("Smallest text" at 50%).
	var low: float = max(SSL_FLOOR.tfl_ratio(), room / max(1.0, float(Utils.project_height)))
	low = min(low, 1.0)
	var ratio := 1.0
	if not _ssl_fits(pin, room, 1.0):
		ratio = low
		if _ssl_fits(pin, room, low):
			var high := 1.0
			for _i in range(SSL_SCALE_STEPS):
				var middle: float = (low + high) / 2.0
				if _ssl_fits(pin, room, middle):
					low = middle
				else:
					high = middle
			ratio = low
	ssl_set_wide(true, pin, ratio)
	ssl_layout_now()
	_ssl_fill_need = ssl_text_height()


# True once when the widened pop-up's text is taller or shorter than the one
# it was fitted for (a line added after the fit).
func _ssl_text_changed() -> bool:
	var need: float = ssl_text_height()
	if abs(need - _ssl_fill_need) <= 1.0 or int(need) in _ssl_refit_needs:
		return false
	_ssl_refit_needs.append(int(need))
	return true


func _ssl_fits(pin: Control, room: float, ratio: float) -> bool:
	ssl_set_wide(true, pin, ratio)
	ssl_layout_now()
	return ssl_text_height() * ratio <= room + 0.5


func _ssl_set_max_height(value: float) -> void:
	var key: String = SSL_CONTRACTS.QCT_SSL_MAX_HEIGHT_META
	if value > 0.0:
		set_meta(key, value)
	elif has_meta(key):
		remove_meta(key)


# The description's scroll view, or null. Read by shop_layout.gd (wheel).
func ssl_scroll_view() -> ScrollContainer:
	if _panel == null or not _panel.has_method("get_description_scroll"):
		return null
	var scroll = _panel.get_description_scroll()
	return scroll if scroll is ScrollContainer else null


# The pop-up's height with its description's whole text, whatever height
# tooltip_fit's watcher has given the description's scroll view so far (it
# keeps the last item's height for a frame or more).
func ssl_text_height() -> float:
	var height: float = get_combined_minimum_size().y
	var scroll = ssl_scroll_view()
	if scroll == null or not scroll.is_visible_in_tree():
		return height
	for child in scroll.get_children():
		if child is Control and not child is ScrollBar and child.visible:
			return height - scroll.get_combined_minimum_size().y + child.get_combined_minimum_size().y
	return height


func ssl_set_scale(value: float) -> void:
	if not is_equal_approx(rect_scale.x, value):
		rect_scale = Vector2(value, value)
	_ssl_smooth_text(value < 0.999)


# The game's fonts draw unfiltered: scaled down, their letters were sampled
# by nearest pixel and looked jagged (a Tumor at 0.85).
# While the pop-up is scaled, each label of it draws a copy of its font with
# filtering and mipmaps on. Walked each frame while scaled (about 40
# controls), since the game makes new effect lines per item and text_fit
# swaps sizes. Each copy names the game's full-size font in text_fit's base
# meta, so text_fit sizes and copies from that font, never from a filtered
# one; a size it sets is filtered again here the next frame. Back at full size
# each slot gets the font it had back, or no override when it had none.
func _ssl_smooth_text(on: bool) -> void:
	if not on and not _ssl_smoothed:
		return
	_ssl_smoothed = on
	_ssl_smooth_under(self, on)


func _ssl_smooth_under(node: Node, on: bool) -> void:
	for child in node.get_children():
		if child is RichTextLabel:
			for slot in SSL_RICH_FONT_SLOTS:
				_ssl_smooth_slot(child, slot, on)
		elif child is Label or child is Button:
			_ssl_smooth_slot(child, "font", on)
		if child.get_child_count() > 0:
			_ssl_smooth_under(child, on)


func _ssl_smooth_slot(control: Control, slot: String, on: bool) -> void:
	var current: Font = control.get_font(slot)
	if not current is DynamicFont:
		return
	var plain_meta: String = SSL_PLAIN_META + slot
	if on:
		# The Font size option resizes the game's font in place.
		var source = _ssl_smooth_originals.get(current.get_instance_id())
		if source != null and current.size != source.size:
			current.size = source.size
		if not current.use_filter:
			# text_fit puts the game's font back as an override; only its
			# smaller copies (with its base meta) count as an override to keep.
			if not control.has_font_override(slot):
				control.set_meta(plain_meta, true)
			elif current.has_meta(SSL_TEXT_FIT_BASE) and control.has_meta(plain_meta):
				control.remove_meta(plain_meta)
			control.add_font_override(slot, _ssl_smooth_of(current))
		return
	var original = _ssl_smooth_originals.get(current.get_instance_id())
	if original == null:
		return
	if control.has_meta(plain_meta):
		control.remove_meta(plain_meta)
		control.add_font_override(slot, null)
	else:
		control.add_font_override(slot, original)


func _ssl_smooth_of(font: DynamicFont) -> DynamicFont:
	var copy = _ssl_smooth_copies.get(font.get_instance_id())
	if copy == null:
		copy = font.duplicate()
		copy.use_filter = true
		copy.use_mipmaps = true
		# duplicate() keeps text_fit's meta on its own copies; the game's
		# font gets it here.
		if not font.has_meta(SSL_TEXT_FIT_BASE):
			copy.set_meta(SSL_TEXT_FIT_BASE, font)
		_ssl_smooth_copies[font.get_instance_id()] = copy
		_ssl_smooth_originals[copy.get_instance_id()] = font
	elif copy.size != font.size:
		copy.size = font.size
	return copy


func _ssl_panel_base() -> float:
	if _ssl_base_width < 0.0 and _panel != null:
		_ssl_base_width = _panel.rect_min_size.x
	return max(0.0, _ssl_base_width)


# Over Details, a box of the side column (set bonus, tags, last-wave box)
# shows only while it shows something, and the column only while one of its
# boxes does: an item with no tags kept an empty 350 px tags box beside the
# panel, so a widened panel pushed past Details' right edge (smoke,
# 2026-12-21). Shown again when it gets content, and only if this hid it.
# True when anything changed.
func _ssl_fit_side() -> bool:
	var side: Control = _ssl_side()
	if side == null:
		return false
	var changed := false
	for child in side.get_children():
		if not child is Control:
			continue
		var empty: bool = child.get_combined_minimum_size().y <= 4.0
		if child.visible and empty:
			child.visible = false
			_ssl_hidden_boxes.append(child)
			changed = true
		elif not child.visible and empty == false and _ssl_hidden_boxes.has(child):
			child.visible = true
			_ssl_hidden_boxes.erase(child)
			changed = true
	var content := _ssl_side_width(side) > 0.0
	if changed:
		rect_size = Vector2.ZERO
	if side.visible and not content:
		side.visible = false
		_ssl_side_hidden = true
		return true
	if not side.visible and _ssl_side_hidden and content:
		side.visible = true
		_ssl_side_hidden = false
		return true
	return changed


func _ssl_side() -> Control:
	if _synergy_container == null or not is_instance_valid(_synergy_container):
		return null
	var side = _synergy_container.get_parent()
	return side if side is Control else null


# The widest box of the side column that shows something, 0 for none.
func _ssl_side_width(side: Control) -> float:
	var width := 0.0
	for child in side.get_children():
		if child is Control and child.visible and child.get_combined_minimum_size().y > 4.0:
			width = max(width, child.get_combined_minimum_size().x)
	return width


# The item panel's width that fills the Details panel beside the side column,
# for the pop-up shown at that scale (the side column scales with it).
func ssl_wide_width(pin: Control, ratio := 1.0) -> float:
	if _panel == null or pin == null:
		return 0.0
	var width: float = (pin.rect_size.x - 2.0 * SSL_PAD) / max(0.1, ratio)
	# The side column counts only with a box that shows something: the tags
	# box stays visible and 350 px wide when an item has no tags.
	var side: Control = _ssl_side()
	if side != null and side.visible:
		var side_width: float = max(_ssl_side_width(side), side.get_combined_minimum_size().x)
		if side_width > 0.0:
			width -= side_width + get_constant("separation")
	return floor(width)


func ssl_set_wide(value: bool, pin: Control = null, ratio := 1.0) -> void:
	if _panel == null:
		return
	var base := _ssl_panel_base()
	ssl_wide = value and pin != null
	ssl_wide_scale = ratio if ssl_wide else 1.0
	var width: float = max(base, ssl_wide_width(pin, ratio)) if ssl_wide else base
	if not is_equal_approx(_panel.rect_min_size.x, width):
		_panel.rect_min_size.x = width
		# The root keeps the size the game gave it; shrink it to the new minimum.
		rect_size = Vector2.ZERO


# Lays out the pop-up now, as the deferred container sort would, and asks
# each label for its height so its text wraps at its new width. Twice: the
# labels' new heights change the containers above them. The last item's lines
# stay children until the frame ends; they are hidden so they take no room
# (a long item's lines left a short one measured long, and wide).
func ssl_layout_now() -> void:
	for _i in range(2):
		rect_size = Vector2.ZERO
		_ssl_sort_under(self)


func _ssl_sort_under(node: Node) -> void:
	for child in node.get_children():
		if child is CanvasItem and child.is_queued_for_deletion() and child.visible:
			child.hide()
	if node is Container and node.has_method("_sort_children"):
		node.call("_sort_children")
	for child in node.get_children():
		if not child is Control or not child.visible:
			continue
		if child is RichTextLabel and child.rect_size.x > 1.0:
			child.get_content_height()
			child.get_combined_minimum_size()
		if child.get_child_count() > 0:
			_ssl_sort_under(child)
