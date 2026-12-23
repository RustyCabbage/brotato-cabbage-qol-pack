extends "res://items/global/weapon_data.gd"

# Shows the real average time of one attack as the Cooldown value of a weapon's
# tooltip, in place of vanilla's figure, for example "Cooldown: 0.82s" where
# vanilla says 0.79s. Vanilla's figure is the attack animation (swing, thrust
# or recoil) plus the cooldown stat. In play the game also draws each cooldown
# at random around the stat, raised to at least 1 frame, so the mean rises
# when the low end is clipped, and each attack takes about 1 frame more
# (measured by the attack_cycle smoke group: SMG 11.99 frames over 199
# attacks against 10.90 without it). The long reload every X shots is not
# averaged in; vanilla's own line for it stays.
#
# The value is coloured like vanilla's: against the weapon's unmodified
# stats, or against the current weapon in the upgrade preview.

# Extra time per attack seen in game, on top of animation and cooldown.
const WAS_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const WAS_FRAME_OVERHEAD := 1.0 / 60.0
const WAS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")


func get_weapon_stats_text(player_index: int, hide_if_non_unlock_in_codex: bool = false) -> String:
	var text: String = .get_weapon_stats_text(player_index, hide_if_non_unlock_in_codex)
	if not WAS_SWITCHES.qsw_on("weapon_attack_speed"):
		return text
	if text == "" or stats == null:
		return text

	var current = get_current_stats(player_index)
	if current == null:
		return text
	var cycle: float = was_get_average_cycle(current, player_index, false)
	if cycle <= 0.0:
		return text

	var base_cycle: float = was_get_average_cycle(stats, player_index, true)
	if stats_compare_to != null and stats_compare_to.has_method("was_get_average_cycle"):
		var compared = stats_compare_to.get_current_stats(player_index)
		if compared != null:
			base_cycle = stats_compare_to.was_get_average_cycle(compared, player_index, false)

	var base_stats = stats
	if stats_compare_to != null:
		var compared_base = stats_compare_to.get_current_stats(player_index)
		if compared_base != null:
			base_stats = compared_base
	# Nothing to change when both round to the cooldowns vanilla shows and
	# colours by.
	var same_now: bool = was_format(cycle) == was_format(current.get_cooldown_value(player_index, 1.0))
	var same_base: bool = was_format(base_cycle) == was_format(current.get_base_cooldown_value(base_stats, 1.0))
	if same_now and same_base:
		return text
	var vanilla_value: String = current.get_cooldown_text(base_stats, player_index)
	var value: String = current.get_signed_col_a(-cycle, -base_cycle) + was_format(cycle) + current.col_b
	var cooldown_label: String = current.get_col_a() + tr("COOLDOWN") + current.col_b
	return was_replace_on_line_with(text, cooldown_label, vanilla_value, value)


# Replaces the first from_text after the needle on the needle's line; text
# unchanged when the line or from_text is missing.
func was_replace_on_line_with(text: String, needle: String, from_text: String, to_text: String) -> String:
	var at: int = text.find(needle)
	if at < 0:
		return text
	var end: int = text.find("\n", at)
	if end < 0:
		end = text.length()
	var found: int = text.find(from_text, at + needle.length())
	if found < 0 or found + from_text.length() > end:
		return text
	return text.substr(0, found) + to_text + text.substr(found + from_text.length())


# "0.87s": seconds per attack, rounded like vanilla's Cooldown value.
func was_format(cycle: float) -> String:
	var step: float = 0.001 if cycle < 0.2 else 0.01
	return WAS_TXT.t("weapon_attack_speed.seconds") % str(stepify(cycle, step))


# Seconds per normal attack (no long reload): animation, cooldown, the mean
# raise of the random cooldown draw and the frame overhead. Not used by
# weapon_dps, which also averages the long reload in.
func was_get_average_cycle(weapon_stats, player_index: int, is_base: bool) -> float:
	if weapon_stats == null:
		return 0.0
	var value: float
	if is_base:
		value = weapon_stats.get_base_cooldown_value(weapon_stats, 1.0)
	else:
		value = weapon_stats.get_cooldown_value(player_index, 1.0)
	if value <= 0.0:
		return 0.0
	return (
		value
		+ was_random_cooldown_extra(int(weapon_stats.cooldown), was_weapon_count(player_index))
		+ WAS_FRAME_OVERHEAD
	)


# Mean of the random cooldown draw rand_range(max(1, c - r), c + r) frames,
# r = min(n * c / 5, 5 * n), n the weapon count up to 6, less c, in seconds
# (weapon.gd get_next_cooldown, get_max_rand_cooldown). 0 when n is unknown.
static func was_random_cooldown_extra(cooldown: int, weapon_count: int) -> float:
	var n: int = int(min(weapon_count, 6))
	if n <= 0 or cooldown <= 0:
		return 0.0
	var spread: float = min(n * cooldown / 5.0, n * 5.0)
	var low: float = max(1.0, cooldown - spread)
	return ((low + cooldown + spread) / 2.0 - cooldown) / 60.0


# The player's weapons, plus this one when it is not among them (shop,
# level-up); an upgrade preview keeps the count. 0 with no known player.
func was_weapon_count(player_index: int) -> int:
	if player_index < 0 or player_index >= RunData.get_player_count():
		return 0
	var held: Array = RunData.get_player_weapons_ref(player_index)
	for weapon in held:
		if weapon == self or weapon == stats_compare_to:
			return held.size()
	return held.size() + 1
