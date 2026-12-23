extends Reference

# run_history: where finished runs are kept (since 2026-12-20), per save
# profile, so opening the screen, recording a run and deleting one each touch
# one small file instead of the whole history.
#
# user://qol_run_history/p<profile + 1>/
#   runs/<uid>.json  one run's whole entry (run_history_store.gd describes an
#                    entry), tooltips and sources included. Written once,
#                    through a .tmp that is read back before it is put in
#                    place. These files are the history.
#   index.bin        a cache of what the list and All runs read, rebuilt
#                    from runs/ whenever it is missing or unreadable: "QRH1",
#                    the version (32 bits), a string table (32-bit length,
#                    then var2bytes of a PoolStringArray), then records, each
#                    a 32-bit length and var2bytes of a packed row (an Array,
#                    see "Rows") or a tombstone {"del": uid}. A row written
#                    with the table holds ids as indexes in it; a row
#                    appended later carries its own id list, so recording
#                    never reads the file. A cut last record is ignored.
#   bad/             run files that could not be read, set aside
#                    (run_history_bad.gd), one per run.
#
# Recording a run writes its file and appends its row; deleting removes the
# file and appends a tombstone. Opening (run_history_open.gd) reads
# the index, compares it with a listing of runs/ (a file without a row is read
# and added, a row without a file dropped), trims the profile to RH_MAX, and
# rewrites the index when tombstones pass 20% of its rows or RH_COMPACT_TOMBS,
# when RH_COMPACT_RAW rows hold plain ids, or when it had to be rebuilt. The
# rows read last stay in memory (Engine meta RH_STATE_META) with the index's
# length; an open that finds the same length uses them.
#
# The list of earlier versions (one JSON file, RH_V1_PATH, with tooltips in
# RH_V1_TIPS_DIR) moves here on the first open that finds it: each entry,
# with its tooltips put back, becomes a run file (an entry whose uid another
# entry already used gets "_2", "_3"), then the indexes are written, then the
# old file is renamed RH_V1_DONE. Entries whose file exists are skipped, so an
# interrupted move goes on where it stopped, and so are entries whose uid has
# a tombstone in the index (deleted after an unfinished move). The old tooltip files are left
# where they are.

const RH_BAD := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_bad.gd")
const RH_QSV := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/saved_value.gd")

const RH_ROOT := "user://qol_run_history/"
const RH_INDEX_NAME := "index.bin"
const RH_RUNS_NAME := "runs/"
const RH_BAD_NAME := "bad/"
const RH_MAGIC := "QRH1"
# 2 since 2026-12-21: packed records (see "Rows"). An index of another
# version is rebuilt from the run files, without a warning.
const RH_INDEX_VERSION := 2
# Header bytes before the string table: magic, version, table length.
const RH_HEADER := 12
# The game's save profiles (ProgressData.profile_count).
const RH_PROFILES := 3
# Kept per profile: the oldest run of the profile goes first. About 2,500
# hours of play.
const RH_MAX := 5000
const RH_COMPACT_TOMBS := 500
const RH_COMPACT_RAW := 200
# The earlier list, and the names it is kept under once moved.
const RH_V1_PATH := "user://qol_run_history.json"
const RH_V1_TIPS_DIR := "user://qol_run_history_tips/"
const RH_V1_DONE := "user://qol_run_history.v1.json"
const RH_V1_TMP_DONE := "user://qol_run_history.v1-tmp.json"
# Unreadable earlier lists set aside, newest kept.
const RH_BAD_KEEP := 3
# Engine meta: {profile: state} (see rh_new_state), runs written to nowhere
# yet, the last runs shown, and a number that changes with every write.
const RH_STATE_META := "qol_rh_state"
const RH_PENDING_META := "qol_rh_pending"
const RH_SHOWN_META := "qol_rh_shown"
const RH_SHOWN_KEEP := 8
const RH_REV_META := "qol_rh_rev"
# What a row keeps of an entry: what the list, the filters and All runs read.
const RH_ROW_RUN := [
	"time",
	"date",
	"won",
	"endless",
	"coop",
	"wave",
	"zone",
	"danger",
	"retries",
	"quit",
	"hazards",
	"seconds",
	"kills",
	"elites",
	"bosses",
	"loot_aliens",
	"last_wave",
]
const RH_ROW_PLAYER := ["level", "damage", "healing", "materials", "spent"]
# A row's packed record, kept in the row (see "Rows").
const RH_Z := "z"
# A packed item: id index << RH_COUNT_BITS | count, the count capped.
const RH_COUNT_BITS := 12
const RH_COUNT_MAX := 4095
# A run file read for showing could not be opened, was unreadable (and set
# aside), or is gone.
const RH_READ_BUSY := "busy"
const RH_READ_BAD := "bad"
const RH_READ_GONE := "gone"

