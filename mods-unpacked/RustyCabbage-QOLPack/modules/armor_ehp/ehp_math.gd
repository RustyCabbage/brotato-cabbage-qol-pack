extends Reference

# armor_ehp figures: effective HP, the raw damage Max HP soaks up on average
# with an Armor and a Dodge value: Max HP / (share of damage taken) / (share of
# hits not dodged), as in player.gd get_damage_value. Dodge is capped by the
# dodge cap (Utils.get_capped_stat) and counts as 0 below 0. Left out: the
# 1-damage floor per hit and hits that skip Armor or Dodge. No figure when Max
# HP is not the health pool: materials as health (damage comes off materials)
# or die in one hit (any hit that lands kills), nor when every hit is dodged.

const GAIN := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/character_stat_gains/gain_text.gd")
const SYN := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/stat_synergy/synergy_math.gd")
const SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const FOSSIL := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/fossil_synergy/fossil_math.gd")
const PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")

# The stats whose lines get an EHP figure.
const EHP_KEYS := ["stat_armor", "stat_dodge"]
# The stats an item's figure counts: its Max HP lines count with its Armor and
# Dodge lines (Medal: +Max HP and +Armor give one figure).
const ITEM_KEYS := ["stat_armor", "stat_dodge", "stat_max_hp"]


# Effective HP at this Armor and Dodge (the Dodge stat in percent, before the
# cap; the current one when not given), or -1.0 when the player is unknown, Max
# HP is not the health pool or every hit is dodged. dodge_cap: the cap to use,
# the player's when not given. max_hp: the Max HP stat before its cap (the
# current Max HP when not given); hp_cap: its cap, the player's when not given.
static func ehp(armor: int, player_index, dodge = null, dodge_cap = null, max_hp = null, hp_cap = null) -> float:
	if typeof(player_index) != TYPE_INT or player_index < 0 or player_index >= RunData.players_data.size():
		return -1.0
	var mah: int = RunData.get_player_effect(Keys.materials_as_health_hash, player_index)
	var one_hit: int = RunData.get_player_effect(Keys.die_in_one_hit_hash, player_index)
	if mah > 0 or one_hit > 0:
		return -1.0
	var hp: float = RunData.get_player_max_health(player_index)
	if typeof(max_hp) == TYPE_INT or typeof(max_hp) == TYPE_REAL:
		hp = capped_max_hp(max_hp, player_index, hp_cap)
	var coef: float = RunData.get_armor_coef(armor)
	if coef <= 0.0:
		return -1.0
	if typeof(dodge) != TYPE_INT and typeof(dodge) != TYPE_REAL:
		dodge = Utils.get_stat(Keys.stat_dodge_hash, player_index)
	var hit_share: float = 1.0 - dodge_chance(dodge, player_index, dodge_cap)
	if hit_share <= 0.0:
		return -1.0
	return hp / coef / hit_share


# Max HP at this Max HP stat, as RunData.get_player_max_health: capped by the
# HP cap, at least 1, a whole number. cap: the player's HP cap when not given.
static func capped_max_hp(max_hp: float, player_index, cap = null) -> float:
	if typeof(cap) != TYPE_INT and typeof(cap) != TYPE_REAL:
		cap = RunData.get_player_effect(Keys.hp_cap_hash, player_index)
	return float(int(max(1.0, min(max_hp, cap))))


# The chance to dodge a hit at this Dodge stat (percent): capped by the dodge
# cap as Utils.get_capped_stat does, 0 below 0 (randf() < a negative never
# dodges), as a share. cap: the player's dodge cap when not given.
static func dodge_chance(dodge: float, player_index, cap = null) -> float:
	if typeof(cap) != TYPE_INT and typeof(cap) != TYPE_REAL:
		cap = RunData.get_player_effect(Keys.dodge_cap_hash, player_index)
	return clamp(min(dodge, cap), 0.0, 100.0) / 100.0


# A plain "+N Armor" or "+N% Dodge" line (effect.gd, or a chosen Mechanize
# bonus) that the game sums into the stat; keys: the stats to accept.
static func is_ehp_line(e, keys: Array = EHP_KEYS) -> bool:
	if e == null or not e is Effect or not GAIN.is_plain(e):
		return false
	if not e.key in keys or e.custom_key != "" or e.custom_args.size() > 0:
		return false
	return e.storage_method == Effect.StorageMethod.SUM


# The stat change of a plain line (after the gain factor), or null when it is 0.
static func line_amount(e, player_index):
	var value = e.get_applied_value(player_index)
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_REAL:
		return null
	if value == 0:
		return null
	return float(value * GAIN.get_factor(e, player_index))


# The effective HP that changes of Armor, Dodge and Max HP together make
# (amounts: stat key to change, after the gain factor; a missing key is no
# change): owned, down from the current values; offered, up from them, at the
# dodge and HP caps the offered item sets when bought (Ghost Outfit replaces the
# dodge cap with 70). An owned item's caps are in the player's already for the
# side with it; the side without it takes the caps selling it leaves
# (owned_cap_without). null when there is no figure.
static func change_gain(amounts: Dictionary, player_index, owned: bool, item = null):
	var pair: Array = change_pair(amounts, player_index, owned, item)
	if pair.empty():
		return null
	return pair[1] - pair[0]


