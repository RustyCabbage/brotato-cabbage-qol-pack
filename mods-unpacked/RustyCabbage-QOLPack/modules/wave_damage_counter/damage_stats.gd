extends Reference

# wave_damage_counter: figures kept between the wave and the shop, stored in
# RunData.tracked_item_effects[player] under keys no vanilla item uses, so
# they are saved and loaded with the run. main.gd writes them when the wave's
# timer ends; the shop's weapon and item tooltips read them.

# Reads stored values of the wrong type (another version, a hand edit) as 0.
const WDC_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const WDC_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const SPLIT := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/overlap_split.gd")
const QSV := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/saved_value.gd")
const WOK := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/overkill.gd")

const WAVE_TOTAL_ID := "wdc_last_wave_total"
const WAVE_NUMBER_ID := "wdc_last_wave_number"
# Each player's damage over the run, for the run shares.
const RUN_TOTAL_ID := "wdc_run_total"
# The wave the run total was first written in: 1 when it covers the whole run,
# -1 once a wave ended with the counter off (main.gd wdc_mark_run_partial).
const RUN_TOTAL_START_ID := "wdc_run_total_start"
const RUN_PREFIX := "wdc_run_damage_"
# Items and characters: [wave number, damage that wave, overkill that wave],
# and the run total.
const ITEM_WAVE_PREFIX := "wdc_wave_damage_"
const ITEM_RUN_PREFIX := "wdc_item_run_damage_"
# Weapons: [wave number, damage that wave from the structures they spawn].
const WEAPON_STRUCTURE_PREFIX := "wdc_weapon_structure_damage_"
const BUILDER_PREFIX := "item_builder_turret_"
# Landmines a weapon spawns (Screwdriver) explode under
# "wdc_weapon_mines_<weapon id>" instead of the Landmines item's key
# (landmine.gd extension), so the item's row keeps only its own mines.
const WEAPON_MINE_PREFIX := "wdc_weapon_mines_"
# Turrets a weapon spawns (Crowbar's Bleeding Turrets, Wrench turrets) use the
# matching item's own effect, so the game tracks them under that item's key
# and, with the item held, its row took them. The entity_spawner.gd (wave
# start) and player.gd (every N kills) extensions give a weapon's structures
# a copy tracked under "wdc_weapon_spawned_<my_id>" (one key per weapon tier:
# Wrench tiers spawn different turrets, and a held lower tier must not take a
# higher tier's damage), counted on that tier's row. Runs saved before kept
# one key per weapon ("wdc_weapon_spawned_<weapon_id>"), counted on the first
# tier listed.
const WEAPON_SPAWN_PREFIX := "wdc_weapon_spawned_"
# Dart traps a weapon spawns (Awl) have no tracking key in the game; the
# dart_trap.gd extension tracks them under "wdc_weapon_dart_trap_<my_id>".
# Runs saved before used the bare key for every Awl.
const DART_TRAP_ID := "wdc_weapon_dart_trap"
const DART_TRAP_PREFIX := "wdc_weapon_dart_trap_"
# Copies made by spawn_copy, one per structure effect and weapon.
const SPAWN_COPIES := {}
# Weapons: [wave number, damage that wave from the enemies they charmed].
# Pocket Factory's turrets use the Turret item's own effect, so the game tracks
# them under item_turret with the Turret item's turrets and Wrench turrets.
# The main.gd extension gives the ones it spawns a copy tracked under this key.
const POCKET_FACTORY_TURRET_ID := "wdc_pocket_factory_turrets"
const WEAPON_OVERLAP_PREFIX := "wdc_weapon_overlap_"
# Weapons: [wave number, damage past each kill on the weapon's row (all
# copies' hits, structures, burns), copies], written at wave end (main.gd);
# 0 with wave_overkill off. Never part of a damage figure: the shop shows it as
# its own line. The live figure on the WeaponData (overkill.gd) is neither
# saved nor copied to an upgraded weapon by the game.
const WEAPON_OVERKILL_PREFIX := "wdc_weapon_overkill_"
const WEAPON_CHARM_PREFIX := "wdc_weapon_charm_damage_"
# Damage charmed enemies dealt, tracked per source (Virus, a weapon, the
# character) under "wdc_charmed_<source id>" (charm behaviour extension).
const CHARM_PREFIX := "wdc_charmed_"
# Per player, a source's (weapon tier, item or character id) damage-amp bonus
# credited to it (amp_split.gd); a weapon's wave figure as [wave, damage].
const AMP_PREFIX := "wdc_amp_"
const WEAPON_AMP_PREFIX := "wdc_weapon_amp_damage_"
# A source's amp inside its own hits (6 Blowguns amping each other): already
# on its row, counted only for its "Amp bonus" line.
const AMP_SELF_PREFIX := "wdc_amp_self_"
const WEAPON_AMP_SELF_PREFIX := "wdc_weapon_amp_self_"
# Meta on a charmed enemy: [player index, charm_key of its source].
const CHARM_META := "wdc_charm"
# Meta on RunData: each player's last charm source, for enemies charmed with no
# source of their own (spawned by a charmed enemy).
const CHARM_LAST_META := "wdc_charm_last"
# The run number (main.gd wdc_run_uid) of the last wave started.
const CHARM_RUN_META := "wdc_charm_run"
# Key of the run number in tracked_item_effects[0], hashed like the game's keys.
const CHARM_RUN_KEY := "qol_wdc_run_uid"
# Fire puddles (Arsonist's explosions and burning deaths, Magma Boots' trail)
# burn with no tracking key and no source, so the game counts their burns for
# nothing. The gpe_spawner.gd extension marks each puddle with a stand-in
# source (fire_puddle_source.gd) for the item or character whose effect made
# it; the fire_puddle.gd extension gives a burn the puddle sets that source,
# and each tick of it tracks under the source's key: the item's own key when
# its tooltip has a damage line (Magma Boots), else
# "wdc_fire_puddle_<source id>" (Arsonist).
const FIRE_PUDDLE_PREFIX := "wdc_fire_puddle_"
# Meta on a fire puddle: its stand-in source node, absent for puddles the pack
# does not count (Molotov's carry the weapon already).
const FIRE_PUDDLE_META := "wdc_fire_puddle_source"
# Effect keys that spawn fire puddles with no source: the trail one, then the
# rest (explosions, burning deaths).
const FIRE_TRAIL_KEY := "fire_trail"
const FIRE_OTHER_KEYS := ["fire_explosion", "fire_puddle_on_burning_death"]