# Paths


static func rh_profile_dir(profile: int) -> String:
	return RH_ROOT + "p%d/" % (profile + 1)


static func rh_runs_dir(profile: int) -> String:
	return rh_profile_dir(profile) + RH_RUNS_NAME


static func rh_index_path(profile: int) -> String:
	return rh_profile_dir(profile) + RH_INDEX_NAME


static func rh_safe_uid(uid: String) -> bool:
	return uid != "" and uid.is_valid_filename() and uid.find("..") < 0 and not uid.ends_with(".tmp")


# A run's file, or "" when its uid is not a safe file name.
static func rh_run_path(profile: int, uid: String) -> String:
	return rh_runs_dir(profile) + uid + ".json" if rh_safe_uid(uid) else ""


# Runs are matched by uid without case (Windows file names ignore it).
static func rh_uid_key(uid) -> String:
	return str(uid).to_lower()


# The game's current save profile (0 to 2).
static func rh_current_profile() -> int:
	return RH_QSV.qsv_int(ProgressData.get("current_profile_id"))


# The profile a saved run was played on; runs saved before profiles were kept
# (and hand edits that are not a number or outside the game's 0 to 2) count
# as profile 0, so every run shows on some profile.
static func rh_profile_of(run: Dictionary) -> int:
	var profile: int = RH_QSV.qsv_int(run.get("profile", 0))
	return profile if profile >= 0 and profile < RH_PROFILES else 0


# Files


# True when the file at path reads back as exactly the expected text.
static func rh_written_ok(path: String, expected: String) -> bool:
	var file := File.new()
	if file.open(path, File.READ) != OK:
		return false
	var text := file.get_as_text()
	file.close()
	return text.length() == expected.length() and text == expected


# Writes text through a .tmp put in place only once it reads back whole, so a
# cut write never replaces a good file.
static func rh_write_text(path: String, text: String) -> bool:
	var dir := Directory.new()
	var folder := path.get_base_dir()
	if not dir.dir_exists(folder) and dir.make_dir_recursive(folder) != OK:
		return false
	var tmp := path + ".tmp"
	var file := File.new()
	if file.open(tmp, File.WRITE) != OK:
		return false
	file.store_string(text)
	file.close()
	if not rh_written_ok(tmp, text) or dir.rename(tmp, path) != OK:
		dir.remove(tmp)
		return false
	return true


static func rh_write_run(profile: int, entry: Dictionary) -> bool:
	var path := rh_run_path(profile, str(entry.get("uid", "")))
	return path != "" and rh_write_text(path, JSON.print(entry))


# A saved run: its entry, or RH_READ_BUSY, RH_READ_BAD (the file is set aside
# in bad/) or RH_READ_GONE.
static func rh_read_run(profile: int, uid: String):
	var path := rh_run_path(profile, uid)
	var file := File.new()
	if path == "" or not file.file_exists(path):
		return RH_READ_GONE
	if file.open(path, File.READ) != OK:
		return RH_READ_BUSY
	var parsed = rh_parse(file.get_as_text())
	file.close()
	if not parsed is Dictionary or not parsed.get("players") is Array:
		var bad := rh_profile_dir(profile) + RH_BAD_NAME
		var dir := Directory.new()
		if dir.dir_exists(bad) or dir.make_dir_recursive(bad) == OK:
			RH_BAD.rh_set_aside(path, uid + ".json", 1, bad)
		rh_log("run_history: run file %s unreadable; set aside" % uid)
		return RH_READ_BAD
	return parsed


