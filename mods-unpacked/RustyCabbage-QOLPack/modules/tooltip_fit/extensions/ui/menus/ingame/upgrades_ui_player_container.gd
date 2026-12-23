extends "res://ui/menus/ingame/upgrades_ui_player_container.gd"

# tooltip_fit: the solo item box wraps its description in its own scroll view
# capped at max_item_description_height (400 px). fit_watcher.gd lets that view
# grow to the whole description as far as the level-up screen has room. The
# co-op item box has no such view (coop_description_scroll handles it).
#
# Godot 3 calls the vanilla _ready as well as this one; do not call it here.

const TTF_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const TTF_BOX_WATCHER := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/tooltip_fit/fit_watcher.gd")

var _ttf_box_watcher = null


func _ready() -> void:
	if not TTF_SWITCHES.qsw_on("tooltip_fit"):
		return
	if _item_description_scroll == null or not is_instance_valid(_item_description):
		return
	_ttf_box_watcher = TTF_BOX_WATCHER.new()
	_ttf_box_watcher.name = "TooltipFitBoxWatcher"
	add_child(_ttf_box_watcher)
	_ttf_box_watcher.setup(_item_description_scroll, _item_description)


# Called by name from character_select_fit (shared/contracts.gd QCT_TTF_BOX_WATCHER).
func ttf_get_box_watcher() -> Node:
	return _ttf_box_watcher
