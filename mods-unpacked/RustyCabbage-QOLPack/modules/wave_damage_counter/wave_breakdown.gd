extends Reference

# This wave's damage and healing by source for each player, as the damage and
# healing panels last computed them, kept on RunData (not saved with the run)
# so the stats panel's wave tab (wave_breakdown_tab) can list them in the shop,
# the pause menu and the end-of-wave screen. An entry counts only for the wave,
# character and run it was made in, and only while its kind's counter is on;
# without one (after quitting the game and Continue) the saved figures of the
# current wave stand in (wdc_read).
# Each publish also keeps that wave's figures for the run, in
# RunData.tracked_item_effects (saved with the run) under a key no vanilla item
# uses: [[mark], [-1, earlier waves summed], [wave, its figures]], each figure
# [WDC_RUN_ID_PREFIX + id, amount, count], the wave's last figures replacing
# its earlier ones within one play of the wave. A new play of a wave (the next
# wave, or the same wave again after an Hourglass) folds the earlier entries
# into the -1 entry first. Only while wave_breakdown_tab is on. The run tab
# adds them up (wdc_run_read).
# The mark says which waves the figures cover (WDC_MARK_*): the first wave
# recorded, the newest, a sticky "partial" (a wave skipped, a counter switched
# off during a wave) and a "pending" wave whose play published while the tab
# was off. Run figures are whole only from wave 1 with no gap (wdc_run_whole).
# Saves from before the mark have none and count as whole, as before; older
# pack versions skip the mark (its size is not 2).
# Continue and Retry wave load the run through Utils.convert_to_hash_array,
# which turns every String into a hash or an int unless it starts with
# "res://"; the prefix keeps the ids. Saves from before the prefix hold plain
# ids, or hashes after a resume: _wdc_run_id reads all three.

const WDC_META := "qol_wave_breakdown"
# Reads saved figures of the wrong type (another version, a hand edit) as 0.
const WDC_QSV := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/saved_value.gd")
const WDC_RUN_PREFIX := "qol_run_breakdown_"
const WDC_RUN_ID_PREFIX := "res://qol_id/"
# The run's token (player 1's tracked values): wave entries made in another run
# (RunData outlives a run) are not this run's.
const WDC_RUN_TOKEN_KEY := "qol_run_token"
# The mark entry of the run figures: [WDC_MARK, first wave, newest wave,
# partial (0 or 1), pending wave (0 for none)].
const WDC_MARK := -2
const WDC_MARK_SIZE := 5
const WDC_MARK_FIRST := 1
const WDC_MARK_LAST := 2
const WDC_MARK_PARTIAL := 3
const WDC_MARK_PENDING := 4
# Per player and kind, the play (wave scene) that last published (not saved):
# {"scene": instance id, "recorded": bool, "pending_own": bool}.
const WDC_PLAY_META := "qol_wave_breakdown_play"
# Each kind's counter switch.
const WDC_KIND_SWITCH := {
	"damage": "wave_damage_counter", "heal": "wave_heal_counter", "material": "wave_material_counter"
}
const WDC_STATS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/damage_stats.gd")
const WDC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WDC_LSS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/lifesteal_source.gd")
# A source that is another player's item (an ally's Metal Detector or Lootworm
# doubling a shared pickup): "ally:<owner's player number>:<item id>" (saves
# from before the number: "ally:<item id>", folded into the new row when one
# owner has that item, wdc_fold_allies), drawn faded gray with the
# owner's mark ("P2") in their colour (shared/palette.gd QPL_ALLY_FADE).
# Materials a hit took (wave_material_counter): negative rows in QPL_BAD.
const WDC_ALLY_PREFIX := "ally:"
# The amount's field in a source, by kind.
const WDC_AMOUNT := {"damage": "damage", "heal": "healed", "material": "gained"}
# Icons of the sources that are not items or weapons, by kind.
const WDC_KIND_ICON_SCRIPTS := {
	"heal": ["res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_heal_counter/heal_panel.gd", "WHC_KIND_ICONS"],
	"material":
	["res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_material_counter/material_panel.gd", "WMC_KIND_ICONS"],
}


