extends Reference

# run_history: finished runs, kept by the pack in its own files, never in the
# game's save (run_history_index.gd: one file per run, per save profile, and
# an index the list reads). One entry is added when the end-of-run screen
# opens (solo end_run.gd, co-op coop_end_run.gd), whether the run was won,
# lost, ended from the pause menu or ended after a lost wave. The run history
# screen (run_history_screen.gd, opened from the title menu) lists them and
# can delete one.
#
# Entry: {"uid", "profile" (the game's save profile, ProgressData
# current_profile_id, 0 to 2; absent in runs saved before it was kept, which
# count as profile 0, the first), "time" (unix), "date" (local, "YYYY-MM-DD HH:MM"), "won",
# "endless", "coop", "wave", "zone", "danger", "retries", "seconds", "kills",
# "elites", "bosses", "loot_aliens" (these five only for runs counted from
# their first wave, run_clock.gd; "seconds" also not when the clock missed
# part of the run), "players": [{
# "character", "level", "weapons": [[id, cursed, meca, tip]], "items": [[id,
# count, cursed, meca, tip]], "stats": {STAT_KEY: value}, "damage",
# "healing", "materials" (null when not kept for the whole run; "materials"
# may be absent), "top_damage": [[id, amount]] (only when "sources" has no
# "damage", since 2026-12-20), "sources": {"damage", "heal", "material":
# [[id, amount, count]]} (the run tab's figures, a weapon's tiers in one,
# largest first; a kind is absent when not kept for the whole run), "spent":
# [shop rerolls, level-up rerolls, shop buys and dismantles] (materials,
# absent when not kept for the whole run)}], "hazards": the lost wave's
# hazards (RH_HAZARD_NAMES keys; [] for a plain wave; only for runs lost,
# saved since 2026-12-20), "quit": true for a run not won that was ended from
# the pause menu (no "hazards"; absent otherwise and in older runs),
# "last_wave": an endless run's figures at the end of wave 20
# (rh_note_last_wave), {"seconds", "kills", "elites", "bosses",
# "loot_aliens", "players": [{"damage", "healing", "materials", "level",
# "spent"}]}, a figure absent when not kept. Ids are the game's my_id
# strings; the screen looks them up again, so entries stay small and
# readable. meca (Primal Dread) is null for an item or weapon that is not
# mechanized, else {"rank": times a weapon was mechanized (0 for items),
# "mods": [[stat key, value]]}, the chosen stat bonuses (ModularEffect, one
# per stat, as the game adds a second pick of a stat to the first). Runs
# saved before meca was kept have entries of two (weapons) or three (items)
# values. tip is the tooltip as the game showed it at the end of the run
# (rh_tip_of), absent in runs saved before tooltips were kept. Copies of an
# item share one line and the first copy's tooltip, as in the game's
# inventory.

