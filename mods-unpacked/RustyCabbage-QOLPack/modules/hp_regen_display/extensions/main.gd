extends "res://main.gd"

# hp_regen_display: during a wave, each player's HUD life label shows the HP
# regenerated per second after the HP figure, e.g. "23 / 30  (+0.4/s)", while
# the rate is positive and HP is below max (at full HP regeneration heals
# nothing). The 0.5 s refresh adds the figure back once HP drops. Rate as player.gd computes it: one tick of
# _hp_regen_val (times the hp_regen_bonus multiplier while below its health
# threshold) every RunData.get_hp_regeneration_timer(stat) seconds; with the
# torture effect, that many HP every second; 0 under no_heal (heal() refuses).
# No figure once the wave ends: player._clean_up stops the regeneration timer.
# The refresh timer exists only while the switch is on: the wave listens for
# switch changes (shared/switches.gd) and adds it, or frees it and takes the
# figures off, at once.

const HRD_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const HRD_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const HRD_TIMER_NAME := "HrdRegenRefresh"
const HRD_REFRESH_SECONDS := 0.5
const HRD_MARK := "/s)"


func _on_EntitySpawner_players_spawned(players: Array) -> void:
	._on_EntitySpawner_players_spawned(players)
	HRD_SWITCHES.qsw_listen(self)
	hrd_sync()


func hrd_qsw_changed() -> void:
	hrd_sync()


# The timer while the switch is on; off: the timer goes and each label gets
# the game's own text back (hrd_apply without the switch).
func hrd_sync() -> void:
	var timer = get_node_or_null(HRD_TIMER_NAME)
	if HRD_SWITCHES.qsw_on("hp_regen_display") and not _cleaning_up:
		hrd_add_timer()
	elif timer != null:
		timer.stop()
		remove_child(timer)  # qol-own-node
		timer.queue_free()
	hrd_refresh_all()


func _on_player_health_updated(player: Player, current_val: int, max_val: int) -> void:
	._on_player_health_updated(player, current_val, max_val)
	if not HRD_SWITCHES.qsw_on("hp_regen_display"):
		return
	if is_instance_valid(player):
		hrd_apply(player.player_index)


func hrd_add_timer() -> void:
	if has_node(HRD_TIMER_NAME):
		return
	var timer := Timer.new()
	timer.name = HRD_TIMER_NAME
	timer.wait_time = HRD_REFRESH_SECONDS
	timer.autostart = true
	add_child(timer)
	var hrd_err = timer.connect("timeout", self, "hrd_refresh_all")


func hrd_refresh_all() -> void:
	for i in _players_ui.size():
		hrd_apply(i)


# Rewrites the label only when its suffix is missing or out of date.
func hrd_apply(player_index: int) -> void:
	if player_index < 0 or player_index >= _players.size() or player_index >= _players_ui.size():
		return
	var player = _players[player_index]
	var ui = _players_ui[player_index]
	if not is_instance_valid(player) or ui == null:
		return
	var label = ui.life_label
	if label == null or not is_instance_valid(label):
		return
	if RunData.get_player_effect(Keys.die_in_one_hit_hash, player_index) == 1:
		return
	var suffix := ""
	# Off (switched while the wave runs) or the wave is ending (no regeneration
	# then): no suffix, so the game's own text comes back.
	if (
		HRD_SWITCHES.qsw_on("hp_regen_display")
		and not player.dead
		and not player.cleaning_up
		and not _cleaning_up
		and player.current_stats.health < player.max_stats.health
	):
		suffix = hrd_format(hrd_rate(player))
	var text: String = label.text
	if suffix == "":
		if text.find(HRD_MARK) == -1:
			return
	elif text.ends_with(suffix):
		return
	ui.update_life_label(player)
	label.text += suffix


# HP regenerated per second by the player's regeneration timer; 0 when none.
func hrd_rate(player) -> float:
	var idx: int = player.player_index
	# player.heal() returns 0 under no_heal (Golem) before torture is read.
	if RunData.get_player_effect_bool(Keys.no_heal_hash, idx):
		return 0.0
	var torture = RunData.get_player_effect(Keys.torture_hash, idx)
	if torture > 0:
		return float(torture)
	var stat := int(Utils.get_stat(Keys.stat_hp_regeneration_hash, idx))
	if stat <= 0:
		return 0.0
	var per_tick := float(player._hp_regen_val)
	var bonus = RunData.get_player_effect(Keys.hp_regen_bonus_hash, idx)
	if bonus is Array:
		var multiplier := 0.0
		for effect in bonus:
			if player.current_stats.health < player.max_stats.health * (effect[1] / 100.0):
				multiplier += effect[0]
		per_tick *= 1.0 + multiplier
	return per_tick / RunData.get_hp_regeneration_timer(stat)


# "  (+0.4/s)": one decimal, two below 0.1, no trailing zeros ("(+1/s)").
func hrd_format(rate: float) -> String:
	if rate <= 0.0:
		return ""
	# A rate that prints as 0 (below 0.005) shows nothing, as regen_gain.
	var change: String = HRD_FIGURES.qfg_small_change(rate)
	if change == "":
		return ""
	return "  (" + change + "/s)"