static func wave_total_key() -> int:
	return Keys.generate_hash(WAVE_TOTAL_ID)


static func run_total_key() -> int:
	return Keys.generate_hash(RUN_TOTAL_ID)


static func run_total_start_key() -> int:
	return Keys.generate_hash(RUN_TOTAL_START_ID)


# True when the player's run total covers the run from wave 1 (a run saved
# before run totals were kept has run figures for earlier waves without it, and
# a wave ended with the counter off is missing from every run figure).
static func run_total_is_whole(player_index: int) -> bool:
	return get_value(player_index, run_total_start_key()) == 1


static func wave_number_key() -> int:
	return Keys.generate_hash(WAVE_NUMBER_ID)


# True while the stored wave totals describe the wave whose damage the weapons
# hold: in the shop after that wave (RunData.current_wave moves on only when
# the shop closes), not during the next wave or after a lost one.
static func totals_are_current(player_index: int) -> bool:
	return get_value(player_index, wave_number_key()) == RunData.current_wave


# One run total per weapon family (all tiers and copies of a weapon share it,
# since combining weapons replaces them).
static func run_key(weapon) -> int:
	return Keys.generate_hash(RUN_PREFIX + str(weapon.weapon_id))


static func item_wave_key(id: String) -> int:
	return Keys.generate_hash(ITEM_WAVE_PREFIX + run_id(id))


static func item_run_key(id: String) -> int:
	return Keys.generate_hash(ITEM_RUN_PREFIX + run_id(id))


# The Builder's turret changes item as it levels; one run total for all levels.
static func run_id(id: String) -> String:
	if id.begins_with(BUILDER_PREFIX):
		return "item_builder_turret"
	return id


