extends Reference

# The current Mechanize tier of a mechanized weapon (Primal Dread), drawn as a
# small light blue number in the bottom-left corner of its icon, as
# curse_indicator draws the curse percent top right. The tier is the weapon's
# meca_rank, shown as "8+" past 8: dlc_2_data.get_meca_stat_value spreads
# ranks 1 to 8 over the level-up tiers and stops growing the stat values from
# 8 on. It is not the parts cost of the next Mechanize (rank + 1, which keeps growing).
# Items cannot be Mechanized and get no number.

const BADGE_NAME := "MpcPartsBadge"
const FONT_PATH := "res://resources/fonts/actual/base/font_26_outline_thick.tres"
const EDGE := 6.0
const WIDTH := 60.0
const HEIGHT := 34.0
# Ranks past this give the same stat values (get_meca_stat_value).
const MAX_TIER := 8
# See curse_badge.gd: keeps the colour under a focused ButtonWithIcon.
const FOCUS_COLOR_META := "button_with_icon__focus_font_color"


# The game's Mechanize blue, lightened: the plain one is hard to read on the
# dark icon panel.
static func badge_color() -> Color:
	return Utils.MECA_COLOR.lightened(0.45)


# The current Mechanize tier (1 to 8), or 0 for anything that is not a
# mechanized weapon of rank 1 or more (plain weapons, items, no DLC).
static func get_tier(item) -> int:
	if item == null or not (item is WeaponData) or not item.is_meca:
		return 0
	return int(clamp(item.meca_rank, 0, MAX_TIER))


static func get_text(item) -> String:
	var tier := get_tier(item)
	if tier == 0:
		return ""
	return "8+" if item.meca_rank > MAX_TIER else str(tier)


# Shows, updates or hides the badge on holder for item; the label is reused.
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
	badge.align = Label.ALIGN_LEFT
	badge.valign = Label.VALIGN_BOTTOM
	badge.anchor_top = 1.0
	badge.anchor_bottom = 1.0
	badge.margin_left = EDGE
	badge.margin_right = EDGE + WIDTH
	badge.margin_top = -HEIGHT - EDGE * 0.5
	badge.margin_bottom = -EDGE * 0.5
	var font = load(FONT_PATH)
	if font != null:
		badge.add_font_override("font", font)
	badge.add_color_override("font_color", badge_color())
	badge.set_meta(FOCUS_COLOR_META, badge_color())
	return badge
