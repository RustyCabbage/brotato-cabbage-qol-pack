extends VBoxContainer

# wave_heal_counter: one player's healing this wave, as a total line and the
# sources (every one in the HUD) with their icons, items and weapons on their rarity colour.
# Reads the figures the player.gd extension keeps (whc_heals). Copies of one
# item share a row. Refreshed a few times a second. Sizes come from the
# wave_damage_counter_text_size option. The same panel, its rows on one line,
# shows on the solo end-of-wave screen (main.gd). Rows, order in the corner
# and "+N more": shared/counter_panel.gd. The panel follows its switch and the
# Text size option at once (whc_qsw_changed).

const WHC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WHC_FONT := preload("res://resources/fonts/actual/base/font_35_outline.tres")
const WHC_TEXT_SIZE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/text_size.gd")
const WHC_REFRESH_S := 0.25
const WHC_END := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/end_breakdown.gd")
const WHC_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/wave_breakdown.gd")
const WHC_FADE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/counter_fade.gd")
const WHC_QCP := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/counter_panel.gd")
const WHC_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const WHC_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
# Rows made at setup; a HUD panel adds one for each further source.
const WHC_MAX_ROWS := 4
const WHC_HUD_FIT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/hud_fit.gd")
const WHC_LSS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/lifesteal_source.gd")
# The Life Steal badge beside a split life steal row's icon, as a share of it.
const WHC_BADGE_SCALE := 0.6
# lifesteal_sources: Life Steal rows kept by source while the corner
# overflows; the smaller ones fold into the plain Life Steal row.
const WHC_LIFESTEAL_KEEP := 3
# Heals without an item: their stat or consumable icon.
const WHC_KIND_ICONS := {
	"stat_hp_regeneration": preload("res://items/stats/hp_regeneration.png"),
	"stat_lifesteal": preload("res://items/stats/lifesteal.png"),
	"consumable": preload("res://items/consumables/fruit/fruit.png"),
	"other": preload("res://items/stats/max_hp.png"),
}

# Source count at the last refresh, read by shared/hud_fit.gd.
var qhf_want := 0
var whc_player_index := 0
var whc_total := 0
# Each row's share of the total, as "(42%)".
var whc_show_share := true

var _whc_player = null
var _whc_left := true
var _whc_wait := 0.0
var _whc_total_label: Label = null
var _whc_rows := []
var _whc_row_font: DynamicFont = null
var _whc_icon_size := 40.0
var _whc_grid: GridContainer = null
# Solo end-of-wave strip: the total and the rows on one line, then "+N more".
var _whc_strip := false
# HUD panel that fades while a player is near it (shared/counter_fade.gd).
var _whc_fade := false
# True while the switch is off (whc_qsw_changed): hidden, not refreshed.
var _whc_off := false
# True once this panel marked the run figures partial for a switch change.
var _whc_off_marked := false
var _whc_more: Label = null
var _whc_total_font: DynamicFont = null
# The last figures read while the player node existed.
var _whc_heals := {}
# Tracking key hash -> source, for every item or weapon held at a refresh this
# wave, so an item sold or lost mid-wave keeps its row.
var _whc_known := {}
# Tracking key hash -> item or weapon data, built from the game's lists on the
# first key no held item has (an ally's Medical Turret in co-op).
var _whc_catalog := {}


