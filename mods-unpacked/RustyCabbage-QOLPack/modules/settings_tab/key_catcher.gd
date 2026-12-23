extends Node

# settings_tab: while a key row waits for a key, this node is the last child
# of the scene tree's root, so Godot gives it each event before any menu
# (the Options menu's own _input would take Escape and close the menu). It
# hands events to the key rows (key_rows.gd qkr_take) and is freed when the
# wait ends.

var qkc_rows: WeakRef = null


func _input(event: InputEvent) -> void:
	var rows = qkc_rows.get_ref() if qkc_rows != null else null
	if rows == null:
		queue_free()
		return
	rows.qkr_take(event)