# kind: "damage" or "heal". sources: the panel's sources, largest first, each
# with "icon", "tier", "count" and the amount under "damage" or "healed".
static func wdc_publish(player_index: int, kind: String, total: int, sources: Array) -> void:
	var store: Dictionary = RunData.get_meta(WDC_META) if RunData.has_meta(WDC_META) else {}
	store["%d:%s" % [player_index, kind]] = {
		"wave": RunData.current_wave,
		"character": _wdc_character_id(player_index),
		"total": total,
		"sources": sources.duplicate(),
		"run": _wdc_run_token(true),
	}
	RunData.set_meta(WDC_META, store)
	_wdc_run_record(player_index, kind, sources)


# The entry for this wave, or null when there is none or the kind's counter
# is off. Without an entry of this run (the game was quit and the run
# continued), the saved figures of the current wave, when the run record's
# last entry is that wave.
static func wdc_read(player_index: int, kind: String):
	var switch: String = WDC_KIND_SWITCH.get(kind, "")
	if switch != "" and not WDC_SWITCHES.qsw_on(switch):
		return null
	var entry = null
	if RunData.has_meta(WDC_META):
		entry = RunData.get_meta(WDC_META).get("%d:%s" % [player_index, kind])
	var token = _wdc_run_token(false)
	if (
		entry is Dictionary
		and token != null
		and WDC_QSV.qsv_is_num(entry.get("run"))
		and int(entry.get("run")) == int(token)
		and entry.wave == RunData.current_wave
		and entry.character == _wdc_character_id(player_index)
	):
		return _wdc_listed(entry, kind)
	return _wdc_saved_wave(player_index, kind)


# The entry without its sources of only overkill while Overkill is off (it was
# published while on).
static func _wdc_listed(entry: Dictionary, kind: String) -> Dictionary:
	if kind != "damage" or WDC_SWITCHES.qsw_on("wave_overkill"):
		return entry
	var listed: Dictionary = entry.duplicate()
	listed.sources = []
	for source in entry.sources:
		if int(source.get("damage", 0)) > 0:
			listed.sources.append(source)
	return listed


# The current wave's saved figures as a wave entry, or null.
static func _wdc_saved_wave(player_index: int, kind: String):
	var waves = _wdc_waves(player_index, kind)
	if not waves is Array or waves.empty():
		return null
	var last = waves[waves.size() - 1]
	if not last is Array or last.size() != 2 or WDC_QSV.qsv_int(last[0], -2) != RunData.current_wave:
		return null
	var read = _wdc_read_waves([last], kind)
	if read == null:
		return null
	read["wave"] = RunData.current_wave
	read["character"] = _wdc_character_id(player_index)
	read["run"] = _wdc_run_token(false)
	return read


# This run's token, made on first use when create is set; null when none.
static func _wdc_run_token(create: bool):
	if RunData.tracked_item_effects.empty() or not RunData.tracked_item_effects[0] is Dictionary:
		return null
	var marks: Dictionary = RunData.tracked_item_effects[0]
	var key: int = Keys.generate_hash(WDC_RUN_TOKEN_KEY)
	var token = marks.get(key)
	if WDC_QSV.qsv_is_num(token):
		return int(token)
	if not create:
		return null
	# Its own generator: the game's random sequence is left as it is.
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var made: int = (OS.get_unix_time() % 1000000) * 1000 + rng.randi_range(1, 1000)
	marks[key] = made
	return made


# The run figures of a kind as saved, or null.
static func _wdc_waves(player_index: int, kind: String):
	if player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return null
	return RunData.tracked_item_effects[player_index].get(Keys.generate_hash(WDC_RUN_PREFIX + kind))


static func _wdc_character_id(player_index: int) -> String:
	if player_index >= RunData.get_player_count():
		return ""
	var character = RunData.get_player_character(player_index)
	return str(character.my_id) if character != null else ""