# [EHP without the changes, EHP with them] for change_gain, or [] when there
# is no figure.
static func change_pair(amounts: Dictionary, player_index, owned: bool, item = null) -> Array:
	var now := {}
	var without := {}
	var with_line := {}
	for key in ITEM_KEYS:
		now[key] = Utils.get_stat(Keys.generate_hash(key), player_index)
		var amount: float = amounts.get(key, 0.0)
		without[key] = now[key] - amount if owned else now[key]
		with_line[key] = now[key] if owned else now[key] + amount
	var dodge_cap = RunData.get_player_effect(Keys.dodge_cap_hash, player_index)
	var hp_cap = RunData.get_player_effect(Keys.hp_cap_hash, player_index)
	var dodge_cap_without = owned_cap_without(item, "dodge_cap", dodge_cap) if owned else dodge_cap
	var hp_cap_without = owned_cap_without(item, "hp_cap", hp_cap) if owned else hp_cap
	var ehp_without: float = ehp(
		int(without["stat_armor"]),
		player_index,
		without["stat_dodge"],
		dodge_cap_without,
		without["stat_max_hp"],
		hp_cap_without
	)
	if not owned:
		dodge_cap = GAIN.item_cap(item, "dodge_cap", dodge_cap)
		hp_cap = GAIN.item_cap(item, "hp_cap", hp_cap)
	var ehp_with: float = ehp(
		int(with_line["stat_armor"]), player_index, with_line["stat_dodge"], dodge_cap, with_line["stat_max_hp"], hp_cap
	)
	if ehp_without < 0.0 or ehp_with < 0.0:
		return []
	return [ehp_without, ehp_with]


# The cap (cap_key: "dodge_cap" or "hp_cap") the player has once this owned
# item is sold, from cap (the current one), as the item's effects' unapply
# leaves it (effect.gd unapply, run_data.gd remove_item): a REPLACE line puts
# back the value it replaced (Ghost Outfit: the dodge cap before it, 60 by
# default), a StatCapEffect (Handcuffs) lifts the cap, a SUM line takes its
# value off.
static func owned_cap_without(item, cap_key: String, cap):
	if item == null or not item is Object or not "effects" in item:
		return cap
	for e in item.effects:
		if e == null or not e is Effect or e.key != cap_key:
			continue
		if e is StatCapEffect:
			cap = Utils.LARGE_NUMBER
		elif e.storage_method == Effect.StorageMethod.REPLACE:
			cap = e.base_value
		elif e.storage_method == Effect.StorageMethod.SUM:
			cap -= e.value
	return cap


# "EHP 120 → 135" (whole numbers), "" when both round the same or unknown.
static func total_text(pair: Array) -> String:
	if pair.size() != 2 or int(round(pair[0])) == int(round(pair[1])):
		return ""
	var texts: Array = FIGURES.qfg_apart(pair[0], pair[1], [FIGURES.qfg_int(pair[0]), FIGURES.qfg_int(pair[1])])
	return FIGURES.qfg_total(FIGURES.qfg_ehp(), texts[0], texts[1])


# "120 EHP" (whole number), the stat popups' figure; "" when unknown.
static func figure_text(value: float) -> String:
	if value < 0.0:
		return ""
	return FIGURES.qfg_int(value) + " " + FIGURES.qfg_ehp()


# A "+N Armor (or % Dodge) for every <X>" line (Fossil: Left Arm, for every
# fossil); keys: the stats to accept.
static func is_scaling_ehp_line(e, keys: Array = EHP_KEYS) -> bool:
	return e != null and e is GainStatForEveryStatEffect and e.key in keys


# The stat change of a "for every" line's bracket (after the gain factor), or
# null when it is 0: the game's RunData.get_scaling_bonus, or for an offered
# item with fossil_synergy on, the bonus that fix puts in the bracket (the
# item's own fossils counted).
static func scaling_amount(e, item, player_index, owned: bool, removed: Array = []):
	if e.nb_stat_scaled == 0:
		return null
	var bonus: int = RunData.get_scaling_bonus(
		e.value, e.stat_scaled, e.nb_stat_scaled, e.perm_stats_only, player_index
	)
	if not owned and e.stat_scaled == FOSSIL.FOSSIL and SWITCHES.qsw_on("fossil_synergy"):
		bonus = FOSSIL.own_bonus_after(e, item, player_index, removed)
	if bonus == 0:
		return null
	return float(bonus * SYN.gain_factor(e.key, player_index))


# "(+2.6 EHP)": one decimal, none when whole; "" when it rounds to 0.
static func gain_text(gain: float) -> String:
	return FIGURES.qfg_note(FIGURES.qfg_change(gain, 1), FIGURES.qfg_ehp())


# A per-line figure as a note, in the note gray like dps_gain's.
static func note(text: String) -> String:
	return PALETTE.qpl_wrap(PALETTE.QPL_NOTE, text)


# The whole-item line "EHP A → B" in the label amber (the colour of the
# game's own tracking lines), like dps_gain's total line.
static func total_color(text: String) -> String:
	return PALETTE.qpl_wrap(PALETTE.QPL_LABEL, text)
