extends "res://ui/menus/ingame/coop_upgrades_ui_player_container.gd"

# The solo item-box panel wraps its description in a height-capped
# ScrollContainer; the co-op panel does not, so a long description makes the
# page taller than the carousel and pushes the buttons off the panel.
#
# For the mouse-and-keyboard player only, this extension watches for that
# overflow and, when it happens, switches the description to its built-in
# scroll mode with a viewport exactly as tall as the space that is left.
# Descriptions that fit are never touched.

const CDS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CDS_UPG_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
const CDS_STABLE_FRAMES := 3
const CDS_MIN_VIEW_HEIGHT := 100.0
const CDS_TOLERANCE := 1.0

var _cds_scroll_mode := false
var _cds_view_height := 0.0
var _cds_last_sample := Vector2(-1.0, -1.0)
var _cds_stable_frames := 0


func show_item(item_data: ItemParentData) -> void:
	_cds_restore_expanded()
	.show_item(item_data)


# Godot 3 also calls the vanilla _process; do not call it from here.
func _process(_delta: float) -> void:
	if not CDS_SWITCHES.qsw_on("coop_description_scroll"):
		return
	if not _cds_should_manage():
		_cds_reset_sampling()
		return

	var overflow: float = _cds_get_overflow()
	var sample: Vector2
	if _cds_scroll_mode:
		sample = Vector2(_cds_view_height, overflow)
	else:
		sample = Vector2(_item_description._vbox_container.get_combined_minimum_size().y, overflow)

	if overflow <= CDS_TOLERANCE or sample.x <= CDS_MIN_VIEW_HEIGHT:
		_cds_reset_sampling()
		return

	# Layout settles over a few frames after an item is shown (wrapped text
	# reports a wrong height at first), so only act on a stable measurement.
	if sample.is_equal_approx(_cds_last_sample):
		_cds_stable_frames += 1
	else:
		_cds_last_sample = sample
		_cds_stable_frames = 0
	if _cds_stable_frames < CDS_STABLE_FRAMES:
		return

	var view_height: float = max(CDS_MIN_VIEW_HEIGHT, sample.x - overflow)
	_cds_reset_sampling()
	if _cds_scroll_mode:
		_cds_set_view_height(view_height)
	else:
		_cds_enter_scroll_mode(view_height)


func _cds_should_manage() -> bool:
	if not RunData.is_coop_run or RunData.get_player_count() <= 1:
		return false
	if player_index < 0 or player_index >= RunData.get_player_count():
		return false
	if player_index >= CoopService.connected_players.size():
		return false
	if CoopService.is_player_using_gamepad(player_index):
		return false
	return _item_data != null and _items_container.visible and is_visible_in_tree()


# How far the upgrades/items page sticks out below the carousel's content area.
func _cds_get_overflow() -> float:
	var page = carousel.get_content_element(0)
	if not (page is Control) or not page.is_visible_in_tree():
		return 0.0
	var content = page.get_parent()
	if not (content is Control):
		return 0.0
	return page.rect_size.y - content.rect_size.y


func _cds_reset_sampling() -> void:
	_cds_last_sample = Vector2(-1.0, -1.0)
	_cds_stable_frames = 0


func _cds_set_view_height(view_height: float) -> void:
	_cds_view_height = view_height
	# reduce_scroll_min_height(amount) sets the minimum to (default - amount).
	_item_description.reduce_scroll_min_height(_item_description._default_scroll_min_height - view_height)


func _cds_enter_scroll_mode(view_height: float) -> void:
	_cds_scroll_mode = true
	_cds_set_view_height(view_height)
	_item_description.allow_scroll_when_crowded = true
	# With the flag set, vanilla set_item moves the text into the scroll
	# container and turns on wheel and right-stick scrolling.
	_item_description.set_item(_item_data, player_index)
	_item_description._scroll_container.scroll_vertical = 0
	# The switch frees the lines of the old text box. Fixes that hook the
	# description's set_item add theirs again; income_payback adds its line
	# after show_item, so it is asked again here.
	if has_method(CDS_UPG_CONTRACTS.QCT_IPB_REFRESH) and CDS_SWITCHES.qsw_on("income_payback"):
		call(CDS_UPG_CONTRACTS.QCT_IPB_REFRESH, _item_data)


# Puts the description back into the vanilla expanded layout before the next
# item is shown.
func _cds_restore_expanded() -> void:
	_cds_reset_sampling()
	if not _cds_scroll_mode:
		return
	_cds_scroll_mode = false
	_cds_view_height = 0.0

	_item_description.allow_scroll_when_crowded = false
	for child in _item_description._effects_scrolled.get_children():
		child.queue_free()
	_item_description.expand_indefinitely = true
	_item_description._vbox_container.visible = _item_description.show_details
	_item_description._scroll_container.visible = false
	_item_description._scroll_container.scroll_vertical = 0
	_item_description.reduce_scroll_min_height(0.0)
	_item_description._set_scroll_input_enabled(false)