static func _wdc_run_record(player_index: int, kind: String, sources: Array) -> void:
	if player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return
	var tracked: Dictionary = RunData.tracked_item_effects[player_index]
	var key: int = Keys.generate_hash(WDC_RUN_PREFIX + kind)
	var waves = tracked.get(key)
	var play: Dictionary = _wdc_play(player_index, kind)
	var wave: int = RunData.current_wave
	if not _wdc_run_kept():
		# This play's figures are not kept (or stop being kept): the wave
		# counts as partial unless the tab comes back on in the same play,
		# whose next publish replaces them all.
		var off_mark = _wdc_mark_of(waves) if waves is Array else null
		if off_mark == null and waves is Array:
			# A record saved before the mark gets one, or it would read whole.
			off_mark = _wdc_add_mark(waves)
			tracked[key] = waves
		if off_mark != null:
			_wdc_pending_to_partial(off_mark, play)
			off_mark[WDC_MARK_PENDING] = wave
			play.pending_own = true
		return
	var field: String = WDC_AMOUNT.get(kind, "")
	var figures := []
	for source in sources:
		var figure := [WDC_RUN_ID_PREFIX + str(source.id), int(source.get(field, 0)), int(source.get("count", 1))]
		# wave_overkill: a damage row's damage past the kill, a 4th element
		# only when there is some (older versions read the first three).
		if int(source.get("overkill", 0)) > 0:
			figure.append(int(source.overkill))
		figures.append(figure)
	if not waves is Array:
		waves = []
	var mark = _wdc_mark_of(waves)
	if mark == null:
		# A new record starts at this wave; one saved before the mark counts
		# from wave 1, as before.
		var newest: int = _wdc_newest_wave(waves)
		if waves.empty():
			mark = [WDC_MARK, wave, wave - 1, 0, 0]
		else:
			mark = [WDC_MARK, 1, newest if newest > 0 else wave - 1, 0, 0]
		waves.push_front(mark)
	_wdc_pending_to_partial(mark, play)
	mark[WDC_MARK_PENDING] = 0
	play.pending_own = false
	if play.recorded:
		for entry in waves:
			if entry is Array and entry.size() == 2 and WDC_QSV.qsv_int(entry[0], -2) == wave:
				entry[1] = figures
				mark[WDC_MARK_LAST] = wave
				tracked[key] = waves
				return
	# The first publish of a play (a new wave, or the same wave again after
	# an Hourglass, which then stays in the -1 entry): earlier waves fold into
	# one summed entry (wave -1), so the saved data stays the size of two
	# waves' sources however long the run. Idempotent across Retry wave (the
	# game restores the record from before the lost try, and the new scene is
	# a new play) and Continue (no play recorded yet in this session).
	if WDC_QSV.qsv_int(mark[WDC_MARK_LAST], 0) < wave - 1:
		mark[WDC_MARK_PARTIAL] = 1
	play.recorded = true
	var earlier := []
	var overkill: Dictionary = _wdc_summed_overkill(waves)
	for figure in _wdc_summed(waves, kind):
		var folded := [WDC_RUN_ID_PREFIX + figure[0], figure[1], figure[2]]
		if int(overkill.get(figure[0], 0)) > 0:
			folded.append(int(overkill[figure[0]]))
		earlier.append(folded)
	mark[WDC_MARK_LAST] = wave
	tracked[key] = [mark, [-1, earlier], [wave, figures]]


# A pending wave left by another play (one whose figures stopped being kept
# before its end) makes the run figures partial.
static func _wdc_pending_to_partial(mark: Array, play: Dictionary) -> void:
	if WDC_QSV.qsv_int(mark[WDC_MARK_PENDING], 0) != 0 and not play.pending_own:
		mark[WDC_MARK_PARTIAL] = 1


# The run figures' mark entry, or null (saved before the mark).
static func _wdc_mark_of(waves: Array):
	for entry in waves:
		if entry is Array and entry.size() == WDC_MARK_SIZE and WDC_QSV.qsv_int(entry[0], 0) == WDC_MARK:
			return entry
	return null