# -1 when the file is missing or cannot be opened.
static func rh_file_len(path: String) -> int:
	var file := File.new()
	if not file.file_exists(path) or file.open(path, File.READ) != OK:
		return -1
	var length := file.get_len()
	file.close()
	return length


# A line in the debug trace (debug_mode) when it is on, and a warning.
static func rh_log(text: String) -> void:
	push_warning(text)
	if Engine.has_meta("qol_dbg"):
		Engine.get_meta("qol_dbg").dbg_write(text)


# Rows
#
# A row is what the list, the filters and All runs read of an entry. On disk
# (and kept in the row as RH_Z) it is a packed record, an Array:
#   [uid, the RH_ROW_RUN values in order (null when the entry has none),
#    players]
# with each player an Array:
#   [character, the RH_ROW_PLAYER values in order (null when none),
#    weapons, items]
# where character is an index in the profile's id table, weapons the
# indexes of its weapons (PoolIntArray, each once) and items one int per
# item, index << RH_COUNT_BITS | count (PoolIntArray). Positions, not keys,
# and one int per item keep a four-player row near 1.3 KB (a Dictionary per
# row and player took 2.9 KB). A record appended to an index whose table is
# not read carries its own id list as a fourth element (PoolStringArray).
#
# In memory a row is a Dictionary: "uid", "profile", "time", "ids" (the id
# table) and RH_Z, read without decoding the rest. rh_full adds the entry's
# fields ("won", "players" as Dictionaries with "character", the
# RH_ROW_PLAYER figures, "w" and "i" as above), once, when a row is shown or
# counted.


static func rh_row_of(entry: Dictionary, uid: String, profile: int, ids: Array, lookup: Dictionary) -> Dictionary:
	var values := []
	for key in RH_ROW_RUN:
		values.append(entry.get(key))
	var players := []
	for player in RH_QSV.qsv_array(entry.get("players")):
		if player is Dictionary:
			players.append(_rh_player_record(player, ids, lookup))
	return rh_full(rh_slim([uid, values, players], profile, ids))


static func _rh_player_record(player: Dictionary, ids: Array, lookup: Dictionary) -> Array:
	var out := [rh_intern(str(player.get("character", "")), ids, lookup)]
	for key in RH_ROW_PLAYER:
		out.append(player.get(key))
	var weapons := PoolIntArray()
	var seen := {}
	for weapon in RH_QSV.qsv_array(player.get("weapons")):
		if weapon is Array and not weapon.empty():
			var key: int = rh_intern(str(weapon[0]), ids, lookup)
			if not seen.has(key):
				seen[key] = true
				weapons.append(key)
	var items := PoolIntArray()
	var at := {}
	for item in RH_QSV.qsv_array(player.get("items")):
		if item is Array and not item.empty():
			var key: int = rh_intern(str(item[0]), ids, lookup)
			var count: int = RH_QSV.qsv_int(item[1], 1) if item.size() > 1 else 1
			if at.has(key):
				count += items[at[key]] & RH_COUNT_MAX
				items[at[key]] = rh_item_int(key, count)
			else:
				at[key] = items.size()
				items.append(rh_item_int(key, count))
	out.append(weapons)
	out.append(items)
	return out


# An item of a packed player: its id index and count (0 to RH_COUNT_MAX).
static func rh_item_int(key: int, count: int) -> int:
	return (key << RH_COUNT_BITS) | int(clamp(count, 0, RH_COUNT_MAX))


static func rh_intern(id: String, ids: Array, lookup: Dictionary) -> int:
	var key = lookup.get(id)
	if key == null:
		key = ids.size()
		ids.append(id)
		lookup[id] = key
	return key


