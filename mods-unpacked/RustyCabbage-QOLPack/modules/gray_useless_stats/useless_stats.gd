extends Reference

# gray_useless_stats: decides whether an effect line does nothing for a
# player's character, and grays such a line. Static only; no state.
#
# A line is useless when its stat (the effect's key) is:
#   - a stat whose gain modifier is -100 or lower: RunData, TempStats and
#     LinkedStats all multiply the stat by 1 + gain / 100, so it is always 0
#     (Mage melee and ranged damage, Hunter harvesting, Chunky speed, Time
#     Shifter dodge);
#   - a healing stat when the player has no_heal (Golem): Player.heal returns
#     0 before anything heals. HP regeneration and life steal still count while
#     the player owns a weapon that scales on them (Meat Tenderizer) or a
#     "+X for every Y" effect that reads them (Bloody Hand), since those read
#     the stat itself;
#   - a health stat when the player dies in one hit (die_in_one_hit, Wounded:
#     max HP, armor and healing) or uses materials as health
#     (materials_as_health, Droid: max HP and healing; max HP only sets the
#     invincibility time after a hit, Player.get_iframes, and more of it
#     makes that time shorter, so a max HP loss is not grayed);
#   - attack speed when the player has no weapon slots and no weapons (Bull,
#     Beast Master): structures and pets ignore it;
#   - a damage stat gained (positive) by a player with the pacifist effect,
#     who is paid for every enemy left alive at the end of the wave;
#   - HP regeneration or life steal that stays at or below the point where it
#     does anything, with and without the line, but only when the character's
#     own fixed penalty on that stat is -100 or worse (Veteran starts at -100 of
#     each, so the floor is practically unreachable). A character with a small penalty
#     (Beast Master at -2 HP regeneration) or none gets its item lines as usual.
#     Regeneration stops at 0 or less (Player.check_hp_regen), and a weapon's
#     life steal is its own plus the stat / 100 (WeaponService), so the stat
#     must top -100 x the best life steal among the player's weapons;
#   - dodge, crit chance, speed or max HP gained (positive) while the stat is
#     already at or above its cap (dodge_cap, crit_chance_cap, speed_cap,
#     hp_cap), whether the character sets it (Ghost, Sailor) or an item does:
#     Shackles and Handcuffs (StatCapEffect) cap speed and max HP at their
#     value when bought, so any later gain does nothing.
# Every rule but Pacifist's and the -100% gain lets the stat count again while
# something the player owns scales on or reads it (is_stat_scaled_on); no_heal
# does so only for HP regeneration and life steal.
# Only plain effects (effect.gd, including its conditional forms such as
# "while below half health") and "+X stat for every Y" effects are judged;
# other effect scripts (but see is_triggered_gain) use key for other things.

const SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")
const GUS_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const GAIN_TEXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/character_stat_gains/gain_text.gd")
const PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const ICON_MODULATE := Color(1.0, 1.0, 1.0, 0.4)  # qol-color: fades the icon, keeps its own colours
const NOTES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/line_notes.gd")
const COUNTS := 0
const USELESS := 1
const SCALING_ONLY := 2
const HEAL_KEYS := [
	"stat_hp_regeneration",
	"stat_lifesteal",
	"consumable_heal",
	"consumable_heal_percent",
	"consumable_heal_over_time",
]
# Healing stats other things can scale on; the rest only heal.
const SCALABLE_HEAL_KEYS := ["stat_hp_regeneration", "stat_lifesteal"]
# die_in_one_hit: any hit that gets through kills, so these do nothing.
const ONE_HIT_KEYS := HEAL_KEYS + ["stat_max_hp", "stat_armor"]
# materials_as_health: damage comes off materials after armor and dodge, and
# HP never drops. Max HP only divides the materials lost in
# Player.get_iframes, so more of it shortens the invincibility after a hit:
# a Max HP gain is useless, a loss lengthens it and counts.
const MATERIALS_HEALTH_KEYS := HEAL_KEYS + ["stat_max_hp"]
# Damage stats that work against the pacifist effect.
const PACIFIST_KEYS := [
	"stat_percent_damage",
	"stat_melee_damage",
	"stat_ranged_damage",
	"stat_elemental_damage",
	"stat_engineering",
]
# Effects whose [stat, ...] entries read a stat of the player.
const READER_EFFECTS := ["dmg_on_dodge", "structures_cooldown_reduction"]
# Utils.get_capped_stat: stat -> its cap effect.
const CAP_KEYS := {
	"stat_dodge": "dodge_cap",
	"stat_crit_chance": "crit_chance_cap",
	"stat_speed": "speed_cap",
	"stat_max_hp": "hp_cap",
}
# Stats that do nothing at or below a floor (stat_floor).
const FLOOR_KEYS := ["stat_hp_regeneration", "stat_lifesteal"]
# A floor stat is judged only when the character's own penalty on it is this
# low or lower (is_at_floor).
const FLOOR_PENALTY := -100.0
# WeaponStats.get_col_a(): the colour of a weapon stat's label.


