extends "res://main.gd"

# wave_damage_bonus: during a wave, beside each player's HUD life bar, the
# player's temporary % Damage and Attack Speed (TempStats, cleared each wave),
# each with the game's stat icon, e.g. "<dmg> +35%  <as> +12%". Masochist gains
# +5% Damage per hit (temp_stats_on_hit), Wisdom +5% Damage every 5 s and
# Crystal +1% Attack Speed per second, lost on hit (temp_stats_per_interval);
# Triangle of Power, Scythe IV, on-dodge, moving/still and other temporary
# effects feed the same pools, so each figure is all of them. A stat shows
# while its value is not 0, or the player has a per-hit, per-dodge or
# per-interval source for it (so Masochist sees +0% at wave start). Left
# corners: right of the bar; right corners (co-op): left of it. Text at the
# counters' row size (wave_damage_counter_text_size), never larger than the
# life label's; the box fades near a player like the counter panels
# (bonus_box.gd).

const WDB_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WDB_TIMER_NAME := "WdbRefresh"
const WDB_NODE_NAME := "QolWaveDamageBonus"
const WDB_REFRESH_SECONDS := 0.25
const WDB_GAP := 12.0
const WDB_STAT_GAP := 18
const WDB_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const WDB_TEXT_SIZE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/text_size.gd")
const WDB_BOX := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_bonus/bonus_box.gd")
# Outlined like the HUD counters, so it reads on light ground (mockup B).
const WDB_FONT_PATH := "res://resources/fonts/actual/base/font_35_outline.tres"
# Entry node names, in display order; wdb_stats() gives their stat hashes.
const WDB_ENTRIES := ["Damage", "AttackSpeed"]


# The refresh timer and the boxes exist only while the switch is on: the wave
# listens for switch changes (shared/switches.gd) and adds or frees them at
# once.
func _on_EntitySpawner_players_spawned(players: Array) -> void:
	._on_EntitySpawner_players_spawned(players)
	WDB_SWITCHES.qsw_listen(self)
	wdb_sync()


# A switch or option changed: the boxes are made again at the next refresh,
# so a new Text size applies at once.
func wdb_qsw_changed() -> void:
	wdb_free_boxes()
	wdb_sync()


func wdb_sync() -> void:
	var timer = get_node_or_null(WDB_TIMER_NAME)
	if WDB_SWITCHES.qsw_on("wave_damage_bonus"):
		if timer == null:
			timer = Timer.new()
			timer.name = WDB_TIMER_NAME
			timer.wait_time = WDB_REFRESH_SECONDS
			timer.autostart = true
			var wdb_err = timer.connect("timeout", self, "wdb_refresh_all")
			add_child(timer)
		wdb_refresh_all()
		return
	if timer != null:
		timer.stop()
		remove_child(timer)  # qol-own-node
		timer.queue_free()
	wdb_free_boxes()


func wdb_free_boxes() -> void:
	for ui in _players_ui:
		if ui == null or ui.life_bar == null or not is_instance_valid(ui.life_bar):
			continue
		var box = ui.life_bar.get_node_or_null(WDB_NODE_NAME)
		if box != null:
			ui.life_bar.remove_child(box)  # qol-own-node
			box.queue_free()


func wdb_refresh_all() -> void:
	for i in _players_ui.size():
		wdb_apply(i)


func wdb_stats() -> Array:
	return [Keys.stat_percent_damage_hash, Keys.stat_attack_speed_hash]


# The wave's temporary value of a stat for a player, as the game applies it.
func wdb_value(player_index: int, stat_hash: int = Keys.stat_percent_damage_hash) -> int:
	return int(round(TempStats.get_stat(stat_hash, player_index)))


# True when the player holds an effect that adds this stat temporarily during
# the wave: per hit (Masochist), per dodge, or per interval (Wisdom, Crystal).
func wdb_has_source(player_index: int, stat_hash: int = Keys.stat_percent_damage_hash) -> bool:
	for key in [Keys.temp_stats_on_hit_hash, Keys.temp_stats_on_dodge_hash, Keys.temp_stats_per_interval_hash]:
		var effects = RunData.get_player_effect(key, player_index)
		if not effects is Array:
			continue
		for effect in effects:
			if effect is Array and effect.size() > 1 and effect[0] == stat_hash:
				return true
	return false