# True for a packed record as read from an index (the fourth element, an own
# id list, is checked by the reader).
static func rh_is_record(record) -> bool:
	return record is Array and record.size() >= 3 and record[0] is String and record[1] is Array and record[2] is Array


# A row from a packed record, its fields not decoded yet.
static func rh_slim(record: Array, profile: int, ids: Array) -> Dictionary:
	var row := {"uid": record[0], "profile": profile, "ids": ids, RH_Z: record}
	var values: Array = record[1]
	if not values.empty() and values[0] != null:
		row["time"] = values[0]
	return row


# The row with the entry's fields (decoded on the first call).
static func rh_full(row: Dictionary) -> Dictionary:
	if row.has("players") or not rh_is_record(row.get(RH_Z)):
		return row
	var record: Array = row[RH_Z]
	var values: Array = record[1]
	for k in int(min(values.size(), RH_ROW_RUN.size())):
		if values[k] != null:
			row[RH_ROW_RUN[k]] = values[k]
	var ids: Array = row.ids
	var players := []
	for packed in record[2]:
		if not packed is Array or packed.size() < RH_ROW_PLAYER.size() + 3:
			continue
		var key = packed[0]
		var player := {"character": str(ids[key]) if key is int and key >= 0 and key < ids.size() else ""}
		for k in RH_ROW_PLAYER.size():
			if packed[k + 1] != null:
				player[RH_ROW_PLAYER[k]] = packed[k + 1]
		var weapons = packed[RH_ROW_PLAYER.size() + 1]
		var items = packed[RH_ROW_PLAYER.size() + 2]
		player["w"] = weapons if weapons is PoolIntArray else PoolIntArray()
		player["i"] = items if items is PoolIntArray else PoolIntArray()
		players.append(player)
	row["players"] = players
	return row


static func rh_is_row(run) -> bool:
	return run is Dictionary and run.get("ids") is Array


# The record with its id indexes turned from those of `local` into those of
# ids (grown as needed), in place.
static func rh_reintern(record: Array, local: Array, ids: Array, lookup: Dictionary) -> void:
	var weapons_at: int = RH_ROW_PLAYER.size() + 1
	for packed in record[2]:
		if not packed is Array or packed.size() < weapons_at + 2:
			continue
		packed[0] = _rh_remap(packed[0], local, ids, lookup)
		var weapons := PoolIntArray()
		if packed[weapons_at] is PoolIntArray:
			for key in packed[weapons_at]:
				weapons.append(_rh_remap(key, local, ids, lookup))
		packed[weapons_at] = weapons
		var items := PoolIntArray()
		if packed[weapons_at + 1] is PoolIntArray:
			for value in packed[weapons_at + 1]:
				items.append(rh_item_int(_rh_remap(value >> RH_COUNT_BITS, local, ids, lookup), value & RH_COUNT_MAX))
		packed[weapons_at + 1] = items


static func _rh_remap(key, local: Array, ids: Array, lookup: Dictionary) -> int:
	var id: String = str(local[key]) if key is int and key >= 0 and key < local.size() else ""
	return rh_intern(id, ids, lookup)


# The row in another id table: a new row, its record copied.
static func rh_rebased(row: Dictionary, ids: Array, lookup: Dictionary) -> Dictionary:
	var record: Array = row[RH_Z].duplicate(true)
	rh_reintern(record, row.ids, ids, lookup)
	return rh_slim(record, rh_profile_of(row), ids)


# The record appended for a row: its ids written out beside it, as the
# index's table is not read when a run is recorded.
static func rh_plain_record(row: Dictionary) -> Array:
	var record: Array = row[RH_Z].duplicate(true)
	record.append(PoolStringArray(row.ids))
	return record


# The index file


static func _rh_store_header(file: File, ids: Array) -> void:
	file.store_buffer(RH_MAGIC.to_ascii())
	file.store_32(RH_INDEX_VERSION)
	var table := var2bytes(PoolStringArray(ids))
	file.store_32(table.size())
	file.store_buffer(table)


