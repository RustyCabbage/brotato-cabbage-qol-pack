extends VBoxContainer

# wave_damage_counter: one player's damage this wave, as a total line and the
# sources (every one in the HUD) with their icons on their rarity colour, as in the game's
# inventory slots. Weapons count what the game adds to each
# weapon's dmg_dealt_last_wave (reset as the wave starts; the shop shows the
# same figure as "Damage dealt last wave"). Items and characters whose tooltip
# has a damage line count how much that tracked value grew since the wave
# started. Copies of one weapon or item share a row. Giant Belt, Greek Fire
# and Scared Sausage damage is taken off the weapon or key the game also
# credits it to (overlap_split.gd), so their rows count like any. Refreshed
# a few times a second. Sizes come from the wave_damage_counter_text_size option. The same
# panel, its rows on one line, shows on the solo end-of-wave screen (main.gd).
# Rows, order in the corner and "+N more": shared/counter_panel.gd. The
# panel follows its switch and the Text size option at once (wdc_qsw_changed).

const WDC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WDC_FONT := preload("res://resources/fonts/actual/base/font_35_outline.tres")
const WDC_TEXT_SIZE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/text_size.gd")
const WDC_REFRESH_S := 0.25
const WDC_END := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/end_breakdown.gd")
const WDC_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/wave_breakdown.gd")
const WDC_FADE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/counter_fade.gd")
const WDC_QCP := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/counter_panel.gd")
const WDC_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const WDC_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
# Rows made at setup; a HUD panel adds one for each further source.
const WDC_MAX_ROWS := 6
const WDC_DAMAGE_TEXTS := ["DAMAGE_DEALT", "EXPLOSION_DAMAGE_DEALT"]
# Characters whose damage the game tracks but whose tooltip has no damage line
# (the Chef's burning blast).
const WDC_UNTEXTED := ["character_chef"]
# Effects whose sources the game merges into one explosion, tracked whole under
# the first one's key (run_data.gd handle_explode_effect): Glutton with Spicy
# Sauce. Each source's row gets its part of the damage.
const WDC_MERGED_BLASTS := [
	"explode_on_consumable", "explode_on_death", "explode_on_overkill", "explode_on_evolved_death"
]
# Items tracked as an array of values: the entries that are damage, as
# item_parent_data._get_tracking_text labels them (entry 1 of Bot-o-mine is
# landmines dropped, of Hungry Hungry Dinosaur fruits eaten; the dinosaur adds
# its hits to entry 0). Any other array counts entry 0.
const WDC_DAMAGE_ENTRIES := {
	"item_bonk_dog": [0, 1],
	"item_bot_o_mine": [0],
	"item_hungry_hungry_dinosaur": [0],
}

# Items with no damage line of their own whose structures track under another
# item's key.
const WDC_ITEM_STRUCTURE_KEYS := {"item_pocket_factory": ["item_turret"]}
# Builder's turret: one item per level (item_builder_turret_0 to _3), its
# tracking text empty. The turret tracks under the key of the level it spawned
# at, which the game sets to 0 when it spawns while the player holds a ranged
# weapon (_wdc_grown sees the drop), so a level gained mid-wave
# leaves this wave's damage under the earlier level's key.
const WDC_BUILDER_PREFIX := "item_builder_turret_"
const WDC_BUILDER_LEVELS := 4
const WDC_LANDMINE_SCENE := "res://entities/structures/landmine/landmine.tscn"
const WDC_SPLIT := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/overlap_split.gd")
const WDC_OVERKILL := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/overkill.gd")
const WDC_STATS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/damage_stats.gd")

# Source count at the last refresh, read by shared/hud_fit.gd.
var qhf_want := 0
var wdc_player_index := 0
var wdc_total := 0
# Each row's share of the total, as "(42%)".
var wdc_show_share := true

