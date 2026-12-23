extends VBoxContainer

# wave_material_counter: one player's materials gained this wave, as a total
# line and the sources with their icons, items on their rarity colour. Reads
# the gains the main.gd extension sorts by what was running when the gold
# changed (wmc_gains: picked-up materials, Harvesting, anything else), and
# splits out the items whose tooltip counts "Materials gained": Metal
# Detector and Lootworm from the pickups by the part they doubled (main.gd's
# wmc_bonus; an ally's as its own faded gray row with the holder's mark, "P2"
# in their colour), Bag, Piggy Bank, Hunting Trophy,
# Flare, Black Flag, Recycling Machine from the rest) by how much their figure
# grew since the wave started, and weapons whose tooltip counts it (Thief
# Dagger) by their figure this wave. Copies of one item share a row. Refreshed a few
# times a second. Sizes come from the wave_damage_counter_text_size option.
# Materials a hit took (main.gd's wmc_losses: Droid, Failsafe Core) follow as
# negative rows, last, in red and without a share; the total counts gains only.
# The same panel shows on the end-of-wave screen (main.gd). Rows, order in
# the corner and "+N more": shared/counter_panel.gd. The panel follows its
# switch and the Text size option at once (wmc_qsw_changed).

const WMC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WMC_FONT := preload("res://resources/fonts/actual/base/font_35_outline.tres")
const WMC_TEXT_SIZE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/text_size.gd")
const WMC_REFRESH_S := 0.25
const WMC_END := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/end_breakdown.gd")
const WMC_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/wave_breakdown.gd")
const WMC_FADE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/counter_fade.gd")
const WMC_QCP := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/counter_panel.gd")
const WMC_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const WMC_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
# Rows made at setup; a HUD panel adds one for each further source.
const WMC_MAX_ROWS := 4
# Gains without an item: pickups, Harvesting, anything else.
const WMC_KIND_ICONS := {
	"pickup": preload("res://items/materials/material_ui.png"),
	"harvesting": preload("res://items/stats/harvesting.png"),
	"other": preload("res://items/materials/material_bag.png"),
}
const WMC_TRACKING_TEXT := "MATERIALS_GAINED"
const WMC_OPTIONS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/options.gd")
const WMC_WEAPONS_OPTION := "wave_material_counter_weapons"
# Items that double a material pickup, counted by main.gd per pickup (the rest
# by how much their figure grew).
const WMC_PICKUP_ITEMS := ["item_metal_detector", "item_lootworm"]

# Source count at the last refresh, read by shared/hud_fit.gd.
var qhf_want := 0
var wmc_player_index := 0
var wmc_total := 0
# Each row's share of the total, as "(42%)".
var wmc_show_share := true

var _wmc_main = null
var _wmc_left := true
var _wmc_wait := 0.0
var _wmc_total_label: Label = null
var _wmc_rows := []
var _wmc_row_font: DynamicFont = null
var _wmc_icon_size := 40.0
var _wmc_grid: GridContainer = null
# Solo end-of-wave strip: the total and the rows on one line, then "+N more".
var _wmc_strip := false
# HUD panel that fades while a player is near it (shared/counter_fade.gd).
var _wmc_fade := false
# True while the switch is off (wmc_qsw_changed): hidden, not refreshed.
var _wmc_off := false
# True once this panel marked the run figures partial for a switch change.
var _wmc_off_marked := false
var _wmc_more: Label = null
var _wmc_total_font: DynamicFont = null
# The last gains read while the wave's main scene existed.
var _wmc_gains := {}
var _wmc_bonus := {}
var _wmc_losses := {}
var _wmc_tracked_at_start := {}