# columns: rows side by side (1 in the HUD). strip: total and rows on one
# line, as many as fit the parent's width (solo end-of-wave screen).
func whc_setup(player_index: int, left: bool, player, columns := 1, max_rows := WHC_MAX_ROWS, strip := false) -> void:
	whc_player_index = player_index
	_whc_strip = strip
	_whc_fade = not strip
	_whc_player = player
	_whc_left = left
	mouse_filter = MOUSE_FILTER_IGNORE
	pause_mode = PAUSE_MODE_PROCESS
	add_constant_override("separation", 2)
	_whc_row_font = WHC_FONT.duplicate()
	_whc_total_font = WHC_FONT.duplicate()
	var total_font: DynamicFont = _whc_total_font
	whc_apply_sizes()

	_whc_total_label = Label.new()
	_whc_total_label.mouse_filter = MOUSE_FILTER_IGNORE
	_whc_total_label.add_font_override("font", total_font)
	_whc_total_label.align = Label.ALIGN_LEFT if left else Label.ALIGN_RIGHT
	_whc_total_label.add_color_override("font_color", WHC_PALETTE.QPL_GOOD)
	_whc_total_label.valign = Label.VALIGN_CENTER
	if not strip:
		add_child(_whc_total_label)

	_whc_grid = GridContainer.new()
	_whc_grid.mouse_filter = MOUSE_FILTER_IGNORE
	_whc_grid.columns = max(1, columns)
	_whc_grid.add_constant_override("hseparation", 18)
	_whc_grid.add_constant_override("vseparation", 2)
	# Not filling the width: the rows sit at the panel's left or right edge.
	_whc_grid.size_flags_horizontal = 0 if left else SIZE_SHRINK_END
	add_child(_whc_grid)
	if strip:
		size_flags_horizontal = SIZE_SHRINK_CENTER
		_whc_grid.size_flags_horizontal = SIZE_SHRINK_CENTER
		_whc_grid.columns = max_rows + 2
		_whc_grid.add_child(_whc_total_label)
	for _i in max_rows:
		_whc_rows.append(_whc_make_row())
	# "+N more": in a strip the rows that do not fit, in a HUD panel the rows
	# past the limit with 3 or 4 players.
	_whc_more = WHC_QCP.qcp_make_more(_whc_grid, _whc_row_font, left, strip)
	WHC_SWITCHES.qsw_listen(self)
	_whc_off = not WHC_SWITCHES.qsw_on("wave_heal_counter")
	if _whc_off:
		hide()
	whc_refresh()


# Font and icon sizes from the Text size option.
func whc_apply_sizes() -> void:
	var sizes: Dictionary = WHC_TEXT_SIZE.wdc_sizes()
	_whc_row_font.size = sizes.row
	_whc_total_font.size = sizes.total
	_whc_icon_size = sizes.icon
	WHC_QCP.qcp_resize_rows(_whc_rows, _whc_icon_size, WHC_BADGE_SCALE)


# A switch or option changed (shared/switches.gd): off hides the panel and,
# while the wave runs, marks the run figures partial (this wave's figures
# stop short); on shows it again. Sizes follow the Text size option.
func whc_qsw_changed() -> void:
	if _whc_total_label == null:
		return
	whc_apply_sizes()
	var off: bool = not WHC_SWITCHES.qsw_on("wave_heal_counter")
	if off == _whc_off:
		return
	_whc_off = off
	if off:
		hide()
		if not _whc_off_marked and WHC_STORE.wdc_wave_running(self):
			_whc_off_marked = true
			WHC_STORE.wdc_mark_partial(whc_player_index, "heal")
		return
	_whc_wait = 0.0
	WHC_QCP.qcp_reveal(self)


func qcp_switched_off() -> bool:
	return _whc_off


# shared/hud_fit.gd: height of one row line, and of the rest of the panel.
func qhf_line() -> float:
	var vsep := float(_whc_grid.get_constant("vseparation"))
	# From the sizes, not a row's measure: a hidden row measures smaller.
	return max(_whc_icon_size, _whc_row_font.get_height()) + vsep


func qhf_overhead() -> float:
	var label_h: float = _whc_total_label.get_combined_minimum_size().y
	return label_h + float(get_constant("separation")) - float(_whc_grid.get_constant("vseparation"))


# The row nodes, in order (hidden ones included).
func whc_row_nodes() -> Array:
	return WHC_QCP.qcp_row_nodes(_whc_rows)


func _process(delta: float) -> void:
	# Off (switched in pause > Options): hidden, not refreshed or published.
	if _whc_off:
		return
	if _whc_fade:
		modulate.a = WHC_FADE.wcf_alpha(self, modulate.a, delta)
	_whc_wait -= delta
	# HUD panels also while hidden (at the end of a co-op wave), so the wave
	# tab gets the final figures; the solo strip only once it shows.
	if _whc_wait > 0.0 or (_whc_strip and not is_visible_in_tree()):
		return
	_whc_wait = WHC_REFRESH_S
	whc_refresh()