var _wdc_left := true
var _wdc_tracked_at_start := {}
var _wdc_wait := 0.0
var _wdc_total_label: Label = null
# wave_overkill: the total's overkill note, gray, after the total on its line.
var _wdc_total_ok: Label = null
var _wdc_rows := []
var _wdc_row_font: DynamicFont = null
var _wdc_icon_size := 40.0
var _wdc_grid: GridContainer = null
# Solo end-of-wave strip: the total and the rows on one line, then "+N more".
var _wdc_strip := false
# HUD panel that fades while a player is near it (shared/counter_fade.gd).
var _wdc_fade := false
# True while the switch is off (wdc_qsw_changed): hidden, not refreshed.
var _wdc_off := false
# True once this panel marked the run figures partial for a switch change.
var _wdc_off_marked := false
var _wdc_more: Label = null
var _wdc_total_font: DynamicFont = null
# Overkill (wave_overkill) filed under the key of the last _wdc_grown figure.
var _wdc_ok_last := 0


# columns: rows side by side (1 in the HUD). strip: total and rows on one
# line, as many as fit the parent's width (solo end-of-wave screen).
func wdc_setup(player_index: int, left: bool, columns := 1, max_rows := WDC_MAX_ROWS, strip := false) -> void:
	wdc_player_index = player_index
	_wdc_strip = strip
	_wdc_fade = not strip
	_wdc_left = left
	mouse_filter = MOUSE_FILTER_IGNORE
	# Also refreshes behind a paused screen, so the figures are current when
	# it closes.
	pause_mode = PAUSE_MODE_PROCESS
	add_constant_override("separation", 2)
	_wdc_tracked_at_start = RunData.tracked_item_effects[player_index].duplicate(true)
	_wdc_row_font = WDC_FONT.duplicate()
	_wdc_total_font = WDC_FONT.duplicate()
	wdc_apply_sizes()

	_wdc_total_label = Label.new()
	_wdc_total_label.mouse_filter = MOUSE_FILTER_IGNORE
	_wdc_total_label.add_font_override("font", _wdc_total_font)
	_wdc_total_label.align = Label.ALIGN_LEFT if left else Label.ALIGN_RIGHT
	if RunData.is_coop_run:
		_wdc_total_label.add_color_override("font_color", CoopService.get_player_color(player_index))
	_wdc_total_label.valign = Label.VALIGN_CENTER
	_wdc_total_ok = Label.new()
	_wdc_total_ok.name = "OverkillNote"
	_wdc_total_ok.mouse_filter = MOUSE_FILTER_IGNORE
	_wdc_total_ok.add_font_override("font", _wdc_total_font)
	_wdc_total_ok.add_color_override("font_color", WDC_PALETTE.QPL_INFO_COLOR)
	_wdc_total_ok.valign = Label.VALIGN_CENTER
	_wdc_total_ok.hide()
	var total_line := HBoxContainer.new()
	total_line.name = "TotalLine"
	total_line.mouse_filter = MOUSE_FILTER_IGNORE
	total_line.add_constant_override("separation", 6)
	total_line.alignment = BoxContainer.ALIGN_BEGIN if left else BoxContainer.ALIGN_END
	total_line.add_child(_wdc_total_label)
	total_line.add_child(_wdc_total_ok)
	if not strip:
		add_child(total_line)

	_wdc_grid = GridContainer.new()
	_wdc_grid.mouse_filter = MOUSE_FILTER_IGNORE
	_wdc_grid.columns = max(1, columns)
	_wdc_grid.add_constant_override("hseparation", 18)
	_wdc_grid.add_constant_override("vseparation", 2)
	# Not filling the width: the rows sit at the panel's left or right edge.
	_wdc_grid.size_flags_horizontal = 0 if left else SIZE_SHRINK_END
	add_child(_wdc_grid)
	if strip:
		size_flags_horizontal = SIZE_SHRINK_CENTER
		_wdc_grid.size_flags_horizontal = SIZE_SHRINK_CENTER
		_wdc_grid.columns = max_rows + 2
		_wdc_grid.add_child(total_line)
	for _i in max_rows:
		_wdc_rows.append(_wdc_make_row())
	# "+N more": in a strip the rows that do not fit, in a HUD panel the rows
	# past the limit with 3 or 4 players.
	_wdc_more = WDC_QCP.qcp_make_more(_wdc_grid, _wdc_row_font, left, strip)
	WDC_SWITCHES.qsw_listen(self)
	_wdc_off = not WDC_SWITCHES.qsw_on("wave_damage_counter")
	if _wdc_off:
		hide()
	wdc_refresh()