const RH_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const RH_INDEX := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_index.gd")
const RH_OPEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_open.gd")
# The earlier one-file list, moved on the first open (run_history_index.gd).
const RH_PATH := RH_INDEX.RH_V1_PATH
const RH_TIPS_DIR := RH_INDEX.RH_V1_TIPS_DIR
const RH_PROFILES := RH_INDEX.RH_PROFILES
const RH_MAX := RH_INDEX.RH_MAX
const RH_BAD_KEEP := RH_INDEX.RH_BAD_KEEP
# Marks the run as recorded, in RunData.tracked_item_effects[0] (reset with
# each new run; an int like the game's own values), so a second end-of-run
# screen for the same run adds nothing.
const RH_RECORDED_KEY := "qol_run_history_uid"
# Engine meta holding [list sizes, {id: [list, place]}]; see _rh_index.
const RH_INDEX_META := "qol_rh_index"
# In tracked_item_effects[0]: the run was ended from the pause menu's End run
# (menu_end_run.gd extension). Reset with the run's tracked values.
const RH_QUIT_KEY := "qol_run_history_quit"
const RH_BREAKDOWN := "res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/wave_breakdown.gd"
const RH_TOP_SOURCES := 5
const RH_CLOCK := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_clock.gd")
# The game's tooltip body, filled for each weapon and item at the end of the
# run so the pack's own tooltip lines are kept too.
const RH_DESCRIPTION_SCENE := "res://ui/menus/shop/item_description.tscn"
# Reads saved fields of the wrong type (another version, a hand edit) as
# absent.
const RH_QSV := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/saved_value.gd")
# The stats panel's primary stats, in its order (stats_container.tscn).
const RH_STATS := [
	"stat_max_hp",
	"stat_hp_regeneration",
	"stat_lifesteal",
	"stat_percent_damage",
	"stat_melee_damage",
	"stat_ranged_damage",
	"stat_elemental_damage",
	"stat_attack_speed",
	"stat_crit_chance",
	"stat_engineering",
	"stat_range",
	"stat_armor",
	"stat_dodge",
	"stat_speed",
	"stat_luck",
	"stat_harvesting",
]
const RH_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const RH_STATS_ORDER := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/stats_order.gd")
# sort_stats_first's dropdown entry id and inventory_sort's option, read from
# the scripts of those modules.
const RH_STATS_FIRST := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/sort_stats_first/stats_first_id.gd")
const RH_SORT_ORDER := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/inventory_sort/sort_order.gd")
# The game's SortInventoryButton.SavePresset.PLAYER0_ITEM (solo shop Items).
const RH_SOLO_ITEM_PRESET := 1
# Kinds of the run figures kept with each player, and the most sources kept
# of each.
const RH_SOURCE_KINDS := ["damage", "heal", "material"]
const RH_MAX_SOURCES := 40
# The last regular wave; an endless run's figures are noted after it.
const RH_LAST_WAVE := 20
const RH_LAST_WAVE_KEY := "qol_rh_last_wave"
const RH_LAST_WAVE_RUN := ["seconds", "kills", "elites", "bosses", "loot_aliens"]
const RH_LAST_WAVE_PLAYER := ["damage", "healing", "materials", "level"]
# Wave hazards: text key, by the key saved in "hazards".
const RH_HAZARD_NAMES := {
	"elite": "run_history.elite",
	"horde": "run_history.horde",
	"fog": "run_history.fog",
	"projectiles": "run_history.projectiles",
	"boss": "run_history.boss",
	"two_bosses": "run_history.two_bosses",
}


# Adds the current run (RunData) to the history once: its file and its row
# (run_history_index.gd), never a read of the history. Returns the new entry,
# or null when the run was already recorded, has no players, or its file
# could not be written (it is then kept in memory and tried once more on the
# next open). host, a node in the tree (the end-of-run screen), is where
# tooltips are filled; without it none are kept.
static func rh_record_current_run(host: Node = null):
	var count: int = RunData.get_player_count()
	if count <= 0 or RunData.tracked_item_effects.empty():
		return null
	var marks = RunData.tracked_item_effects[0]
	if not marks is Dictionary:
		return null
	var mark_key: int = Keys.generate_hash(RH_RECORDED_KEY)
	if marks.has(mark_key):
		return null
	var entry := rh_entry_from_run(host)
	if entry.players.empty():
		return null
	marks[mark_key] = 1
	if not RH_INDEX.rh_store_entry(entry):
		RH_INDEX.rh_keep_pending(entry)
		RH_INDEX.rh_log("run_history: run %s not written; tried again on the next open" % entry.uid)
		return null
	return entry


static func rh_entry_from_run(host: Node = null) -> Dictionary:
	var description = _rh_description_in(host)
	var now := OS.get_datetime()
	var unix := OS.get_unix_time()
	var players := []
	for i in RunData.get_player_count():
		var player = _rh_player(i, description)
		if player != null:
			players.append(player)
	# Freed in place, never taken out of the tree first: see rh_tip_of.
	if description != null:
		description.queue_free()
	var entry := {
		"uid": "%d_%d" % [unix, randi() % 1000000],
		"profile": rh_current_profile(),
		"time": unix,
		"date": "%04d-%02d-%02d %02d:%02d" % [now.year, now.month, now.day, now.hour, now.minute],
		"won": RunData.run_won,
		"endless": RunData.is_endless_run,
		"coop": RunData.is_coop_run,
		"wave": RunData.current_wave,
		"zone": RunData.current_zone,
		"danger": RunData.current_difficulty,
		"retries": RunData.retries,
		"players": players,
	}
	_rh_add_counts(entry)
	if not RunData.run_won and rh_quit_marked():
		entry["quit"] = true
	elif not RunData.run_won and not (RunData.is_endless_run and RunData.current_wave > RH_LAST_WAVE):
		entry["hazards"] = rh_hazards_now()
	var last_wave = rh_last_wave_of_run()
	if last_wave != null:
		entry["last_wave"] = last_wave
	return entry