# columns: rows side by side (1 in the HUD). strip: total and rows on one
# line, as many as fit the parent's width (solo end-of-wave screen).
func wmc_setup(player_index: int, left: bool, main, columns := 1, max_rows := WMC_MAX_ROWS, strip := false) -> void:
	wmc_player_index = player_index
	_wmc_strip = strip
	_wmc_fade = not strip
	_wmc_main = main
	# Taken by main.gd before the wave's start effects (Piggy Bank) apply.
	var starts = main.get("wmc_tracked_at_start") if main != null else null
	if starts is Array and player_index < starts.size():
		_wmc_tracked_at_start = starts[player_index]
	else:
		_wmc_tracked_at_start = RunData.tracked_item_effects[player_index].duplicate(true)
	_wmc_left = left
	mouse_filter = MOUSE_FILTER_IGNORE
	pause_mode = PAUSE_MODE_PROCESS
	add_constant_override("separation", 2)
	_wmc_row_font = WMC_FONT.duplicate()
	_wmc_total_font = WMC_FONT.duplicate()
	var total_font: DynamicFont = _wmc_total_font
	wmc_apply_sizes()

	_wmc_total_label = Label.new()
	_wmc_total_label.mouse_filter = MOUSE_FILTER_IGNORE
	_wmc_total_label.add_font_override("font", total_font)
	_wmc_total_label.align = Label.ALIGN_LEFT if left else Label.ALIGN_RIGHT
	_wmc_total_label.add_color_override("font_color", WMC_PALETTE.QPL_GOLD)
	_wmc_total_label.valign = Label.VALIGN_CENTER
	if not strip:
		add_child(_wmc_total_label)

	_wmc_grid = GridContainer.new()
	_wmc_grid.mouse_filter = MOUSE_FILTER_IGNORE
	_wmc_grid.columns = max(1, columns)
	_wmc_grid.add_constant_override("hseparation", 18)
	_wmc_grid.add_constant_override("vseparation", 2)
	# Not filling the width: the rows sit at the panel's left or right edge.
	_wmc_grid.size_flags_horizontal = 0 if left else SIZE_SHRINK_END
	add_child(_wmc_grid)
	if strip:
		size_flags_horizontal = SIZE_SHRINK_CENTER
		_wmc_grid.size_flags_horizontal = SIZE_SHRINK_CENTER
		_wmc_grid.columns = max_rows + 2
		_wmc_grid.add_child(_wmc_total_label)
	for _i in max_rows:
		_wmc_rows.append(_wmc_make_row())
	# "+N more": in a strip the rows that do not fit, in a HUD panel the rows
	# past the limit with 3 or 4 players.
	_wmc_more = WMC_QCP.qcp_make_more(_wmc_grid, _wmc_row_font, left, strip)
	WMC_SWITCHES.qsw_listen(self)
	_wmc_off = not WMC_SWITCHES.qsw_on("wave_material_counter")
	if _wmc_off:
		hide()
	wmc_refresh()


# Font and icon sizes from the Text size option.
func wmc_apply_sizes() -> void:
	var sizes: Dictionary = WMC_TEXT_SIZE.wdc_sizes()
	_wmc_row_font.size = sizes.row
	_wmc_total_font.size = sizes.total
	_wmc_icon_size = sizes.icon
	WMC_QCP.qcp_resize_rows(_wmc_rows, _wmc_icon_size)


# A switch or option changed (shared/switches.gd): off hides the panel and,
# while the wave runs, marks the run figures partial (this wave's figures
# stop short); on shows it again. Sizes follow the Text size option.
func wmc_qsw_changed() -> void:
	if _wmc_total_label == null:
		return
	wmc_apply_sizes()
	var off: bool = not WMC_SWITCHES.qsw_on("wave_material_counter")
	if off == _wmc_off:
		return
	_wmc_off = off
	if off:
		hide()
		if not _wmc_off_marked and WMC_STORE.wdc_wave_running(self):
			_wmc_off_marked = true
			WMC_STORE.wdc_mark_partial(wmc_player_index, "material")
		return
	_wmc_wait = 0.0
	WMC_QCP.qcp_reveal(self)


func qcp_switched_off() -> bool:
	return _wmc_off


# shared/hud_fit.gd: height of one row line, and of the rest of the panel.
func qhf_line() -> float:
	var vsep := float(_wmc_grid.get_constant("vseparation"))
	# From the sizes, not a row's measure: a hidden row measures smaller.
	return max(_wmc_icon_size, _wmc_row_font.get_height()) + vsep


func qhf_overhead() -> float:
	var label_h: float = _wmc_total_label.get_combined_minimum_size().y
	return label_h + float(get_constant("separation")) - float(_wmc_grid.get_constant("vseparation"))


# The row nodes, in order (hidden ones included).
func wmc_row_nodes() -> Array:
	return WMC_QCP.qcp_row_nodes(_wmc_rows)


func _process(delta: float) -> void:
	# Off (switched in pause > Options): hidden, not refreshed or published.
	if _wmc_off:
		return
	if _wmc_fade:
		modulate.a = WMC_FADE.wcf_alpha(self, modulate.a, delta)
	_wmc_wait -= delta
	# HUD panels also while hidden (at the end of a co-op wave), so the wave
	# tab gets the final figures; the solo strip only once it shows.
	if _wmc_wait > 0.0 or (_wmc_strip and not is_visible_in_tree()):
		return
	_wmc_wait = WMC_REFRESH_S
	wmc_refresh()


