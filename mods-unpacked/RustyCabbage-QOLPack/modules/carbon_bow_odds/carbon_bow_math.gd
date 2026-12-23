extends Reference

# carbon_bow_odds: the chance of each Carbon Bow arrow type, with no node
# state, so the smoke checks can call it directly.
#
# From the game 1.2.0.6 decomp (carbon_bow.gd pick_projectile_stat): each
# arrow picks one of Melee Damage, Ranged Damage, Elemental Damage and
# Engineering with weight max(0, stat), where stat is Utils.get_stat (run
# stats plus temporary and linked stats). When all four are 0 or below, each
# has the same chance (Utils.get_rand_element).

const EFFECT_ID := "weapon_carbon_bow_stat"
const STAT_NAMES := ["stat_melee_damage", "stat_ranged_damage", "stat_elemental_damage", "stat_engineering"]
const MAX_PLAYERS := 4
const PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")


# Chance from 0 to 1 that an arrow uses stat_name, or -1.0 when it cannot be
# worked out (no such stat, no player).
static func chance(stat_name: String, player_index: int) -> float:
	if not stat_name in STAT_NAMES or not valid_player(player_index):
		return -1.0
	var total := 0.0
	var own := 0.0
	for sn in STAT_NAMES:
		var weight: float = max(0.0, Utils.get_stat(Keys.generate_hash(sn), player_index))
		total += weight
		if sn == stat_name:
			own = weight
	if total <= 0.0:
		return 1.0 / max(1, STAT_NAMES.size())
	return own / total


static func valid_player(player_index: int) -> bool:
	return player_index >= 0 and player_index < MAX_PLAYERS and player_index < RunData.get_player_count()


# " (40%)" for one Carbon Bow arrow effect, or "" for any other
# effect.
static func get_suffix(effect, player_index: int) -> String:
	if effect == null or not effect.has_method("get_id") or effect.get_id() != EFFECT_ID:
		return ""
	var stat_name = effect.get("stat_name")
	if not stat_name is String or stat_name == "":
		return ""
	var c: float = chance(stat_name, player_index)
	if c < 0.0:
		return ""
	return " " + PALETTE.qpl_wrap(PALETTE.QPL_NOTE, "(" + percent_text(c) + ")")


static func percent_text(c: float) -> String:
	if c > 0.0 and c < 0.005:
		return "<1%"
	if c < 1.0 and c > 0.995:
		return ">99%"
	return "%d%%" % int(round(c * 100.0))