# Marks the current run as ended by the player (End run in the pause menu).
static func rh_mark_quit() -> void:
	if RunData.tracked_item_effects.empty() or not RunData.tracked_item_effects[0] is Dictionary:
		return
	RunData.tracked_item_effects[0][Keys.generate_hash(RH_QUIT_KEY)] = 1


static func rh_quit_marked() -> bool:
	if RunData.tracked_item_effects.empty() or not RunData.tracked_item_effects[0] is Dictionary:
		return false
	return RH_QSV.qsv_int(RunData.tracked_item_effects[0].get(Keys.generate_hash(RH_QUIT_KEY), 0)) == 1


# Kept from the run clock (run_clock.gd) when it ran from the first wave.
static func _rh_add_counts(entry: Dictionary) -> void:
	var seconds: int = RH_CLOCK.rh_run_seconds()
	if seconds >= 0:
		entry["seconds"] = seconds
	var kills: int = RH_CLOCK.rh_run_kills()
	if kills >= 0:
		entry["kills"] = kills
		entry["elites"] = RunData.elites_killed_this_run.size()
		entry["bosses"] = RunData.bosses_killed_this_run.size()
		entry["loot_aliens"] = RunData.loot_aliens_killed_this_run


# The current wave's hazards (the game's timeline icons): elite, horde, fog,
# projectiles, and the boss (two from Danger 5) on the last regular wave.
static func rh_hazards_now() -> Array:
	var wave: int = RunData.current_wave
	var out := []
	for spawn in RunData.elites_spawn:
		if spawn is Array and spawn.size() >= 2 and spawn[0] == wave:
			var key := "elite" if spawn[1] == EliteType.ELITE else "horde"
			if not key in out:
				out.append(key)
	for event in RunData.events_spawn:
		if event is Array and event.size() >= 2 and event[0] == wave:
			# A String, or its hash should a resume have hashed it.
			var kind := str(event[1])
			var key := ""
			if kind in ["fog_of_war", str(Keys.generate_hash("fog_of_war"))]:
				key = "fog"
			elif kind in ["bullet_hell", str(Keys.generate_hash("bullet_hell"))]:
				key = "projectiles"
			if key != "" and not key in out:
				out.append(key)
	if wave == RH_LAST_WAVE:
		out.append("two_bosses" if RunData.current_difficulty >= 5 else "boss")
	return out


# In the shop after wave 20 of an endless run, once: notes the run's figures
# so far in player 1's tracked values (numbers only, -1 when not kept; a
# resumed run hashes Strings), so the statistics can count an endless run
# as far as wave 20 like any other run.
static func rh_note_last_wave() -> void:
	if not RunData.is_endless_run or RunData.current_wave != RH_LAST_WAVE:
		return
	var marks = RH_CLOCK.rh_marks()
	var key: int = Keys.generate_hash(RH_LAST_WAVE_KEY)
	if marks == null or marks.has(key):
		return
	var counts := {}
	_rh_add_counts(counts)
	var note := []
	for field in RH_LAST_WAVE_RUN:
		note.append(int(counts.get(field, -1)))
	note.append(RunData.get_player_count())
	for i in RunData.get_player_count():
		var player := {"level": RunData.get_player_level(i)}
		_rh_add_figures(player, i)
		for field in RH_LAST_WAVE_PLAYER:
			note.append(int(player[field]) if RH_QSV.qsv_is_num(player.get(field)) else -1)
		var spent = RH_CLOCK.rh_spend_of(i)
		for slot in RH_CLOCK.RH_SPEND_KEYS.size():
			note.append(int(spent[slot]) if spent is Array else -1)
	marks[key] = note