static func weapon_structure_key(weapon_id: String) -> int:
	return Keys.generate_hash(WEAPON_STRUCTURE_PREFIX + weapon_id)


static func weapon_mine_key(weapon_id: String) -> int:
	return Keys.generate_hash(WEAPON_MINE_PREFIX + weapon_id)


static func weapon_spawn_key(weapon_id: String) -> int:
	return Keys.generate_hash(WEAPON_SPAWN_PREFIX + weapon_id)


static func weapon_dart_key(weapon_id: String) -> int:
	return Keys.generate_hash(DART_TRAP_PREFIX + weapon_id)


# A copy of a weapon's structure effect tracked under the weapon's own key,
# made once per effect and weapon (again if the original's value, stats, scene
# or curse changed), and the player's tracked value for that key
# set to 0 when missing.
static func spawn_copy(effect: Resource, weapon_id: String, player_index: int) -> Resource:
	var key: int = weapon_spawn_key(weapon_id)
	if player_index >= 0 and player_index < RunData.tracked_item_effects.size():
		var tracked: Dictionary = RunData.tracked_item_effects[player_index]
		var stored = tracked.get(key)
		if typeof(stored) != TYPE_INT and typeof(stored) != TYPE_REAL:
			tracked[key] = 0
	var cache_id: String = "%s:%d" % [weapon_id, effect.get_instance_id()]
	var copy = SPAWN_COPIES.get(cache_id)
	# Made anew when the original changed since (a copy is a snapshot).
	if (
		copy != null
		and copy.value == effect.value
		and copy.stats == effect.stats
		and copy.scene == effect.scene
		and copy.get("is_cursed") == effect.get("is_cursed")
	):
		return copy
	copy = effect.duplicate()
	copy.tracking_key = WEAPON_SPAWN_PREFIX + weapon_id
	copy.tracking_key_hash = key
	# Not exported, so duplicate() leaves them at their defaults.
	for prop in ["is_cursed", "curse_factor", "key_hash", "custom_key_hash", "base_value"]:
		if prop in effect:
			copy.set(prop, effect.get(prop))
	SPAWN_COPIES[cache_id] = copy
	return copy


# Whether key is a weapon's spawn key carried by a copy made this session
# (every turret a weapon spawned with the fix on carries one).
static func is_spawn_copy_key(key: int) -> bool:
	for copy in SPAWN_COPIES.values():
		if int(copy.tracking_key_hash) == key:
			return true
	return false


# A weapon about to break in the wave (Brick): its figures, kept until the
# next wave starts. Returns the key for the hits it still lands in that frame
# (player.gd), which broken() adds; Keys.empty_hash for none.
static func note_broken(player_index: int, weapon_pos: int) -> int:
	var weapons: Array = RunData.get_player_weapons_ref(player_index)
	if weapon_pos < 0 or weapon_pos >= weapons.size() or weapons[weapon_pos] == null:
		return Keys.empty_hash
	var weapon = weapons[weapon_pos]
	var all: Array = RunData.get_meta(SPLIT.BROKEN_META) if RunData.has_meta(SPLIT.BROKEN_META) else []
	while all.size() <= player_index:
		all.append([])
	var key: int = Keys.generate_hash("wdc_broken_weapon_%d" % all[player_index].size())
	var tracked: Dictionary = RunData.tracked_item_effects[player_index]
	tracked[key] = 0
	tracked[WOK.wok_key(key)] = 0
	all[player_index].append(
		{
			"key": key,
			"my_id": weapon.my_id,
			"weapon_id": weapon.weapon_id,
			"icon": weapon.icon,
			"tier": weapon.tier,
			"damage": weapon_own_damage(weapon, player_index),
			"overkill": WOK.wok_weapon_noted(weapon),
		}
	)
	RunData.set_meta(SPLIT.BROKEN_META, all)
	return key


