extends "res://ui/menus/shop/item_description.gd"

# tooltip_fit: the description's scroll view grows to show all of its text,
# as far as the screen or panel it sits in has room, so a long item or weapon
# no longer needs scrolling. fit_watcher.gd does the sizing every frame.
#
# Godot 3 calls the vanilla _ready as well as this one; do not call it here.

const TTF_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const TTF_WATCHER := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/tooltip_fit/fit_watcher.gd")

var _ttf_watcher = null


func _ready() -> void:
	if not TTF_SWITCHES.qsw_on("tooltip_fit"):
		return
	if not is_instance_valid(_scroll_container):
		return
	_ttf_watcher = TTF_WATCHER.new()
	_ttf_watcher.name = "TooltipFitWatcher"
	add_child(_ttf_watcher)
	_ttf_watcher.setup(_scroll_container)


# Called by name from character_select_fit (shared/contracts.gd QCT_TTF_WATCHER).
func ttf_get_watcher() -> Node:
	return _ttf_watcher