func wmc_refresh() -> void:
	if _wmc_total_label == null:
		return
	var published: Array = wmc_sources()
	var sources: Array = wmc_merge_weapons(published, "gained")
	wmc_total = 0
	for source in sources:
		wmc_total += int(max(source.gained, 0))
	_wmc_total_label.text = Text.text(WMC_TRACKING_TEXT, [WMC_FIGURES.qfg_int(wmc_total)])

	# HUD panels show every source (with 3 or 4 players the first rows only):
	# a row is added for each new one. The
	# strip keeps its rows and ends in "+N more" when the line is full.
	if not _wmc_strip:
		var wmc_want: int = sources.size()
		if RunData.get_player_count() > 2:
			wmc_want = int(min(wmc_want, WMC_MAX_ROWS))
		while _wmc_rows.size() < wmc_want:
			_wmc_rows.append(_wmc_make_row())
	var texts := []
	for i in min(_wmc_rows.size(), sources.size()):
		var source: Dictionary = sources[i]
		texts.append(WMC_QCP.qcp_figure(int(source.gained), wmc_total, int(source.count), wmc_show_share))
	var shown := _wmc_fit(texts, sources.size())

	for i in _wmc_rows.size():
		var row: Array = _wmc_rows[i]
		if i >= shown:
			row[0].hide()
			continue
		var source: Dictionary = sources[i]
		row[1].texture = source.icon
		# The materials icon is grey; the game tints it green (gold_icon.gd).
		row[1].modulate = Utils.GOLD_COLOR if source.icon == WMC_KIND_ICONS.pickup else Color.white
		WMC_QCP.qcp_set_tier(row[3], source.tier)
		row[2].text = texts[i]
		# A loss: red text (Godot 3 can't remove a colour override).
		row[2].modulate = WMC_PALETTE.QPL_BAD if source.gained < 0 else Color.white
		# An ally's item: icon and figure faded gray, then the holder's mark
		# in their colour.
		var ally_of: int = int(source.get("ally_of", -1)) if source.get("ally") else -1
		row[3].modulate = WMC_PALETTE.QPL_ALLY_FADE if source.get("ally") else Color.white
		if source.get("ally"):
			row[2].modulate = WMC_PALETTE.QPL_ALLY_FADE
		var mark: String = WMC_QCP.qcp_player_mark(ally_of) if ally_of >= 0 else ""
		WMC_QCP.qcp_set_note(row, mark, CoopService.get_player_color(ally_of) if ally_of >= 0 else Color.white)
		row[0].show()
	WMC_STORE.wdc_publish(wmc_player_index, "material", wmc_total, published)


# Rows to show: all of texts (with 3 or 4 players at most WMC_MAX_ROWS), or in a
# strip as many as fit its parent's width, with "+N more" for the rest.
func _wmc_fit(texts: Array, source_count: int) -> int:
	if not _wmc_strip:
		return WMC_QCP.qcp_hud_shown(self, _wmc_grid, _wmc_more, texts.size(), source_count, WMC_MAX_ROWS)
	var widths := []
	for text in texts:
		widths.append(_wmc_icon_size + 6.0 + _wmc_row_font.get_string_size(text).x)
	var total_w: float = _wmc_total_font.get_string_size(_wmc_total_label.text).x
	var hsep := float(_wmc_grid.get_constant("hseparation"))
	return WMC_QCP.qcp_strip_shown(self, _wmc_more, _wmc_row_font, hsep, total_w, widths, source_count)