# The player's weapons that broke this wave, as note_broken kept them, with
# the hits each landed after it broke.
static func broken(player_index: int) -> Array:
	var all: Array = RunData.get_meta(SPLIT.BROKEN_META) if RunData.has_meta(SPLIT.BROKEN_META) else []
	if player_index < 0 or player_index >= all.size():
		return []
	var tracked: Dictionary = RunData.tracked_item_effects[player_index]
	var out := []
	for kept in all[player_index]:
		var lost: Dictionary = kept.duplicate()
		var late: int = stored_int(tracked.get(kept.key, 0)) - SPLIT.wdc_key_taken(player_index, kept.key)
		lost.damage = int(kept.damage) + int(max(0, late))
		lost.overkill = int(kept.overkill) + WOK.wok_key_noted(kept.key, tracked, {})
		out.append(lost)
	return out


static func pocket_factory_key() -> int:
	return Keys.generate_hash(POCKET_FACTORY_TURRET_ID)


static func fire_puddle_key(source_id: String) -> int:
	return Keys.generate_hash(FIRE_PUDDLE_PREFIX + source_id)


static func charm_key(source_id: String) -> int:
	return Keys.generate_hash(CHARM_PREFIX + source_id)


static func amp_key(source_id: String) -> int:
	return Keys.generate_hash(AMP_PREFIX + source_id)


static func weapon_amp_key(weapon_id: String) -> int:
	return Keys.generate_hash(WEAPON_AMP_PREFIX + weapon_id)


static func amp_self_key(source_id: String) -> int:
	return Keys.generate_hash(AMP_SELF_PREFIX + source_id)


static func weapon_amp_self_key(weapon_id: String) -> int:
	return Keys.generate_hash(WEAPON_AMP_SELF_PREFIX + weapon_id)


# A weapon's amp inside its own hits last wave; copies split it.
static func weapon_amp_self_damage(weapon, player_index: int) -> int:
	return _weapon_split(weapon, player_index, weapon_amp_self_key(weapon.my_id))


# Damage-amp bonus last wave credited to one weapon (Lute, Blowgun); copies
# split it.
static func weapon_amp_damage(weapon, player_index: int) -> int:
	return _weapon_split(weapon, player_index, weapon_amp_key(weapon.my_id))


static func weapon_charm_key(weapon_id: String) -> int:
	return Keys.generate_hash(WEAPON_CHARM_PREFIX + weapon_id)


# Damage last wave from the enemies one weapon charmed (Flute); copies of a
# weapon split it, as for structures.
static func weapon_charm_damage(weapon, player_index: int) -> int:
	return _weapon_split(weapon, player_index, weapon_charm_key(weapon.my_id))


# Damage last wave from the structures one weapon spawned (turrets, landmines,
# dart traps). Copies of a weapon share a row in the panel, so they split it.
static func weapon_structure_damage(weapon, player_index: int) -> int:
	return _weapon_split(weapon, player_index, weapon_structure_key(weapon.my_id))


# True while a wave runs: its timer counts down. The game's WaveTimer.stop()
# (main.gd clean_up_room, at wave end or death) only pauses it.
static func wave_running() -> bool:
	var timer = RunData.wave_timer
	if not is_instance_valid(timer):
		return false
	return not timer.paused and not timer.is_stopped()


# A [wave number, damage, copies] figure stored for one weapon id, split
# between the copies of that weapon held when it was stored (a sale or combine
# since does not move a copy's share onto the others); 0 when it is not for the
# current wave, and while a wave runs (a Retry wave or Hourglass replay has the
# number of the first play, whose figure it would add). Figures saved before
# the count was kept ([wave, damage]) split between the copies held now.
static func _weapon_split(weapon, player_index: int, key: int) -> int:
	if player_index < 0 or player_index >= RunData.tracked_item_effects.size() or wave_running():
		return 0
	var value = RunData.tracked_item_effects[player_index].get(key)
	if not value is Array or value.size() < 2 or QSV.qsv_int(value[0], -1) != RunData.current_wave:
		return 0
	var copies := 0
	if value.size() >= 3:
		copies = QSV.qsv_int(value[2])
	if copies <= 0:
		for other in RunData.get_player_weapons_ref(player_index):
			if other.my_id == weapon.my_id:
				copies += 1
	return int(QSV.qsv_int(value[1]) / max(1, copies))


