extends Reference

# Notes the tooltip fixes append to the end of one effect line, kept in one
# fixed order whichever extension of item_description.gd runs first:
# dps_gain's DPS figure, armor_ehp's EHP figure, regen_gain's HP/s figure,
# then gray_useless_stats' source note (" (Meat Tenderizer)") last.
# A note is either a QPL_NOTE figure, a space then a colour tag opened right
# before "(" (" [color=QPL_NOTE](+0.5 DPS)[/color]"), or a QPL_SOURCE tag
# opened right before " (" ("[color=QPL_SOURCE] (Name +1 more)[/color]"), each
# running to the end of the text. Only these notes are taken: a QPL_NOTE one
# ending in " DPS)", " DPS, +N%)", " EHP)" or " HP/s)" (the units from
# shared/figures.gd qfg_dps..., which the notes are built from), or a QPL_SOURCE one, so
# a coloured part of the game's own text is never moved.

const QLN_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const QLN_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const QLN_DPS := 0
const QLN_EHP := 1
const QLN_HPS := 2
const QLN_SOURCE := 3


# Where the last note on the text starts, or -1 when it ends with none.
static func qln_last_note_start(text: String) -> int:
	if not text.ends_with(")[/color]"):
		return -1
	var at: int = text.find_last("[color=")
	if at < 0:
		return -1
	var close: int = text.find("]", at)
	if close < 0:
		return -1
	var colour: String = text.substr(at + 7, close - at - 7)
	if colour == QLN_PALETTE.QPL_SOURCE and text.substr(close + 1, 2) == " (":
		return at
	if colour != QLN_PALETTE.QPL_NOTE or text.substr(close + 1, 1) != "(" or at == 0 or text.substr(at - 1, 1) != " ":
		return -1
	if qln_rank(text.substr(at)) == QLN_SOURCE:
		return -1
	return at - 1


# Where the first of the trailing notes starts (all notes at the end, not
# only the last), or -1 when the text ends with none.
static func qln_notes_start(text: String) -> int:
	var cut := -1
	var head := text
	while true:
		var at: int = qln_last_note_start(head)
		if at < 0:
			break
		cut = at
		head = head.left(at)
	return cut


# [text before the notes, [notes in their order]].
static func qln_split(text: String) -> Array:
	var notes := []
	var head := text
	while true:
		var at: int = qln_last_note_start(head)
		if at < 0:
			break
		notes.push_front(head.substr(at))
		head = head.left(at)
	return [head, notes]


# A note's place in the order, by its text (an unknown one goes last).
static func qln_rank(note: String) -> int:
	if qln_has_unit(note, QLN_FIGURES.qfg_dps()) or note.find(" " + QLN_FIGURES.qfg_dps() + ", ") >= 0:
		return QLN_DPS
	if qln_has_unit(note, QLN_FIGURES.qfg_ehp()):
		return QLN_EHP
	if qln_has_unit(note, QLN_FIGURES.qfg_hps()):
		return QLN_HPS
	return QLN_SOURCE


# True when the note ends with " <unit>)", the shape qfg_note builds.
static func qln_has_unit(note: String, unit: String) -> bool:
	return note.ends_with(" " + unit + ")[/color]")


# The text with note (its leading space or colour tag included) put among the
# trailing notes at its place in the order: after every note of the same or
# an earlier place, before the rest.
static func qln_insert(text: String, note: String) -> String:
	var parts: Array = qln_split(text)
	var rank: int = qln_rank(note)
	var out: String = parts[0]
	var placed := false
	for other in parts[1]:
		if not placed and qln_rank(other) > rank:
			out += note
			placed = true
		out += other
	if not placed:
		out += note
	return out
