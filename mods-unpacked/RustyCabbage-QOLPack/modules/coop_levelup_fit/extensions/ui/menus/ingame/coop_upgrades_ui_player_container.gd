extends "res://ui/menus/ingame/coop_upgrades_ui_player_container.gd"

# coop_levelup_fit: in co-op, the level-up choices page holds four cards, the
# reroll button and the strip of remaining level-ups in a fixed height. With
# the pack's extra lines (DPS change, EHP, payback) the cards grow and push
# the reroll button below the screen.
#
# While a player's choices show, this extension:
# - tightens each card: less space between the name and the effects, smaller
#   gaps around each effect line, blank effect lines hidden;
# - tightens the column: smaller gaps between cards, no spacer above reroll;
# - gives every visible card the height of the tallest one;
# - if four equal cards still do not fit, draws the effect text of all cards
#   one step smaller at a time (same size on every card) until they fit;
#   at the smallest step the cards keep their own heights.
# Turning the switch off puts the game's values back.
#
# Godot 3 also calls the vanilla _process; do not call it from here.

const CLF_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CLF_SCALES := [1.0, 0.92, 0.84, 0.76]
const CLF_DESC_SEP := 12
const CLF_CARD_MARGIN_TOP := 14
const CLF_CARD_MARGIN_BOTTOM := -2
const CLF_LINE_MARGIN_TOP := 2
const CLF_LINE_MARGIN_BOTTOM := 1
const CLF_CARDS_SEP := 4
const CLF_STABLE_FRAMES := 1
const CLF_META_HIDDEN := "clf_hidden"
const CLF_META_BASE := "clf_base_font"
const CLF_META_MARGINS := "clf_margins"

var _clf_active := false
var _clf_level := 0
var _clf_cards_key := []
var _clf_last_sample := Vector2(-1.0, -1.0)
var _clf_stable := 0
var _clf_equal := true
# Once the cards fit, the page is left alone until its size changes.
var _clf_settled := false
var _clf_sig := Vector2(-1.0, -1.0)
# [node, constant or property name, is_constant, value before]; a constant
# that came from the theme is put back as an override of the same value.
var _clf_saved := []
var _clf_fonts := {}


func _process(_delta: float) -> void:
	if not CLF_SWITCHES.qsw_on("coop_levelup_fit"):
		if _clf_active:
			clf_restore()
		return
	if not _clf_applies():
		return
	_clf_active = true
	var cards: Array = clf_visible_cards()
	var key := []
	for card in cards:
		key.append(card.upgrade_data)
	if key != _clf_cards_key:
		_clf_cards_key = key
		_clf_level = 0
		_clf_equal = true
		_clf_settled = false
		_clf_reset_sampling()
	var sig: Vector2 = _clf_signature()
	if _clf_settled:
		if _clf_sig.x < 0.0:
			_clf_sig = sig
			return
		if sig.is_equal_approx(_clf_sig):
			return
		_clf_settled = false
		_clf_reset_sampling()
	_clf_compact(cards)
	_clf_fit(cards)
	if _clf_settled:
		_clf_sig = Vector2(-1.0, -1.0)


# Page minimum height and room: cached by the engine, cheap each frame.
func _clf_signature() -> Vector2:
	var page = carousel.get_content_element(0)
	if not (page is Control) or not (page.get_parent() is Control):
		return Vector2.ZERO
	return Vector2(page.get_combined_minimum_size().y, page.get_parent().rect_size.y)


func _clf_applies() -> bool:
	if not RunData.is_coop_run:
		return false
	if not is_instance_valid(_upgrades_container) or not _upgrades_container.visible:
		return false
	if carousel == null or carousel.index != 0 or not is_visible_in_tree():
		return false
	return true


func clf_visible_cards() -> Array:
	var out := []
	for card in _get_upgrade_uis():
		if is_instance_valid(card) and card.visible:
			out.append(card)
	return out


func clf_get_level() -> int:
	return _clf_level


