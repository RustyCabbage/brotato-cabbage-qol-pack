extends ScrollContainer

# wave_breakdown_tab: a scroll list of every source of this wave's damage,
# healing and materials for one player, as the counters last counted them
# (wave_breakdown.gd): per kind, the total line, then each source with its
# icon on its rarity colour, its amount and share. Refreshed twice a second
# while shown, rebuilt only when a figure changed. Used by the stats panel's
# wave tab and by the co-op wave page after the stats. With wbt_run set, it
# lists the whole run's figures so far instead (wave_breakdown.gd
# wdc_run_read): the run tab and the co-op run page. A run total that misses
# part of the run (a wave not counted) ends in "(partial)". Every place that
# shows these lists asks wbt_counters_on() whether there is anything to list.

const WBT_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const WBT_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
# mutation_tracker's log (shared, so a build without the module still loads).
const WBT_MUTATION_LOG := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/mutation_log.gd")
const WBT_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const WBT_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const WBT_QCP := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/counter_panel.gd")
const WBT_OVERKILL := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/overkill.gd")
# wave_stats_gained's rows (shared, as the mutation log).
const WBT_GAINS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/stats_gained.gd")
const WBT_GAINS_TEXT := "wave_breakdown_tab.stats_gained"
const WBT_SCROLL_GUARD := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/scroll_guard.gd")
const WBT_MATERIALS := preload(
	"res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_material_counter/material_panel.gd"
)
const WBT_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/wave_breakdown.gd")
const WBT_ROW_FONT := preload("res://resources/fonts/actual/base/font_22.tres")
const WBT_TOTAL_FONT := preload("res://resources/fonts/actual/base/font_26.tres")
const WBT_ICON := 32.0
const WBT_MATERIAL_ICON := "res://items/materials/material_ui.png"
const WBT_TIER_ALPHA := 0.6
const WBT_REFRESH_S := 0.5
# Pixels a second for co-op stick and D-pad scrolling (the game's item
# description scrolls at the same speed).
const WBT_SCROLL_SPEED := 600.0
# Pixels per mouse wheel step (the game's item description uses the same).
const WBT_WHEEL_STEP := 70.0
# The fixes whose rows the lists show.
const WBT_SOURCES := [
	"wave_damage_counter", "wave_heal_counter", "wave_material_counter", "mutation_tracker", "wave_stats_gained"
]
# After a run total that misses part of the run.
const WBT_PARTIAL_TEXT := "wave_breakdown_tab.partial"
const WBT_KINDS := [
	["damage", "damage", "DAMAGE_DEALT"],
	["heal", "healed", "HEALTH_RECOVERED"],
	["material", "gained", "MATERIALS_GAINED"],
]

var wbt_player_index := 0
# When set, the player index is read from its player_index (a co-op column).
var wbt_index_from: Object = null
var wbt_rows_focusable := true
# The whole run's figures instead of this wave's.
var wbt_run := false
var wbt_list: VBoxContainer = null
# At the end of a run: the run figures no longer change, so they are read
# once. Mid-run they are read again at each refresh (the wave adds to them).
var wbt_final := false
var _wbt_wait := 0.0
var _wbt_shown_key := ""
# Run figures by "player:kind": [stamp, figures]. Read once when wbt_final;
# mid-run read again only when the saved figures changed (_wbt_run_stamp).
var _wbt_run_cache := {}


func wbt_setup(height: float) -> void:
	rect_min_size.y = height
	scroll_horizontal_enabled = false
	# Rows take focus, so a gamepad can move down a long list and it scrolls.
	follow_focus = wbt_rows_focusable
	pause_mode = PAUSE_MODE_PROCESS
	wbt_list = VBoxContainer.new()
	wbt_list.size_flags_horizontal = SIZE_EXPAND_FILL
	wbt_list.add_constant_override("separation", 2)
	add_child(wbt_list)
	# Rows can wrap; the guard stops a bar that shows and hides forever.
	WBT_SCROLL_GUARD.qsg_guard(self)
	wbt_refresh()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		set_process(false)
		return
	if wbt_list == null:
		return
	if not wbt_rows_focusable:
		_wbt_scroll_by_input(delta)
	_wbt_wait -= delta
	if _wbt_wait > 0.0:
		return
	_wbt_wait = WBT_REFRESH_S
	wbt_refresh()