func whc_refresh() -> void:
	if _whc_total_label == null:
		return
	var sources: Array = whc_sources()
	whc_total = 0
	for source in sources:
		whc_total += source.healed
	_whc_total_label.text = Text.text("HEALTH_RECOVERED", [WHC_FIGURES.qfg_int(whc_total)])
	# The rows shown; the wave tab still gets every source.
	var all_sources: Array = sources
	if not _whc_strip:
		sources = whc_fold_lifesteal(sources)

	# HUD panels show every source (with 3 or 4 players the first rows only):
	# a row is added for each new one. The
	# strip keeps its rows and ends in "+N more" when the line is full.
	if not _whc_strip:
		var whc_want: int = sources.size()
		if RunData.get_player_count() > 2:
			whc_want = int(min(whc_want, WHC_MAX_ROWS))
		while _whc_rows.size() < whc_want:
			_whc_rows.append(_whc_make_row())
	var texts := []
	for i in min(_whc_rows.size(), sources.size()):
		var source: Dictionary = sources[i]
		texts.append(WHC_QCP.qcp_figure(int(source.healed), whc_total, int(source.count), whc_show_share))
	var badged := []
	for i in texts.size():
		badged.append(sources[i].get("badge") != null)
	var shown := _whc_fit(texts, sources.size(), badged)

	for i in _whc_rows.size():
		var row: Array = _whc_rows[i]
		if i >= shown:
			row[0].hide()
			continue
		var source: Dictionary = sources[i]
		row[1].texture = source.icon
		WHC_QCP.qcp_set_tier(row[3], source.tier)
		row[2].text = texts[i]
		row[4].texture = source.get("badge")
		row[4].visible = source.get("badge") != null
		row[0].show()
	WHC_STORE.wdc_publish(whc_player_index, "heal", whc_total, all_sources)


# Rows to show: all of texts (with 3 or 4 players at most WHC_MAX_ROWS), or in a
# strip as many as fit its parent's width, with "+N more" for the rest.
func _whc_fit(texts: Array, source_count: int, badged := []) -> int:
	if not _whc_strip:
		return WHC_QCP.qcp_hud_shown(self, _whc_grid, _whc_more, texts.size(), source_count, WHC_MAX_ROWS)
	var widths := []
	for i in texts.size():
		var w: float = _whc_icon_size + 6.0 + _whc_row_font.get_string_size(texts[i]).x
		if i < badged.size() and badged[i]:
			w += _whc_icon_size * WHC_BADGE_SCALE + 6.0
		widths.append(w)
	var total_w: float = _whc_total_font.get_string_size(_whc_total_label.text).x
	var hsep := float(_whc_grid.get_constant("hseparation"))
	return WHC_QCP.qcp_strip_shown(self, _whc_more, _whc_row_font, hsep, total_w, widths, source_count)


# lifesteal_sources: while this HUD corner's panels want more lines than fit,
# keeps the WHC_LIFESTEAL_KEEP largest Life Steal rows by source and adds the
# rest to the plain Life Steal row, so the damage rows get the lines. Sources
# stay largest first.
func whc_fold_lifesteal(sources: Array) -> Array:
	if not WHC_LSS.lss_on():
		return sources
	var badged := 0
	for source in sources:
		if source.get("badge") != null:
			badged += 1
	if badged <= WHC_LIFESTEAL_KEEP:
		return sources
	var half: bool = RunData.get_player_count() > 2
	# Measured with every row wanted; _whc_fit sets the shown count after.
	qhf_want = sources.size()
	if half:
		qhf_want = int(min(sources.size(), WHC_MAX_ROWS))
	var overflow: bool = WHC_HUD_FIT.qhf_overflow(self, half) or (half and sources.size() > WHC_MAX_ROWS)
	if not overflow:
		return sources
	var out := []
	var plain = null
	var folded := 0
	var kept := 0
	for source in sources:
		if source.get("badge") != null:
			kept += 1
			if kept > WHC_LIFESTEAL_KEEP:
				folded += int(source.healed)
				continue
		if source.id == "stat_lifesteal":
			plain = source.duplicate()
			out.append(plain)
			continue
		out.append(source)
	if plain == null:
		plain = {"id": "stat_lifesteal", "icon": WHC_KIND_ICONS.stat_lifesteal, "tier": 0, "count": 1, "healed": 0}
		out.append(plain)
	plain.healed = int(plain.healed) + folded
	out.sort_custom(self, "_whc_more_healed")
	return out


