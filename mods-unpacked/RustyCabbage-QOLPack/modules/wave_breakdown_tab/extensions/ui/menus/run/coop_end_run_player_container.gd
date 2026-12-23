extends "res://ui/menus/run/coop_end_run_player_container.gd"

# wave_breakdown_tab: the co-op end-of-run column's carousel gets two pages
# after the stats pages: the last wave ("Wave 20" after a win) and the whole
# run, each listing that player's damage, healing and materials (coop_page.gd).

const WBT_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WBT_COOP_PAGE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_breakdown_tab/coop_page.gd")

var wbt_wave_list = null
var wbt_run_list = null


func _ready() -> void:
	if not WBT_SWITCHES.qsw_on("wave_breakdown_tab"):
		return
	wbt_wave_list = WBT_COOP_PAGE.wbt_add_page(carousel, secondary_stats_container, self)
	wbt_run_list = WBT_COOP_PAGE.wbt_add_page(carousel, secondary_stats_container, self, true, true)


func _process(_delta: float) -> void:
	if wbt_wave_list != null:
		WBT_COOP_PAGE.wbt_sync(carousel)
