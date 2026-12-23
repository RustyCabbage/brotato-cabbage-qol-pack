extends "res://main.gd"

# mutation_tracker: notes what each mutation did at the end of a wave and on
# an item taken from an item box (mutation_log.gd).

const MTK_LOG := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/mutation_log.gd")


func _on_EndWaveTimer_timeout() -> void:
	var snapshots := mtk_snapshot_all()
	# The game mutates in RunData.on_wave_end, before the first yield, so the
	# items have changed by the time the parent returns or yields.
	._on_EndWaveTimer_timeout()
	for player_index in snapshots.size():
		MTK_LOG.mtk_record(player_index, snapshots[player_index])


# Each player's snapshot (null while the switch is off).
func mtk_snapshot_all() -> Array:
	var snapshots := []
	for player_index in RunData.get_player_count():
		snapshots.append(MTK_LOG.mtk_snapshot(player_index))
	return snapshots


func on_item_box_take_button_pressed(item_data: ItemParentData, consumable: UpgradesUI.ConsumableToProcess) -> void:
	var snapshot = MTK_LOG.mtk_snapshot(consumable.player_index, [item_data])
	.on_item_box_take_button_pressed(item_data, consumable)
	MTK_LOG.mtk_record(consumable.player_index, snapshot)
