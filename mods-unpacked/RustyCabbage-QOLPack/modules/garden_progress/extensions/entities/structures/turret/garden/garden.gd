extends "res://entities/structures/turret/garden/garden.gd"

# garden_progress: a bar under each Garden structure toward its next fruit
# (garden_bar.gd). The bar node exists only while the switch is on.

const GDP_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const GDP_BAR := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/garden_progress/garden_bar.gd")
const GDP_BAR_NAME := "GdpGardenBar"

# The cooldown drawn after the last fruit; 0 until the first one.
var gdp_full := 0.0


func set_data(data: Resource) -> void:
	.set_data(data)
	GDP_SWITCHES.qsw_listen(self)
	gdp_sync()


func _get_next_cooldown(at_wave_begin: bool = false) -> float:
	var cooldown: float = ._get_next_cooldown(at_wave_begin)
	gdp_full = cooldown
	return cooldown


func gdp_qsw_changed() -> void:
	gdp_sync()


func gdp_sync() -> void:
	var bar = get_node_or_null(GDP_BAR_NAME)
	if GDP_SWITCHES.qsw_on("garden_progress"):
		if bar == null:
			bar = GDP_BAR.new()
			bar.name = GDP_BAR_NAME
			add_child(bar)
	elif bar != null:
		remove_child(bar)  # qol-own-node
		bar.queue_free()
