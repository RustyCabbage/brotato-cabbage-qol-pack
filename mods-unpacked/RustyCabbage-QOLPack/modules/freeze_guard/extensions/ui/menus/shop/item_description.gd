extends "res://ui/menus/shop/item_description.gd"

# freeze_guard (built in, no switch): every item description gets the shared
# scroll guard (shared/scroll_guard.gd), whatever switches are on. Many fixes
# change a description's text, and any text can land on the height where the
# scroll bar would show and hide forever in one frame; the guard ends that.
#
# It also marks a Codex render around set_item (shared/screen.gd
# qsc_codex_begin), so effect lines and weapon texts drawn inside it show
# base figures with no player part; built in, so every build has the mark.
#
# Godot 3 calls the vanilla _ready as well as this one; do not call it here.

const FGD_SCROLL_GUARD := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/scroll_guard.gd")
const FGD_SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")


func _ready() -> void:
	if is_instance_valid(_scroll_container):
		FGD_SCROLL_GUARD.qsg_ensure(self, _scroll_container)


func set_item(item_data: ItemParentData, player_index: int, item_count := 1) -> void:
	if item_data != item:
		FGD_SCROLL_GUARD.qsg_release_under(self)
	var codex: bool = FGD_SCREEN.qsc_codex_begin(self)
	.set_item(item_data, player_index, item_count)
	FGD_SCREEN.qsc_codex_end(codex)


func set_custom_data(name: String, icon: Resource) -> void:
	FGD_SCROLL_GUARD.qsg_release_under(self)
	.set_custom_data(name, icon)


# The guard watching this description's scroll box, or null.
func fgd_get_guard() -> Node:
	return get_node_or_null(FGD_SCROLL_GUARD.QSG_NAME)
