extends Control

# solo_wave_layout's empty column at the left of the solo end-of-wave
# screen's row (end_breakdown.gd makes it): the HUD's damage, healing and
# materials panels stay on that screen above it, so the cards start right of
# the widest of them. Its width: from the column's left edge to the right edge
# of the widest panel shown (its corner's x plus its minimum width), at least
# WDC_MIN_WIDTH. Measured again whenever a panel's size or visibility changes
# (rows added, Text size, overkill notes, longer figures).

# The HUD panels' group (shared/counter_panel.gd QCP_GROUP; not preloaded:
# that script preloads end_breakdown.gd, which preloads this one).
const WDC_GROUP := "qol_hud_counters"
const WDC_MIN_WIDTH := 360.0
# Room kept between the panels and the first card.
const WDC_GAP := 12.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_READY or what == NOTIFICATION_VISIBILITY_CHANGED:
		wdc_watch()
		wdc_measure()


# Listens to every HUD panel (made before or after this column) once.
func wdc_watch() -> void:
	if not is_inside_tree():
		return
	for panel in get_tree().get_nodes_in_group(WDC_GROUP):
		for signal_name in ["minimum_size_changed", "visibility_changed"]:
			if not panel.is_connected(signal_name, self, "wdc_measure"):
				var wdc_err = panel.connect(signal_name, self, "wdc_measure", [], CONNECT_DEFERRED)


func wdc_measure() -> void:
	if not is_inside_tree():
		return
	var width := WDC_MIN_WIDTH
	var left: float = get_global_rect().position.x
	for panel in get_tree().get_nodes_in_group(WDC_GROUP):
		if not panel is Control or not panel.visible or not panel.get_parent() is Control:
			continue
		var corner_x: float = panel.get_parent().get_global_rect().position.x
		width = max(width, corner_x + panel.get_combined_minimum_size().x + WDC_GAP - left)
	if abs(rect_min_size.x - width) > 0.5:
		rect_min_size.x = width