# The note of rh_note_last_wave as an entry's "last_wave", or null.
static func rh_last_wave_of_run():
	var marks = RH_CLOCK.rh_marks()
	var note = marks.get(Keys.generate_hash(RH_LAST_WAVE_KEY)) if marks != null else null
	if not note is Array or note.size() <= RH_LAST_WAVE_RUN.size():
		return null
	var out := {}
	var at := 0
	for field in RH_LAST_WAVE_RUN:
		if RH_QSV.qsv_int(note[at], -1) >= 0:
			out[field] = int(note[at])
		at += 1
	var players := []
	var spend_size: int = RH_CLOCK.RH_SPEND_KEYS.size()
	var count := RH_QSV.qsv_int(note[at])
	at += 1
	for _i in count:
		if at + RH_LAST_WAVE_PLAYER.size() + spend_size > note.size():
			break
		var player := {}
		for field in RH_LAST_WAVE_PLAYER:
			if RH_QSV.qsv_int(note[at], -1) >= 0:
				player[field] = int(note[at])
			at += 1
		var spent := []
		for _s in spend_size:
			spent.append(RH_QSV.qsv_int(note[at], -1))
			at += 1
		if spent.min() >= 0:
			player["spent"] = spent
		players.append(player)
	out["players"] = players
	return out


static func _rh_player(index: int, description = null):
	var character = RunData.get_player_character(index)
	if character == null:
		return null
	var weapons := []
	for weapon in RunData.get_player_weapons(index):
		if weapon != null:
			weapons.append(
				[str(weapon.my_id), weapon.is_cursed, rh_meca_of(weapon), rh_tip_of(weapon, index, description)]
			)
	var items := []
	var at := {}
	for item in RunData.get_player_items(index):
		if item == null:
			continue
		var meca = rh_meca_of(item)
		var removed = item.get("mutation_removed_effects")
		var key := (
			"%s:%s:%s:%s:%d"
			% [
				item.my_id,
				item.is_cursed,
				to_json(meca),
				item.get("is_mutant") == true,
				removed.size() if removed is Array else 0
			]
		)
		if at.has(key):
			items[at[key]][1] += 1
		else:
			at[key] = items.size()
			items.append([str(item.my_id), 1, item.is_cursed, meca, rh_tip_of(item, index, description)])
	var stats := {}
	for stat in RH_STATS:
		stats[stat.to_upper()] = int(round(Utils.get_stat(Keys.generate_hash(stat), index)))
	var player := {
		"character": str(character.my_id),
		"level": RunData.get_player_level(index),
		"weapons": weapons,
		"items": items,
		"stats": stats,
		"damage": null,
		"healing": null,
		"top_damage": [],
	}
	_rh_add_figures(player, index)
	var spent = RH_CLOCK.rh_spend_of(index)
	if spent is Array:
		player["spent"] = spent
	return player


# The wave counters' run figures, when they were kept for the whole run.
# Figures that miss part of the run are saved as null (the screen,
# records, totals and averages skip a null, as when nothing was kept):
# "materials" is then null, top_damage stays empty and the kind is left
# out of "sources".
static func _rh_add_figures(player: Dictionary, index: int) -> void:
	var breakdown = load(RH_BREAKDOWN) if ResourceLoader.exists(RH_BREAKDOWN) else null
	if breakdown == null:
		return
	var damage = _rh_whole_figures(breakdown, index, "damage")
	if damage is Dictionary:
		player["damage"] = int(damage.total)
		player["top_damage"] = []
		for source in damage.sources:
			if player.top_damage.size() >= RH_TOP_SOURCES:
				break
			player.top_damage.append([str(source.id), int(source.damage)])
	var healing = _rh_whole_figures(breakdown, index, "heal")
	if healing is Dictionary:
		player["healing"] = int(healing.total)
	var materials = breakdown.wdc_run_read(index, "material")
	if materials is Dictionary:
		player["materials"] = (int(materials.total) if materials.get("whole", true) != false else null)
	var sources := {}
	for kind in RH_SOURCE_KINDS:
		var figures = breakdown.wdc_run_figures(index, kind)
		if figures is Array and not figures.empty():
			figures.sort_custom(RhByAmount.new(), "rh_more")
			sources[kind] = figures.slice(0, min(figures.size(), RH_MAX_SOURCES) - 1)
	if not sources.empty():
		player["sources"] = sources
	# The damage sources hold the top five already: top_damage is kept only
	# for a run without them (the screen reads it for runs saved before
	# sources were kept, and those still load as they are).
	if sources.has("damage"):
		player.erase("top_damage")


