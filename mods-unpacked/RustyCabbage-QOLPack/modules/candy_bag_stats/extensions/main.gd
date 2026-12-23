extends "res://main.gd"

# candy_bag_stats: notes which stats Candy Bag rolls at the start of the wave
# (candy_log.gd). The game rolls them in its _ready; Godot runs _enter_tree
# before and this script's _ready after it, so stat_added is heard only for
# that window.

const CBS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CBS_LOG := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/candy_bag_stats/candy_log.gd")

# Per player: the Candy Bag count when listening began, gains kept, and the
# gain waiting for the count to rise (null when none).
var _cbs_start_counts := []
var _cbs_kept := []
var _cbs_pending := []


func _enter_tree() -> void:
	if not CBS_SWITCHES.qsw_on("candy_bag_stats"):
		return
	_cbs_start_counts = []
	_cbs_kept = []
	_cbs_pending = []
	for player_index in RunData.get_player_count():
		_cbs_start_counts.append(CBS_LOG.cbs_count(player_index))
		_cbs_kept.append(0)
		_cbs_pending.append(null)
	if not RunData.is_connected("stat_added", self, "cbs_on_stat_added"):
		if RunData.connect("stat_added", self, "cbs_on_stat_added") != OK:
			return


func _ready() -> void:
	if not RunData.is_connected("stat_added", self, "cbs_on_stat_added"):
		return
	cbs_stop()
	for player_index in _cbs_pending.size():
		cbs_keep_pending(player_index)


func _exit_tree() -> void:
	cbs_stop()


func cbs_stop() -> void:
	if RunData.is_connected("stat_added", self, "cbs_on_stat_added"):
		RunData.disconnect("stat_added", self, "cbs_on_stat_added")


# The game adds a Candy Bag stat (+1 to a primary stat), then raises its
# Candy Bag count. Each +1 heard replaces the pending one; the pending gain is
# kept once the count has risen past the gains kept so far. So a stray +1
# before a roll, or one added by a listener connected before this one (heard
# first), is replaced by the roll's own; a +1 after the last roll is never
# kept (no rise follows). A +1 added in reaction by a listener connected after
# this one would be kept in place of the roll's stat; none is known.
func cbs_on_stat_added(stat_hash, value, _db_mod, player_index) -> void:
	if not player_index is int or player_index < 0 or player_index >= _cbs_pending.size():
		return
	cbs_keep_pending(player_index)
	if not CBS_SWITCHES.qsw_on("candy_bag_stats"):
		return
	if value != 1 or not stat_hash is int or not stat_hash in RunData.primary_stats_list:
		return
	_cbs_pending[player_index] = stat_hash


func cbs_keep_pending(player_index: int) -> void:
	if typeof(_cbs_pending[player_index]) == TYPE_NIL:
		return
	if CBS_LOG.cbs_count(player_index) <= _cbs_start_counts[player_index] + _cbs_kept[player_index]:
		return
	_cbs_kept[player_index] += 1
	CBS_LOG.cbs_add(player_index, _cbs_pending[player_index], RunData.current_wave)
	_cbs_pending[player_index] = null
