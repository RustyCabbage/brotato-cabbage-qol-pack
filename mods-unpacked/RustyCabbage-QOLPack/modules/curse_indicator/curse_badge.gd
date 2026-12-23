extends Reference

# The curse percent of a cursed item or weapon, drawn as a small label in the
# top-right corner of its icon. Cursing an item (dlc_1_data.gd curse_item)
# rolls one boost per weapon stat block and per effect, each
# 40% + 2% per wave after the first (up to wave 21) +/- 30%, and stores the
# largest in curse_factor. The badge shows that number: "+68%" means the
# strongest of the item's effects was raised by 68% over the uncursed item.

const BADGE_NAME := "CinCurseBadge"
const FONT_PATH := "res://resources/fonts/actual/base/font_26_outline_thick.tres"
const EDGE := 6.0
# A focused or hovered ButtonWithIcon (button_with_icon.gd) recolours every
# Label under it to its colour inverted, which turns purple green, unless the
# Label carries this meta with the colour to use instead.
const FOCUS_COLOR_META := "button_with_icon__focus_font_color"
const WIDTH := 90.0


# The rounded percent, or -1 for an item that is not cursed or has no stored
# factor (an item cursed before the game saved curse_factor).
static func get_percent(item) -> int:
	if item == null or not (item is ItemParentData) or not item.is_cursed:
		return -1
	var factor: float = item.curse_factor
	# The game's own reading (ItemService._get_curse_factor) also takes the
	# largest Effect.curse_factor. 1.2.0.5 never sets that field, but saves
	# carry it, so it is read the same way.
	for effect in item.effects:
		if "curse_factor" in effect:
			factor = max(factor, effect.curse_factor)
	if factor <= 0.0:
		return -1
	return int(round(factor * 100.0))


static func get_text(item) -> String:
	var percent := get_percent(item)
	if percent < 0:
		return ""
	return "+%d%%" % percent


# Shows, updates or hides the badge on holder for item. Safe to call again
# with another item: the same label is reused.
static func apply(holder: Control, item) -> void:
	if holder == null:
		return
	var text := get_text(item)
	var badge: Label = holder.get_node_or_null(BADGE_NAME)
	if text == "":
		if badge != null:
			badge.hide()
		return
	if badge == null:
		badge = _make_badge()
		holder.add_child(badge)
	badge.text = text
	badge.show()


static func get_badge(holder: Node) -> Label:
	if holder == null:
		return null
	return holder.get_node_or_null(BADGE_NAME) as Label


static func _make_badge() -> Label:
	var badge := Label.new()
	badge.name = BADGE_NAME
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.align = Label.ALIGN_RIGHT
	badge.anchor_left = 1.0
	badge.anchor_right = 1.0
	badge.margin_left = -WIDTH
	badge.margin_right = -EDGE
	badge.margin_top = EDGE * 0.5
	var font = load(FONT_PATH)
	if font != null:
		badge.add_font_override("font", font)
	badge.add_color_override("font_color", Utils.CURSE_COLOR)
	badge.set_meta(FOCUS_COLOR_META, Utils.CURSE_COLOR)
	return badge