# Font and icon sizes from the Text size option.
func wdc_apply_sizes() -> void:
	var sizes: Dictionary = WDC_TEXT_SIZE.wdc_sizes()
	_wdc_row_font.size = sizes.row
	_wdc_total_font.size = sizes.total
	_wdc_icon_size = sizes.icon
	WDC_QCP.qcp_resize_rows(_wdc_rows, _wdc_icon_size)


# A switch or option changed (shared/switches.gd): off hides the panel and,
# while the wave runs, marks the run figures partial (this wave's figures
# stop short); on shows it again. Sizes follow the Text size option.
func wdc_qsw_changed() -> void:
	if _wdc_total_label == null:
		return
	wdc_apply_sizes()
	var off: bool = not WDC_SWITCHES.qsw_on("wave_damage_counter")
	if off == _wdc_off:
		return
	_wdc_off = off
	if off:
		hide()
		if not _wdc_off_marked and WDC_STORE.wdc_wave_running(self):
			_wdc_off_marked = true
			WDC_STORE.wdc_mark_partial(wdc_player_index, "damage")
		return
	_wdc_wait = 0.0
	if _wdc_strip:
		show()
	else:
		WDC_QCP.qcp_reveal(self)


func qcp_switched_off() -> bool:
	return _wdc_off


# shared/hud_fit.gd: height of one row line, and of the rest of the panel.
func qhf_line() -> float:
	var vsep := float(_wdc_grid.get_constant("vseparation"))
	# From the sizes, not a row's measure: a hidden row measures smaller.
	return max(_wdc_icon_size, _wdc_row_font.get_height()) + vsep


func qhf_overhead() -> float:
	var label_h: float = _wdc_total_label.get_combined_minimum_size().y
	return label_h + float(get_constant("separation")) - float(_wdc_grid.get_constant("vseparation"))


# The row nodes, in order (hidden ones included).
func wdc_row_nodes() -> Array:
	return WDC_QCP.qcp_row_nodes(_wdc_rows)


func _process(delta: float) -> void:
	# Off (switched in pause > Options): hidden, not refreshed or published.
	if _wdc_off:
		return
	if _wdc_fade:
		modulate.a = WDC_FADE.wcf_alpha(self, modulate.a, delta)
	_wdc_wait -= delta
	# HUD panels also while hidden (at the end of a co-op wave), so the wave
	# tab gets the final figures; the solo strip only once it shows.
	if _wdc_wait > 0.0 or (_wdc_strip and not is_visible_in_tree()):
		return
	_wdc_wait = WDC_REFRESH_S
	wdc_refresh()


# The run figures miss part of this wave: Wave tab "(partial)", no "This run"
# in the shop's tooltips. made_late: the panel was made after the wave
# started (its switch came on), so even a run total not started yet is cut.
func wdc_mark_run_partial(made_late: bool) -> void:
	WDC_STORE.wdc_mark_partial(wdc_player_index, "damage")
	var tracked: Dictionary = RunData.tracked_item_effects[wdc_player_index]
	if made_late or tracked.has(WDC_STATS.run_total_start_key()):
		tracked[WDC_STATS.run_total_start_key()] = -1


func wdc_refresh() -> void:
	if _wdc_total_label == null:
		return
	var sources: Array = wdc_sources()
	wdc_total = 0
	for source in sources:
		wdc_total += source.damage
	var ok_total := 0
	for source in sources:
		ok_total += int(source.get("overkill", 0))
	_wdc_total_label.text = Text.text("DAMAGE_DEALT", [WDC_FIGURES.qfg_int(wdc_total)])
	# wave_overkill: the damage past the kill, apart from the total.
	var ok_note: String = WDC_OVERKILL.wok_total_text(wdc_total, ok_total)
	_wdc_total_ok.text = ok_note
	_wdc_total_ok.visible = ok_note != ""

	# HUD panels show every source (with 3 or 4 players the first rows only):
	# a row is added for each new one. The
	# strip keeps its rows and ends in "+N more" when the line is full.
	if not _wdc_strip:
		var wdc_want: int = sources.size()
		if RunData.get_player_count() > 2:
			wdc_want = int(min(wdc_want, WDC_MAX_ROWS))
		while _wdc_rows.size() < wdc_want:
			_wdc_rows.append(_wdc_make_row())
	var texts := []
	for i in min(_wdc_rows.size(), sources.size()):
		var source: Dictionary = sources[i]
		texts.append(WDC_QCP.qcp_figure(int(source.damage), wdc_total, int(source.count), wdc_show_share))
	var ok_texts := wdc_overkill_texts(sources, texts.size())
	var shown := _wdc_fit(texts, sources.size(), ok_texts)

	for i in _wdc_rows.size():
		var row: Array = _wdc_rows[i]
		if i >= shown:
			row[0].hide()
			continue
		var source: Dictionary = sources[i]
		row[1].texture = source.icon
		WDC_QCP.qcp_set_tier(row[3], source.tier)
		row[2].text = texts[i]
		WDC_QCP.qcp_set_note(row, ok_texts[i], WDC_PALETTE.QPL_INFO_COLOR)
		row[0].show()
	WDC_STORE.wdc_publish(wdc_player_index, "damage", wdc_total, sources)


