extends "res://entities/structures/turret/garden/garden.gd"

# fruit_over_planter: pickups under a Planter are drawn above it
# (fruit_cover.gd). The cover node exists only while the switch is on.

const FOP_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const FOP_COVER := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/fruit_over_planter/fruit_cover.gd")
const FOP_COVER_NAME := "FopFruitCover"


func set_data(data: Resource) -> void:
	.set_data(data)
	FOP_SWITCHES.qsw_listen(self)
	fop_sync()


func fop_qsw_changed() -> void:
	fop_sync()


func fop_sync() -> void:
	var cover = get_node_or_null(FOP_COVER_NAME)
	if FOP_SWITCHES.qsw_on("fruit_over_planter"):
		if cover == null:
			cover = FOP_COVER.new()
			cover.name = FOP_COVER_NAME
			add_child(cover)
	elif cover != null:
		remove_child(cover)  # qol-own-node
		cover.queue_free()
