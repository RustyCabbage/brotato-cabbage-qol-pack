extends "res://main.gd"

# profile_lock_fix: clears leftover lock marks (unlock_owned.gd) before the
# screen builds its item grids: _enter_tree runs before any _ready.

const PLF_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const PLF_UNLOCK := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/profile_lock_fix/unlock_owned.gd")


func _enter_tree() -> void:
	if plf_applies():
		PLF_UNLOCK.plf_clear()


func plf_applies() -> bool:
	return PLF_SWITCHES.qsw_on("profile_lock_fix")
