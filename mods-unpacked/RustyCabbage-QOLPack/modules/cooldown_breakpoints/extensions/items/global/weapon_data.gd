extends "res://items/global/weapon_data.gd"

# Adds a short note to the end of the Cooldown line of a weapon's tooltip: the
# smallest whole Attack Speed % increase that lowers the weapon's cooldown by
# at least one frame, for example "Cooldown: 1.02s (next at +7%)". The game
# keeps a cooldown as a whole number of frames, so the cooldown itself only
# drops at these steps; smaller gains still add up towards the next one.
#
# At the minimum cooldown the note says whether more Attack Speed still helps:
# the shown value also holds the attack animation, which has no frame steps
# (MeleeShootingData, RangedShootingData, WeaponService init stats). Melee
# swings shrink at any Attack Speed unless animation driven; ranged recoil
# only shrinks while Attack Speed is above 0. "(soft-capped)" when that
# part still shrinks, "(no gain)" when nothing does.
#
# Model of the game's cooldown (WeaponService init stats and
# apply_attack_speed_mod_to_cooldown), same operations in the same order since
# `as int` truncates: a = (Attack Speed + attack_speed_mod) / 100.0;
# c = max(cooldown, MIN_COOLDOWN); cooldown = int(max(MIN_COOLDOWN,
# c * (1 + abs(a)))) for a < 0, int(max(MIN_COOLDOWN, c / (1 + a))) otherwise.
# The note only shows when this model gives the same cooldown the game computed
# for the weapon, so a modifier the model leaves out hides the note instead of
# showing a wrong number. Minimum and maximum cooldown effects apply after the
# speed mod and are not modelled: with one active the step may not lower the
# cooldown.
#
# cooldown and attack_speed_mod are the weapon's own values plus the bonuses
# init stats adds before the speed mod: weapon type bonuses, class bonuses
# (Brawler's +50% for Unarmed, Doctor's +200% for Medical) and per-weapon
# stack or gain effects. Without them a character with such a bonus never saw
# the note, since the model's cooldown did not match the game's.
#
# Weapons with a long reload every X shots (Revolver, Machine Gun, Grenade
# Launcher, Combat Shotgun, Chain Gun, Chainsaw) get the same note on the
# "Cooldown is Xs every N shots" line, for the long reload's own frames: the
# game takes round(cooldown x multiplier) before the speed mod, applies the
# speed mod to it, and waits max(cooldown, that) frames.

const CBP_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const CBP_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CBP_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const CBP_SMALL_GAINS := "cooldown_breakpoints.soft_capped"
const CBP_NO_GAIN := "cooldown_breakpoints.no_gain"
const CBP_MAX_STEP := 300
const CBP_SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")


# " (next at +12%)" as a gray note.
static func cbp_note(value: String) -> String:
	return " " + CBP_PALETTE.qpl_wrap(CBP_PALETTE.QPL_NOTE, "(" + value + ")")


func get_weapon_stats_text(player_index: int, hide_if_non_unlock_in_codex: bool = false) -> String:
	var text: String = .get_weapon_stats_text(player_index, hide_if_non_unlock_in_codex)
	if not CBP_SWITCHES.qsw_on("cooldown_breakpoints"):
		return text
	if text == "" or stats == null:
		return text
	if player_index < 0 or player_index >= RunData.get_player_count():
		return text
	# The Codex shows base figures with no player part (shared/screen.gd).
	if CBP_SCREEN.qsc_codex_render():
		return text
	var current = get_current_stats(player_index)
	if current == null:
		return text
	var scales: bool = cbp_animation_scales(current, player_index)
	var value: String = cbp_step_text(cbp_get_step(current, player_index), scales)
	if value != "":
		text = cbp_insert(text, current, cbp_note(value))
	var long_value: String = cbp_step_text(cbp_get_long_step(current, player_index), scales)
	if long_value != "":
		text = cbp_insert_long(text, current, player_index, cbp_note(long_value))
	return text


# "next at +7%", one of the minimum notes, or "" when no note should show.
func cbp_step_text(step: int, scales: bool) -> String:
	if step == 0:
		return CBP_TXT.t(CBP_SMALL_GAINS) if scales else CBP_TXT.t(CBP_NO_GAIN)
	if step < 0:
		return ""
	return CBP_TXT.t("cooldown_breakpoints.next_at") + str(step) + "%"


# The smallest whole Attack Speed % raise that lowers the cooldown by a frame;
# 0 when the cooldown is at its minimum; -1 when unknown or past +300%.
func cbp_get_step(current, player_index: int) -> int:
	var pre: Array = cbp_pre_speed(player_index)
	var base: int = int(pre[0])
	var now: int = int(current.cooldown)
	if base <= 0 or now <= 0:
		return -1
	var percent: float = Utils.get_stat(Keys.stat_attack_speed_hash, player_index) + pre[1]
	if cbp_cooldown(base, percent / 100.0) != now:
		return -1
	# With unbounded Attack Speed the cooldown falls to MIN_COOLDOWN.
	if now <= WeaponService.MIN_COOLDOWN:
		return 0
	for step in range(1, CBP_MAX_STEP + 1):
		if cbp_cooldown(base, (percent + step) / 100.0) < now:
			return step
	return -1


# True when more Attack Speed still shortens the attack animation part of the
# shown cooldown. Melee: the thrust (0.2 s - speed / 10, floor 0.01 s) and,
# above 0, the pull-back shrink, unless the weapon is animation driven (fixed
# attack_duration). Ranged: recoil_duration is divided by 1 + speed only when
# speed is above 0.
func cbp_animation_scales(current, player_index: int) -> bool:
	if current is MeleeWeaponStats:
		if current.has_method("is_animation_driven") and current.is_animation_driven():
			return false
		# Below 1.9 the thrust shrinks; above 0 the pull-back does.
		return true
	var pre: Array = cbp_pre_speed(player_index)
	var speed: float = (Utils.get_stat(Keys.stat_attack_speed_hash, player_index) + pre[1]) / 100.0
	return speed > 0 and float(current.recoil_duration) > 0.0