# The newest wave with figures, -1 when none.
static func _wdc_newest_wave(waves: Array) -> int:
	var newest := -1
	for entry in waves:
		if entry is Array and entry.size() == 2:
			newest = int(max(newest, WDC_QSV.qsv_int(entry[0], -1)))
	return newest


# This player's and kind's play state, a new one for a new wave scene (a new
# wave, Retry wave, or the first publish after a launch).
static func _wdc_play(player_index: int, kind: String) -> Dictionary:
	var plays: Dictionary = RunData.get_meta(WDC_PLAY_META) if RunData.has_meta(WDC_PLAY_META) else {}
	var scene_id := 0
	var tree = Engine.get_main_loop()
	if tree is SceneTree and tree.current_scene != null:
		scene_id = tree.current_scene.get_instance_id()
	var key := "%d:%s" % [player_index, kind]
	var play = plays.get(key)
	if not play is Dictionary or play.get("scene") != scene_id:
		play = {"scene": scene_id, "recorded": false, "pending_own": false}
		plays[key] = play
		RunData.set_meta(WDC_PLAY_META, plays)
	return play


# A counter switched off during a wave (its panel calls this): the wave's
# figures are cut off or will undercount, so the run figures are partial.
# Writes only the mark (a mark alone when nothing was recorded yet).
static func wdc_mark_partial(player_index: int, kind: String) -> void:
	if player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return
	var tracked: Dictionary = RunData.tracked_item_effects[player_index]
	var key: int = Keys.generate_hash(WDC_RUN_PREFIX + kind)
	var waves = tracked.get(key)
	if not waves is Array:
		waves = []
	var mark = _wdc_mark_of(waves)
	if mark == null:
		mark = _wdc_add_mark(waves)
	mark[WDC_MARK_PARTIAL] = 1
	tracked[key] = waves


# Adds a mark to run figures that have none (a record saved before the mark
# counts from wave 1) and returns it.
static func _wdc_add_mark(waves: Array) -> Array:
	var newest: int = _wdc_newest_wave(waves)
	var mark := [
		WDC_MARK, RunData.current_wave if waves.empty() else 1, newest if newest > 0 else RunData.current_wave - 1, 0, 0
	]
	waves.push_front(mark)
	return mark


# True while the wave of the scene is still running (its wave timer counts
# down); true when that cannot be told.
static func wdc_wave_running(node: Node) -> bool:
	if node == null or not node.is_inside_tree():
		return true
	var scene = node.get_tree().current_scene
	var timer = scene.get("_wave_timer") if scene != null else null
	if not timer is Timer:
		return true
	return not timer.is_stopped()


# True when the run figures of a kind cover every wave of the run so far:
# no mark (saved before the mark, as before), or recorded from wave 1 with
# no wave skipped, no counter switched off during a wave, and the newest wave
# recorded (during a wave, the one before also counts: its first publish may
# be still to come).
static func wdc_run_whole(player_index: int, kind: String) -> bool:
	var waves = _wdc_waves(player_index, kind)
	if not waves is Array:
		return true
	var mark = _wdc_mark_of(waves)
	if mark == null:
		return true
	if WDC_QSV.qsv_int(mark[WDC_MARK_FIRST], 1) > 1 or WDC_QSV.qsv_int(mark[WDC_MARK_PARTIAL], 0) != 0:
		return false
	if WDC_QSV.qsv_int(mark[WDC_MARK_PENDING], 0) != 0:
		return false
	var behind: int = 1 if _wdc_in_wave() else 0
	return WDC_QSV.qsv_int(mark[WDC_MARK_LAST], 0) >= RunData.current_wave - behind


static func _wdc_in_wave() -> bool:
	var tree = Engine.get_main_loop()
	if not tree is SceneTree or tree.current_scene == null:
		return false
	return tree.current_scene.get("_wave_timer") != null