# A weapon's damage last wave: its own hits, its structures', that of the
# enemies it charmed and the damage-amp bonus it caused.
static func weapon_wave_damage(weapon, player_index: int) -> int:
	return (
		weapon_own_damage(weapon, player_index)
		+ weapon_structure_damage(weapon, player_index)
		+ weapon_charm_damage(weapon, player_index)
		+ weapon_amp_damage(weapon, player_index)
	)


# The game's last-wave figure of one weapon without the Giant Belt, Greek Fire
# and Scared Sausage damage inside it, which counts on those items' rows
# (overlap_split.gd), and other sources' damage-amp bonus (amp_split.gd).
# Overkill is never in it (weapon_overkill).
static func weapon_own_damage(weapon, player_index: int) -> int:
	var taken: int = SPLIT.wdc_weapon_taken(weapon)
	if not SPLIT.wdc_weapon_has(weapon):
		taken = _weapon_split(weapon, player_index, weapon_overlap_key(weapon.my_id))
	return int(max(0, weapon.dmg_dealt_last_wave - taken))


# This copy's share of its row's damage past the kill last wave, as stored at
# wave end; 0 with wave_overkill off.
static func weapon_overkill(weapon, player_index: int) -> int:
	if not WOK.wok_on():
		return 0
	return _weapon_split(weapon, player_index, weapon_overkill_key(weapon.my_id))


# [wave number, item damage taken off all copies of one weapon id], saved at
# wave end (main.gd) for a run resumed in the shop.
static func weapon_overlap_key(weapon_id: String) -> int:
	return Keys.generate_hash(WEAPON_OVERLAP_PREFIX + weapon_id)


static func weapon_overkill_key(weapon_id: String) -> int:
	return Keys.generate_hash(WEAPON_OVERKILL_PREFIX + weapon_id)


# An item's (or character's) damage in the wave the totals describe; 0 when
# none was recorded for that wave.
static func item_wave_damage(player_index: int, id: String) -> int:
	if player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return 0
	var value = RunData.tracked_item_effects[player_index].get(item_wave_key(id))
	if not value is Array or value.size() < 2 or QSV.qsv_int(value[0], -1) != RunData.current_wave:
		return 0
	return QSV.qsv_int(value[1])


# An item's damage past the kill last wave (third entry of its wave figure);
# 0 with wave_overkill off.
static func item_wave_overkill(player_index: int, id: String) -> int:
	if not WOK.wok_on() or player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return 0
	var value = RunData.tracked_item_effects[player_index].get(item_wave_key(id))
	if not value is Array or value.size() < 3 or QSV.qsv_int(value[0], -1) != RunData.current_wave:
		return 0
	return QSV.qsv_int(value[2])


# "Overkill: N (X%)", X its share of damage + overkill; [] for none.
static func overkill_lines(damage: int, overkill: int) -> Array:
	if overkill <= 0:
		return []
	return [
		WDC_TXT.t("wave_damage_counter.overkill") % [WDC_FIGURES.qfg_int(overkill), share(overkill, damage + overkill)]
	]


# A stored figure as an int; 0 when it is not a number.
static func stored_int(value) -> int:
	return QSV.qsv_int(value)


static func get_value(player_index: int, key: int) -> int:
	if player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return 0
	return QSV.qsv_int(RunData.tracked_item_effects[player_index].get(key, 0))


