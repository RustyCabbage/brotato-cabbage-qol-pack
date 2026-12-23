extends "res://ui/menus/shop/shop_item.gd"

# Shop (solo and co-op cards share this script): a mechanized item's two stat
# choices also show the player's current and after value, compact (two
# lines, at most the 21 px co-op card font) so the card keeps its vanilla
# width. The values are checked again each frame the card
# shows them, because buying another item can change the player's stats
# while this card stays in the shop.

const MCS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const MCS_ITEM_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
const MCS_TEXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/meca_choice_stats/meca_choice_text.gd")

# The choice row height the description was last shortened for, or -1.
var _mcs_row_height := -1.0


func manage_effect_choice_button_visibility() -> void:
	.manage_effect_choice_button_visibility()
	if not MCS_SWITCHES.qsw_on("meca_choice_stats"):
		return
	_mcs_row_height = -1.0
	mcs_relabel()


# Godot 3 also calls the vanilla _process when there is one; do not call it here.
func _process(_delta: float) -> void:
	if not MCS_SWITCHES.qsw_on("meca_choice_stats"):
		return
	if item_data == null or not item_data.is_meca or not _effect_choice_container.is_visible_in_tree():
		return
	mcs_relabel()
	_mcs_fit_description()


func mcs_relabel() -> void:
	if item_data == null or not item_data.is_meca:
		return
	# The solo card (two buttons side by side in about 330 px) stacks values
	# of 100 or more on their own lines; the co-op card and a row of the
	# co-op style solo shop (QCT_COMPACT_ROW_META, solo_shop_layout) have room.
	var stack: bool = not RunData.is_coop_run and not has_meta(MCS_ITEM_CONTRACTS.QCT_COMPACT_ROW_META)
	MCS_TEXT.relabel(item_data, _effect_button_0, _effect_button_1, player_index, true, false, stack)


# Vanilla shortens the description's scroll area by the height of the choice
# row, measured before the text here made the row taller. The buttons resize
# in their own _process, so this measures again once they have.
func _mcs_fit_description() -> void:
	var parent = _effect_choice_container.get_parent()
	if not (parent is BoxContainer):
		return
	var height: float = _effect_choice_container.get_combined_minimum_size().y + parent.get_constant("separation")
	if is_equal_approx(height, _mcs_row_height):
		return
	_mcs_row_height = height
	_item_description.reduce_scroll_min_height(height)