func clf_is_equal() -> bool:
	return _clf_equal


# Height of the card's content alone, without the minimum height set here.
func clf_natural_height(card: Control) -> float:
	var margin = card.get_node_or_null("MarginContainer")
	if not (margin is Control):
		return card.get_combined_minimum_size().y
	var box = card.get_stylebox("panel")
	var pad: float = box.get_minimum_size().y if box != null else 0.0
	return margin.get_combined_minimum_size().y + pad


func _clf_fit(cards: Array) -> void:
	if cards.empty():
		return
	var page = carousel.get_content_element(0)
	if not (page is Control) or not (page.get_parent() is Control):
		return
	var room: float = page.get_parent().rect_size.y
	var used := 0.0
	var tallest := 0.0
	for card in cards:
		used += card.get_combined_minimum_size().y
		tallest = max(tallest, clf_natural_height(card))
	var fixed: float = page.get_combined_minimum_size().y - used
	var per_card: float = (room - fixed) / max(1, cards.size())

	var sample := Vector2(tallest, fixed)
	if sample.is_equal_approx(_clf_last_sample):
		_clf_stable += 1
	else:
		_clf_last_sample = sample
		_clf_stable = 0

	if tallest <= per_card:
		_clf_set_heights(cards, tallest)
		_clf_settled = _clf_stable >= CLF_STABLE_FRAMES
		return
	# Too tall: cards at their own heights while the layout settles, then a
	# smaller text step.
	_clf_set_heights(cards, -1.0)
	if _clf_stable < CLF_STABLE_FRAMES:
		return
	if _clf_level < CLF_SCALES.size() - 1:
		_clf_level += 1
		_clf_reset_sampling()
		return
	_clf_equal = false
	_clf_settled = true


func _clf_set_heights(cards: Array, height: float) -> void:
	for card in cards:
		if not _clf_has_saved(card, "rect_min_size"):
			_clf_save(card, "rect_min_size", false, card.rect_min_size)
		var h: float = height
		if h < 0.0:
			h = _clf_saved_value(card, "rect_min_size").y
		if not is_equal_approx(card.rect_min_size.y, h):
			card.rect_min_size = Vector2(card.rect_min_size.x, h)


func _clf_reset_sampling() -> void:
	_clf_last_sample = Vector2(-1.0, -1.0)
	_clf_stable = 0


func _clf_compact(cards: Array) -> void:
	_clf_constant(_upgrades_container, "separation", CLF_CARDS_SEP)
	var spacer = _upgrades_container.get_node_or_null("EmptySpace")
	if spacer is Control:
		if not _clf_has_saved(spacer, "rect_min_size"):
			_clf_save(spacer, "rect_min_size", false, spacer.rect_min_size)
		if spacer.rect_min_size.y != 0.0:
			spacer.rect_min_size = Vector2(spacer.rect_min_size.x, 0.0)
	var scale: float = CLF_SCALES[_clf_level]
	for card in cards:
		var margin = card.get_node_or_null("MarginContainer")
		if margin is MarginContainer:
			_clf_constant(margin, "margin_top", CLF_CARD_MARGIN_TOP)
			_clf_constant(margin, "margin_bottom", CLF_CARD_MARGIN_BOTTOM)
		var desc = card._upgrade_description
		if not is_instance_valid(desc):
			continue
		_clf_constant(desc, "separation", CLF_DESC_SEP)
		var effects = desc.get_effects()
		if not (effects is Node):
			continue
		for line in effects.get_children():
			if not (line is EffectLine) or line.is_queued_for_deletion():
				continue
			_clf_line(line, scale)