# A player of the current run (shared/screen.gd).
static func is_player_valid(player_index) -> bool:
	return SCREEN.qsc_player_valid(player_index)


# The stat an effect line grants, or "" when the line is not judged.
static func get_stat_key(effect) -> String:
	if effect == null or not effect is Effect:
		return ""
	var script = effect.get_script()
	if script != Effect and not effect is GainStatForEveryStatEffect and not is_triggered_gain(effect):
		return ""
	return effect.key


# A gain of a capped stat that something triggers (Saltwater's decaying Speed
# on hit, Extra Stomach, Bone Dice): DoubleValueEffect, whose value is the
# amount of one trigger. At the cap a further trigger does nothing, so the cap
# is compared with the stat as it is, without taking the line's value off.
static func is_triggered_gain(effect) -> bool:
	return effect.get_script() == DoubleValueEffect and CAP_KEYS.has(effect.key)


# owned: the line belongs to an item the player holds, so its gain is already
# in the stat (inventory); otherwise it is offered (shop, level-up).
# item: the line's item, whose own cap effects (Ghost Outfit's dodge_cap)
# apply with an offered line (is_at_cap); null when there is none.
static func is_useless(effect, player_index: int, owned := false, item = null) -> bool:
	return effect_verdict(effect, player_index, owned, item) == USELESS


# verdict for an effect line: COUNTS, USELESS or SCALING_ONLY.
static func effect_verdict(effect, player_index: int, owned := false, item = null) -> int:
	if not is_player_valid(player_index):
		return COUNTS
	var key: String = get_stat_key(effect)
	if key == "":
		return COUNTS
	var value = effect.value
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_REAL:
		value = 0
	return verdict(key, player_index, value, owned and not is_triggered_gain(effect), 0.0, item)


# value is the line's amount: rules for gains only (Pacifist, caps) need it
# above 0; 0 means unknown and skips them.
# weapon_lifesteal: the base life steal of a weapon whose own Life Steal line
# is judged (value 0), which counts towards the life steal floor.
static func is_stat_useless(key: String, player_index: int, value = 0, owned := false, weapon_lifesteal := 0.0) -> bool:
	return verdict(key, player_index, value, owned, weapon_lifesteal) == USELESS


# COUNTS, USELESS, or SCALING_ONLY (useless for the character, read by
# something the player owns).
static func verdict(key: String, player_index: int, value = 0, owned := false, weapon_ls := 0.0, item = null) -> int:
	if not is_player_valid(player_index):
		return COUNTS
	var effects: Dictionary = RunData.get_player_effects(player_index)
	var gain = effects.get(Keys.generate_hash("gain_" + key), 0)
	if _is_number(gain) and gain <= -100:
		return USELESS
	if key in HEAL_KEYS and _effect_on(effects, "no_heal"):
		if key in SCALABLE_HEAL_KEYS and is_stat_scaled_on(key, player_index):
			return _scaled_verdict(value)
		return USELESS
	if value > 0 and key in PACIFIST_KEYS and _effect_on(effects, "pacifist"):
		return USELESS
	var useless := false
	if key in ONE_HIT_KEYS and _effect_on(effects, "die_in_one_hit"):
		useless = true
	elif (
		key in MATERIALS_HEALTH_KEYS
		and (key != "stat_max_hp" or (_is_number(value) and value > 0))
		and _effect_on(effects, "materials_as_health")
	):
		# A Max HP loss lengthens the invincibility after a hit, so only gains.
		useless = true
	elif key == "stat_attack_speed" and not has_weapons(player_index):
		useless = true
	elif is_at_floor(key, player_index, value, owned, weapon_ls):
		useless = true
	elif (
		value > 0
		and is_at_cap(key, player_index, _scaled_gain(key, player_index, value) if owned else 0, owned, item)
	):
		useless = true
	elif _is_number(value) and value < 0 and stays_at_cap(key, player_index, value, owned, item):
		# A loss that leaves the stat at or above its cap (Max HP past
		# Handcuffs', Speed past Shackles'): the character keeps the capped
		# value; only what reads the stat loses it (orange), else gray.
		return SCALING_ONLY if is_stat_scaled_on(key, player_index) else USELESS
	if not useless:
		return COUNTS
	return _scaled_verdict(value) if is_stat_scaled_on(key, player_index) else USELESS


