extends Reference

# run_history: opening a profile's history (run_history_index.gd has the
# files): runs not written at the end of their run are tried once more, the
# earlier one-file list is moved, the index is read and compared with the run
# files, the profile is trimmed to RH_MAX, and the index is rewritten when it
# needs it. In pieces (rh_open_step), so the screen can say it is busy
# instead of freezing on a long open.

const RH_INDEX := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_index.gd")
const RH_BAD := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_bad.gd")
const RH_QSV := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/saved_value.gd")
# Open steps.
const RH_STEP_PENDING := 0
const RH_STEP_MOVE := 1
const RH_STEP_INDEX := 2
const RH_STEP_LIST := 3
const RH_STEP_READ := 4
const RH_STEP_FINISH := 5
const RH_STEP_DONE := 6
# job.status after an open: the history could not be read now, or its index
# was rebuilt from the run files.
const RH_STATUS_BUSY := "busy"
const RH_STATUS_REBUILT := "rebuilt"
# Runs read from files in one open beyond which the screen says it is busy.
const RH_MANY_READS := 50


# A job that opens the profile's history; run it with rh_open_step until it
# returns true. Then "rows" holds the rows, oldest first (null when the
# history could not be read now), "status" RH_STATUS_* or "", and "updating"
# is true while it moves the earlier list or reads many run files.
static func rh_open_begin(profile := -1) -> Dictionary:
	return {
		"profile": profile if profile >= 0 else RH_INDEX.rh_current_profile(),
		"step": RH_STEP_PENDING,
		"status": "",
		"rows": null,
		"updating": false,
		"pause": false,
		"move": null,
		"state": null,
		"rebuild": false,
		"dropped": [],
		"todo": [],
		"at": 0,
		"added": [],
	}


# Works on the job for up to budget microseconds (at least one piece). True
# when it is done.
static func rh_open_step(job: Dictionary, budget: int) -> bool:
	var start := OS.get_ticks_usec()
	while job.step != RH_STEP_DONE:
		var step: int = job.step
		if step == RH_STEP_PENDING:
			_rh_retry_pending()
			job.step = RH_STEP_MOVE
		elif step == RH_STEP_MOVE:
			if _rh_move_step(job, start, budget):
				job.step = RH_STEP_INDEX
		elif step == RH_STEP_INDEX:
			_rh_index_step(job)
		elif step == RH_STEP_LIST:
			_rh_list_step(job)
		elif step == RH_STEP_READ:
			_rh_read_step(job, start, budget)
		else:
			_rh_finish_step(job)
		# A frame for the screen to show what it is doing before a long step.
		if job.pause:
			job.pause = false
			return false
		if job.step != RH_STEP_DONE and OS.get_ticks_usec() - start >= budget:
			return false
	return true


# Opens the profile's history at once: its rows, oldest first, or null when
# it cannot be read now.
static func rh_open_now(profile := -1):
	var job := rh_open_begin(profile)
	while not rh_open_step(job, 1 << 30):
		pass
	return job.rows


# Runs whose file could not be written at the end of the run: tried once more.
static func _rh_retry_pending() -> void:
	if not Engine.has_meta(RH_INDEX.RH_PENDING_META):
		return
	var pending: Array = Engine.get_meta(RH_INDEX.RH_PENDING_META)
	Engine.remove_meta(RH_INDEX.RH_PENDING_META)
	for entry in pending:
		if entry is Dictionary and not RH_INDEX.rh_store_entry(entry):
			RH_INDEX.rh_log("run_history: run %s could not be written again; not kept" % str(entry.get("uid", "")))


static func _rh_index_step(job: Dictionary) -> void:
	var profile: int = job.profile
	var state = RH_INDEX.rh_state(profile)
	if state != null and state.bytes >= 0 and RH_INDEX.rh_file_len(RH_INDEX.rh_index_path(profile)) == state.bytes:
		job.state = state
		job.step = RH_STEP_LIST
		return
	state = RH_INDEX.rh_read_index(profile)
	if state.read == "busy":
		job.status = RH_STATUS_BUSY
		job.step = RH_STEP_DONE
		return
	if state.read == "corrupt":
		job.status = RH_STATUS_REBUILT
		RH_INDEX.rh_log("run_history: profile %d index unreadable; rebuilt from the run files" % (profile + 1))
	job.rebuild = state.read != "ok"
	job.state = state
	job.step = RH_STEP_LIST


