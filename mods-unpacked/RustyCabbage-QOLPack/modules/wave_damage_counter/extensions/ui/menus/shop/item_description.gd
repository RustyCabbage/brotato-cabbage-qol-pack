extends "res://ui/menus/shop/item_description.gd"

# wave_damage_counter: Pocket Factory's description gets the gray
# "Damage dealt: N" line the Turret and other structure items have (the game
# gives Pocket Factory no tracking text). N is its turrets' damage this run:
# the larger of the run total the pack records at each wave's end (it counts
# turrets spawned while the fix was off, which tracked as the Turret item) and
# the live figure under the pack's key (damage_stats.gd pocket_factory_key).

const WDC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WDC_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const WDC_STATS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/damage_stats.gd")
const WDC_FACTORY_ID := "item_pocket_factory"


func _generate_description_effects(
	player_index, effects: Array, colored: bool = true, activate_tab: bool = true, removed_effects: Array = []
):
	._generate_description_effects(player_index, effects, colored, activate_tab, removed_effects)
	var text: String = wdc_factory_text(player_index)
	if text == "":
		return
	var line = effect_line.instance()
	get_effects().add_child(line)
	line._display_special_text(text, null)


# The line's text, as the game writes a tracking line; empty when the fix is
# off, the item is not Pocket Factory or no figure is recorded for the player.
func wdc_factory_text(player_index) -> String:
	if not WDC_SWITCHES.qsw_on("wave_damage_counter"):
		return ""
	if item == null or not item is ItemData or item.my_id != WDC_FACTORY_ID:
		return ""
	if typeof(player_index) != TYPE_INT or player_index < 0 or player_index == RunData.DUMMY_PLAYER_INDEX:
		return ""
	if player_index >= RunData.tracked_item_effects.size():
		return ""
	var tracked: Dictionary = RunData.tracked_item_effects[player_index]
	var run_key: int = WDC_STATS.item_run_key(WDC_FACTORY_ID)
	var live_key: int = WDC_STATS.pocket_factory_key()
	if not tracked.has(run_key) and not tracked.has(live_key):
		return ""
	var damage: int = int(max(WDC_STATS.get_value(player_index, run_key), WDC_STATS.get_value(player_index, live_key)))
	return (
		"\n[color=#%s]%s[/color]"
		% [Utils.SECONDARY_FONT_COLOR.to_html(), Text.text("DAMAGE_DEALT", [WDC_FIGURES.qfg_int(damage)])]
	)