# A kind's run figures when they cover the whole run, else null.
static func _rh_whole_figures(breakdown, index: int, kind: String):
	var figures = breakdown.wdc_run_read(index, kind)
	if not figures is Dictionary or figures.get("whole", true) == false:
		return null
	return figures


# The current save profile's runs as rows (run_history_index.gd rh_row_of:
# what the list and All runs read), oldest first, or null when the history
# cannot be read now. Moves the earlier one-file list first when it is there.
# rh_run_of gives a row's whole entry.
static func rh_load(profile := -1):
	return RH_OPEN.rh_open_now(profile)


# A run's whole entry for showing (from the last few shown or its file), or
# the run as given when it is an entry already or its file cannot be read.
static func rh_with_tips(run: Dictionary) -> Dictionary:
	var whole = RH_INDEX.rh_run_of(run)
	return whole if whole is Dictionary else run


# Replaces the stored history with runs (entries, any profile, oldest
# first). For tests and tools.
static func rh_save(runs: Array) -> bool:
	return RH_INDEX.rh_replace_all(runs)


static func rh_delete(uid: String) -> bool:
	return RH_INDEX.rh_delete(uid)


# True when the file at path reads back as exactly the expected text.
static func rh_written_ok(path: String, expected: String) -> bool:
	return RH_INDEX.rh_written_ok(path, expected)


# The game's current save profile (0 to 2).
static func rh_current_profile() -> int:
	return RH_INDEX.rh_current_profile()


static func rh_profile_of(run: Dictionary) -> int:
	return RH_INDEX.rh_profile_of(run)


# Removes the oldest runs of this profile (runs is oldest first) until it has
# at most keep; other profiles' runs stay. Returns the removed runs.
static func rh_trim(runs: Array, profile: int, keep: int) -> Array:
	var removed := []
	var mine := 0
	for run in runs:
		if rh_profile_of(run) == profile:
			mine += 1
	var i := 0
	while mine > keep and i < runs.size():
		if rh_profile_of(runs[i]) == profile:
			removed.append(runs[i])
			runs.remove(i)
			mine -= 1
		else:
			i += 1
	return removed


# The runs of the current profile, in the order given.
static func rh_profile_runs(runs: Array) -> Array:
	var profile := rh_current_profile()
	var out := []
	for run in runs:
		if run is Dictionary and rh_profile_of(run) == profile:
			out.append(run)
	return out


# True only for a saved true; a hand-edited 1 or "true" reads as false.
static func rh_flag(value) -> bool:
	return typeof(value) == TYPE_BOOL and value


# A run counts as won when the game marked it won, or when it is an endless
# run that got past wave 20 (wave 20 was beaten before it ended). The list,
# the details and All runs all go by this.
static func rh_run_won(run: Dictionary) -> bool:
	if rh_flag(run.get("won")):
		return true
	return rh_flag(run.get("endless")) and RH_QSV.qsv_int(run.get("wave", 0)) > RH_LAST_WAVE


# The mechanized state of an item or weapon (Primal Dread), or null when it is
# not mechanized: {"rank", "mods": [[stat key, value]]}. The game keeps a
# chosen bonus as a ModularEffect in the item's effects
# (DLC2Data.change_effect_option_to_modular_effect) and counts a weapon's
# mechanizations in meca_rank.
static func rh_meca_of(item):
	if item == null or not item.get("is_meca"):
		return null
	var mods := []
	for effect in item.effects:
		if effect is ModularEffect:
			mods.append([str(effect.key), effect.value])
	var rank = item.get("meca_rank")
	return {"rank": int(rank) if rank != null else 0, "mods": mods}