# wave_overkill "Per row": the gray text after each of the first count rows
# (shared/overkill.gd wok_note); "" for none, or with another choice.
func wdc_overkill_texts(sources: Array, count: int) -> Array:
	var out := []
	var per_row: bool = WDC_OVERKILL.wok_per_row()
	for i in count:
		var overkill := int(sources[i].get("overkill", 0))
		out.append(WDC_OVERKILL.wok_note(int(sources[i].damage), overkill) if per_row and overkill > 0 else "")
	return out


# Rows to show: all of texts (with 3 or 4 players at most WDC_MAX_ROWS), or in a
# strip as many as fit its parent's width, with "+N more" for the rest.
func _wdc_fit(texts: Array, source_count: int, ok_texts := []) -> int:
	if not _wdc_strip:
		return WDC_QCP.qcp_hud_shown(self, _wdc_grid, _wdc_more, texts.size(), source_count, WDC_MAX_ROWS)
	var widths := []
	for i in texts.size():
		var w: float = _wdc_icon_size + 6.0 + _wdc_row_font.get_string_size(texts[i]).x
		if i < ok_texts.size() and ok_texts[i] != "":
			w += 6.0 + _wdc_row_font.get_string_size(ok_texts[i]).x
		widths.append(w)
	var total_w: float = _wdc_total_font.get_string_size(_wdc_total_label.text).x
	if _wdc_total_ok.visible:
		total_w += 6.0 + _wdc_total_font.get_string_size(_wdc_total_ok.text).x
	var hsep := float(_wdc_grid.get_constant("hseparation"))
	return WDC_QCP.qcp_strip_shown(self, _wdc_more, _wdc_row_font, hsep, total_w, widths, source_count)


