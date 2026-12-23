extends "res://ui/menus/ingame/upgrades_ui.gd"

# solo_wave_layout: the solo end-of-wave screen laid out as a 2-player co-op
# column: left to right an empty column under the HUD's damage, healing and
# materials panels (wave_damage_counter's end_breakdown.gd makes it), the cards one under the
# other (upgrades_ui_player_container.gd), the stats panel with Primary and
# Secondary, and a panel with Inventory, Wave and Run tabs (side_panel.gd).
# While the game shows its weapon list for a Mechanize crate (left of the
# cards), the side panel hides so the row still fits the screen.
# While a card is hovered or focused, each stat it changes shows the change
# ("+9", the player's positive or negative colour) just left of its value in
# the stats panel, as coop_levelup_stats does in co-op (shared/stat_change.gd).
# The marks are children of the value labels, which lay out nothing, so the
# panel keeps its size.

const SWL_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const SWL_UI_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
const SWL_SIDE_PANEL := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/solo_wave_layout/side_panel.gd")
const SWL_SIDE_WIDTH := 400.0
const SWL_TOP := 100
# Game scenes, loaded when the screen is built (no preload of game files).
const SWL_POPUP_MANAGER_PATH := "res://ui/menus/global/popup_manager.tscn"
const SWL_ITEM_POPUP_PATH := "res://ui/menus/shop/item_popup.tscn"
const SWL_STAT_CHANGE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/stat_change.gd")
const SWL_PREVIEW_NAME := "SwlStatPreview"
const SWL_PREVIEW_GAP := 6.0

var swl_side_panel: Control = null
# The side panel's item pop-up (no buttons) and its pop-up manager.
var swl_item_popup = null
var _swl_popups = null
var _swl_holder: MarginContainer = null
# The card whose changes show, and the stats panel's primary stat rows, found
# once.
var _swl_preview_for = null
var _swl_stat_rows := []


func _ready() -> void:
	if is_coop_ui or RunData.is_coop_run or not SWL_SWITCHES.qsw_on("solo_wave_layout"):
		return
	if not is_instance_valid(_stats_container) or not is_instance_valid(_player_container1):
		return
	var stats_holder: Control = _stats_container.get_parent()
	_swl_holder = MarginContainer.new()
	_swl_holder.name = "SwlSideHolder"
	_swl_holder.rect_min_size.x = SWL_SIDE_WIDTH
	_swl_holder.add_constant_override("margin_top", SWL_TOP)
	stats_holder.get_parent().add_child_below_node(stats_holder, _swl_holder)
	swl_side_panel = SWL_SIDE_PANEL.new()
	_swl_holder.add_child(swl_side_panel)
	swl_side_panel.swl_setup(_stats_container, _player_container1)
	# Hovered or focused slots open an item pop-up, as in the shop: one of the
	# panel's own with its own pop-up manager. The game's pop-up here has
	# Combine, Recycle and Cancel, which only a crate weapon's list answers;
	# a pressed slot froze it on screen with the focus on a dead Cancel.
	_swl_popups = load(SWL_POPUP_MANAGER_PATH).instance()
	_swl_popups.name = "SwlInventoryPopups"
	add_child(_swl_popups)
	swl_item_popup = load(SWL_ITEM_POPUP_PATH).instance()
	swl_item_popup.name = "SwlInventoryItemPopup"
	swl_item_popup.visible = false
	add_child(swl_item_popup)
	swl_item_popup.player_index = 0
	swl_item_popup.buttons_enabled = false
	_swl_popups.add_item_popup(swl_item_popup, 0)
	_swl_popups.connect_inventory_container(swl_side_panel.swl_weapons)
	_swl_popups.connect_inventory_container(swl_side_panel.swl_items)
	if _weapons_column != null:
		var swl_err = _weapons_column.connect("visibility_changed", self, "_swl_on_weapons_column")
		_swl_on_weapons_column()


func _swl_on_weapons_column() -> void:
	if _swl_holder != null and _weapons_column != null:
		_swl_holder.visible = not _weapons_column.visible


# The stacked cards' choice under the mouse or with the focus, else null.
func swl_hovered_upgrade():
	var cards = (
		_player_container1.get(SWL_UI_CONTRACTS.QCT_SWL_CARDS)
		if is_instance_valid(_player_container1)
		else null
	)
	if not cards is Array:
		return null
	for card in cards:
		if not is_instance_valid(card) or not card.is_visible_in_tree():
			continue
		var button = card.get("button")
		if button is BaseButton and (button.is_hovered() or button.has_focus()):
			return card.get("upgrade_data")
	return null


func _process(_delta: float) -> void:
	if swl_side_panel == null or not is_visible_in_tree():
		return
	var upgrade = swl_hovered_upgrade()
	if upgrade == _swl_preview_for:
		return
	_swl_preview_for = upgrade
	swl_show_changes(upgrade)


