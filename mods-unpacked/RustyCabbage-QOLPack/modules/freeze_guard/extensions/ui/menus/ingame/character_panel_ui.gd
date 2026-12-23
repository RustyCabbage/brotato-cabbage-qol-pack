extends "res://ui/menus/ingame/character_panel_ui.gd"

# freeze_guard (built in, no switch): the character panel's own scroll box
# (_scroll_container, around the description that character_select_fit
# resizes) gets the shared scroll guard (shared/scroll_guard.gd), once; the
# hold ends when the panel shows another character, weapon or difficulty.
#
# Godot 3 calls the vanilla _ready as well as this one; do not call it here.

const FGD_SCROLL_GUARD := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/scroll_guard.gd")


func _ready() -> void:
	if is_instance_valid(_scroll_container):
		FGD_SCROLL_GUARD.qsg_ensure(self, _scroll_container)


func set_data(p_item_data: ItemParentData, _player_index: int) -> void:
	FGD_SCROLL_GUARD.qsg_release_under(self)
	.set_data(p_item_data, _player_index)


# The guard watching the panel's scroll box, or null.
func fgd_get_guard() -> Node:
	return get_node_or_null(FGD_SCROLL_GUARD.QSG_NAME)