# A hidden copy of the game's tooltip body added to host (a node in the tree),
# filled once per weapon and item line by rh_tip_of; null without a host.
# The caller frees it (queue_free, left in the tree).
static func _rh_description_in(host: Node):
	if host == null or not host.is_inside_tree() or not ResourceLoader.exists(RH_DESCRIPTION_SCENE):
		return null
	var description = load(RH_DESCRIPTION_SCENE).instance()
	description.visible = false
	host.add_child(description)
	if not (description.has_method("set_item") and description.has_method("get_effects")):
		description.queue_free()
		return null
	return description


# The tooltip of an item or weapon as the game shows it now for this player
# (item_description.gd set_item, with the pack's own tooltip lines), or null
# without a description: {"name", "tier", "category", "mutant", "lines":
# [[bbcode, icon path or "" (also when the icon was hidden), removed by a
# mutation, left indent, icon tint as html or "" for none]], "stats":
# the weapon's stat lines in bbcode, "" for an item}.
static func rh_tip_of(item, index: int, description):
	if item == null or description == null or not is_instance_valid(description):
		return null
	# The previous item's lines are freed at the end of the frame and skipped
	# below. They stay in the tree until then: a line struck out by a mutation
	# has a deferred _draw_strikethrough that yields on get_tree(), and out of
	# the tree that is a yield on null, which crashes the release game
	# (2026-12-07 crash at the co-op end-of-run screen, Tumor and Ghost
	# Outfit mutated).
	for old in description.get_effects().get_children():
		if not old.is_queued_for_deletion():
			old.queue_free()
	description.set_item(item, index)
	var removed: Array = item.get("mutation_removed_effects") if item.get("mutation_removed_effects") is Array else []
	var lines := []
	for line in description.get_effects().get_children():
		if line.is_queued_for_deletion() or not line.get("text_descr") is RichTextLabel:
			continue
		var text: String = line.text_descr.bbcode_text
		if text == "":
			continue
		var icon := ""
		var tint := ""
		var icon_node = line.get("effect_icon")
		if (
			icon_node is TextureRect
			and icon_node.texture != null
			and icon_node.visible
			and line.get("icon_visible") != false
		):
			icon = icon_node.texture.resource_path
			# The dimmed icon of a grayed line (gray_useless_stats,
			# no_healing_warning).
			if icon_node.modulate != Color.white:
				tint = icon_node.modulate.to_html(true)
		var indent := 0
		if line is Control and line.has_constant_override("margin_left"):
			indent = line.get_constant("margin_left")
		lines.append([text, icon, line.get("effect") != null and removed.has(line.effect), indent, tint])
	var stats := ""
	var stats_label = description.get_weapon_stats() if description.has_method("get_weapon_stats") else null
	if stats_label is RichTextLabel and stats_label.visible:
		stats = stats_label.bbcode_text
	var name_label = description.get("_name")
	var category_label = description.get("_category")
	return {
		"name": name_label.text if name_label is Label else str(item.my_id),
		"tier": int(item.tier),
		"category": category_label.text if category_label is Label else "",
		"mutant": item.get("is_mutant") == true,
		"lines": lines,
		"stats": stats,
	}


# Display helpers. Each falls back to the stored id when the game no longer
# has it (a DLC turned off, an item renamed).


# entries: [[id, count, cursed, meca, tip]], saved in the order obtained.
# Stats first (shared/stats_order.gd) when the player uses that order: in
# solo the shop's saved sort is "Stats first" (sort_stats_first on), in co-op
# the "Co-op item order" picker is on `stats` (inventory_sort on). Otherwise
# the saved order. Solo also follows the shop's reverse button; the co-op
# picker has no reverse. The preset index copies the game's PLAYER0_ITEM.
static func rh_sorted_items(entries: Array, coop: bool) -> Array:
	var reverse := false
	if coop:
		if not (RH_SWITCHES.qsw_on("inventory_sort") and RH_SORT_ORDER.ivs_order() == RH_SORT_ORDER.IVS_STATS):
			return entries
	else:
		if not RH_SWITCHES.qsw_on("sort_stats_first"):
			return entries
		var settings = ProgressData.settings
		var presets = settings.get("sort_inventory_presset")
		var reverses = settings.get("sort_inventory_presset_reverse")
		var preset: int = RH_SOLO_ITEM_PRESET
		if not presets is Array or presets.size() <= preset or presets[preset] == null:
			return entries
		if int(presets[preset]) != RH_STATS_FIRST.SSF_ID:
			return entries
		reverse = reverses is Array and reverses.size() > preset and reverses[preset] == true
	var pairs := []
	for entry in entries:
		pairs.append([rh_data_of(entry[0]), entry])
	var sorted := []
	for pair in RH_STATS_ORDER.qso_ordered_data(pairs, reverse):
		sorted.append(pair[1])
	return sorted