# True when the stat stays at or above its cap with a loss of value (raw,
# below 0): the game reads the capped stat (Utils.get_capped_stat), so the
# loss changes nothing for the character. An owned line's loss is already in
# the stat; without it the stat is higher still.
static func stays_at_cap(key: String, player_index: int, value, owned := false, item = null) -> bool:
	if not CAP_KEYS.has(key):
		return false
	var cap = RunData.get_player_effects(player_index).get(Keys.generate_hash(CAP_KEYS[key]), null)
	if not _is_number(cap):
		return false
	if not owned:
		cap = GAIN_TEXT.item_cap(item, CAP_KEYS[key], cap)
	var now: float = Utils.get_stat(Keys.generate_hash(key), player_index)
	var after: float = now if owned else now + _scaled_gain(key, player_index, value)
	return after >= cap


# A line something owned still reads: a gain is SCALING_ONLY (orange); a loss
# or an unknown amount keeps its own colour, since it lowers what is read.
static func _scaled_verdict(value) -> int:
	return SCALING_ONLY if _is_number(value) and value > 0 else COUNTS


# A raw line value as the stat holds it: value times the character's gain
# factor (RunData.get_stat, Extra stat gain items and characters).
static func _scaled_gain(key: String, player_index: int, value) -> float:
	return float(value) * RunData.get_stat_gain(Keys.generate_hash(key), player_index)


static func _is_number(value) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_REAL


static func _effect_on(effects: Dictionary, name: String) -> bool:
	var value = effects.get(Keys.generate_hash(name), 0)
	return _is_number(value) and value > 0


# False only when the player holds no weapon and cannot get a slot for one.
static func has_weapons(player_index: int) -> bool:
	var player_data = RunData.players_data[player_index]
	if "weapons" in player_data and not player_data.weapons.empty():
		return true
	var effects: Dictionary = RunData.get_player_effects(player_index)
	return _effect_on(effects, "weapon_slot") or _effect_on(effects, "weapon_slot_upgrades")


# True when a capped stat, less held_gain, is at or above its cap. held_gain
# is the line's own gain when it is already in the stat (an owned item), so
# an item that helps hold the stat at its cap still counts; offered lines
# (shop, level-up) pass 0. An offered line is judged against the cap its item
# sets when bought (GAIN_TEXT.item_cap): Ghost Outfit's dodge_cap 70 replaces
# Sailor's 20 or Ghost's 90, and dodge reads as min(stat, cap).
static func is_at_cap(key: String, player_index: int, held_gain = 0, owned := true, item = null) -> bool:
	if not CAP_KEYS.has(key):
		return false
	var cap = RunData.get_player_effects(player_index).get(Keys.generate_hash(CAP_KEYS[key]), null)
	if not _is_number(cap):
		return false
	if not owned:
		cap = GAIN_TEXT.item_cap(item, CAP_KEYS[key], cap)
	return Utils.get_stat(Keys.generate_hash(key), player_index) - held_gain >= cap