# [[id, amount, count, in_last], ...] of all of waves added up, ids (plain,
# without WDC_RUN_ID_PREFIX) in first-seen order, each count from the latest
# wave that has the id, in_last true when the last entry of waves has it.
static func _wdc_summed(waves: Array, kind: String) -> Array:
	var amounts := {}
	var counts := {}
	var in_last := {}
	var order := []
	for e in waves.size():
		var entry = waves[e]
		if not entry is Array or entry.size() != 2 or not entry[1] is Array:
			continue
		for figure in entry[1]:
			if not figure is Array or figure.size() < 3:
				continue
			var id: String = _wdc_run_id(figure[0], kind)
			if not amounts.has(id):
				amounts[id] = 0
				order.append(id)
			amounts[id] += WDC_QSV.qsv_int(figure[1])
			counts[id] = WDC_QSV.qsv_int(figure[2], 1)
			if e == waves.size() - 1:
				in_last[id] = true
	var out := []
	for id in order:
		out.append([id, amounts[id], counts[id], in_last.has(id)])
	return out


# The run's overkill by id (a damage figure's 4th element, wave_overkill),
# every wave added up; ids without any are left out.
static func _wdc_summed_overkill(waves: Array) -> Dictionary:
	var out := {}
	for entry in waves:
		if not entry is Array or entry.size() != 2 or not entry[1] is Array:
			continue
		for figure in entry[1]:
			if not figure is Array or figure.size() < 4:
				continue
			var amount: int = WDC_QSV.qsv_int(figure[3])
			if amount <= 0:
				continue
			var id: String = _wdc_run_id(figure[0], "damage")
			out[id] = int(out.get(id, 0)) + amount
	return out


# A saved figure's id: WDC_RUN_ID_PREFIX stripped; a plain String (saved before
# the prefix, not yet resumed) as it is; a number (a resume hashed it) mapped
# back through Keys.hash_to_string or the items, weapons, characters and the
# kind's own ids, else its digits (an id made of digits only).
static func _wdc_run_id(value, kind: String) -> String:
	if value is String:
		if value.begins_with(WDC_RUN_ID_PREFIX):
			return value.substr(WDC_RUN_ID_PREFIX.length())
		return value
	if not (value is int or value is float):
		return str(value)
	var hsh := int(value)
	if Keys.hash_to_string.has(hsh):
		return str(Keys.hash_to_string[hsh])
	for list in [ItemService.items, ItemService.weapons, ItemService.characters]:
		for data in list:
			if data != null and str(data.my_id).hash() == hsh:
				return str(data.my_id)
	for id in _wdc_kind_icons(kind):
		if str(id).hash() == hsh:
			return str(id)
	return str(hsh)


# Run figures are kept only while the wave tab is on.
static func _wdc_run_kept() -> bool:
	return WDC_SWITCHES.qsw_on("wave_breakdown_tab")


# This run's figures for a kind, every wave added up: {"total": int, "sources":
# [{"id", "icon", "tier", "count", and the amount under the kind's field}],
# "whole": wdc_run_whole}, largest first; null when nothing was recorded.
static func wdc_run_read(player_index: int, kind: String):
	var waves = _wdc_waves(player_index, kind)
	if not waves is Array or waves.empty():
		return null
	var read = _wdc_read_waves(waves, kind)
	if read == null:
		return null
	read["whole"] = wdc_run_whole(player_index, kind)
	return read


# Saved wave entries added up as {"total", "sources"}, or null when empty.
static func _wdc_read_waves(waves: Array, kind: String):
	# The run's overkill on each row (every tier of a weapon in one, as the
	# damage), for the Run tab's notes.
	var by_row := {}
	if kind == "damage":
		var overkill: Dictionary = _wdc_summed_overkill(waves)
		for id in overkill:
			var family: String = wdc_weapon_family(id)
			var row: String = family if family != "" else id
			by_row[row] = int(by_row.get(row, 0)) + int(overkill[id])
	# A row with only overkill stays, as in the HUD panel.
	var keep: Dictionary = by_row if WDC_SWITCHES.qsw_on("wave_overkill") else {}
	var read = wdc_sources_of(_wdc_merged_tiers(_wdc_summed(waves, kind)), kind, keep)
	if read == null or by_row.empty():
		return read
	for source in read.sources:
		var family: String = wdc_weapon_family(source.id)
		var amount := int(by_row.get(family if family != "" else source.id, 0))
		if amount > 0:
			source.overkill = amount
	return read