# The same for the long reload's frames; -1 also for weapons without one.
func cbp_get_long_step(current, player_index: int) -> int:
	if int(current.additional_cooldown_every_x_shots) <= 0:
		return -1
	var pre: Array = cbp_pre_speed(player_index)
	var base: int = int(pre[0])
	if base <= 0 or float(pre[2]) <= 0.0:
		return -1
	var big: int = int(round(base * float(pre[2])))
	var percent: float = Utils.get_stat(Keys.stat_attack_speed_hash, player_index) + pre[1]
	var now: int = cbp_long(base, big, percent / 100.0)
	var game: float = current.cooldown * current.additional_cooldown_multiplier
	if now <= 0 or abs(game - now) > 0.01:
		return -1
	if now <= WeaponService.MIN_COOLDOWN:
		return 0
	for step in range(1, CBP_MAX_STEP + 1):
		if cbp_long(base, big, (percent + step) / 100.0) < now:
			return step
	return -1


# The game's long reload in frames: the speed mod applied to the rounded
# long base (no pre-clamp), never shorter than the normal cooldown.
func cbp_long(base: int, big: int, speed: float) -> int:
	var cooldown: int = cbp_cooldown(base, speed)
	var reload: int = cbp_speed_mod(big, speed)
	return int(max(cooldown, reload))


# [cooldown, attack_speed_mod, additional_cooldown_multiplier] as WeaponService init stats has them just
# before the speed mod: the same type, class, stack and gain bonuses in the
# same order, read for this player only.
func cbp_pre_speed(player_index: int) -> Array:
	var values := {
		"cooldown": stats.cooldown,
		"attack_speed_mod": stats.attack_speed_mod,
		"additional_cooldown_multiplier": stats.additional_cooldown_multiplier,
	}
	# Vanilla builds RangedWeaponStats for anything not melee.
	var is_melee: bool = stats is MeleeWeaponStats
	for bonus in RunData.get_player_effect(Keys.weapon_type_bonus_hash, player_index):
		var stat_name: String = Keys.hash_to_string.get(bonus[1], "")
		if not values.has(stat_name):
			continue
		if bonus[0] == (WeaponType.MELEE if is_melee else WeaponType.RANGED):
			values[stat_name] = cbp_add(values[stat_name], bonus[2])
	for bonus in RunData.get_player_effect(Keys.weapon_class_bonus_hash, player_index):
		var stat_name: String = Keys.hash_to_string.get(bonus[1], "")
		if not values.has(stat_name):
			continue
		for set in sets:
			if set.my_id_hash == bonus[0]:
				values[stat_name] = cbp_add(values[stat_name], bonus[2])
	for effect in effects:
		if effect is WeaponStackEffect and values.has(effect.stat_name):
			var same := 0
			for weapon in RunData.get_player_weapons_ref(player_index):
				if weapon.weapon_id_hash == effect.weapon_stacked_id_hash:
					same += 1
			values[effect.stat_name] = cbp_add(values[effect.stat_name], effect.value * max(0.0, same - 1))
		elif effect is WeaponGainStatForEveryStatEffect and values.has(effect.increased_stat_name):
			var bonus = RunData.get_scaling_bonus(
				effect.value, effect.stat_scaled, effect.nb_stat_scaled, true, player_index
			)
			values[effect.increased_stat_name] = cbp_add(values[effect.increased_stat_name], bonus)
	return [values["cooldown"], values["attack_speed_mod"], values["additional_cooldown_multiplier"]]


# old + value kept in old's type: the game writes each bonus into a typed
# stats property, so an int property truncates after every addition.
func cbp_add(old, value):
	if typeof(old) == TYPE_INT:
		return int(old + value)
	return old + value


# The game's cooldown for a base cooldown and attack speed (a fraction),
# mirroring WeaponService: pre-clamp, then the speed mod.
func cbp_cooldown(base: int, speed: float) -> int:
	var cooldown: int = base
	if cooldown < WeaponService.MIN_COOLDOWN:
		cooldown = WeaponService.MIN_COOLDOWN
	return cbp_speed_mod(cooldown, speed)


# WeaponService.apply_attack_speed_mod_to_cooldown.
func cbp_speed_mod(cooldown: int, speed: float) -> int:
	if speed < 0:
		return max(WeaponService.MIN_COOLDOWN, cooldown * (1 + abs(speed))) as int
	return max(WeaponService.MIN_COOLDOWN, cooldown / (1 + speed)) as int


# Appends the note to the end of the Cooldown line; text unchanged when the
# tooltip has no Cooldown line.
func cbp_insert(text: String, current, note: String) -> String:
	var at: int = text.find(current.get_col_a() + tr("COOLDOWN") + current.col_b)
	if at < 0:
		return text
	var end: int = text.find("\n", at)
	if end < 0:
		return text + note
	return text.substr(0, end) + note + text.substr(end)


# Appends the note to the end of the long reload line, rebuilt as vanilla
# builds it; text unchanged when that line is not found.
func cbp_insert_long(text: String, current, player_index: int, note: String) -> String:
	var base_stats = stats
	if stats_compare_to != null:
		base_stats = stats_compare_to.get_current_stats(player_index)
	var line: String = current.get_additional_cooldown_text(base_stats, player_index)
	if line == "":
		return text
	var at: int = text.find(line)
	if at < 0:
		return text
	var end: int = at + line.length()
	return text.substr(0, end) + note + text.substr(end)
