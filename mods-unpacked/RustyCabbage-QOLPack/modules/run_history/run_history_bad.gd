extends Reference

# run_history: a history file that cannot be read is set aside as
# <name>.bad-<unix time>-<n>, and only the newest few of a name are kept: the
# earlier one-file list beside it in user://, a run file in its profile's bad/
# folder (run_history_index.gd).


# Moves the file at path aside into folder as a .bad file and removes
# set-aside files of name there beyond the keep newest. False when it could
# not.
static func rh_set_aside(path: String, name: String, keep: int, folder := "user://") -> bool:
	var dir := Directory.new()
	if dir.open(folder) != OK:
		return false
	var bad_path: String = _rh_bad_path(dir, name, folder)
	if bad_path == "" or dir.rename(path, bad_path) != OK:
		return false
	_rh_trim_bad(dir, name, keep)
	return true


# A set-aside name later than every earlier one: .bad-<unix time>-<time since
# launch in microseconds, ten digits>, so names sort by age even within one
# second and a trimmed name is never used again. "" when the name exists (the
# caller then leaves the file).
static func _rh_bad_path(dir: Directory, name: String, folder: String) -> String:
	var bad := "%s.bad-%d-%010d" % [name, OS.get_unix_time(), OS.get_ticks_usec() % 10000000000]
	if dir.file_exists(bad):
		return ""
	return folder + bad


# Removes set-aside files beyond the keep newest. Names of one length sort by
# time (unix times have ten digits until 2286).
static func _rh_trim_bad(dir: Directory, name: String, keep: int) -> void:
	var prefix := name + ".bad"
	var found := []
	if dir.list_dir_begin(true, true) != OK:
		return
	var next := dir.get_next()
	while next != "":
		if next.begins_with(prefix) and not dir.current_is_dir():
			found.append(next)
		next = dir.get_next()
	dir.list_dir_end()
	found.sort_custom(RhBadOrder.new(), "older")
	while found.size() > keep:
		dir.remove(found.pop_front())


# Oldest first: the plain .bad of earlier versions, then by the time in the
# name.
class RhBadOrder:
	func older(a: String, b: String) -> bool:
		if a.length() != b.length():
			return a.length() < b.length()
		return a < b