# This wave's materials by source, largest first, without sources at 0:
# [{"id": String, "icon": Texture, "tier": int, "gained": int, "count": int}].
func wmc_sources() -> Array:
	if is_instance_valid(_wmc_main) and _wmc_main.get("wmc_gains") is Array:
		var all: Array = _wmc_main.wmc_gains
		if wmc_player_index < all.size():
			_wmc_gains = all[wmc_player_index].duplicate()
		var bonus = _wmc_main.get("wmc_bonus")
		if bonus is Array and wmc_player_index < bonus.size():
			_wmc_bonus = bonus[wmc_player_index].duplicate()
		var losses = _wmc_main.get("wmc_losses")
		if losses is Array and wmc_player_index < losses.size():
			_wmc_losses = losses[wmc_player_index].duplicate()
	var kinds := {}
	for kind in WMC_KIND_ICONS:
		kinds[kind] = int(_wmc_gains.get(kind, 0))
	var by_id := {}
	var tracked: Dictionary = RunData.tracked_item_effects[wmc_player_index]
	for item in RunData.get_player_items_ref(wmc_player_index):
		if str(item.tracking_text).to_upper() != WMC_TRACKING_TEXT:
			continue
		if by_id.has(item.my_id):
			by_id[item.my_id].count += 1
			continue
		by_id[item.my_id] = {"id": item.my_id, "icon": item.icon, "tier": item.tier, "gained": 0, "count": 1}
		# Metal Detector, Lootworm: the part of this player's pickups they
		# doubled (below, with the allies').
		if item.my_id in WMC_PICKUP_ITEMS:
			continue
		var key: int = Keys.generate_hash(item.my_id)
		var grown: int = _wmc_int(tracked.get(key, 0)) - _wmc_int(_wmc_tracked_at_start.get(key, 0))
		if grown <= 0:
			continue
		# An item's share comes out of the gains it happened within, as far as
		# they go.
		var kind := "other"
		var taken: int = min(grown, kinds[kind])
		kinds[kind] -= taken
		by_id[item.my_id].gained = taken
	# Doubled pickups, own items and allies' (faded gray rows), out of the
	# pickups.
	var bonus_ids: Array = _wmc_bonus.keys()
	bonus_ids.sort()
	for id in bonus_ids:
		var taken: int = min(int(round(float(_wmc_bonus[id]))), kinds.pickup)
		if taken <= 0:
			continue
		kinds.pickup -= taken
		if not by_id.has(id):
			var parts: Array = WMC_STORE.wdc_ally_split(str(id))
			var data = WMC_STORE.wdc_data_of(parts[1])
			if data == null:
				kinds.pickup += taken
				continue
			by_id[id] = {"id": id, "icon": data.icon, "tier": data.tier, "gained": 0, "count": 1}
			if parts[1] != id:
				by_id[id].ally = true
				by_id[id].ally_of = parts[0]
		by_id[id].gained += taken
	# Weapons whose tooltip counts materials gained (Thief Dagger: a crit kill
	# can give one) keep this wave's figure on the weapon itself (reset when the
	# next wave starts); copies of one tier share a row. After the items, out of
	# the gains outside pickups.
	for weapon in RunData.get_player_weapons_ref(wmc_player_index):
		if str(weapon.tracking_text).to_upper() != WMC_TRACKING_TEXT:
			continue
		var gained: int = _wmc_int(weapon.get("tracked_value_added_this_wave"))
		if not by_id.has(weapon.my_id):
			by_id[weapon.my_id] = {
				"id": weapon.my_id, "icon": weapon.icon, "tier": weapon.tier, "gained": 0, "count": 0
			}
		by_id[weapon.my_id].count += 1
		var taken: int = min(max(gained, 0), kinds.other)
		kinds.other -= taken
		by_id[weapon.my_id].gained += taken
	var sources := []
	for id in by_id:
		if by_id[id].gained > 0:
			sources.append(by_id[id])
	for kind in kinds:
		if kinds[kind] > 0:
			sources.append({"id": kind, "icon": WMC_KIND_ICONS[kind], "tier": 0, "gained": kinds[kind], "count": 1})
	# Materials a hit took: the character (Droid) or Failsafe Core, negative.
	for id in _wmc_losses:
		var lost: int = int(_wmc_losses[id])
		var data = WMC_STORE.wdc_data_of(str(id))
		if lost <= 0 or data == null:
			continue
		sources.append(
			{"id": str(id), "icon": data.icon, "tier": WMC_STORE.wdc_tier_or_zero(data), "gained": -lost, "count": 1}
		)
	sources.sort_custom(self, "_wmc_more_gained")
	return sources


# Option wave_material_counter_weapons "one": every weapon row (Thief's Dagger
# tiers, Drill IV: materials on a crit kill) shown as one row, with the icon
# and tier of the weapon that gave most and the sum, without a count (xN
# means copies everywhere else, and the row holds different weapons). The
# figures saved for the Wave and Run tabs keep a row per weapon; the tabs
# merge them the same way when they show them. amount: the row's figure field.
static func wmc_merge_weapons(sources: Array, amount: String) -> Array:
	if _wmc_weapons_option() != "one":
		return sources
	var merged = null
	var out := []
	for source in sources:
		if not str(source.get("id", "")).begins_with("weapon_") or int(source.get(amount, 0)) <= 0:
			out.append(source)
			continue
		if merged == null:
			merged = source.duplicate()
			out.append(merged)
			continue
		merged[amount] = int(merged[amount]) + int(source[amount])
		merged.count = 1
	# The sum may pass rows above it (sources come largest first).
	if merged != null:
		var at: int = out.find(merged)
		while at > 0 and int(out[at - 1].get(amount, 0)) < int(merged[amount]):
			out[at] = out[at - 1]
			at -= 1
		out[at] = merged
	return out


static func _wmc_weapons_option() -> String:
	var value = WMC_OPTIONS.qop_get(WMC_WEAPONS_OPTION)
	return value if typeof(value) == TYPE_STRING else ""


static func _wmc_int(value) -> int:
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_REAL:
		return int(value)
	return 0


func _wmc_more_gained(a: Dictionary, b: Dictionary) -> bool:
	if a.gained != b.gained:
		return a.gained > b.gained
	return a.id < b.id


func _wmc_make_row() -> Array:
	return WMC_QCP.qcp_make_row(_wmc_grid, _wmc_row_font, _wmc_icon_size, _wmc_left)