# Extra tooltip lines for a weapon's "Damage dealt last wave" box: the parts
# from its structures and from the enemies it charmed, this copy's share of
# the player's wave damage (and of the team's in co-op), then "This run" for the weapon family (all copies and
# tiers) with its share of the run, only while the run figures cover the whole
# run. Empty when nothing was recorded.
static func tooltip_lines(weapon, player_index: int) -> String:
	var damage: int = weapon_wave_damage(weapon, player_index)
	var lines := []
	var structures := weapon_structure_damage(weapon, player_index)
	if structures > 0:
		lines.append(WDC_TXT.t("wave_damage_counter.structures") % WDC_FIGURES.qfg_int(structures))
	var charmed := weapon_charm_damage(weapon, player_index)
	if charmed > 0:
		lines.append(WDC_TXT.t("wave_damage_counter.charmed") % WDC_FIGURES.qfg_int(charmed))
	# All the amp its debuff caused: on other sources' hits and its own.
	var amp := weapon_amp_damage(weapon, player_index) + weapon_amp_self_damage(weapon, player_index)
	if amp > 0:
		lines.append(WDC_TXT.t("wave_damage_counter.amp_bonus") % WDC_FIGURES.qfg_int(amp))
	lines.append_array(overkill_lines(damage, weapon_overkill(weapon, player_index)))
	if totals_are_current(player_index):
		lines.append_array(wave_share_lines(damage, player_index))
	var run_total: int = get_value(player_index, run_key(weapon))
	if run_total > 0 and run_total_is_whole(player_index):
		lines.append(
			(
				WDC_TXT.t("wave_damage_counter.this_run")
				% [WDC_FIGURES.qfg_int(run_total), run_share_text(run_total, player_index)]
			)
		)
	return "\n".join(PoolStringArray(lines))


# The info box lines for a held item that dealt damage last wave: the damage,
# its share of the player's wave damage, of the team's in co-op, and its run
# total and run share when the item's own tooltip has no damage line (the
# Builder's turret; Pocket Factory's gets one from item_description.gd).
# Empty when nothing was recorded for that wave.
# with_damage false leaves out the damage line, for the Builder's turret, whose
# box the game already fills.
static func item_tooltip_lines(item, player_index: int, with_damage := true) -> String:
	if not totals_are_current(player_index):
		return ""
	var damage: int = item_wave_damage(player_index, item.my_id)
	if damage <= 0:
		return ""
	var lines := []
	if with_damage:
		lines.append(WDC_TXT.t("wave_damage_counter.damage_last_wave") % WDC_FIGURES.qfg_int(damage))
	lines.append_array(overkill_lines(damage, item_wave_overkill(player_index, item.my_id)))
	lines.append_array(wave_share_lines(damage, player_index))
	if str(item.tracking_text).to_upper() != "DAMAGE_DEALT" and item.my_id != "item_pocket_factory":
		var run_total: int = get_value(player_index, item_run_key(item.my_id))
		if run_total > 0 and run_total_is_whole(player_index):
			lines.append(
				(
					WDC_TXT.t("wave_damage_counter.this_run")
					% [WDC_FIGURES.qfg_int(run_total), run_share_text(run_total, player_index)]
				)
			)
	return "\n".join(PoolStringArray(lines))


# "N% of your damage", with " (team: M%)" in co-op. The box title already
# says the figures are last wave's.
static func wave_share_lines(damage: int, player_index: int) -> Array:
	var own_total: int = get_value(player_index, wave_total_key())
	if own_total <= 0:
		return []
	var line: String = WDC_TXT.t("wave_damage_counter.pct_of_your_damage") % share(damage, own_total)
	if RunData.is_coop_run:
		var team_total := team_value(wave_total_key())
		if team_total > 0:
			line += WDC_TXT.t("wave_damage_counter.team_pct") % share(damage, team_total)
	return [line]


# " (N%)" for a run figure, " (N%, team: M%)" in co-op. Left out when a run
# total does not cover the whole run (a run saved before this version).
static func run_share_text(run_damage: int, player_index: int) -> String:
	var parts := []
	if not run_total_is_whole(player_index):
		return ""
	parts.append("%d%%" % share(run_damage, get_value(player_index, run_total_key())))
	if RunData.is_coop_run:
		var whole := true
		for i in RunData.get_player_count():
			whole = whole and run_total_is_whole(i)
		if whole:
			parts.append(WDC_TXT.t("wave_damage_counter.team_pct_2") % share(run_damage, team_value(run_total_key())))
	return " (%s)" % ", ".join(PoolStringArray(parts))


static func team_value(key: int) -> int:
	var total := 0
	for i in RunData.get_player_count():
		total += get_value(i, key)
	return total


static func share(part: int, total: int) -> int:
	return int(clamp(round(100.0 * part / max(1, total)), 0, 100))