# While hidden, _process stops (a wave keeps many of these hidden); the
# visibility change that shows this node again starts it.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_ENTER_TREE:
		set_process(is_visible_in_tree())


# The mouse wheel over the list scrolls it. Taken here, before the GUI gets
# the event: in the shop another control took the wheel first, so the list
# never moved (seen in solo and co-op).
func _input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed or not is_visible_in_tree():
		return
	# The game's bug report box, open over the pause menu, takes the wheel.
	if BugReporter.visible:
		return
	var direction := 0.0
	if event.button_index == BUTTON_WHEEL_UP:
		direction = -1.0
	elif event.button_index == BUTTON_WHEEL_DOWN:
		direction = 1.0
	else:
		return
	var bar: VScrollBar = get_v_scrollbar()
	if bar.max_value <= rect_size.y:
		return
	var local: InputEvent = make_input_local(event)
	if not Rect2(Vector2.ZERO, rect_size).has_point(local.position):
		return
	var factor: float = event.factor if event.factor > 0.0 else 1.0
	scroll_vertical += int(round(direction * factor * WBT_WHEEL_STEP))
	get_tree().set_input_as_handled()


# Co-op rows take no focus, so a player scrolls the list with the right stick,
# and with up and down (D-pad, left stick, arrow keys) while their focus
# emulator has no focused control (the end-of-run screen clears it on pages
# after the stats, and the emulator then ignores up and down itself).
func _wbt_scroll_by_input(delta: float) -> void:
	if not RunData.is_coop_run:
		return
	var index := wbt_player_index
	if is_instance_valid(wbt_index_from) and wbt_index_from.get("player_index") is int:
		index = wbt_index_from.player_index
	if index < 0 or index >= RunData.get_player_count():
		return
	var amount: float = Utils.get_player_rjoy_vector(index).y
	var device: int = CoopService.get_remapped_player_device(index)
	if device >= 0 and _wbt_focus_free(index):
		var down := "ui_down_%d" % device
		var up := "ui_up_%d" % device
		if InputMap.has_action(down) and InputMap.has_action(up):
			amount += Input.get_action_strength(down) - Input.get_action_strength(up)
	amount = clamp(amount, -1.0, 1.0)
	if abs(amount) > 0.01:
		scroll_vertical += int(round(amount * WBT_SCROLL_SPEED * delta))


func _wbt_focus_free(index: int) -> bool:
	# The end-of-wave column keeps its own emulator; others use the scene's.
	var emulator = null
	if is_instance_valid(wbt_index_from):
		emulator = wbt_index_from.get("focus_emulator")
	if not is_instance_valid(emulator):
		emulator = Utils.get_focus_emulator(index)
	if not is_instance_valid(emulator):
		return true
	# The emulator still moves a hidden focused control, so only a null one
	# leaves up and down to this list.
	return emulator.get("focused_control") == null


# True when the lists can show something: a damage, healing or materials
# counter, mutation_tracker or wave_stats_gained is on (live switches). The
# stats panel's tabs, the co-op pages and solo_wave_layout's tabs all ask it.
static func wbt_counters_on() -> bool:
	for key in WBT_SOURCES:
		if WBT_SWITCHES.qsw_on(key):
			return true
	return false


# The game's "Wave 7"; plain English when the key gives nothing usable.
static func wbt_wave_text(wave: int) -> String:
	var text: String = Text.text("WAVE", [str(wave)])
	if text == "" or text.find("WAVE") >= 0:
		return WBT_TXT.t("wave_breakdown_tab.wave") % wave
	return text


# The run tab's and page's name.
static func wbt_run_text() -> String:
	return WBT_TXT.t("wave_breakdown_tab.run")


