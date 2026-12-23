extends "res://main.gd"

# xp_bonus: follows each player's XP (RunData xp_added) and credits what it
# rose by to the XP Gain sources (xp_bonus_math.gd). The signal comes once
# with the new XP, then once after each level-up with the XP left over, so a
# drop is a level-up and only rises count.

const XPB_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const XPB_MATH := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/xp_bonus/xp_bonus_math.gd")

# Player index -> XP at the last signal.
var _xpb_last := {}


func _ready() -> void:
	if not XPB_SWITCHES.qsw_on("xp_bonus"):
		return
	for player_index in RunData.get_player_count():
		_xpb_last[player_index] = float(RunData.players_data[player_index].current_xp)
	if not RunData.is_connected("xp_added", self, "xpb_on_xp_added"):
		var err = RunData.connect("xp_added", self, "xpb_on_xp_added")
		if err != OK:
			push_warning("xp_bonus: xp_added not connected")


func xpb_on_xp_added(current_xp, _max_xp, player_index) -> void:
	var last = _xpb_last.get(player_index, null)
	_xpb_last[player_index] = float(current_xp)
	if last == null or not XPB_SWITCHES.qsw_on("xp_bonus"):
		return
	var gained: float = float(current_xp) - float(last)
	if gained > 0.0:
		XPB_MATH.xpb_credit(int(player_index), gained)