# Marks each primary stat the upgrade changes; clears the rest.
func swl_show_changes(upgrade) -> void:
	if _swl_stat_rows.empty():
		_swl_find_stat_rows(_stats_container)
	for stat in _swl_stat_rows:
		if not is_instance_valid(stat):
			continue
		var value = stat.get("_value")
		if not value is Label:
			continue
		var row: Node = value.get_parent()
		var mark: Label = value.get_node_or_null(SWL_PREVIEW_NAME)
		if mark == null and row != null:
			mark = row.get_node_or_null(SWL_PREVIEW_NAME)
		var shown: int = 0
		if upgrade != null and stat.get("key_hash") is int:
			shown = SWL_STAT_CHANGE.qch_shown_change(upgrade, stat.key_hash, 0)
		if shown == 0:
			if mark != null:
				mark.hide()
			continue
		if mark == null:
			mark = Label.new()
			mark.name = SWL_PREVIEW_NAME
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mark.valign = Label.VALIGN_CENTER
			mark.add_font_override("font", value.get_font("font"))
			value.add_child(mark)
		mark.text = SWL_STAT_CHANGE.qch_text(shown)
		mark.add_color_override("font_color", SWL_STAT_CHANGE.qch_color(shown))
		mark.show()
		swl_place_mark(mark, value)


# The mark sits just left of the value's text (the game's Value label is
# right aligned, 45 px wide at least, beside the stat name, a Button that
# fills the row). Over the gap between the name's text and the value's when
# it fits there; else as its own label in the row before the value, so it
# never covers the name.
func swl_place_mark(mark: Label, value: Label) -> void:
	mark.rect_size = mark.get_combined_minimum_size()
	var left: float = _swl_text_left(value) - SWL_PREVIEW_GAP - mark.rect_size.x
	var row: Node = value.get_parent()
	var fits := true
	if row is BoxContainer:
		var name_button: Button = null
		for child in row.get_children():
			if child is Button and child.get_index() < value.get_index():
				name_button = child
		if name_button != null:
			var name_end: float = name_button.rect_position.x + _swl_name_text_end(name_button)
			fits = value.rect_position.x + left >= name_end + SWL_PREVIEW_GAP
	var holder: Node = value if fits or not row is BoxContainer else row
	if mark.get_parent() != holder:
		mark.get_parent().remove_child(mark)  # qol-own-node
		holder.add_child(mark)
	if holder == row:
		# Right before the value (move_child counts after taking mark out).
		var at: int = value.get_index()
		if mark.get_index() < at:
			at -= 1
		if mark.get_index() != at:
			row.move_child(mark, at)
	else:
		mark.rect_position = Vector2(left, (value.rect_size.y - mark.rect_size.y) / 2.0)


# Where a Button's text (with its icon) ends, from its alignment and style.
static func _swl_name_text_end(button: Button) -> float:
	var font: Font = button.get_font("font")
	var text_w: float = font.get_string_size(TranslationServer.translate(button.text)).x if font != null else 0.0
	if button.icon != null:
		text_w += button.icon.get_width() + button.get_constant("hseparation")
	var style: StyleBox = button.get_stylebox("normal")
	var margin_left: float = style.get_margin(MARGIN_LEFT) if style != null else 0.0
	var margin_right: float = style.get_margin(MARGIN_RIGHT) if style != null else 0.0
	if button.align == Button.ALIGN_LEFT:
		return margin_left + text_w
	if button.align == Button.ALIGN_RIGHT:
		return button.rect_size.x - margin_right
	return (button.rect_size.x + text_w) / 2.0


# The stats panel's primary stat rows (the game's StatContainer nodes).
func _swl_find_stat_rows(node: Node) -> void:
	if node == null:
		return
	for child in node.get_children():
		if child is StatContainer:
			_swl_stat_rows.append(child)
		else:
			_swl_find_stat_rows(child)


# Where the value label's text starts, from its alignment and style (Godot
# 3's Label: right aligned text ends at the style's right margin, left
# aligned text starts at its left margin).
static func _swl_text_left(value: Label) -> float:
	var text_w: float = value.get_font("font").get_string_size(value.text).x
	var style: StyleBox = value.get_stylebox("normal")
	var margin_left: float = style.get_margin(MARGIN_LEFT) if style != null else 0.0
	var margin_right: float = style.get_margin(MARGIN_RIGHT) if style != null else 0.0
	if value.align == Label.ALIGN_RIGHT:
		return value.rect_size.x - margin_right - text_w
	if value.align == Label.ALIGN_CENTER:
		return (value.rect_size.x - text_w) / 2.0
	return margin_left