func wbt_refresh() -> void:
	if wbt_list == null:
		return
	if is_instance_valid(wbt_index_from) and wbt_index_from.get("player_index") is int:
		if wbt_index_from.player_index >= 0:
			wbt_player_index = wbt_index_from.player_index
	var entries := []
	var shown_key := str(wbt_player_index)
	var mutations: Array = _wbt_mutations()
	shown_key += "|%s|m" % wbt_run
	for mutation in mutations:
		shown_key += ",%d:%s" % [mutation.wave, mutation.text]
	var gains: Array = _wbt_gains()
	shown_key += "|g"
	for gain in gains:
		shown_key += "," + gain.text
	# The overkill notes follow the Overkill picker.
	shown_key += "|ok%s%s" % [WBT_OVERKILL.wok_on(), WBT_OVERKILL.wok_per_row()]
	for kind in WBT_KINDS:
		var entry = _wbt_run_entry(kind[0]) if wbt_run else WBT_STORE.wdc_read(wbt_player_index, kind[0])
		entries.append(entry)
		if entry != null:
			shown_key += "|%d|%s" % [entry.total, str(entry.get("whole", true))]
			for source in entry.sources:
				shown_key += (
					",%s:%d:%d:%d"
					% [source.id, int(source[kind[1]]), source.count, int(source.get("overkill", 0))]
				)
	if shown_key == _wbt_shown_key and wbt_list.get_child_count() > 0:
		return
	_wbt_shown_key = shown_key
	WBT_SCROLL_GUARD.qsg_release_under(self)
	for child in wbt_list.get_children():
		wbt_list.remove_child(child)  # qol-own-node
		child.queue_free()
	var any := not mutations.empty()
	if any:
		_wbt_add_mutations(mutations)
	if not gains.empty():
		any = true
		_wbt_add_gains(gains)
	for k in WBT_KINDS.size():
		var kind: Array = WBT_KINDS[k]
		var entry = entries[k]
		if entry == null:
			continue
		any = true
		var total := Label.new()
		total.add_font_override("font", WBT_TOTAL_FONT)
		# Wraps instead of widening the panel ("Damage dealt this run: 12,345
		# (partial)" made the level-up panel 413 px wide, past the screen edge).
		total.autowrap = true
		total.text = Text.text(kind[2], [WBT_FIGURES.qfg_int(entry.total)])
		# wave_overkill: the damage past the kill, apart from the total.
		var ok_total := 0
		for source in entry.sources:
			ok_total += int(source.get("overkill", 0))
		var ok_note: String = WBT_OVERKILL.wok_total_text(int(entry.total), ok_total)
		# Run figures that miss part of the run (wave_breakdown.gd wdc_run_whole).
		if entry.get("whole", true) == false:
			total.text += " " + WBT_TXT.t(WBT_PARTIAL_TEXT)
		# Each kind's total in its colour (docs/modules.md "Counter colours").
		if kind[0] == "heal":
			total.add_color_override("font_color", WBT_PALETTE.QPL_GOOD)
		elif kind[0] == "material":
			total.add_color_override("font_color", WBT_PALETTE.QPL_GOLD)
		wbt_list.add_child(total)
		# The overkill note, gray, on its own line under the total (the total
		# wraps, so it cannot share a line with a second label).
		if ok_note != "":
			var ok_label := Label.new()
			ok_label.name = "OverkillNote"
			ok_label.add_font_override("font", WBT_TOTAL_FONT)
			ok_label.autowrap = true
			ok_label.text = ok_note
			ok_label.add_color_override("font_color", WBT_PALETTE.QPL_INFO_COLOR)
			wbt_list.add_child(ok_label)
		var rows: Array = entry.sources
		if kind[0] == "material":
			rows = WBT_MATERIALS.wmc_merge_weapons(rows, kind[1])
		for source in rows:
			wbt_list.add_child(_wbt_row(source, int(source[kind[1]]), int(entry.total)))
	if not any:
		var none := Label.new()
		none.add_font_override("font", WBT_ROW_FONT)
		none.autowrap = true
		none.text = (
			WBT_TXT.t("wave_breakdown_tab.nothing_this_run")
			if wbt_run
			else WBT_TXT.t("wave_breakdown_tab.nothing_this_wave")
		)
		wbt_list.add_child(none)


func _wbt_run_entry(kind: String):
	var key := "%d:%s" % [wbt_player_index, kind]
	# Overkill on or off changes which rows are listed.
	var stamp: String = ("" if wbt_final else _wbt_run_stamp(kind)) + str(WBT_OVERKILL.wok_on())
	var cached = _wbt_run_cache.get(key)
	if cached == null or cached[0] != stamp:
		cached = [stamp, WBT_STORE.wdc_run_read(wbt_player_index, kind)]
		_wbt_run_cache[key] = cached
	return cached[1]


