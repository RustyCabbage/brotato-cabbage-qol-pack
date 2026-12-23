extends Reference

# Player-facing text of the pack, read from text/en.txt (the one place to
# change a wording). A script preloads this file and asks t("section.key").
# The file is read once, on the first call, and kept as one dictionary on
# Engine, so a lookup is one meta read and one dictionary read.
#
# File format, one entry per line:
#   [section]           starts a section (a fix's key, or "shared")
#   key = text          the entry section.key; text runs to the line end
#   key = " text "      quotes keep spaces at the start or end
#   # ...               a comment; blank lines are skipped
# In the text, \n is a line break. Format codes (%s, %d, %+d, %.1f, %%) are
# filled in by the code in order, so a reworded line keeps each of them.
# A key missing from the file reads as the key itself; a line with format
# codes then fails to format, so scripts/check.py keeps code and file in step
# (every key the code names exists, and format codes match the values).
# A name ending in _one is the line for a count of exactly 1.

const QT_PATH := "res://mods-unpacked/RustyCabbage-QOLPack/text/en.txt"
const QT_META := "qol_text"


static func t(key: String) -> String:
	var table: Dictionary = Engine.get_meta(QT_META) if Engine.has_meta(QT_META) else qt_load()
	return table.get(key, key)


static func qt_load() -> Dictionary:
	var table := {}
	var file := File.new()
	if file.open(QT_PATH, File.READ) != OK:
		push_warning("QOL Pack: cannot read %s; text shows as keys" % QT_PATH)
	else:
		table = qt_parse(file.get_as_text())
		file.close()
	Engine.set_meta(QT_META, table)
	return table


static func qt_parse(source: String) -> Dictionary:
	var table := {}
	var section := ""
	for raw in source.split("\n"):
		var line: String = raw.strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var cut := line.find(" = ")
		if cut < 0:
			if line.begins_with("[") and line.ends_with("]"):
				section = line.substr(1, line.length() - 2).strip_edges()
			continue
		var value: String = line.substr(cut + 3)
		if value.length() >= 2 and value.begins_with('"') and value.ends_with('"'):
			value = value.substr(1, value.length() - 2)
		table[section + "." + line.substr(0, cut).strip_edges()] = value.replace("\\n", "\n")
	return table