# This wave's damage by source, largest first, without sources at 0:
# [{"id": String, "icon": Texture, "tier": int, "damage": int, "count": int}].
func wdc_sources() -> Array:
	WDC_SPLIT.wdc_resolve()
	var by_id := {}
	var order := []
	for weapon in RunData.get_player_weapons_ref(wdc_player_index):
		_wdc_add(
			by_id,
			order,
			weapon,
			WDC_STATS.weapon_own_damage(weapon, wdc_player_index),
			WDC_OVERKILL.wok_weapon_noted(weapon)
		)

	# Weapons that broke this wave (Brick) keep their row.
	for lost in WDC_STATS.broken(wdc_player_index):
		_wdc_add(by_id, order, lost, int(lost.damage), int(lost.overkill))

	var tracked: Dictionary = RunData.tracked_item_effects[wdc_player_index]
	var seen := {}
	for item in RunData.get_player_items_ref(wdc_player_index):
		if not (str(item.tracking_text).to_upper() in WDC_DAMAGE_TEXTS or item.my_id in WDC_UNTEXTED):
			continue
		if seen.has(item.my_id):
			by_id[item.my_id].count += 1
			continue
		seen[item.my_id] = true
		_wdc_add(by_id, order, item, _wdc_grown(item.my_id, Keys.generate_hash(item.my_id), tracked))

	_wdc_split_blasts(by_id)

	# Turrets, landmines and dart traps a weapon spawns (Wrench, Crowbar,
	# Screwdriver, Awl) count under the weapon's own keys (wdc_structure_keys);
	# the weapon's row keeps that part in "structures". A turret spawned with
	# the fix off tracks under the item's key, which counts for the weapon
	# unless a held damage item has that key. Two weapons with one key: the
	# first one listed.
	var item_keys := {}
	for id in seen:
		item_keys[Keys.generate_hash(id)] = true
	var counted := {}
	for weapon in RunData.get_player_weapons_ref(wdc_player_index):
		for key in wdc_structure_keys(weapon):
			if item_keys.has(key) or counted.has(key):
				continue
			counted[key] = true
			var grown: int = _wdc_grown("", key, tracked)
			if grown > 0 and by_id.has(weapon.my_id):
				by_id[weapon.my_id].damage += grown
				by_id[weapon.my_id].overkill += _wdc_ok_last
				by_id[weapon.my_id].structures += grown
	# Pocket Factory's turrets, tracked under their own key by the main.gd
	# extension, count on its row whatever else the player holds.
	var factory_key: int = WDC_STATS.pocket_factory_key()
	for item in RunData.get_player_items_ref(wdc_player_index):
		if item.my_id != "item_pocket_factory" or counted.has(factory_key):
			continue
		counted[factory_key] = true
		var grown: int = _wdc_grown("", factory_key, tracked)
		if grown > 0:
			_wdc_add(by_id, order, item, grown)
			by_id[item.my_id].count = _wdc_held(item.my_id)
	# Items that spawn structures tracked under another item's key: turrets a
	# Pocket Factory spawned with the fix off (or before it came on) track as
	# the Turret item (main.gd's turret_effect). Same rule as for weapons.
	for item in RunData.get_player_items_ref(wdc_player_index):
		if not WDC_ITEM_STRUCTURE_KEYS.has(item.my_id):
			continue
		for key_name in WDC_ITEM_STRUCTURE_KEYS[item.my_id]:
			var key: int = Keys.generate_hash(key_name)
			if item_keys.has(key) or counted.has(key):
				continue
			counted[key] = true
			var grown: int = _wdc_grown("", key, tracked)
			if grown <= 0:
				continue
			if by_id.has(item.my_id):
				by_id[item.my_id].damage += grown
				by_id[item.my_id].overkill += _wdc_ok_last
			else:
				_wdc_add(by_id, order, item, grown)
	# Damage of the enemies a source charmed (Flute, Virus, Romantic), tracked
	# per source by the charm behaviour extension. A weapon's row keeps it in
	# "charmed"; an item or character without a damage row gets one.
	var charm_done := {}
	for weapon in RunData.get_player_weapons_ref(wdc_player_index):
		if charm_done.has(weapon.my_id):
			continue
		charm_done[weapon.my_id] = true
		var grown: int = _wdc_grown("", WDC_STATS.charm_key(weapon.my_id), tracked)
		if grown > 0 and by_id.has(weapon.my_id):
			by_id[weapon.my_id].damage += grown
			by_id[weapon.my_id].overkill += _wdc_ok_last
			by_id[weapon.my_id].charmed += grown
	for item in RunData.get_player_items_ref(wdc_player_index):
		if charm_done.has(item.my_id):
			continue
		charm_done[item.my_id] = true
		var grown: int = _wdc_grown("", WDC_STATS.charm_key(item.my_id), tracked)
		if grown <= 0:
			continue
		if by_id.has(item.my_id):
			by_id[item.my_id].damage += grown
			by_id[item.my_id].overkill += _wdc_ok_last
		else:
			_wdc_add(by_id, order, item, grown)
	# Damage-amp bonus a source caused (Lute, Ice Cube, Bleeding Turret),
	# taken off the hitters (amp_split.gd). A weapon's row keeps it in "amp";
	# an item or character without a damage row gets one.
	var amp_done := {}
	for weapon in RunData.get_player_weapons_ref(wdc_player_index):
		if amp_done.has(weapon.my_id):
			continue
		amp_done[weapon.my_id] = true
		var grown: int = _wdc_grown("", WDC_STATS.amp_key(weapon.my_id), tracked)
		# Its share of amped kills' overkill (shared/overkill.gd wok_amp_split).
		if by_id.has(weapon.my_id):
			by_id[weapon.my_id].overkill += _wdc_ok_last
		if grown > 0 and by_id.has(weapon.my_id):
			by_id[weapon.my_id].damage += grown
			by_id[weapon.my_id].amp += grown
		var own: int = _wdc_grown("", WDC_STATS.amp_self_key(weapon.my_id), tracked)
		if own > 0 and by_id.has(weapon.my_id):
			by_id[weapon.my_id].amp_self += own
	for item in RunData.get_player_items_ref(wdc_player_index):
		if amp_done.has(item.my_id):
			continue
		amp_done[item.my_id] = true
		var grown: int = _wdc_grown("", WDC_STATS.amp_key(item.my_id), tracked)
		if by_id.has(item.my_id):
			by_id[item.my_id].overkill += _wdc_ok_last
		if grown <= 0:
			# Overkill of amped kills with no amp damage yet: a row of its own.
			if _wdc_ok_last > 0 and not by_id.has(item.my_id):
				_wdc_add(by_id, order, item, 0)
			continue
		if by_id.has(item.my_id):
			by_id[item.my_id].damage += grown
		else:
			_wdc_add(by_id, order, item, grown)
	# Fire puddle burns of an item or character without a damage line
	# (Arsonist), tracked under the pack's key by the fire_puddle.gd
	# extension. An item with one (Magma Boots) tracks them under its own key,
	# counted above.
	var puddle_done := {}
	for item in RunData.get_player_items_ref(wdc_player_index):
		if puddle_done.has(item.my_id) or seen.has(item.my_id):
			continue
		puddle_done[item.my_id] = true
		var grown: int = _wdc_grown("", WDC_STATS.fire_puddle_key(item.my_id), tracked)
		if grown <= 0:
			continue
		if by_id.has(item.my_id):
			by_id[item.my_id].damage += grown
			by_id[item.my_id].overkill += _wdc_ok_last
		else:
			_wdc_add(by_id, order, item, grown)
	# The Builder's turret, under the level it holds now, counting every
	# level's key.
	for item in RunData.get_player_items_ref(wdc_player_index):
		if not item.my_id.begins_with(WDC_BUILDER_PREFIX) or by_id.has(item.my_id):
			continue
		var grown := 0
		var builder_overkill := 0
		for level in WDC_BUILDER_LEVELS:
			grown += _wdc_grown("", Keys.generate_hash(WDC_BUILDER_PREFIX + str(level)), tracked)
			builder_overkill += _wdc_ok_last
		_wdc_add(by_id, order, item, grown, builder_overkill)

	var sources := []
	for id in order:
		# A row with only overkill (an amp source's share of a kill) stays
		# while Overkill is on.
		if by_id[id].damage > 0 or (by_id[id].overkill > 0 and WDC_OVERKILL.wok_on()):
			sources.append(by_id[id])
	sources.sort_custom(self, "_wdc_more_damage")
	return sources