# This wave's healing by source, largest first, without sources at 0:
# [{"id": String, "icon": Texture, "tier": int, "healed": int, "count": int}].
func whc_sources() -> Array:
	if is_instance_valid(_whc_player) and _whc_player.get("whc_heals") is Dictionary:
		_whc_heals = _whc_player.whc_heals.duplicate()
	var owned := _whc_owned()
	for key in owned:
		_whc_known[key] = owned[key]
	var by_id := {}
	for key in _whc_heals:
		var healed := int(_whc_heals[key])
		if healed <= 0:
			continue
		var source: Dictionary
		if key is String and WHC_LSS.lss_inner(key) != "":
			source = _whc_lifesteal_source(key)
		elif key is String:
			source = {"id": key, "icon": WHC_KIND_ICONS.get(key, WHC_KIND_ICONS.other), "tier": 0, "count": 1}
		elif _whc_known.has(key):
			source = _whc_known[key].duplicate()
		elif _whc_lookup(key) != null:
			var data = _whc_lookup(key)
			source = {"id": data.my_id, "icon": data.icon, "tier": data.tier, "count": 1}
		else:
			source = {"id": "other", "icon": WHC_KIND_ICONS.other, "tier": 0, "count": 1}
		if by_id.has(source.id):
			by_id[source.id].healed += healed
		else:
			source.healed = healed
			by_id[source.id] = source
	var sources: Array = by_id.values()
	sources.sort_custom(self, "_whc_more_healed")
	return sources


# A "lifesteal:<id>" heal (lifesteal_sources): the weapon's or pet item's
# icon, rarity and copies, with the Life Steal badge.
func _whc_lifesteal_source(key: String) -> Dictionary:
	var inner: String = WHC_LSS.lss_inner(key)
	var hsh: int = Keys.generate_hash(inner)
	var source: Dictionary
	if _whc_known.has(hsh):
		source = _whc_known[hsh].duplicate()
	elif _whc_lookup(hsh) != null:
		var data = _whc_lookup(hsh)
		source = {"icon": data.icon, "tier": data.tier, "count": 1}
	else:
		source = {"icon": WHC_KIND_ICONS.other, "tier": 0, "count": 1}
	source.id = key
	source.badge = WHC_LSS.BADGE
	return source


# Tracking key hash -> source for each item and weapon the player holds.
func _whc_owned() -> Dictionary:
	var owned := {}
	var lists := [RunData.get_player_items_ref(whc_player_index), RunData.get_player_weapons_ref(whc_player_index)]
	for list in lists:
		for data in list:
			var key: int = data.get_my_id_hash()
			if owned.has(key):
				owned[key].count += 1
			else:
				owned[key] = {"id": data.my_id, "icon": data.icon, "tier": data.tier, "count": 1}
	return owned


# The item or weapon whose tracking key is key, from any player's held items,
# then from the game's item and weapon lists; null when none has it. A heal
# from another player's structure (Medical Turret healing an ally in co-op)
# tracks on the healed player under that item's key.
func _whc_lookup(key: int):
	if _whc_catalog.has(key):
		return _whc_catalog[key]
	var lists := []
	for i in RunData.get_player_count():
		lists.append(RunData.get_player_items_ref(i))
		lists.append(RunData.get_player_weapons_ref(i))
	lists.append(ItemService.items)
	lists.append(ItemService.weapons)
	for list in lists:
		for data in list:
			if data != null and data.get_my_id_hash() == key:
				_whc_catalog[key] = data
				return data
	_whc_catalog[key] = null
	return null


func _whc_more_healed(a: Dictionary, b: Dictionary) -> bool:
	if a.healed != b.healed:
		return a.healed > b.healed
	return a.id < b.id


func _whc_make_row() -> Array:
	return WHC_QCP.qcp_make_row(_whc_grid, _whc_row_font, _whc_icon_size, _whc_left, WHC_BADGE_SCALE)