static func _rh_list_step(job: Dictionary) -> void:
	var profile: int = job.profile
	var state: Dictionary = job.state
	var listed = _rh_list_runs(profile)
	if listed == null:
		job.status = RH_STATUS_BUSY
		job.step = RH_STEP_DONE
		return
	for key in state.by_uid:
		if not listed.has(key):
			job.dropped.append(key)
	for key in listed:
		if not state.by_uid.has(key):
			job.todo.append(listed[key])
	if job.todo.size() > RH_MANY_READS:
		job.updating = true
		job.pause = true
	job.step = RH_STEP_READ


# {uid key: uid} of the profile's run files, or null when the folder cannot
# be read.
static func _rh_list_runs(profile: int):
	var out := {}
	var dir := Directory.new()
	var folder := RH_INDEX.rh_runs_dir(profile)
	if not dir.dir_exists(folder):
		return out
	if dir.open(folder) != OK or dir.list_dir_begin(true, true) != OK:
		return null
	var name := dir.get_next()
	while name != "":
		if name.ends_with(".json") and not dir.current_is_dir():
			var uid := name.left(name.length() - 5)
			out[RH_INDEX.rh_uid_key(uid)] = uid
		name = dir.get_next()
	dir.list_dir_end()
	return out


static func _rh_read_step(job: Dictionary, start: int, budget: int) -> void:
	var profile: int = job.profile
	var state: Dictionary = job.state
	while job.at < job.todo.size():
		var uid: String = job.todo[job.at]
		job.at += 1
		var read = RH_INDEX.rh_read_run(profile, uid)
		if read is Dictionary:
			job.added.append(RH_INDEX.rh_row_of(read, uid, profile, state.ids, state.lookup))
		if OS.get_ticks_usec() - start >= budget:
			return
	job.step = RH_STEP_FINISH


static func _rh_finish_step(job: Dictionary) -> void:
	var profile: int = job.profile
	var state: Dictionary = job.state
	var rewrite: bool = job.rebuild or state.bad_tail
	var tombs := []
	if not job.dropped.empty():
		var gone := {}
		for key in job.dropped:
			gone[key] = true
			state.by_uid.erase(key)
			tombs.append({"del": key})
		var kept := []
		for row in state.rows:
			if not gone.has(RH_INDEX.rh_uid_key(row.uid)):
				kept.append(row)
		state.rows = kept
	if not job.added.empty():
		for row in job.added:
			RH_INDEX.rh_add_row(state, row)
		state.rows.sort_custom(RhByTime.new(), "rh_older")
		rewrite = true
	var changed: bool = rewrite or not tombs.empty()
	# The cap, oldest first (rows recorded while the profile was not open).
	var dir := Directory.new()
	while state.rows.size() > RH_INDEX.RH_MAX:
		var old: Dictionary = state.rows.pop_front()
		state.by_uid.erase(RH_INDEX.rh_uid_key(old.uid))
		var path := RH_INDEX.rh_run_path(profile, str(old.uid))
		if path != "" and dir.file_exists(path):
			dir.remove(path)
		tombs.append({"del": str(old.uid)})
		changed = true
	var all_tombs: int = state.tombs + tombs.size()
	if all_tombs > RH_INDEX.RH_COMPACT_TOMBS or (all_tombs > 0 and 5 * all_tombs > state.records):
		rewrite = true
	if state.plain > RH_INDEX.RH_COMPACT_RAW:
		rewrite = true
	# No index is made for a profile with no runs.
	if rewrite and not (state.rows.empty() and state.read == "missing"):
		state.bytes = RH_INDEX.rh_write_index(profile, state.rows, state.ids, tombs)
		state.records = state.rows.size()
		state.tombs = 0
		state.plain = 0
		state.bad_tail = false
		state.read = "ok"
	elif not tombs.empty():
		var span := RH_INDEX.rh_append(profile, tombs)
		state.bytes = span[1] if not span.empty() and span[0] == state.bytes else -1
		state.tombs += tombs.size()
	RH_INDEX.rh_states()[profile] = state
	if changed:
		RH_INDEX.rh_bump()
	job.rows = state.rows.duplicate()
	job.step = RH_STEP_DONE