# The item, weapon or character with this id, or null.
static func rh_data_of(id: String):
	var at = _rh_index().get(id)
	if at == null:
		return null
	var data = _rh_data_lists()[at[0]][at[1]]
	if data != null and data.my_id == id:
		return data
	# A list was reordered at the same size: index it again.
	Engine.remove_meta(RH_INDEX_META)
	at = _rh_index().get(id)
	return _rh_data_lists()[at[0]][at[1]] if at != null else null


static func _rh_data_lists() -> Array:
	return [ItemService.items, ItemService.weapons, ItemService.characters]


# Where every item, weapon and character is, {id: [list, place]}, never the
# item itself: Engine's metas are freed last, and a scripted resource or a
# texture still held there crashes the game as it closes (Windows log,
# 2026-12-21). By id (the first match wins, as a scan of
# the lists in this order would). Built once and again when a list's size
# changes (a DLC switched on or off); the details panel asks for hundreds of
# ids each time the selection moves.
static func _rh_index() -> Dictionary:
	var lists := _rh_data_lists()
	var sizes := [lists[0].size(), lists[1].size(), lists[2].size()]
	if Engine.has_meta(RH_INDEX_META):
		var cached: Array = Engine.get_meta(RH_INDEX_META)
		if cached[0] == sizes:
			return cached[1]
	var index := {}
	for l in lists.size():
		for i in lists[l].size():
			var data = lists[l][i]
			if data != null and not index.has(data.my_id):
				index[data.my_id] = [l, i]
	Engine.set_meta(RH_INDEX_META, [sizes, index])
	return index


static func rh_name_of(id: String) -> String:
	var data = rh_data_of(id)
	if data == null or str(data.name) == "":
		return id
	return TranslationServer.translate(data.name)


static func rh_zone_name(zone: int) -> String:
	for data in ZoneService.zones:
		if data != null and int(data.my_id) == zone:
			return TranslationServer.translate(data.name)
	return RH_TXT.t("run_history.zone") % zone


static func rh_danger_text(danger: int) -> String:
	for data in ItemService.difficulties:
		if data != null and int(data.value) == danger:
			return Text.text(data.name, [str(danger)])
	return RH_TXT.t("run_history.danger") % danger


# "Well Rounded" or "Well Rounded + Brawler".
static func rh_characters_text(run: Dictionary) -> String:
	var names := []
	for player in RH_QSV.qsv_array(run.get("players")):
		if player is Dictionary:
			names.append(rh_name_of(str(player.get("character", ""))))
	return PoolStringArray(names).join(" + ")


# A saved run ended from the pause menu (only a saved true counts).
static func rh_quit(run: Dictionary) -> bool:
	var quit = run.get("quit")
	return typeof(quit) == TYPE_BOOL and quit


# "Won", "Lost, wave 12", "Quit, wave 12" (ended from the pause menu), or for
# endless "Endless, wave 27".
static func rh_result_text(run: Dictionary) -> String:
	var wave := RH_QSV.qsv_int(run.get("wave", 0))
	if run.get("endless", false):
		return RH_TXT.t("run_history.endless_wave") % wave
	if run.get("won", false):
		return RH_TXT.t("run_history.won")
	if rh_quit(run):
		return RH_TXT.t("run_history.quit_wave") % wave
	return RH_TXT.t("run_history.lost_wave") % wave


# Figures [id, amount, count], largest amount first.
class RhByAmount:
	func rh_more(a: Array, b: Array) -> bool:
		return int(a[1]) > int(b[1])