# True when a floor stat (FLOOR_KEYS) stays at or below its floor with the
# line's gain, or, for a loss, was already below it without the line. value is
# raw; the stat gains it times the character's gain factor. An owned line's
# value is already in the stat. Only for a character whose own penalty on the
# stat is FLOOR_PENALTY or worse (character_penalty); a smaller one, or none,
# is never judged, so a negative total alone does not gray a line.
# value 0 (no line, as for a weapon's Life Steal line) asks whether the stat
# is below its floor now, so a stat sitting at 0 still counts.
static func is_at_floor(key: String, player_index: int, value = 0, owned := false, weapon_lifesteal := 0.0) -> bool:
	if not key in FLOOR_KEYS:
		return false
	if character_penalty(key, player_index) > FLOOR_PENALTY:
		return false
	var floor_value: float = stat_floor(key, player_index, weapon_lifesteal)
	if not _is_number(value) or value == 0:
		return Utils.get_stat(Keys.generate_hash(key), player_index) < floor_value
	var amount: float = float(value) * RunData.get_stat_gain(Keys.generate_hash(key), player_index)
	var now: float = Utils.get_stat(Keys.generate_hash(key), player_index)
	var before: float = now - amount if owned else now
	var after: float = now if owned else now + amount
	if amount > 0:
		return after <= floor_value
	# A loss is grayed only while the stat is already below its floor without
	# it (Veteran); at the floor (0 HP regeneration) it is a real penalty that
	# later gains must cover first.
	return before < floor_value


# The sum of the character's own negative effects on the stat (Veteran's
# -100 HP regeneration), 0 when it has none. Items are not counted.
static func character_penalty(key: String, player_index: int) -> float:
	var character = RunData.get_player_character(player_index)
	if character == null or not "effects" in character:
		return 0.0
	var total := 0.0
	for effect in character.effects:
		if not effect is Effect or effect is GainStatForEveryStatEffect:
			continue
		if effect.key == key and _is_number(effect.value) and effect.value < 0:
			total += float(effect.value)
	return total


# The stat value at or below which a floor stat does nothing.
static func stat_floor(key: String, player_index: int, weapon_lifesteal := 0.0) -> float:
	if key != "stat_lifesteal":
		return 0.0
	var best: float = max(0.0, float(weapon_lifesteal))
	var player_data = RunData.players_data[player_index]
	if "weapons" in player_data:
		for weapon in player_data.weapons:
			if weapon != null and weapon.stats != null and "lifesteal" in weapon.stats:
				best = max(best, float(weapon.stats.lifesteal))
	return -100.0 * best


# True when one of the player's weapons scales on the stat, an effect of
# their character or items has stats that scale on it (Bull's explosion reads
# melee, ranged and elemental damage), or one of their "+X for every Y" effects reads it
# (RunData stat_links entries are [stat hash, value, scaled stat hash, ...]).
static func is_stat_scaled_on(key: String, player_index: int) -> bool:
	var key_hash: int = Keys.generate_hash(key)
	var player_data = RunData.players_data[player_index]
	if "weapons" in player_data:
		for weapon in player_data.weapons:
			if weapon == null or weapon.stats == null or not "scaling_stats" in weapon.stats:
				continue
			# WeaponStats turns each [stat, factor] stat name into its hash at load.
			if _scales_on(weapon.stats, key, key_hash):
				return true
	var sources: Array = []
	var character = RunData.get_player_character(player_index)
	if character != null:
		sources.append(character)
	if "items" in player_data:
		sources += player_data.items
	for source in sources:
		if source == null or not "effects" in source:
			continue
		for effect in source.effects:
			if effect is Object and "stats" in effect and _scales_on(effect.stats, key, key_hash):
				return true
	var links = RunData.get_player_effects(player_index).get(Keys.stat_links_hash, [])
	if typeof(links) == TYPE_ARRAY:
		for link in links:
			if typeof(link) == TYPE_ARRAY and link.size() > 2 and link[2] == key_hash:
				return true
	# Effects whose entries are [stat hash, ...] and read that stat:
	# dmg_on_dodge (Player.take_damage), structures_cooldown_reduction.
	var effects: Dictionary = RunData.get_player_effects(player_index)
	for reader in READER_EFFECTS:
		var entries = effects.get(Keys.generate_hash(reader), [])
		if typeof(entries) != TYPE_ARRAY:
			continue
		for entry in entries:
			if typeof(entry) == TYPE_ARRAY and entry.size() > 0 and _is_stat(entry[0], key, key_hash):
				return true
	return false


# Display names of what the player owns that scales on or reads the stat, in
# the order is_stat_scaled_on looks: weapons, then the character and items
# whose effects scale on it or read it ("+X for every Y", dmg_on_dodge and
# the like). Each name once.
static func scaling_sources(key: String, player_index: int) -> Array:
	var names := []
	for source in _scaling_source_objects(key, player_index):
		_add_name(names, source)
	return names


