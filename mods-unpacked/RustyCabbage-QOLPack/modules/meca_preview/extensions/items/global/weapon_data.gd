extends "res://items/global/weapon_data.gd"

# meca_preview: while the weapon popup previews one Mechanize choice, the
# player's stats hold that choice for one redraw, and the held weapon (the
# preview's stats_compare_to) answers with its stats from before, so the
# preview is coloured against the weapon now. The popup sets and clears the
# meta within one call (meca_preview item_popup.gd mpv_show_option).
#
# A meca weapon offered in the shop carries the hovered, focused or picked
# choice (an EffectOption of its own effects) in a second meta, set by
# shop_item.gd in this module: its stats are worked out with that choice's
# value added to the player's stats, and its text is coloured against the
# offer without the choice. Buying it turns the options into a ModularEffect
# and drops them from its effects, so a meta left on a bought weapon no
# longer applies.

const MPV_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const MPV_META := "qol_mpv_frozen_stats"
const MPV_CHOICE_META := "qol_mpv_offer_choice"
# Set by shop_item.gd while its own redraw holds the choice in the player's
# stats (so figures other fixes read from the player include it): the stats
# are then worked out as they stand.
const MPV_WRAP_META := "qol_mpv_offer_wrapped"
# A combine partner's tracked figure, set by combine_preview for one redraw.
const MPV_TRACKED_META := "qol_tracked_extra"


func get_current_stats(player_index: int) -> WeaponStats:
	if has_meta(MPV_META):
		return get_meta(MPV_META)
	var option = mpv_offer_choice()
	if option == null or has_meta(MPV_WRAP_META) or not mpv_can_add(option, player_index):
		return .get_current_stats(player_index)
	var amount = mpv_amount(option, player_index)
	var effects: Dictionary = RunData.get_player_effects(player_index)
	effects[option.key_hash] += amount
	Utils.reset_stat_cache(player_index)
	var result: WeaponStats = .get_current_stats(player_index)
	effects[option.key_hash] -= amount
	Utils.reset_stat_cache(player_index)
	return result


func get_weapon_stats_text(player_index: int, hide_if_non_unlock_in_codex: bool = false) -> String:
	var option = mpv_offer_choice()
	if option == null or stats_compare_to != null:
		return .get_weapon_stats_text(player_index, hide_if_non_unlock_in_codex)
	# Coloured against the offer as it is without the choice.
	remove_meta(MPV_CHOICE_META)
	var twin = duplicate()
	var without: WeaponStats = null
	if has_meta(MPV_WRAP_META) and mpv_can_add(option, player_index):
		var effects: Dictionary = RunData.get_player_effects(player_index)
		var amount = mpv_amount(option, player_index)
		effects[option.key_hash] -= amount
		Utils.reset_stat_cache(player_index)
		without = .get_current_stats(player_index)
		effects[option.key_hash] += amount
		Utils.reset_stat_cache(player_index)
	else:
		without = .get_current_stats(player_index)
	twin.set_meta(MPV_META, without)
	set_meta(MPV_CHOICE_META, option)
	stats_compare_to = twin
	var text: String = .get_weapon_stats_text(player_index, hide_if_non_unlock_in_codex)
	stats_compare_to = null
	return text


# The offer's previewed choice, or null (switch off, no choice, or the choice
# is no longer one of its options).
func mpv_offer_choice():
	if not has_meta(MPV_CHOICE_META):
		return null
	var option = get_meta(MPV_CHOICE_META)
	if not MPV_SWITCHES.qsw_on("meca_preview") or not is_instance_valid(option) or not option in effects:
		return null
	return option


# Whether the choice's stat is a plain number in the player's effects.
func mpv_can_add(option, player_index: int) -> bool:
	if player_index < 0 or player_index >= RunData.get_player_count():
		return false
	var effects: Dictionary = RunData.get_player_effects(player_index)
	return effects.has(option.key_hash) and typeof(effects[option.key_hash]) in [TYPE_INT, TYPE_REAL]


# The amount Effect.apply adds (meca_choice_text.gd uses the same).
func mpv_amount(option, player_index: int):
	return option.get_applied_value(player_index) if option.has_method("get_applied_value") else option.value


# Upgrade, Combine and Mechanize previews are copies of the weapon without its
# tracked figure (_display_upgrade_preview duplicates the preview; tracked_value
# is not a stored property), so Thief's Dagger's "Materials gained" read 0. The
# game carries the figure over (run_data.gd: a Mechanize keeps it, a combine
# adds both weapons'), so the preview shows the held weapon's figure plus its
# combine partner's.
func _get_tracking_text(player_index: int) -> String:
	var held = stats_compare_to
	if held == null or not "tracked_value" in held:
		return ._get_tracking_text(player_index)
	if not (MPV_SWITCHES.qsw_on("meca_preview") or MPV_SWITCHES.qsw_on("combine_preview")):
		return ._get_tracking_text(player_index)
	var own: int = tracked_value
	tracked_value = int(held.tracked_value)
	if held.has_meta(MPV_TRACKED_META):
		tracked_value += int(held.get_meta(MPV_TRACKED_META))
	var text: String = ._get_tracking_text(player_index)
	tracked_value = own
	return text