# record: a packed row (Array) or a tombstone {"del": uid}.
static func _rh_store_record(file: File, record) -> void:
	var bytes := var2bytes(record)
	file.store_32(bytes.size())
	file.store_buffer(bytes)


# A new state from an index file, or an empty one with "read" "missing" (also
# an index of another version: rebuilt quietly), "busy" or "corrupt".
static func rh_read_index(profile: int) -> Dictionary:
	var out := rh_new_state()
	var path := rh_index_path(profile)
	var file := File.new()
	if not file.file_exists(path):
		out.read = "missing"
		return out
	if file.open(path, File.READ) != OK:
		out.read = "busy"
		return out
	var length := file.get_len()
	var table = null
	if length >= RH_HEADER and file.get_buffer(4).get_string_from_ascii() == RH_MAGIC:
		if file.get_32() != RH_INDEX_VERSION:
			file.close()
			out.read = "missing"
			return out
		var table_size := file.get_32()
		if table_size > 0 and RH_HEADER + table_size <= length:
			table = bytes2var(file.get_buffer(table_size))
	if not table is PoolStringArray:
		file.close()
		out.read = "corrupt"
		return out
	var ids := Array(table)
	var lookup := {}
	for i in ids.size():
		lookup[ids[i]] = i
	var pos: int = file.get_position()
	var keys := []
	var rows := []
	var latest := {}
	while pos + 4 <= length:
		var size := file.get_32()
		if size <= 0 or pos + 4 + size > length:
			out.bad_tail = true
			break
		var record = bytes2var(file.get_buffer(size))
		if record is Dictionary and record.has("del"):
			latest.erase(rh_uid_key(record.del))
			out.gone[rh_uid_key(record.del)] = true
			out.tombs += 1
		elif rh_is_record(record) and (record.size() == 3 or record[3] is PoolStringArray):
			if record.size() > 3:
				rh_reintern(record, Array(record[3]), ids, lookup)
				record.resize(3)
				out.plain += 1
			var key := rh_uid_key(record[0])
			out.gone.erase(key)
			latest[key] = rows.size()
			keys.append(key)
			rows.append(rh_slim(record, profile, ids))
		else:
			out.bad_tail = true
			break
		pos += 4 + size
	file.close()
	# 1 to 3 stray bytes after the last whole record (too few for a size).
	if pos < length:
		out.bad_tail = true
	out.records = rows.size()
	for i in rows.size():
		if latest.get(keys[i], -1) == i:
			out.rows.append(rows[i])
			out.by_uid[keys[i]] = rows[i]
	out.ids = ids
	out.lookup = lookup
	out.bytes = pos
	out.read = "ok"
	return out


# A profile's rows in memory, oldest first, with what they were read from.
static func rh_new_state() -> Dictionary:
	return {
		"read": "",
		"rows": [],
		"by_uid": {},
		"ids": [],
		"lookup": {},
		# The index file's length when it matched these rows, else -1.
		"bytes": -1,
		# Rows, tombstones and rows with plain ids in the file.
		"records": 0,
		"tombs": 0,
		"plain": 0,
		"bad_tail": false,
		# uid keys whose last record is a tombstone (deleted runs), read
		# before a move of the earlier list goes on (run_history_open.gd).
		"gone": {},
	}


# True while the earlier list, or the .tmp of its interrupted save, is there.
static func rh_v1_left() -> bool:
	var dir := Directory.new()
	if dir.open("user://") != OK:
		return true
	var name := RH_V1_PATH.get_file()
	return dir.file_exists(name) or dir.file_exists(name + ".tmp")


