extends "res://ui/menus/shop/item_description.gd"

# base_price: a weapon's or item's base price (its unscaled value, before wave
# inflation and price stats) as a small gray line "Base (30 <materials icon>)"
# under the type line, beside the icon: weapon select (starting weapons and
# starting items), shop cards, inventory and co-op shop pop-ups, item boxes.
# Compact rows (co-op shop list rows, solo_shop_layout's rows), characters,
# upgrades, difficulties and the codex (which shows its own Price line) are
# left alone: a compact row shows name and type only, and the full
# description beside it (hover pop-up, Details panel) has the line.

const BPR_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const BPR_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const BPR_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const BPR_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const BPR_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
const BPR_NODE := BPR_CONTRACTS.QCT_BASE_PRICE_NODE
const BPR_COLOR := BPR_PALETTE.QPL_INFO_COLOR
const BPR_FONT_SCALE := 0.8
const BPR_GAP := 3
const BPR_COOP_ROW := "res://ui/menus/shop/coop_shop_item.tscn"
const BPR_ROW_DEPTH := 6
const BPR_ICON := "res://items/materials/harvesting_icon.png"

var _bpr_scroll_min := -1.0
# The item the description shows, for a redraw on a switch change.
var _bpr_item = null


# Listens for switch changes (shared/switches.gd): the line shows or hides on
# a shown description by the next frame.
func _ready() -> void:
	BPR_SWITCHES.qsw_listen(self)


func bpr_qsw_changed() -> void:
	if _bpr_item != null and is_instance_valid(_bpr_item):
		bpr_update(_bpr_item)


func set_item(item_data: ItemParentData, player_index: int, item_count := 1) -> void:
	.set_item(item_data, player_index, item_count)
	_bpr_item = item_data
	bpr_update(item_data)


func bpr_update(item_data) -> void:
	if not BPR_SWITCHES.qsw_on("base_price") or not bpr_applies(item_data):
		bpr_hide()
		return
	bpr_show(item_data)


func set_custom_data(name: String, icon: Resource) -> void:
	.set_custom_data(name, icon)
	_bpr_item = null
	bpr_hide()


func bpr_applies(item_data) -> bool:
	if item_data == null or show_player_stats:
		return false
	if item_data is CharacterData or item_data is UpgradeData or item_data is DifficultyData:
		return false
	if not (item_data is WeaponData or item_data is ItemData):
		return false
	if silhouette_locked_items and item_data._is_silhouette_in_codex():
		return false
	return not bpr_in_compact_row()


# Compact rows are a short list; the full description beside them has the
# line instead (co-op rows; solo_shop_layout's rows,
# which copy them, follow the same rule).
func bpr_in_compact_row() -> bool:
	var node = get_parent()
	for _i in BPR_ROW_DEPTH:
		if node == null:
			return false
		if node.filename == BPR_COOP_ROW or node.has_meta(BPR_CONTRACTS.QCT_COMPACT_ROW_META):
			return true
		node = node.get_parent()
	return false


func bpr_get_label() -> HBoxContainer:
	if _category == null:
		return null
	var box = _category.get_parent()
	if box == null:
		return null
	return box.get_node_or_null(BPR_NODE) as HBoxContainer


# The line is a row of label, icon, label rather than one RichTextLabel: Godot
# 3.5 draws an inline [img] with its bottom on the text baseline, which left
# the icon riding high on the small font. In a row the icon is centered on the
# text's height.
func bpr_show(item_data) -> void:
	var row := bpr_get_label()
	if row == null:
		if _category == null or _category.get_parent() == null:
			return
		row = bpr_make_row()
		var box = _category.get_parent()
		box.add_child(row)
		box.move_child(row, _category.get_index() + 1)
	row.get_node("Value").text = BPR_TXT.t("base_price.base") % BPR_FIGURES.qfg_int(item_data.value)
	row.show()
	call_deferred("bpr_fit_header")


func bpr_make_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = BPR_NODE
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_constant_override("separation", BPR_GAP)
	var small = null
	var font = _category.get_font("font")
	if font is DynamicFont:
		small = font.duplicate()
		small.size = int(max(8, round(font.size * BPR_FONT_SCALE)))
	var value := bpr_make_text("Value", small)
	row.add_child(value)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.texture = load(BPR_ICON)
	icon.expand = true
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var side: float = small.size if small != null else 16.0
	icon.rect_min_size = Vector2(side, side)
	row.add_child(icon)
	var close := bpr_make_text("Close", small)
	close.text = ")"
	row.add_child(close)
	return row


func bpr_make_text(node_name: String, font) -> Label:
	var label := Label.new()
	label.name = node_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if font != null:
		label.add_font_override("font", font)
	label.add_color_override("font_color", BPR_COLOR)
	return label


func bpr_hide() -> void:
	var label := bpr_get_label()
	if label != null:
		label.hide()
	bpr_restore_header()


# A two-line name plus the price line can be taller than the icon: the header
# grows to fit instead of scrolling. Restored when the line hides.
func bpr_fit_header() -> void:
	var scroll = _name_scroll_container
	var label := bpr_get_label()
	if scroll == null or label == null or not label.visible or _category == null:
		return
	var box = _category.get_parent()
	if box == null:
		return
	if _bpr_scroll_min < 0:
		_bpr_scroll_min = scroll.rect_min_size.y
	scroll.rect_min_size.y = max(_bpr_scroll_min, bpr_header_height(box))


# The name column's height summed by hand: a fit_content_height label's
# cached minimum size is stale until its text is measured, so a RichTextLabel
# counts its measured content height.
func bpr_header_height(box) -> float:
	var total := 0.0
	var shown := 0
	for child in box.get_children():
		if not child is Control or not child.visible:
			continue
		var h: float = child.get_combined_minimum_size().y
		if child is RichTextLabel:
			h = max(h, child.get_content_height())
		total += h
		shown += 1
	return total + max(0, shown - 1) * box.get_constant("separation")


func bpr_restore_header() -> void:
	if _bpr_scroll_min >= 0 and _name_scroll_container != null:
		_name_scroll_container.rect_min_size.y = _bpr_scroll_min
