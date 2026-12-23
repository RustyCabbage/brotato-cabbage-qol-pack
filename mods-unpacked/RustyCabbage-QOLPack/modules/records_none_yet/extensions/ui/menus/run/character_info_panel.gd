extends "res://ui/menus/run/character_info_panel.gd"

# records_none_yet: character selection's Records panel shows the game's raw
# "NOT_SET" key for a character with no win in the selected zone (1.2.0.6:
# set_element finds no difficulty for value -1 and returns after writing
# "NOT_SET", a key with no translation). reset_all has already written the
# intended "Max difficulty beaten" / "None yet", so this puts the title back.

const RNY_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")


func set_element(character_id: int) -> void:
	.set_element(character_id)
	if not RNY_SWITCHES.qsw_on("records_none_yet"):
		return
	rny_fix_title()


# Swaps the raw key for the game's own title; leaves any real record alone.
func rny_fix_title() -> void:
	if _max_diff_title == null or _max_diff_value == null:
		return
	if _max_diff_title.text != "NOT_SET":
		return
	_max_diff_title.text = "MAX_DIFFICULTY_BEATEN"
	_max_diff_value.text = "NO_RECORDS_YET"