# The whole index from rows, through a .tmp. The new length, or -1. While the
# earlier list is still there (it is moved again), the file's tombstones and
# those of tombs are kept, or a deleted run would come back.
static func rh_write_index(profile: int, rows: Array, ids: Array, tombs := []) -> int:
	var gone := {}
	if rh_v1_left():
		gone = rh_read_index(profile).gone
		for tomb in tombs:
			gone[rh_uid_key(tomb.del)] = true
		for row in rows:
			gone.erase(rh_uid_key(row.uid))
	var folder := rh_profile_dir(profile)
	var path := rh_index_path(profile)
	var tmp := path + ".tmp"
	var dir := Directory.new()
	if not dir.dir_exists(folder) and dir.make_dir_recursive(folder) != OK:
		return -1
	var file := File.new()
	if file.open(tmp, File.WRITE) != OK:
		return -1
	_rh_store_header(file, ids)
	for row in rows:
		if rh_is_record(row.get(RH_Z)):
			_rh_store_record(file, row[RH_Z])
	for key in gone:
		_rh_store_record(file, {"del": key})
	var length := file.get_position()
	file.close()
	if rh_file_len(tmp) != length or dir.rename(tmp, path) != OK:
		dir.remove(tmp)
		return -1
	return length


# Adds records at the end of the index (a new index when there is none). An
# index with a broken tail is written again first (_rh_mend), since records
# after it would never be read. [length before, length after], or [] when it
# could not be written.
static func rh_append(profile: int, records: Array) -> Array:
	var folder := rh_profile_dir(profile)
	var path := rh_index_path(profile)
	var file := File.new()
	var before := -1
	if file.file_exists(path):
		if not _rh_mend(profile):
			return []
		if file.open(path, File.READ_WRITE) != OK:
			return []
		before = file.get_len()
		file.seek_end()
	else:
		var dir := Directory.new()
		if not dir.dir_exists(folder) and dir.make_dir_recursive(folder) != OK:
			return []
		if file.open(path, File.WRITE) != OK:
			return []
		_rh_store_header(file, [])
	for record in records:
		_rh_store_record(file, record)
	var after := file.get_position()
	file.close()
	return [before, after]


# Writes the index again when its tail is broken (bytes after the last whole
# record): from the rows in memory when they are there and saw the broken
# tail, else from a fresh reading when walking the record sizes finds one.
# An index whose header is not the pack's is left to the next open (read as
# corrupt, rebuilt from the run files). False when the rewrite failed.
static func _rh_mend(profile: int) -> bool:
	var path := rh_index_path(profile)
	var state = rh_state(profile)
	if state != null and not state.bad_tail:
		return true
	if state == null:
		var end := rh_whole_end(path)
		if end < 0 or end == rh_file_len(path):
			return true
		state = rh_read_index(profile)
		if state.read != "ok":
			return true
	var length := rh_write_index(profile, state.rows, state.ids)
	if length < 0:
		return false
	state.bytes = length
	state.records = state.rows.size()
	state.tombs = 0
	state.plain = 0
	state.bad_tail = false
	return true


# The end of the index's last whole record, found from the record sizes
# alone (nothing is decoded), or -1 when the header is not the pack's.
static func rh_whole_end(path: String) -> int:
	var file := File.new()
	if file.open(path, File.READ) != OK:
		return -1
	var length := file.get_len()
	var pos := -1
	if length >= RH_HEADER and file.get_buffer(4).get_string_from_ascii() == RH_MAGIC:
		if file.get_32() == RH_INDEX_VERSION:
			pos = RH_HEADER + file.get_32()
	if pos > length:
		pos = -1
	while pos >= 0 and pos + 4 <= length:
		file.seek(pos)
		var size := file.get_32()
		if size <= 0 or pos + 4 + size > length:
			break
		pos += 4 + size
	file.close()
	return pos


# Memory


static func rh_states() -> Dictionary:
	if not Engine.has_meta(RH_STATE_META):
		Engine.set_meta(RH_STATE_META, {})
	return Engine.get_meta(RH_STATE_META)


static func rh_state(profile: int):
	return rh_states().get(profile)


# Drops every profile's rows and the runs shown, so the next open reads the
# files again.
static func rh_forget() -> void:
	if Engine.has_meta(RH_STATE_META):
		Engine.remove_meta(RH_STATE_META)
	if Engine.has_meta(RH_SHOWN_META):
		Engine.remove_meta(RH_SHOWN_META)


static func rh_rev() -> int:
	return int(Engine.get_meta(RH_REV_META)) if Engine.has_meta(RH_REV_META) else 0


