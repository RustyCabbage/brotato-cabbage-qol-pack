extends Reference

# item_reminders: what the coming wave start will do to a player because of
# held items, worked out the way main.gd does it when the wave starts.
# - Materials (gain_pct_gold_start_wave): Piggy Bank adds its percent of the
#   materials kept, up to the last normal wave; Entrepreneur's -100% takes
#   them all; a negative total takes them all past the last normal wave.
# - Starting HP (hp_start_wave, hp_start_next_wave, no_cure_between_wave):
#   Weird Ghost and the Hourglasses start the next wave at 1 HP, Sad Tomato
#   at half HP each wave, Veteran keeps the HP left from the last wave. Shown
#   for a one-wave effect, or when the start is below full and an item drains
#   HP every second (Blood Donation, Bloody Hand, Magma Boots, Sick, Scythe
#   IV), since that drain can kill at 1 HP.
# Each reminder: {"kind", "icon" (Texture or null), "text" (short, beside the
# materials count), "tooltip", "tone" ("good", "bad" or "plain")}.

const IRM_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const IRM_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const IRM_GOLD_KEY := "gain_pct_gold_start_wave"
const IRM_HP_NEXT_KEY := "hp_start_next_wave"
const IRM_HP_WAVE_KEY := "hp_start_wave"
const IRM_NO_CURE_KEY := "no_cure_between_wave"
const IRM_LOSE_HP_KEY := "lose_hp_per_second"


static func irm_get(player_index: int) -> Array:
	var result := []
	if player_index < 0 or player_index >= RunData.get_player_count():
		return result
	var gold = irm_gold_reminder(player_index)
	if gold != null:
		result.append(gold)
	var hp = irm_hp_reminder(player_index)
	if hp != null:
		result.append(hp)
	return result


static func irm_effect(key: String, player_index: int):
	return RunData.get_player_effect(Keys.generate_hash(key), player_index)


# Held items, weapons and the character whose own effects use the key.
static func irm_sources(key: String, player_index: int) -> Array:
	var sources := []
	var seen := {}
	var holders: Array = RunData.get_player_items(player_index) + RunData.get_player_weapons(player_index)
	var character = RunData.get_player_character(player_index)
	if character != null:
		holders.append(character)
	for holder in holders:
		if holder == null or seen.has(holder.my_id):
			continue
		for effect in holder.effects:
			if effect != null and effect.key == key:
				seen[holder.my_id] = true
				sources.append(holder)
				break
	return sources


static func irm_names(sources: Array, joiner: String) -> String:
	var names := []
	for source in sources:
		var name: String = TranslationServer.translate(source.name)
		if not names.has(name):
			names.append(name)
	return joiner.join(PoolStringArray(names))


static func irm_with_sources(line: String, sources: Array) -> String:
	if sources.empty():
		return line
	return "%s (%s)" % [line, irm_names(sources, ", ")]


# A one-wave effect stays on its item after use, so an item used in an earlier
# wave cannot be told from one bought now: name them as alternatives.
static func irm_with_one_wave_sources(line: String, sources: Array) -> String:
	if sources.empty():
		return line
	return "%s (%s)" % [line, irm_names(sources, IRM_TXT.t("item_reminders.or"))]


static func irm_icon(sources: Array):
	for source in sources:
		if source.icon != null:
			return source.icon
	return null