# Tracking keys of the structures a weapon's effects spawn, and of what those
# structures explode with. Its turrets and dart traps track under the weapon
# tier's own key
# (damage_stats.gd spawn_copy); the item key stays for turrets spawned with the
# fix off. A weapon's landmines (Screwdriver) explode under
# the weapon's own mine key (landmine.gd extension), not the Landmines item's.
static func wdc_structure_keys(weapon) -> Array:
	var keys := []
	for effect in weapon.effects:
		if effect == null:
			continue
		# Turrets the weapon spawns (at wave start or every N kills), with
		# the fix on: tracked under the weapon's own key.
		# One key per tier (my_id); the weapon_id key holds what runs saved
		# before tracked for all tiers.
		if effect is TurretEffect or effect.get("structure_effect") is TurretEffect:
			for spawn_key in [WDC_STATS.weapon_spawn_key(weapon.my_id), WDC_STATS.weapon_spawn_key(weapon.weapon_id)]:
				if not spawn_key in keys:
					keys.append(spawn_key)
		if effect.get("scene") == null or effect.get("stats") == null:
			continue
		if effect.scene.resource_path == WDC_LANDMINE_SCENE:
			var mine_key: int = WDC_STATS.weapon_mine_key(weapon.my_id)
			if not mine_key in keys:
				keys.append(mine_key)
			continue
		var names := [effect.get("tracking_key")]
		if effect is DartTrapEffect and effect.tracking_key == "":
			# Per tier (dart_trap.gd), then the key runs saved before used.
			var dart_key: int = WDC_STATS.weapon_dart_key(weapon.my_id)
			if not dart_key in keys:
				keys.append(dart_key)
			names = [WDC_STATS.DART_TRAP_ID]
		var subs = effect.get("effects")
		if subs is Array:
			for sub in subs:
				if sub != null:
					names.append(sub.get("tracking_key"))
		for key_name in names:
			if key_name is String and key_name != "":
				var key: int = Keys.generate_hash(key_name)
				if not key in keys:
					keys.append(key)
	return keys


