extends VBoxContainer

# Solo end-of-wave strip (end_breakdown.gd): while it shows, the HUD's damage,
# healing and materials panels hide, so they do not cover the first upgrade card; they
# show again when it closes. Its own panels refresh as it opens, and the strip
# ends left of the stats panel.

const WDC_HUD_PANELS := ["WdcDamagePanel", "WhcHealPanel", "WmcMaterialPanel"]
const WDC_COUNTER_PANEL := "res://mods-unpacked/RustyCabbage-QOLPack/shared/counter_panel.gd"


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_READY:
		wdc_sync_hud()


func wdc_sync_hud() -> void:
	var main = get_tree().current_scene if is_inside_tree() else null
	if main == null:
		return
	var container = main.get_node_or_null("%LifeContainerP1")
	if container == null:
		return
	var showing := is_visible_in_tree()
	if showing:
		_wdc_clear_stats_panel()
		# Current figures from the first frame, not after the next refresh.
		for child in get_children():
			for method in ["wdc_refresh", "whc_refresh", "wmc_refresh"]:
				if child.has_method(method):
					child.call(method)
	# Loaded here: counter_panel.gd preloads end_breakdown.gd, which preloads
	# this script.
	var qcp = load(WDC_COUNTER_PANEL)
	for panel_name in WDC_HUD_PANELS:
		var panel = container.get_node_or_null(panel_name)
		if panel == null:
			continue
		panel.set_meta("qol_strip_open", showing)
		if showing:
			panel.hide()
		else:
			# Unless its switch is off or the end-only switch hides it.
			qcp.qcp_reveal(panel)


# Ends the strip left of the screen's stats panel, which reaches the bottom on
# the right, so long lines stop before it.
func _wdc_clear_stats_panel() -> void:
	var stats = get_parent().get("_stats_container")
	if not stats is Control or not stats.is_visible_in_tree():
		return
	# The same gap as on the left.
	margin_right = stats.get_global_rect().position.x - get_viewport_rect().size.x - margin_left
