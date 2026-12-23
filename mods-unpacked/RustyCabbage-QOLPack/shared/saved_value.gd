extends Reference

# Readers for values the pack saved earlier: in the run save
# (RunData.tracked_item_effects), in user://qol_run_history.json, or in the
# user config. Data written by another version of the pack, or edited by
# hand, can hold any type there; a value of the wrong type reads as the
# fallback instead of stopping the script. Well-formed values read as before.


# A number as an int: ints and floats (JSON numbers come back as floats), and
# strings that hold a number; anything else is the fallback.
static func qsv_int(value, fallback := 0) -> int:
	if qsv_is_num(value):
		return int(value)
	if typeof(value) == TYPE_STRING and value.is_valid_float():
		return int(float(value))
	return fallback


# True for an int or a float (JSON numbers come back as floats).
static func qsv_is_num(value) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_REAL


static func qsv_array(value) -> Array:
	return value if value is Array else []


static func qsv_dict(value) -> Dictionary:
	return value if value is Dictionary else {}
