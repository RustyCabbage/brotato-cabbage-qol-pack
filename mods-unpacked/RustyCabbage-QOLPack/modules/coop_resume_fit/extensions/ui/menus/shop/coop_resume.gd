extends "res://ui/menus/shop/coop_resume.gd"

# coop_resume_fit: the co-op Continue screen (one player's gear at a time)
# shows weapons in 3 columns and, with up to 10 weapons in 2-player co-op
# (fewer with more players), one row, so a 4th weapon needs a scroll while the
# panel has room for a second row. The game sizes it with the co-op shop's
# per-player numbers (player_gear_container.gd _resize_weapons_container).
# This gives the weapons 2 rows and, past 6 weapons, more columns taken
# from the items, which keep at least CRS_MIN_ITEM_COLUMNS.

const CRS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CRS_KEY := "coop_resume_fit"
const CRS_ROWS := 2
const CRS_MIN_WEAPON_COLUMNS := 3
const CRS_TOTAL_COLUMNS := 10  # 7 item + 3 weapon columns fill the panel
const CRS_MIN_ITEM_COLUMNS := 5

var _crs_items_default := -1


# Runs after the game's own _ready (Godot 3 calls both). The game connected
# the gear container to the weapons' elements_changed first, so this
# handler runs after the one that puts the game's sizes back.
func _ready() -> void:
	if not CRS_SWITCHES.qsw_on(CRS_KEY):
		return
	var weapons = crs_weapons()
	if weapons != null and not weapons.is_connected("elements_changed", self, "crs_apply"):
		weapons.connect("elements_changed", self, "crs_apply")
	crs_apply()


func _update_player_index(player_index: int) -> void:
	._update_player_index(player_index)
	crs_apply()


func crs_weapons():
	if not is_instance_valid(_player_gear_container):
		return null
	var weapons = _player_gear_container.get("weapons_container")
	return weapons if is_instance_valid(weapons) else null


func crs_apply() -> void:
	var weapons = crs_weapons()
	if weapons == null:
		return
	var items = _player_gear_container.get("items_container")
	if not is_instance_valid(items):
		return
	if _crs_items_default < 0:
		_crs_items_default = items.reserve_column_count
	if not CRS_SWITCHES.qsw_on(CRS_KEY):
		return
	var count: int = weapons.get_element_count()
	var max_columns := CRS_TOTAL_COLUMNS - CRS_MIN_ITEM_COLUMNS
	var columns := int(ceil(float(count) / CRS_ROWS))
	columns = int(clamp(columns, CRS_MIN_WEAPON_COLUMNS, max_columns))
	weapons.reserve_row_count = CRS_ROWS
	weapons.reserve_column_count = columns
	items.reserve_column_count = int(min(_crs_items_default, CRS_TOTAL_COLUMNS - columns))