static func rh_bump() -> void:
	Engine.set_meta(RH_REV_META, rh_rev() + 1)


# After an append that began at span[0]: the state follows the file when it
# was at that length, else it is dropped (read again on the next open).
static func _rh_follow(profile: int, state, span: Array) -> bool:
	if state == null:
		return false
	if span.empty() or span[0] != state.bytes:
		rh_states().erase(profile)
		return false
	state.bytes = span[1]
	return true


static func rh_add_row(state: Dictionary, row: Dictionary) -> void:
	var key := rh_uid_key(row.uid)
	var old = state.by_uid.get(key)
	if old != null:
		state.rows.erase(old)
	state.rows.append(row)
	state.by_uid[key] = row


# Recording and deleting


# Writes a run's file and adds its row to its profile's index; the oldest
# runs beyond RH_MAX go when the profile's rows are in memory (else at the
# next open). A uid whose file already exists gets "_2", "_3" (entry's uid
# is changed to it), so no saved run is written over. False when the run's
# file could not be written.
static func rh_store_entry(entry: Dictionary) -> bool:
	var profile := rh_profile_of(entry)
	var uid := str(entry.get("uid", ""))
	var base := uid
	var file := File.new()
	var n := 1
	while rh_run_path(profile, uid) != "" and file.file_exists(rh_run_path(profile, uid)):
		n += 1
		uid = "%s_%d" % [base, n]
	if uid != base:
		entry["uid"] = uid
	if not rh_write_run(profile, entry):
		return false
	var row := rh_row_of(entry, uid, profile, [], {})
	var span := rh_append(profile, [rh_plain_record(row)])
	rh_bump()
	var state = rh_state(profile)
	if not _rh_follow(profile, state, span):
		return true
	rh_add_row(state, rh_row_of(entry, uid, profile, state.ids, state.lookup))
	state.records += 1
	state.plain += 1
	_rh_trim_state(profile, state)
	return true


# Removes the oldest rows beyond RH_MAX with their files.
static func _rh_trim_state(profile: int, state: Dictionary) -> Array:
	var tombs := []
	var dir := Directory.new()
	while state.rows.size() > RH_MAX:
		var old: Dictionary = state.rows.pop_front()
		var uid := str(old.uid)
		state.by_uid.erase(rh_uid_key(uid))
		var path := rh_run_path(profile, uid)
		if path != "" and dir.file_exists(path):
			dir.remove(path)
		tombs.append({"del": uid})
	if not tombs.empty():
		if _rh_follow(profile, state, rh_append(profile, tombs)):
			state.tombs += tombs.size()
	return tombs


# Keeps a run whose file could not be written, for the next open to try once
# more.
static func rh_keep_pending(entry: Dictionary) -> void:
	var pending: Array = Engine.get_meta(RH_PENDING_META) if Engine.has_meta(RH_PENDING_META) else []
	pending.append(entry)
	Engine.set_meta(RH_PENDING_META, pending)


# Removes a run: its file, then its row (a tombstone in the index). True when
# there was a file or a row.
static func rh_delete(uid: String, profile := -1) -> bool:
	if profile < 0:
		profile = rh_current_profile()
	var key := rh_uid_key(uid)
	var path := rh_run_path(profile, uid)
	var dir := Directory.new()
	var state = rh_state(profile)
	var row = state.by_uid.get(key) if state != null else null
	var had_file: bool = path != "" and dir.file_exists(path)
	if not had_file and row == null:
		return false
	if had_file and dir.remove(path) != OK:
		return false
	_rh_forget_shown(profile, key)
	var span := rh_append(profile, [{"del": uid}])
	rh_bump()
	if _rh_follow(profile, state, span):
		state.tombs += 1
		if row != null:
			state.rows.erase(row)
			state.by_uid.erase(key)
	return true