static func irm_gold_reminder(player_index: int):
	var pct: float = float(irm_effect(IRM_GOLD_KEY, player_index))
	if pct == 0:
		return null
	var next_wave: int = RunData.get_next_wave()
	var sources := irm_sources(IRM_GOLD_KEY, player_index)
	var gold: int = RunData.get_player_gold(player_index)
	if pct > 0 and next_wave > RunData.nb_of_waves:
		return {
			"kind": "materials",
			"icon": irm_icon(sources),
			"text": "+0",
			"tooltip":
			irm_with_sources(IRM_TXT.t("item_reminders.wave_start_0_pays") % [next_wave, RunData.nb_of_waves], sources),
			"tone": "plain",
		}
	if pct < 0 and next_wave > RunData.nb_of_waves:
		pct = -100.0
	# add_gold takes an int: the game drops the fraction.
	var change := int(gold * (pct / 100.0))
	var lines := []
	if pct > 0:
		lines.append(
			irm_with_sources(
				IRM_TXT.t("item_reminders.wave_start_materials") % [next_wave, IRM_FIGURES.qfg_int(change)], sources
			)
		)
		lines.append(IRM_TXT.t("item_reminders.pct_of_held") % [int(pct), IRM_FIGURES.qfg_int(gold)])
	else:
		lines.append(
			irm_with_sources(
				IRM_TXT.t("item_reminders.wave_start_materials_2") % [next_wave, IRM_FIGURES.qfg_int(-change)], sources
			)
		)
		lines.append(IRM_TXT.t("item_reminders.pct_of_held_spend") % [int(-pct), IRM_FIGURES.qfg_int(gold)])
	return {
		"kind": "materials",
		"icon": irm_icon(sources),
		"text": IRM_FIGURES.qfg_signed(IRM_FIGURES.qfg_int(change)) if pct > 0 else IRM_FIGURES.qfg_int(change),
		"tooltip": "\n".join(PoolStringArray(lines)),
		"tone": "good" if pct > 0 else "bad",
	}


# Mirrors player.gd _get_health_kept_between_waves for the next wave: full HP
# on wave 1, else current HP plus the max HP gained since the wave ended
# (counted only once max_health_end_of_wave is set), capped at max HP.
static func irm_health_kept_between_waves(player_index: int, max_hp: int) -> int:
	if RunData.get_next_wave() <= 1:
		return max_hp
	var player_data = RunData.players_data[player_index]
	var gained := 0
	if player_data.max_health_end_of_wave > 0:
		gained = int(max(0, max_hp - player_data.max_health_end_of_wave))
	return int(min(max_hp, player_data.current_health + gained))


static func irm_hp_reminder(player_index: int):
	var max_hp: int = RunData.get_player_max_health(player_index)
	if max_hp <= 0:
		return null
	var next_pct: int = int(irm_effect(IRM_HP_NEXT_KEY, player_index))
	var wave_pct: int = int(irm_effect(IRM_HP_WAVE_KEY, player_index))
	var no_cure: bool = int(irm_effect(IRM_NO_CURE_KEY, player_index)) != 0
	var loss: int = int(irm_effect(IRM_LOSE_HP_KEY, player_index))
	var one_wave := next_pct != 100
	var start := max_hp
	var start_sources := []
	var start_note := ""
	if one_wave:
		start = int(max(1, int(max_hp * (next_pct / 100.0))))
		start_sources = irm_sources(IRM_HP_NEXT_KEY, player_index)
	elif not no_cure:
		start = int(max(1, int(max_hp * (wave_pct / 100.0))))
		start_sources = irm_sources(IRM_HP_WAVE_KEY, player_index)
	else:
		start = int(max(1, irm_health_kept_between_waves(player_index, max_hp)))
		start_note = IRM_TXT.t("item_reminders.no_heal_between_waves")
	start = int(min(start, max_hp))
	if not one_wave and (loss <= 0 or start >= max_hp):
		return null
	var next_wave: int = RunData.get_next_wave()
	var first: String = (
		IRM_TXT.t("item_reminders.wave_start_hp")
		% [next_wave, IRM_FIGURES.qfg_int(start), IRM_FIGURES.qfg_int(max_hp)]
	)
	if start_note != "":
		first += " (%s)" % start_note
	elif one_wave:
		first = irm_with_one_wave_sources(first, start_sources)
	else:
		first = irm_with_sources(first, start_sources)
	var lines := [first]
	var loss_sources := []
	if loss > 0:
		loss_sources = irm_sources(IRM_LOSE_HP_KEY, player_index)
		lines.append(irm_with_sources(IRM_TXT.t("item_reminders.hp_s") % IRM_FIGURES.qfg_int(loss), loss_sources))
		var seconds := int(ceil(float(start) / loss))
		lines.append(IRM_TXT.t("item_reminders.0_hp_in_s") % seconds)
	var icon = irm_icon(start_sources)
	if icon == null:
		icon = irm_icon(loss_sources)
	return {
		"kind": "hp",
		"icon": icon,
		"text": IRM_TXT.t("item_reminders.hp") % IRM_FIGURES.qfg_int(start),
		"tooltip": "\n".join(PoolStringArray(lines)),
		"tone": "bad" if loss > 0 else "plain",
	}