# What reads the stat, as marks for the orange note: each source's icon
# inline ("[img=WxW]path[/img]", the size the game uses for icons in effect
# text), or its name when it has no icon file. The icon takes the
# place of the name.
static func scaling_marks(key: String, player_index: int) -> Array:
	var marks := []
	var names := []
	for source in _scaling_source_objects(key, player_index):
		if not "name" in source:
			continue
		var name: String = TranslationServer.translate(str(source.name))
		if name == "" or name in names:
			continue
		names.append(name)
		var icon = source.get("icon")
		if icon is Texture and icon.resource_path != "":
			var w: int = int(15 * ProgressData.settings.font_size)
			marks.append("[img=%sx%s]%s[/img]" % [w, w, icon.resource_path])
		else:
			marks.append(name)
	return marks


# Weapons, the character and items that scale on or read the stat.
static func _scaling_source_objects(key: String, player_index: int) -> Array:
	var names := []
	var key_hash: int = Keys.generate_hash(key)
	var player_data = RunData.players_data[player_index]
	if "weapons" in player_data:
		for weapon in player_data.weapons:
			if weapon == null or weapon.stats == null or not "scaling_stats" in weapon.stats:
				continue
			if _scales_on(weapon.stats, key, key_hash):
				names.append(weapon)
	var sources: Array = []
	var character = RunData.get_player_character(player_index)
	if character != null:
		sources.append(character)
	if "items" in player_data:
		sources += player_data.items
	for source in sources:
		if source == null or not "effects" in source:
			continue
		for effect in source.effects:
			if not effect is Object:
				continue
			if "stats" in effect and _scales_on(effect.stats, key, key_hash):
				names.append(source)
			elif effect is GainStatForEveryStatEffect and str(effect.stat_scaled) == key:
				names.append(source)
			elif effect is Effect and str(effect.key) in READER_EFFECTS and _reads_stat(effect, key, key_hash):
				names.append(source)
	return names


# Whether a reader effect (dmg_on_dodge, structures_cooldown_reduction) names
# the stat in its value or arguments.
static func _reads_stat(effect, key: String, key_hash: int) -> bool:
	for v in [effect.value, effect.custom_key]:
		if _is_stat(v, key, key_hash):
			return true
	if "custom_args" in effect:
		for arg in effect.custom_args:
			if arg is Object and "arg_key" in arg and _is_stat(arg.arg_key, key, key_hash):
				return true
	return false


static func _add_name(names: Array, source) -> void:
	if not "name" in source:
		return
	var name: String = TranslationServer.translate(str(source.name))
	if name != "" and not name in names:
		names.append(name)


# Turns one EffectLine's number orange and adds the first mark (scaling_marks:
# an icon, or a name) of what still reads the stat ("+5% Speed (<icon> +1
# more)", or "(scaling)" when none is found). The game's sign colour on the number becomes orange; other
# text and character_stat_gains' gray "| base" part keep theirs, so both
# extension orders read the same ("+0 | +5% Speed"). A line with no sign
# colour is orange as a whole. The note is orange too; the icon is unchanged.
# Notes other fixes appended (DPS, EHP, HP/s) keep their colour and place; the
# orange note goes last (shared/line_notes.gd order), in either order.
static func orange_line(line, effect, player_index: int, names: Array) -> void:
	var parts: Array = NOTES.qln_split(line.text_descr.bbcode_text)
	var text: String = parts[0]
	if text == "" or text == "[EMPTY]":
		text = effect.get_text(player_index, true)
	if text == "" or text == "[EMPTY]":
		return
	var note := GUS_TXT.t("gray_useless_stats.scaling")
	if not names.empty():
		note = " (" + str(names[0])
		if names.size() > 1:
			note += " +" + str(names.size() - 1) + GUS_TXT.t("gray_useless_stats.more")
		note += ")"
	var recoloured: String = recolour_signs(text, PALETTE.QPL_SOURCE)
	if recoloured == text:
		recoloured = "[color=" + PALETTE.QPL_SOURCE + "]" + strip_colors_keep_gray(text) + "[/color]"
	for other in parts[1]:
		recoloured += other
	line.text_descr.bbcode_text = NOTES.qln_insert(recoloured, "[color=" + PALETTE.QPL_SOURCE + "]" + note + "[/color]")


