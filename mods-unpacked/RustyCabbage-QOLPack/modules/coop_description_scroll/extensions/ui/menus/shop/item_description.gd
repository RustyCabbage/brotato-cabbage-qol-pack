extends "res://ui/menus/shop/item_description.gd"

# Vanilla (1.2) already scrolls a crowded description with the right stick and,
# for the mouse-and-keyboard co-op player, with the mouse wheel. This extension
# adds what is still missing for that player:
#   - scroll position reset when a different item is shown,
#   - arrows that show there is more text above or below.
# Nothing here runs for controller players or outside a co-op run.
#
# Godot 3 calls the vanilla _ready as well as the one below, so it must not
# call its parent explicitly.

const CDS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CDS_SCROLL_CUE = preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/coop_description_scroll/scroll_cue.gd")

var _cds_cue = null


func _ready() -> void:
	if not is_instance_valid(_scroll_container):
		return
	if not CDS_SWITCHES.qsw_on("coop_description_scroll"):
		return
	var bar = _scroll_container.get_v_scrollbar()
	if bar == null:
		return
	_cds_cue = CDS_SCROLL_CUE.new()
	_cds_cue.name = "CoopDescriptionScrollCue"
	bar.add_child(_cds_cue)
	_cds_cue.setup(bar, self)


func set_item(item_data: ItemParentData, player_index: int, item_count := 1) -> void:
	var item_changed: bool = item_data != item
	.set_item(item_data, player_index, item_count)
	if item_changed and is_instance_valid(_scroll_container) and _cds_cue != null:
		_scroll_container.scroll_vertical = 0


# True when this description belongs to the mouse-and-keyboard player of a
# co-op run with at least two players.
func cds_is_keyboard_owner() -> bool:
	if not RunData.is_coop_run or RunData.get_player_count() <= 1:
		return false
	if _player_index < 0 or _player_index >= CoopService.connected_players.size():
		return false
	return not CoopService.is_player_using_gamepad(_player_index)