func wdb_format(value: int) -> String:
	if value < 0:
		return "%d%%" % value
	return "+%d%%" % value


func wdb_apply(player_index: int) -> void:
	if player_index < 0 or player_index >= _players_ui.size():
		return
	var ui = _players_ui[player_index]
	if ui == null or ui.life_bar == null or not is_instance_valid(ui.life_bar):
		return
	var bar: Control = ui.life_bar
	var box = bar.get_node_or_null(WDB_NODE_NAME)
	var on: bool = WDB_SWITCHES.qsw_on("wave_damage_bonus")
	var stats := wdb_stats()
	var shown := 0
	var texts := []
	for i in stats.size():
		var value := wdb_value(player_index, stats[i])
		if on and (value != 0 or wdb_has_source(player_index, stats[i])):
			texts.append(wdb_format(value))
			shown += 1
		else:
			texts.append("")
	if shown == 0:
		if box != null:
			box.visible = false
		return
	if box == null:
		box = wdb_build(ui, player_index)
	for i in min(WDB_ENTRIES.size(), texts.size()):
		var entry = box.get_node_or_null(WDB_ENTRIES[i])
		if entry == null:
			continue
		var label: Label = entry.get_node("Label")
		if label.text != texts[i] and texts[i] != "":
			label.text = texts[i]
		entry.visible = texts[i] != ""
	box.visible = true
	wdb_place(ui, box)


func wdb_build(ui, player_index: int) -> HBoxContainer:
	var bar: Control = ui.life_bar
	var box: HBoxContainer = WDB_BOX.new()
	box.name = WDB_NODE_NAME
	box.wdb_corner = get_node_or_null("%%LifeContainerP%s" % str(player_index + 1))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_constant_override("separation", WDB_STAT_GAP)
	var font: Font = wdb_font(ui)
	var height: float = max(24.0, bar.rect_size.y)
	if font != null:
		height = min(height, font.get_height())
	var stats := wdb_stats()
	for i in min(WDB_ENTRIES.size(), stats.size()):
		var entry := HBoxContainer.new()
		entry.name = WDB_ENTRIES[i]
		entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry.add_constant_override("separation", 6)
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.texture = ItemService.get_stat_icon(stats[i])
		icon.expand = true
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.rect_min_size = Vector2(height * 0.9, height * 0.9)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry.add_child(icon)
		var label := Label.new()
		label.name = "Label"
		label.valign = Label.VALIGN_CENTER
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if font != null:
			label.add_font_override("font", font)
		label.add_color_override("font_color", WDB_PALETTE.QPL_BAD)
		entry.add_child(label)
		box.add_child(entry)
	bar.add_child(box)
	return box


# The counters' row font size (Text size option), at most the life label's.
func wdb_font(ui) -> Font:
	var life_font = null
	if ui.life_label != null and is_instance_valid(ui.life_label):
		life_font = ui.life_label.get_font("font")
	var base = load(WDB_FONT_PATH)
	if not base is DynamicFont:
		return life_font
	var font: DynamicFont = base.duplicate()
	var size: int = int(WDB_TEXT_SIZE.wdc_sizes().row)
	if life_font is DynamicFont:
		size = int(min(size, life_font.size))
	font.size = size
	return font


# Right of the bar in a left corner, left of it in a right corner, centred on
# the bar's height. The bar's own corner follows hud_container's flags.
func wdb_place(ui, box: Control) -> void:
	var bar: Control = ui.life_bar
	var box_size: Vector2 = box.get_combined_minimum_size()
	box.rect_size = box_size
	var right_corner: bool = (
		ui.hud_container != null
		and ui.hud_container.size_flags_horizontal == Control.SIZE_SHRINK_END
	)
	var x: float = bar.rect_size.x + WDB_GAP
	if right_corner:
		x = -box_size.x - WDB_GAP
	box.rect_position = Vector2(x, (bar.rect_size.y - box_size.y) / 2.0)