# Every colour tag but PALETTE.QPL_NOTE's replaced by colour.
static func recolour_signs(text: String, colour: String) -> String:
	var regex := RegEx.new()
	if regex.compile("\\[color=([^\\]]*)\\]") != OK:
		return text
	var out := ""
	var last := 0
	for m in regex.search_all(text):
		out += text.substr(last, m.get_start() - last)
		if m.get_string(1) == PALETTE.QPL_NOTE:
			out += m.get_string()
		else:
			out += "[color=" + colour + "]"
		last = m.get_end()
	return out + text.substr(last)


static func _scales_on(stats, key: String, key_hash: int) -> bool:
	if not stats is Object or not "scaling_stats" in stats:
		return false
	for pair in stats.scaling_stats:
		if typeof(pair) == TYPE_ARRAY and pair.size() > 0 and _is_stat(pair[0], key, key_hash):
			return true
	return false


static func _is_stat(value, key: String, key_hash: int) -> bool:
	if typeof(value) == TYPE_INT:
		return value == key_hash
	return str(value) == key


# Grays one EffectLine: the line's text as it stands, without its colours,
# inside the gray colour, and a dimmed icon. Another fix on the same line
# (character_stat_gains, fossil_synergy) may have run first, so the text is
# never rebuilt from the effect, which would undo its change; the effect's own
# text is only a fallback for an empty line.
static func gray_line(line, effect, player_index: int) -> void:
	# Notes other fixes appended (dps_gain's "(0 DPS)") are gray already and
	# stay after the line's own text, so " MOD" is looked for before them.
	var parts: Array = NOTES.qln_split(line.text_descr.bbcode_text)
	var text: String = strip_colors(parts[0])
	if text == "" or text == "[EMPTY]":
		text = effect.get_text(player_index, false)
	if text == "" or text == "[EMPTY]":
		return
	# effect_line.gd already appends a coloured " MOD" to a ModularEffect line.
	if effect is ModularEffect and not text.ends_with(" MOD"):
		text += " MOD"
	var out: String = "[color=" + PALETTE.QPL_NOTE + "]" + text + "[/color]"
	for other in parts[1]:
		out += other
	line.text_descr.bbcode_text = out
	line.effect_icon.modulate = ICON_MODULATE


# Text with every [color] and [/color] tag removed.
static func strip_colors(text: String) -> String:
	var regex := RegEx.new()
	if regex.compile("\\[/?color[^\\]]*\\]") != OK:
		return text
	return regex.sub(text, "", true)


# Text with every colour tag removed except PALETTE.QPL_NOTE segments, which are kept
# whole ("+0 [color=QPL_NOTE]| +5[/color]% Speed").
static func strip_colors_keep_gray(text: String) -> String:
	var open: String = "[color=" + PALETTE.QPL_NOTE + "]"
	var out := ""
	var rest := text
	while true:
		var at: int = rest.find(open)
		if at < 0:
			break
		var close: int = rest.find("[/color]", at + open.length())
		if close < 0:
			break
		out += strip_colors(rest.left(at)) + rest.substr(at, close + 8 - at)
		rest = rest.substr(close + 8)
	return out + strip_colors(rest)


# Grays the weapon stats line whose label is label_text (already translated),
# for example the Life Steal line. Returns the text unchanged when no line has
# that label.
# One line grayed whole, except lost_lifesteal's red "0%", which stays red:
# the weapon's life steal is lost, so that 0 reads red.
static func gray_keep_lost_zero(line: String) -> String:
	var gray: String = "[color=" + PALETTE.QPL_NOTE + "]"
	var red_zero: String = "[color=#%s]0%%[/color]" % ProgressData.settings.color_negative
	var at: int = line.find(red_zero)
	if at < 0:
		return gray + strip_colors(line) + "[/color]"
	var before: String = strip_colors(line.left(at))
	var after: String = strip_colors(line.substr(at + red_zero.length()))
	return gray + before + "[/color]" + red_zero + gray + after + "[/color]"


static func gray_weapon_stat_line(text: String, label_text: String) -> String:
	var lines: Array = Array(text.split("\n"))
	var marker: String = "[color=" + PALETTE.QPL_LABEL + "]" + label_text + "[/color]"
	var changed := false
	for i in lines.size():
		if lines[i].begins_with(marker):
			lines[i] = gray_keep_lost_zero(lines[i])
			changed = true
	if not changed:
		return text
	return PoolStringArray(lines).join("\n")
