extends Reference

# regen_gain: HP regenerated per second, as player.gd heals: one tick of
# _hp_regen_val (1) every RunData.get_hp_regeneration_timer(stat) seconds.

const FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const HEAL_BLOCK := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/no_healing_warning/heal_block.gd")


# HP per second from the regeneration timer at this HP Regeneration stat
# (hp_regen_bonus left out: it depends on HP during the wave); 0 when none.
static func per_second(stat: int) -> float:
	if stat <= 0:
		return 0.0
	return 1.0 / RunData.get_hp_regeneration_timer(stat)


# True when the regeneration stat sets the healing rate: not when healing is
# blocked (no_heal, torture, die_in_one_hit, materials_as_health; the same rule
# as no_healing_warning, which shows such a line as +0).
static func stat_counts(player_index) -> bool:
	return not HEAL_BLOCK.is_blocked(player_index)


# "(+0.4 HP/s)": one decimal, two below 0.1, no trailing zeros; "" when it
# rounds to 0. The values keep the game's int truncation of the stat (the
# callers pass whole stats); only the text is shaped here.
static func change_text(change: float) -> String:
	return FIGURES.qfg_note(FIGURES.qfg_small_change(change), FIGURES.qfg_hps())
