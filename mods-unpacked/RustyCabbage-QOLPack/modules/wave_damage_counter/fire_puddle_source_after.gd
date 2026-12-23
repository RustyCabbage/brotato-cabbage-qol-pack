extends Node

# wave_damage_counter: runs after every other node's physics step
# (process_priority 1000) and has its parent stand-in source
# (fire_puddle_source.gd) give the burns it handed back this frame their
# source again.


func _ready() -> void:
	process_priority = 1000


func _physics_process(_delta: float) -> void:
	var parent = get_parent()
	if parent != null and parent.has_method("wdc_after_physics"):
		parent.wdc_after_physics()