# The whole run's figures of a kind, every tier of a weapon in one, as
# [[id, amount, count]], or null when none were kept or they miss part of the
# run (run_history saves them with the run).
static func wdc_run_figures(player_index: int, kind: String):
	var waves = _wdc_waves(player_index, kind)
	if not waves is Array or waves.empty() or not wdc_run_whole(player_index, kind):
		return null
	var out := []
	for figure in _wdc_merged_tiers(wdc_fold_allies(_wdc_summed(waves, kind))):
		out.append([str(figure[0]), int(figure[1]), int(figure[2])])
	return out


# Figures [[id, amount, count, ...]] as {"total", "sources"} (each source with
# its icon, tier, count and amount), largest first, or null when none count.
# keep: rows (weapon family or id) listed even at 0, for their overkill.
static func wdc_sources_of(summed: Array, kind: String, keep := {}):
	summed = wdc_fold_allies(summed)
	var field: String = WDC_AMOUNT.get(kind, "")
	var sources := []
	var total := 0
	var icons: Dictionary = _wdc_kind_icons(kind)
	for figure in summed:
		var id: String = figure[0]
		var amount: int = figure[1]
		# A negative amount is a loss (wave_material_counter: materials a hit
		# took): listed, not in the total.
		if amount < 0 and kind != "material":
			continue
		if amount == 0:
			var family: String = wdc_weapon_family(id)
			if not keep.has(family if family != "" else id):
				continue
		if amount > 0:
			total += amount
		var source := {"id": id, "icon": icons.get(id), "tier": 0, "count": figure[2]}
		# lifesteal_sources: "lifesteal:<id>" shows the weapon or pet item
		# with the Life Steal badge.
		var inner: String = WDC_LSS.lss_inner(id)
		if inner != "":
			source.badge = WDC_LSS.BADGE
		elif id.begins_with(WDC_ALLY_PREFIX):
			var parts: Array = wdc_ally_split(id)
			inner = parts[1]
			source.ally = true
			source.ally_of = parts[0]
		var data = wdc_data_of(inner if inner != "" else id) if not icons.has(id) else null
		if data != null:
			source.icon = data.icon
			source.tier = int(data.get("tier")) if data.get("tier") != null else 0
		elif source.icon == null:
			source.icon = icons.get("other")
		source[field] = amount
		sources.append(source)
	if sources.empty():
		return null
	sources.sort_custom(WdcByAmount.new(field), "more")
	return {"total": total, "sources": sources}


# Summed figures with every tier of a weapon in one figure, under the id of
# its highest tier seen (its icon, name and colour), in the place of the first
# tier seen. Saved figures stay per tier, so runs saved before read the same.
# The count adds the tiers counted in the last wave (a T3 that became a T4 is
# not counted twice; a tier is counted when it dealt, healed or gained
# something), else, when no tier was, the largest count of a tier.
static func _wdc_merged_tiers(summed: Array) -> Array:
	var out := []
	var at := {}
	for figure in summed:
		var family: String = wdc_weapon_family(figure[0])
		if family == "":
			out.append(figure)
			continue
		if not at.has(family):
			at[family] = out.size()
			out.append([figure[0], figure[1], figure[2] if figure[3] else 0, figure[3], figure[2]])
			continue
		var merged: Array = out[at[family]]
		if _wdc_tier_of(figure[0]) > _wdc_tier_of(merged[0]):
			merged[0] = figure[0]
		merged[1] += figure[1]
		if figure[3]:
			merged[2] += figure[2]
			merged[3] = true
		merged[4] = int(max(merged[4], figure[2]))
	for i in out.size():
		if out[i].size() == 5:
			out[i] = [out[i][0], out[i][1], out[i][2] if out[i][3] else out[i][4], out[i][3]]
	return out