# Moving the earlier list


# One piece of the move; true when there is nothing (more) to move.
static func _rh_move_step(job: Dictionary, start: int, budget: int) -> bool:
	var move = job.move
	if move == null:
		var file := File.new()
		var source := ""
		if file.file_exists(RH_INDEX.RH_V1_PATH):
			source = RH_INDEX.RH_V1_PATH
		elif file.file_exists(RH_INDEX.RH_V1_PATH + ".tmp"):
			source = RH_INDEX.RH_V1_PATH + ".tmp"
		else:
			return true
		job.updating = true
		job.pause = true
		job.move = {"source": source, "entries": null, "uids": [], "at": 0, "tables": {}, "failed": false, "gone": {}}
		return false
	if move.entries == null:
		return _rh_move_read(job, move)
	while move.at < move.entries.size():
		var entry: Dictionary = move.entries[move.at]
		var uid: String = move.uids[move.at]
		move.at += 1
		var profile := RH_INDEX.rh_profile_of(entry)
		# A run deleted since an earlier, unfinished move (a tombstone in the
		# index) is not written again.
		if not move.gone.has(profile):
			move.gone[profile] = RH_INDEX.rh_read_index(profile).gone
		if move.gone[profile].has(RH_INDEX.rh_uid_key(uid)):
			continue
		if not File.new().file_exists(RH_INDEX.rh_run_path(profile, uid)):
			var whole = _rh_v1_whole(entry, uid)
			# No row without a file: the next open would take it for a deleted run.
			if not whole is Dictionary or not RH_INDEX.rh_write_run(profile, whole):
				move.failed = true
				continue
		if not move.tables.has(profile):
			move.tables[profile] = {"rows": [], "ids": [], "lookup": {}}
		var table: Dictionary = move.tables[profile]
		table.rows.append(RH_INDEX.rh_row_of(entry, uid, profile, table.ids, table.lookup))
		if OS.get_ticks_usec() - start >= budget:
			return false
	_rh_move_finish(job, move)
	return true


# Reads the earlier list; an unreadable one is set aside as before
# (.bad-<time>, the RH_BAD_KEEP newest kept). True when nothing is to move.
static func _rh_move_read(job: Dictionary, move: Dictionary) -> bool:
	var file := File.new()
	if file.open(move.source, File.READ) != OK:
		RH_INDEX.rh_log("run_history: cannot open %s; moved on a later open" % move.source)
		job.status = RH_STATUS_BUSY
		return true
	var parsed = RH_INDEX.rh_parse(file.get_as_text())
	file.close()
	if not parsed is Dictionary or not parsed.get("runs") is Array:
		RH_INDEX.rh_log("run_history: %s is not a run list; set aside as .bad" % move.source)
		RH_BAD.rh_set_aside(move.source, RH_INDEX.RH_V1_PATH.get_file(), RH_INDEX.RH_BAD_KEEP)
		return true
	var entries := []
	for run in parsed.runs:
		if run is Dictionary and run.get("players") is Array:
			entries.append(run)
	# The n-th entry of a uid gets "_n" from the second on, the same each time,
	# so an interrupted move finds its own files again.
	var seen := {}
	var uids := []
	for i in entries.size():
		var uid := str(entries[i].get("uid", ""))
		if not RH_INDEX.rh_safe_uid(uid):
			uid = "v1_%d" % i
		var key := RH_INDEX.rh_uid_key(uid)
		seen[key] = int(seen.get(key, 0)) + 1
		uids.append(uid if seen[key] == 1 else "%s_%d" % [uid, seen[key]])
	move.entries = entries
	move.uids = uids
	return false


