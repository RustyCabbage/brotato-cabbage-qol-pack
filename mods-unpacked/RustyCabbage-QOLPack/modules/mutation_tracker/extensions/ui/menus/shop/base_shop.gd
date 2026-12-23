extends "res://ui/menus/shop/base_shop.gd"

# mutation_tracker: notes what a mutation did to a bought item
# (mutation_log.gd).

const MTK_LOG := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/mutation_log.gd")


func buy_item(item_data: ItemData, player_index: int) -> void:
	var snapshot = MTK_LOG.mtk_snapshot(player_index, mtk_bought(item_data, player_index))
	.buy_item(item_data, player_index)
	MTK_LOG.mtk_record(player_index, snapshot)


# The bought item once per copy the game may add (Mirror and Curious add
# duplicates of the same object). One too many is harmless.
func mtk_bought(item_data: ItemData, player_index: int) -> Array:
	var added := [item_data]
	for effect in RunData.get_player_effect(Keys.duplicate_item_hash, player_index):
		for _i in int(effect[1]):
			added.append(item_data)
	return added