# Effect lines are made again for each item; their old values sit in metas.
func _clf_line(line, scale: float) -> void:
	var label = line.text_descr
	if not (label is RichTextLabel):
		return
	var icon = label.get_parent().get_node_or_null("effect_icon")
	var has_icon: bool = icon is TextureRect and icon.visible and icon.texture != null
	var blank: bool = label.text.strip_edges() == "" and not has_icon
	if blank and line.visible:
		line.visible = false
		line.set_meta(CLF_META_HIDDEN, true)
	elif not blank and line.has_meta(CLF_META_HIDDEN):
		line.remove_meta(CLF_META_HIDDEN)
		line.visible = true
	if line is MarginContainer:
		if not line.has_meta(CLF_META_MARGINS):
			line.set_meta(CLF_META_MARGINS, [line.get_constant("margin_top"), line.get_constant("margin_bottom")])
		if line.get_constant("margin_top") != CLF_LINE_MARGIN_TOP:
			line.add_constant_override("margin_top", CLF_LINE_MARGIN_TOP)
		if line.get_constant("margin_bottom") != CLF_LINE_MARGIN_BOTTOM:
			line.add_constant_override("margin_bottom", CLF_LINE_MARGIN_BOTTOM)
	_clf_font(label, scale)


func _clf_font(label: RichTextLabel, scale: float) -> void:
	var current = label.get_font("normal_font")
	var base = current
	if label.has_meta(CLF_META_BASE):
		base = label.get_meta(CLF_META_BASE)
	if not (base is DynamicFont):
		return
	if scale >= 1.0:
		if current != base:
			label.add_font_override("normal_font", base)
		return
	var wanted := int(round(base.size * scale))
	var key := "%d:%d" % [base.get_instance_id(), wanted]
	var font = _clf_fonts.get(key)
	if font == null:
		font = base.duplicate()
		font.size = wanted
		_clf_fonts[key] = font
	if not label.has_meta(CLF_META_BASE):
		label.set_meta(CLF_META_BASE, base)
	if current != font:
		label.add_font_override("normal_font", font)


func _clf_constant(node: Control, name: String, value: int) -> void:
	if not _clf_has_saved(node, name):
		_clf_save(node, name, true, node.get_constant(name))
	if node.get_constant(name) != value:
		node.add_constant_override(name, value)


func _clf_has_saved(node: Object, name: String) -> bool:
	for entry in _clf_saved:
		if entry[0] == node and entry[1] == name:
			return true
	return false


func _clf_saved_value(node: Object, name: String):
	for entry in _clf_saved:
		if entry[0] == node and entry[1] == name:
			return entry[3]
	return node.get(name)


func _clf_save(node: Object, name: String, constant: bool, value) -> void:
	_clf_saved.append([node, name, constant, value])


# Puts back every value changed here.
func clf_restore() -> void:
	for entry in _clf_saved:
		var node = entry[0]
		if not is_instance_valid(node):
			continue
		if not entry[2]:
			node.set(entry[1], entry[3])
		else:
			node.add_constant_override(entry[1], entry[3])
	_clf_saved.clear()
	for card in _get_upgrade_uis():
		if not is_instance_valid(card) or not is_instance_valid(card._upgrade_description):
			continue
		var effects = card._upgrade_description.get_effects()
		if not (effects is Node):
			continue
		for line in effects.get_children():
			if not (line is EffectLine):
				continue
			if line.has_meta(CLF_META_HIDDEN):
				line.remove_meta(CLF_META_HIDDEN)
				line.visible = true
			if line.has_meta(CLF_META_MARGINS):
				var m: Array = line.get_meta(CLF_META_MARGINS)
				line.add_constant_override("margin_top", m[0])
				line.add_constant_override("margin_bottom", m[1])
				line.remove_meta(CLF_META_MARGINS)
			var label = line.text_descr
			if label is RichTextLabel and label.has_meta(CLF_META_BASE):
				label.add_font_override("normal_font", label.get_meta(CLF_META_BASE))
				label.remove_meta(CLF_META_BASE)
	_clf_active = false
	_clf_level = 0
	_clf_equal = true
	_clf_settled = false
	_clf_sig = Vector2(-1.0, -1.0)
	_clf_cards_key = []
	_clf_reset_sampling()