# Shares a merged explosion's damage and overkill, all on the first source's
# row, between its sources by the damage each adds.
func _wdc_split_blasts(by_id: Dictionary) -> void:
	for name in WDC_MERGED_BLASTS:
		var weights := {}
		var total := 0
		var first := ""
		for effect in RunData.get_player_effect(Keys.generate_hash(name), wdc_player_index):
			if first == "":
				first = effect.tracking_key
			if effect.added_by_mutation or not by_id.has(effect.tracking_key):
				continue
			var part: int = WeaponService.get_explosion_damage(effect.stats, wdc_player_index)
			weights[effect.tracking_key] = int(weights.get(effect.tracking_key, 0)) + part
			total += part
		if weights.size() < 2 or total <= 0 or not by_id.has(first):
			continue
		for field in ["damage", "overkill"]:
			var pool: int = by_id[first][field]
			for id in weights:
				if id == first:
					continue
				var moved: int = int(float(pool) * weights[id] / total)
				by_id[id][field] += moved
				by_id[first][field] -= moved


func _wdc_held(id: String) -> int:
	var n := 0
	for item in RunData.get_player_items_ref(wdc_player_index):
		if item.my_id == id:
			n += 1
	return n


# overkill: the damage past the kill (wave_overkill), kept apart; -1 takes the
# last _wdc_grown figure's.
func _wdc_add(by_id: Dictionary, order: Array, data, damage: int, overkill := -1) -> void:
	var id: String = data.my_id
	if not by_id.has(id):
		by_id[id] = {
			"id": id,
			"icon": data.icon,
			"tier": data.tier,
			"damage": 0,
			"count": 0,
			"structures": 0,
			"charmed": 0,
			"amp": 0,
			"amp_self": 0,
			"overkill": 0,
		}
		order.append(id)
	by_id[id].damage += damage
	by_id[id].overkill += _wdc_ok_last if overkill < 0 else overkill
	by_id[id].count += 1


# How much a tracked value grew since the wave started. A value below its
# start was reset by the game (the Builder's turret zeroes its key as it
# spawns), so it counts from 0 from then on.
func _wdc_grown(id: String, key: int, tracked: Dictionary) -> int:
	var now: int = _wdc_damage_value(id, tracked.get(key, 0))
	var before: int = _wdc_damage_value(id, _wdc_tracked_at_start.get(key, 0))
	if now < before:
		_wdc_tracked_at_start[key] = 0
		before = 0
	# Giant Belt, Greek Fire and Scared Sausage damage inside this key's hits
	# counts on those items' rows instead (overlap_split.gd).
	# The damage past each kill filed under the key, kept apart (wave_overkill).
	_wdc_ok_last = WDC_OVERKILL.wok_key_noted(key, tracked, _wdc_tracked_at_start)
	return int(max(0, now - before - WDC_SPLIT.wdc_key_taken(wdc_player_index, key)))


func _wdc_damage_value(id: String, value) -> int:
	if value is Array:
		if value.empty():
			return 0
		var sum := 0
		for i in WDC_DAMAGE_ENTRIES.get(id, [0]):
			if i < value.size():
				sum += WDC_STATS.stored_int(value[i])
		return sum
	return WDC_STATS.stored_int(value)


func _wdc_more_damage(a: Dictionary, b: Dictionary) -> bool:
	if a.damage != b.damage:
		return a.damage > b.damage
	return a.id < b.id


func _wdc_make_row() -> Array:
	return WDC_QCP.qcp_make_row(_wdc_grid, _wdc_row_font, _wdc_icon_size, _wdc_left)
