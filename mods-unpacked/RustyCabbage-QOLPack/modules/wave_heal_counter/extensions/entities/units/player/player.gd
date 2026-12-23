extends "res://entities/units/player/player.gd"

# wave_heal_counter: adds up what each heal restored this wave, by source.
# A heal with a tracking key (an item such as Cute Monkey, or a weapon) counts
# for that key; Torture's regeneration counts for Torture; other heals count
# for the kind of heal that ran them (HP regeneration, life steal, a
# consumable; life steal under its weapon or pet with lifesteal_sources on),
# or "other" (an enemy healer, a healing hitbox without a key).
# The player node is made anew each wave, so the figures start at 0.

const WHC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WHC_LSS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/lifesteal_source.gd")
const WHC_REGEN := "stat_hp_regeneration"
const WHC_LIFESTEAL := "stat_lifesteal"
const WHC_CONSUMABLE := "consumable"
const WHC_OTHER := "other"

# Source -> HP restored this wave. A source is a tracking key hash (int) or one
# of the kinds above (String).
var whc_heals := {}
# The kind of heal running now; main.gd sets it for consumables.
var whc_context := ""


func on_healing_effect(value: int, tracking_key: int = Keys.empty_hash, from_torture: bool = false) -> int:
	var healed: int = .on_healing_effect(value, tracking_key, from_torture)
	if not WHC_SWITCHES.qsw_on("wave_heal_counter"):
		return healed
	if healed > 0:
		var source = whc_source_of(tracking_key, from_torture)
		whc_heals[source] = int(whc_heals.get(source, 0)) + healed
	return healed


func on_health_regen(loop_count: int) -> void:
	var before := whc_context
	whc_context = WHC_REGEN
	.on_health_regen(loop_count)
	whc_context = before


func on_lifesteal_effect(value: int) -> void:
	var before := whc_context
	whc_context = WHC_LIFESTEAL
	.on_lifesteal_effect(value)
	whc_context = before


# Fruit that heals over time (consumable_healing_effect) ends here.
func on_heal_over_time_timer_timeout() -> void:
	var before := whc_context
	whc_context = WHC_CONSUMABLE
	.on_heal_over_time_timer_timeout()
	whc_context = before


func whc_source_of(tracking_key: int, from_torture: bool):
	if tracking_key != Keys.empty_hash:
		return tracking_key
	if from_torture:
		return Keys.generate_hash("item_torture")
	# lifesteal_sources: life steal under the weapon or pet whose hit rolled it.
	if whc_context == WHC_LIFESTEAL:
		var split: String = WHC_LSS.lss_source_id(player_index)
		if split != "":
			return split
	if whc_context != "":
		return whc_context
	return WHC_OTHER