# Replaces the whole history with runs (entries as rh_record_current_run makes
# them, any profile, oldest first): the run files and indexes the pack wrote
# are removed first. For tests and tools; a run is never written this way.
static func rh_replace_all(runs: Array) -> bool:
	_rh_clear()
	var ok := true
	var tables := {}
	for i in runs.size():
		var entry = runs[i]
		if not entry is Dictionary:
			continue
		var uid := str(entry.get("uid", ""))
		if not rh_safe_uid(uid):
			entry = entry.duplicate()
			uid = "run_%d" % i
			entry["uid"] = uid
		var profile := rh_profile_of(entry)
		if not rh_write_run(profile, entry):
			ok = false
			continue
		if not tables.has(profile):
			tables[profile] = {"rows": [], "ids": [], "lookup": {}}
		var table: Dictionary = tables[profile]
		table.rows.append(rh_row_of(entry, uid, profile, table.ids, table.lookup))
	for profile in tables:
		if rh_write_index(profile, tables[profile].rows, tables[profile].ids) < 0:
			ok = false
	rh_bump()
	return ok


# Removes the run files and indexes of every profile (the pack's own files in
# its own folder), and what is kept in memory.
static func _rh_clear() -> void:
	rh_forget()
	var dir := Directory.new()
	for profile in RH_PROFILES:
		var folder := rh_runs_dir(profile)
		if dir.open(folder) == OK and dir.list_dir_begin(true, true) == OK:
			var names := []
			var name := dir.get_next()
			while name != "":
				if name.ends_with(".json") or name.ends_with(".json.tmp"):
					names.append(name)
				name = dir.get_next()
			dir.list_dir_end()
			for file_name in names:
				dir.remove(folder + file_name)
		for path in [rh_index_path(profile), rh_index_path(profile) + ".tmp"]:
			if dir.file_exists(path):
				dir.remove(path)


# Showing one run


# A row's whole entry, from the last RH_SHOWN_KEEP shown or its file: a
# Dictionary, or RH_READ_BUSY, RH_READ_BAD or RH_READ_GONE. A run whose file
# is unreadable or gone loses its row. An entry passed in comes back as it is.
static func rh_run_of(run: Dictionary):
	if not rh_is_row(run):
		return run
	var profile := rh_profile_of(run)
	var uid := str(run.get("uid", ""))
	var key := "%d/%s" % [profile, rh_uid_key(uid)]
	var shown: Array = Engine.get_meta(RH_SHOWN_META) if Engine.has_meta(RH_SHOWN_META) else []
	for i in shown.size():
		if shown[i][0] == key:
			var hit: Array = shown[i]
			shown.remove(i)
			shown.append(hit)
			return hit[1]
	var read = rh_read_run(profile, uid)
	if read is Dictionary:
		shown.append([key, read])
		while shown.size() > RH_SHOWN_KEEP:
			shown.pop_front()
		Engine.set_meta(RH_SHOWN_META, shown)
	elif read != RH_READ_BUSY:
		_rh_drop_row(profile, uid)
	return read


static func _rh_forget_shown(profile: int, key: String) -> void:
	if not Engine.has_meta(RH_SHOWN_META):
		return
	var shown: Array = Engine.get_meta(RH_SHOWN_META)
	var name := "%d/%s" % [profile, key]
	for i in range(shown.size() - 1, -1, -1):
		if shown[i][0] == name:
			shown.remove(i)


# A row whose file is gone: a tombstone, and out of memory.
static func _rh_drop_row(profile: int, uid: String) -> void:
	var state = rh_state(profile)
	var key := rh_uid_key(uid)
	var span := rh_append(profile, [{"del": uid}])
	rh_bump()
	if _rh_follow(profile, state, span):
		state.tombs += 1
		var row = state.by_uid.get(key)
		if row != null:
			state.rows.erase(row)
			state.by_uid.erase(key)


# The parsed JSON text, or null when it is not valid JSON. validate_json first:
# JSON.parse logs an engine error on damaged text, and a damaged run file is
# an expected case here, handled by its caller.
static func rh_parse(text: String):
	if text == "" or validate_json(text) != "":
		return null
	return JSON.parse(text).result
