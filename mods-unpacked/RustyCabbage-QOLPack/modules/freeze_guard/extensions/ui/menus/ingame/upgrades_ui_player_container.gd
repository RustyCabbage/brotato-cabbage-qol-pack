extends "res://ui/menus/ingame/upgrades_ui_player_container.gd"

# freeze_guard (built in, no switch): the level-up and item box's outer scroll
# box (around the item description) gets the shared scroll guard
# (shared/scroll_guard.gd); see the item_description extension.
#
# Godot 3 calls the vanilla _ready as well as this one; do not call it here.

const FGD_SCROLL_GUARD := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/scroll_guard.gd")


func _ready() -> void:
	if is_instance_valid(_item_description_scroll):
		FGD_SCROLL_GUARD.qsg_ensure(self, _item_description_scroll)


func show_item(item_data: ItemParentData) -> void:
	FGD_SCROLL_GUARD.qsg_release_under(self)
	.show_item(item_data)


# The guard watching the item box's outer scroll box, or null.
func fgd_get_guard() -> Node:
	return get_node_or_null(FGD_SCROLL_GUARD.QSG_NAME)
