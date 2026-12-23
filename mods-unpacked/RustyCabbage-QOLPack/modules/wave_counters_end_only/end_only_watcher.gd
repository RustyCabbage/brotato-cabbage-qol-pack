extends Node

# wave_counters_end_only: while the switch is on and the wave timer runs, hides
# each player's HUD counter panels (damage, healing, materials), marking the
# ones it hid; once the wave ends (or the switch goes off) it shows those
# again, unless the solo end-of-wave strip keeps them hidden
# (solo_strip_box.gd) or their own switch is off (shared/counter_panel.gd
# qcp_reveal). A panel made while the panels hide starts hidden and marked
# (qcp_place), so the watcher acts only when the hiding state changes, not
# every frame. Checked every frame, also while the game is paused, so the
# panels show as the end-of-wave screen opens.

const WEO_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WEO_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/wave_breakdown.gd")
const WEO_QCP := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/counter_panel.gd")
const WEO_META := "weo_hidden"

# The hiding state the panels were last set to (-1 before the first frame).
var _weo_applied := -1


func _ready() -> void:
	pause_mode = PAUSE_MODE_PROCESS


# The wave adds it only while the switch is on (extensions/main.gd), and
# calls weo_release once before freeing it when the switch goes off.
func _process(_delta: float) -> void:
	weo_apply()


# True while the panels should be hidden now.
func weo_hiding() -> bool:
	return WEO_SWITCHES.qsw_on("wave_counters_end_only") and WEO_STORE.wdc_wave_running(self)


func weo_apply() -> void:
	var hiding := weo_hiding()
	if int(hiding) == _weo_applied:
		return
	_weo_applied = int(hiding)
	for panel in weo_panels():
		if hiding:
			if panel.visible:
				panel.hide()
				panel.set_meta(WEO_META, true)
		elif panel.has_meta(WEO_META):
			panel.remove_meta(WEO_META)
			WEO_QCP.qcp_reveal(panel)


# Before the watcher goes (switch off): shows what it hid.
func weo_release() -> void:
	for panel in weo_panels():
		if panel.has_meta(WEO_META):
			panel.remove_meta(WEO_META)
			WEO_QCP.qcp_reveal(panel)


# The HUD counter panels of every player's corner.
func weo_panels() -> Array:
	if not is_inside_tree():
		return []
	return get_tree().get_nodes_in_group(WEO_QCP.QCP_GROUP)