# An earlier entry as a run file holds it: its tooltips and sources put back
# from its tooltip file, under its new uid. Null when that file is there but
# cannot be opened (moved on a later open).
static func _rh_v1_whole(entry: Dictionary, uid: String):
	var out: Dictionary = entry.duplicate(true)
	out["uid"] = uid
	out.erase("tips")
	var old_uid := str(entry.get("uid", ""))
	if entry.get("tips") != true or not RH_INDEX.rh_safe_uid(old_uid):
		return out
	var file := File.new()
	var path := RH_INDEX.RH_V1_TIPS_DIR + old_uid + ".json"
	# A name in an opened folder: file_exists of a whole path opens the file,
	# so it is false for one that cannot be opened.
	var dir := Directory.new()
	if dir.open(RH_INDEX.RH_V1_TIPS_DIR) != OK or not dir.file_exists(old_uid + ".json"):
		return out
	if file.open(path, File.READ) != OK:
		return null
	var parsed = RH_INDEX.rh_parse(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		return out
	var tip_players: Array = RH_QSV.qsv_array(parsed.get("players"))
	var players: Array = RH_QSV.qsv_array(out.get("players"))
	for p in int(min(players.size(), tip_players.size())):
		var player = players[p]
		var tips = tip_players[p]
		if not player is Dictionary or not tips is Dictionary:
			continue
		_rh_put_tips(RH_QSV.qsv_array(player.get("weapons")), RH_QSV.qsv_array(tips.get("weapons")), 3)
		_rh_put_tips(RH_QSV.qsv_array(player.get("items")), RH_QSV.qsv_array(tips.get("items")), 4)
		if tips.has("sources") and not player.has("sources"):
			player["sources"] = tips.sources
	return out


static func _rh_put_tips(lines: Array, tips: Array, at: int) -> void:
	for i in int(min(lines.size(), tips.size())):
		var line = lines[i]
		if not line is Array or line.size() < at or not tips[i] is Dictionary:
			continue
		if line.size() == at:
			line.append(tips[i])
		else:
			line[at] = tips[i]


# Writes each profile's index (with runs recorded before the move), then
# renames the earlier list, unless a run file could not be written (the next
# open tries again).
static func _rh_move_finish(job: Dictionary, move: Dictionary) -> void:
	for profile in move.tables:
		var table: Dictionary = move.tables[profile]
		var moved := {}
		for row in table.rows:
			moved[RH_INDEX.rh_uid_key(row.uid)] = true
		var kept := RH_INDEX.rh_read_index(profile)
		if kept.read == "ok":
			for row in kept.rows:
				if not moved.has(RH_INDEX.rh_uid_key(row.uid)):
					table.rows.append(RH_INDEX.rh_rebased(row, table.ids, table.lookup))
		# A later earlier list holds newer runs than those already kept.
		table.rows.sort_custom(RhByTime.new(), "rh_older")
		if RH_INDEX.rh_write_index(profile, table.rows, table.ids) < 0:
			move.failed = true
	RH_INDEX.rh_forget()
	RH_INDEX.rh_bump()
	if move.failed:
		RH_INDEX.rh_log("run_history: some runs of %s could not be written; tried again on the next open" % move.source)
		job.status = RH_STATUS_BUSY
		return
	var dir := Directory.new()
	if dir.rename(move.source, _rh_unused(RH_INDEX.RH_V1_DONE)) != OK:
		RH_INDEX.rh_log("run_history: %s moved but not renamed; moved again on the next open" % move.source)
		return
	# A .tmp of an interrupted save beside the list it was moved from: renamed
	# too, so it is never moved after runs were deleted.
	if move.source == RH_INDEX.RH_V1_PATH and dir.file_exists(RH_INDEX.RH_V1_PATH + ".tmp"):
		dir.rename(RH_INDEX.RH_V1_PATH + ".tmp", _rh_unused(RH_INDEX.RH_V1_TMP_DONE))


# path, or path with "-<unix time>" (and "-<n>") before .json when it exists.
static func _rh_unused(path: String) -> String:
	var file := File.new()
	if not file.file_exists(path):
		return path
	var base := path.get_basename()
	var out := "%s-%d.json" % [base, OS.get_unix_time()]
	var n := 2
	while file.file_exists(out):
		out = "%s-%d-%d.json" % [base, OS.get_unix_time(), n]
		n += 1
	return out


# Oldest first: by time, then uid.
class RhByTime:
	func rh_older(a: Dictionary, b: Dictionary) -> bool:
		var x = a.get("time")
		var y = b.get("time")
		var tx: float = float(x) if typeof(x) == TYPE_INT or typeof(x) == TYPE_REAL else 0.0
		var ty: float = float(y) if typeof(y) == TYPE_INT or typeof(y) == TYPE_REAL else 0.0
		if tx != ty:
			return tx < ty
		return str(a.get("uid", "")) < str(b.get("uid", ""))