# A cheap mark of the player's saved run figures of a kind: the number of
# wave entries, the last entry's wave, its source count and amounts. Reading
# the figures in full looks every source up in the game's lists.
func _wbt_run_stamp(kind: String) -> String:
	if wbt_player_index < 0 or wbt_player_index >= RunData.tracked_item_effects.size():
		return "none"
	var tracked: Dictionary = RunData.tracked_item_effects[wbt_player_index]
	var waves = tracked.get(Keys.generate_hash(WBT_STORE.WDC_RUN_PREFIX + kind))
	if not waves is Array or waves.empty():
		return "empty"
	var last = waves[waves.size() - 1]
	if not last is Array or last.size() != 2 or not last[1] is Array:
		return "odd%d" % waves.size()
	var sum := 0
	for figure in last[1]:
		if figure is Array and figure.size() >= 3:
			sum += int(figure[1]) * 31 + int(figure[2])
			# wave_overkill: a damage figure's overkill (4th element).
			if figure.size() >= 4:
				sum += int(figure[3]) * 17
	# The mark (which waves the figures cover) and the wave: the run figures
	# count as partial without a change to the last entry.
	var mark := ""
	for entry in waves:
		if entry is Array and entry.size() != 2:
			mark += str(entry)
	return "%d|%s|%d|%d|%s|%d" % [waves.size(), str(last[0]), last[1].size(), sum, mark, RunData.current_wave]


func _wbt_row(source: Dictionary, amount: int, total: int) -> Control:
	return wbt_source_row(source, amount, total, wbt_rows_focusable)


# One source's row: icon on its rarity colour, amount and share, then a note:
# wave_overkill's gray "\u2191N (X%)" on a damage row that has overkill
# (this wave's figures, or the run's), an ally's player mark ("P2" in
# their colour) on an ally's row, faded gray (run_history uses it for a saved
# run's breakdown too).
static func wbt_source_row(source: Dictionary, amount: int, total: int, focusable := true) -> Control:
	var row := HBoxContainer.new()
	row.focus_mode = Control.FOCUS_ALL if focusable else Control.FOCUS_NONE
	row.add_constant_override("separation", 8)
	var tier_bg := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(4)
	ItemService.change_inventory_element_stylebox_from_tier(style, source.tier, WBT_TIER_ALPHA)
	tier_bg.add_stylebox_override("panel", style)
	var icon := TextureRect.new()
	icon.expand = true
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.rect_min_size = Vector2(WBT_ICON, WBT_ICON)
	icon.texture = source.icon
	# The materials icon is grey; the game tints it green (gold_icon.gd).
	if source.icon != null and source.icon.resource_path == WBT_MATERIAL_ICON:
		icon.modulate = Utils.GOLD_COLOR
	tier_bg.add_child(icon)
	# A split life steal row (lifesteal_sources): the Life Steal badge.
	var badge: TextureRect = null
	if source.get("badge") != null:
		badge = TextureRect.new()
		badge.expand = true
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.rect_min_size = Vector2.ONE * WBT_ICON * 0.6
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.texture = source.badge
	var label := Label.new()
	label.name = "Figure"
	label.add_font_override("font", WBT_ROW_FONT)
	label.valign = Label.VALIGN_CENTER
	label.text = WBT_QCP.qcp_figure(amount, total, int(source.count), true)
	# A loss (materials a hit took): negative, red, no share.
	if amount < 0:
		label.modulate = WBT_PALETTE.QPL_BAD
	row.add_child(tier_bg)
	if badge != null:
		row.add_child(badge)
	row.add_child(label)
	var note := Label.new()
	note.name = "Note"
	note.add_font_override("font", WBT_ROW_FONT)
	note.valign = Label.VALIGN_CENTER
	if source.has("overkill"):
		note.text = WBT_OVERKILL.wok_row_text(amount, int(source.overkill))
		note.add_color_override("font_color", WBT_PALETTE.QPL_INFO_COLOR)
	# An ally's item (wave_material_counter): icon and figure faded gray, then
	# the holder's mark in their colour.
	if source.get("ally"):
		tier_bg.modulate = WBT_PALETTE.QPL_ALLY_FADE
		label.modulate = WBT_PALETTE.QPL_ALLY_FADE
		var owner_index: int = int(source.get("ally_of", -1))
		if owner_index >= 0:
			note.text = WBT_QCP.qcp_player_mark(owner_index)
			note.add_color_override("font_color", CoopService.get_player_color(owner_index))
	if note.text != "":
		row.add_child(note)
	else:
		note.free()
	return row


