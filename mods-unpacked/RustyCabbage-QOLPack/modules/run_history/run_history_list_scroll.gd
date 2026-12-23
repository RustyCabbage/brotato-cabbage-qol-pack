extends ScrollContainer

# run_history: the run list's scroll box. Keys and controller move focus down
# and up the rows; following focus scrolls the list so the focused row stays
# in view. Rows rebuilt after a delete have no layout yet when they take
# focus, so rh_show_row_later scrolls once the next frame has laid them out.


func _init() -> void:
	follow_focus = true
	scroll_horizontal_enabled = false
	size_flags_vertical = SIZE_EXPAND_FILL


func rh_show_row_later(row: Control) -> void:
	get_tree().create_timer(0.0).connect("timeout", self, "rh_show_row", [row])


# Scrolls the least distance that puts the row fully in view.
func rh_show_row(row) -> void:
	if not is_instance_valid(row) or not is_a_parent_of(row):
		return
	var top: float = row.get_global_rect().position.y - get_global_rect().position.y + scroll_vertical
	var page: float = rect_size.y
	scroll_vertical = int(clamp(scroll_vertical, ceil(top + row.rect_size.y - page), top))