# The weapon family (its weapon_id, such as "weapon_knife") of a weapon's id,
# all tiers alike; "" when the id is not a weapon or has no weapon_id (such a
# weapon keeps its own row).
static func wdc_weapon_family(id: String) -> String:
	var inner: String = WDC_LSS.lss_inner(id)
	if inner != "":
		var family: String = wdc_weapon_family(inner)
		return WDC_LSS.PREFIX + family if family != "" else ""
	for data in ItemService.weapons:
		if data != null and data.my_id == id:
			return str(data.weapon_id) if data.get("weapon_id") != null else ""
	return ""


static func _wdc_tier_of(id: String) -> int:
	var inner: String = WDC_LSS.lss_inner(id)
	var data = wdc_data_of(inner if inner != "" else id)
	return int(data.get("tier")) if data != null and data.get("tier") != null else 0


static func _wdc_kind_icons(kind: String) -> Dictionary:
	if not WDC_KIND_ICON_SCRIPTS.has(kind):
		return {}
	var script = load(WDC_KIND_ICON_SCRIPTS[kind][0])
	if script == null:
		return {}
	var icons = script.get_script_constant_map().get(WDC_KIND_ICON_SCRIPTS[kind][1])
	return icons if icons is Dictionary else {}


# Figures with each old-form ally id ("ally:<item id>", saved before the
# owner's number) folded into the new-form row of the same item
# ("ally:<n>:<item id>") when exactly one owner has one; else left as they
# are. Amounts add up, the count is the larger (the same item in waves saved
# before and after), "counted in the last wave" is either's.
static func wdc_fold_allies(summed: Array) -> Array:
	var owners := {}
	for figure in summed:
		var id := str(figure[0])
		if id.begins_with(WDC_ALLY_PREFIX):
			var parts: Array = wdc_ally_split(id)
			if parts[0] >= 0:
				var rows: Array = owners.get(parts[1], [])
				rows.append(id)
				owners[parts[1]] = rows
	if owners.empty():
		return summed
	var out := []
	var at := {}
	var old := []
	for figure in summed:
		var id := str(figure[0])
		if id.begins_with(WDC_ALLY_PREFIX) and wdc_ally_split(id)[0] < 0:
			var rows: Array = owners.get(wdc_ally_split(id)[1], [])
			if rows.size() == 1:
				old.append([rows[0], figure])
				continue
		at[id] = out.size()
		out.append(figure.duplicate())
	for pair in old:
		var into: Array = out[at[pair[0]]]
		var figure: Array = pair[1]
		into[1] += figure[1]
		into[2] = int(max(into[2], figure[2]))
		if into.size() > 3 and figure.size() > 3:
			into[3] = into[3] or figure[3]
	return out


# The id of an ally's item: owner is the item holder's player index.
static func wdc_ally_id(owner: int, id: String) -> String:
	return "%s%d:%s" % [WDC_ALLY_PREFIX, owner + 1, id]


# [owner's player index (-1 when the id has no number), item id] of an
# "ally:" id.
static func wdc_ally_split(id: String) -> Array:
	var rest: String = id.substr(WDC_ALLY_PREFIX.length()) if id.begins_with(WDC_ALLY_PREFIX) else id
	var colon: int = rest.find(":")
	if colon > 0 and rest.substr(0, colon).is_valid_integer():
		return [int(rest.substr(0, colon)) - 1, rest.substr(colon + 1)]
	return [-1, rest]


# A data's tier, 0 when it has none.
static func wdc_tier_or_zero(data) -> int:
	return int(data.get("tier")) if data != null and data.get("tier") != null else 0


# The item, weapon or character with this id, or null.
static func wdc_data_of(id: String):
	for list in [ItemService.items, ItemService.weapons, ItemService.characters]:
		for data in list:
			if data != null and data.my_id == id:
				return data
	return null


class WdcByAmount:
	var field := ""

	func _init(p_field: String) -> void:
		field = p_field

	func more(a: Dictionary, b: Dictionary) -> bool:
		if a[field] != b[field]:
			return a[field] > b[field]
		return a.id < b.id