# wave_stats_gained's rows for this wave (the run's on the run tab), or none
# while it is off.
func _wbt_gains() -> Array:
	if not WBT_SWITCHES.qsw_on("wave_stats_gained"):
		return []
	return WBT_GAINS.wsg_read(wbt_player_index, wbt_run)


# A "Stats gained" heading, then a row per gain: the character's icon on its
# rarity colour and "+4 Engineering".
func _wbt_add_gains(gains: Array) -> void:
	var heading := Label.new()
	heading.add_font_override("font", WBT_TOTAL_FONT)
	heading.text = WBT_TXT.t(WBT_GAINS_TEXT)
	wbt_list.add_child(heading)
	for gain in gains:
		var row := HBoxContainer.new()
		row.focus_mode = FOCUS_ALL if wbt_rows_focusable else FOCUS_NONE
		row.add_constant_override("separation", 8)
		var tier_bg := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(4)
		ItemService.change_inventory_element_stylebox_from_tier(style, gain.tier, WBT_TIER_ALPHA)
		tier_bg.add_stylebox_override("panel", style)
		var icon := TextureRect.new()
		icon.expand = true
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.rect_min_size = Vector2(WBT_ICON, WBT_ICON)
		icon.texture = gain.icon
		tier_bg.add_child(icon)
		var label := Label.new()
		label.add_font_override("font", WBT_ROW_FONT)
		label.valign = Label.VALIGN_CENTER
		label.text = gain.text
		row.add_child(tier_bg)
		row.add_child(label)
		wbt_list.add_child(row)


# mutation_tracker's rows for this wave (the whole run on the run tab), or
# none while it is off.
func _wbt_mutations() -> Array:
	if not WBT_SWITCHES.qsw_on("mutation_tracker"):
		return []
	if not wbt_run:
		return WBT_MUTATION_LOG.mtk_read(wbt_player_index, false)
	# The run's do not change at the end of a run: read once there.
	if not wbt_final:
		return WBT_MUTATION_LOG.mtk_read(wbt_player_index, true)
	var key := "%d:mutations" % wbt_player_index
	if not _wbt_run_cache.has(key):
		_wbt_run_cache[key] = WBT_MUTATION_LOG.mtk_read(wbt_player_index, true)
	return _wbt_run_cache[key]


# A "Mutations" heading, then a row per mutation: the item's icon on its
# rarity colour and what changed, with the wave first on the run tab.
func _wbt_add_mutations(mutations: Array) -> void:
	var heading := Label.new()
	heading.add_font_override("font", WBT_TOTAL_FONT)
	heading.text = WBT_TXT.t("wave_breakdown_tab.mutations")
	heading.add_color_override("font_color", WBT_PALETTE.QPL_MUTATION)
	wbt_list.add_child(heading)
	for mutation in mutations:
		var row := HBoxContainer.new()
		row.focus_mode = FOCUS_ALL if wbt_rows_focusable else FOCUS_NONE
		row.add_constant_override("separation", 8)
		var tier_bg := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(4)
		ItemService.change_inventory_element_stylebox_from_tier(style, mutation.tier, WBT_TIER_ALPHA)
		tier_bg.add_stylebox_override("panel", style)
		tier_bg.size_flags_vertical = SIZE_SHRINK_CENTER
		var icon := TextureRect.new()
		icon.expand = true
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.rect_min_size = Vector2(WBT_ICON, WBT_ICON)
		icon.texture = mutation.icon
		tier_bg.add_child(icon)
		var label := RichTextLabel.new()
		label.bbcode_enabled = true
		label.fit_content_height = true
		label.scroll_active = false
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.size_flags_vertical = SIZE_SHRINK_CENTER
		label.add_font_override("normal_font", WBT_ROW_FONT)
		var text: String = mutation.text
		if wbt_run:
			text = "%s: %s" % [wbt_wave_text(mutation.wave), text]
		label.bbcode_text = text
		row.add_child(tier_bg)
		row.add_child(label)
		wbt_list.add_child(row)
