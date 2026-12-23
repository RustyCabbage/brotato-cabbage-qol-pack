extends "res://ui/menus/shop/reroll_button.gd"

# Hovering or selecting a Reroll button (shop, level-up, solo and co-op)
# shows a small panel with the chance of each rarity for each item or upgrade
# the next reroll draws, from the game's own tier table and the player's luck
# at that moment. In the shop it counts the "+N tier on reroll" items (the
# game applies the first one listed) and notes when the player's weapons are
# limited to some tiers. On a level-up screen it uses the level being chosen
# for, which the game uses in place of the wave.

const RRO_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const RRO_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const RRO_ODDS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/reroll_odds/rarity_odds.gd")
const RRO_PANEL := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/info_panel.gd")
const RRO_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const RRO_DIM := RRO_PALETTE.QPL_INFO_COLOR
const RRO_FADED_ALPHA := 0.55
const RRO_SIGNALS := [
	["mouse_entered", "_rro_on_mouse_entered"],
	["mouse_exited", "_rro_on_mouse_exited"],
	["focus_entered", "_rro_on_focus_entered"],
	["focus_exited", "_rro_on_focus_exited"],
	["visibility_changed", "_rro_update"],
	["tree_exiting", "_rro_on_tree_exiting"],
]

var rro_player_index := 0
var _rro_odds = null
var _rro_panel: PanelContainer = null
var _rro_hovered := false
var _rro_focused := false
# Whether the cursor was hidden at the last look (_rro_update).
var _rro_cursor_hidden := false


# The button listens for switch changes (shared/switches.gd): its signals are
# connected only while the switch is on, and a change mid-shop connects or
# disconnects them by the next frame, so the panel shows at the next hover or
# focus without waiting for a reroll.
func init(value: int, player_index: int) -> void:
	.init(value, player_index)
	rro_player_index = player_index
	RRO_SWITCHES.qsw_listen(self)
	if not RRO_SWITCHES.qsw_on("reroll_odds"):
		return
	_rro_connect()
	# init runs again after each reroll and before a level-up screen sets its
	# level, so refresh once the caller is done.
	call_deferred("_rro_update")


# Keys hide the cursor and mouse motion shows it, with no signal for either;
# InputService changes the mode after this, so look again when it has.
func _input(_event: InputEvent) -> void:
	if _rro_hovered and RRO_SWITCHES.qsw_on("reroll_odds"):
		call_deferred("_rro_follow_cursor")


func _rro_follow_cursor() -> void:
	if (Input.get_mouse_mode() == Input.MOUSE_MODE_HIDDEN) != _rro_cursor_hidden:
		_rro_update()


func rro_qsw_changed() -> void:
	if RRO_SWITCHES.qsw_on("reroll_odds"):
		_rro_connect()
		_rro_focused = has_focus()
	else:
		_rro_disconnect()
		_rro_hovered = false
		_rro_focused = false
		RRO_PANEL.qip_free(_rro_panel)
		_rro_panel = null
	_rro_update()


func _rro_connect() -> void:
	for pair in RRO_SIGNALS:
		if not is_connected(pair[0], self, pair[1]):
			var err: int = connect(pair[0], self, pair[1])
			if err != OK:
				push_warning("reroll_odds: could not connect %s" % pair[0])


func _rro_disconnect() -> void:
	for pair in RRO_SIGNALS:
		if is_connected(pair[0], self, pair[1]):
			disconnect(pair[0], self, pair[1])


func _rro_on_mouse_entered() -> void:
	_rro_hovered = true
	_rro_update()


# Moving the mouse onto the button also gives it focus, which stays after the
# mouse leaves; the panel should not, so leaving clears both.
func _rro_on_mouse_exited() -> void:
	_rro_hovered = false
	_rro_focused = false
	_rro_update()


func _rro_on_focus_entered() -> void:
	_rro_focused = true
	_rro_update()


func _rro_on_focus_exited() -> void:
	_rro_focused = false
	_rro_update()


func _rro_on_tree_exiting() -> void:
	_rro_hovered = false
	_rro_focused = false
	RRO_PANEL.qip_free(_rro_panel)
	_rro_panel = null


func rro_is_showing() -> bool:
	return _rro_panel != null and _rro_panel.visible


func rro_get_panel() -> Control:
	return _rro_panel


func _rro_update() -> void:
	_rro_cursor_hidden = Input.get_mouse_mode() == Input.MOUSE_MODE_HIDDEN
	var show: bool = (
		RRO_SWITCHES.qsw_on("reroll_odds")
		and ((_rro_hovered and not _rro_cursor_hidden) or _rro_focused)
		and is_inside_tree()
		and is_visible_in_tree()
		and get_parent() != null
	)
	if not show:
		RRO_PANEL.qip_hide(_rro_panel)
		return
	# The pack's info panel (shared/info_panel.gd), in a layer of its own
	# beside the button, below it with the right edges lined up.
	if not RRO_PANEL.qip_valid(_rro_panel):
		_rro_panel = RRO_PANEL.qip_build(self, self)
	RRO_PANEL.qip_fill(_rro_panel, rro_get_lines())
	RRO_PANEL.qip_place(_rro_panel, self, RRO_PANEL.QipAlign.RIGHT)


# The panel's rows as [text, colour] (rarity rows add name and value, drawn
# in two columns): a title, the wave or level and
# luck, one row per rarity, then notes.
func rro_get_lines() -> Array:
	if _rro_odds == null:
		_rro_odds = RRO_ODDS.new()
	var luck: float = Utils.get_stat(Keys.stat_luck_hash, rro_player_index)
	var tiers_data: Array = ItemService._tiers_data
	var level_screen = _rro_level_screen()
	var lines := []
	var chances: Array
	var notes := []
	if level_screen != null:
		var level: int = int(level_screen.get("_level"))
		chances = _rro_odds.level_chances(tiers_data, level, luck / 100.0)
		lines.append([RRO_TXT.t("reroll_odds.odds_per_upgrade"), Color.white])
		lines.append([RRO_TXT.t("reroll_odds.level_luck") % [level, int(round(luck))], RRO_DIM])
	else:
		var wave: int = RunData.current_wave
		var increase := _rro_shop_increase_tier()
		chances = _rro_odds.roll_chances(tiers_data, wave, luck / 100.0, increase)
		lines.append([RRO_TXT.t("reroll_odds.odds_per_item"), Color.white])
		lines.append([RRO_TXT.t("reroll_odds.luck") % [_rro_wave_text(wave), int(round(luck))], RRO_DIM])
		if increase != 0:
			notes.append(RRO_TXT.t("reroll_odds.tier_from_items") % increase)
		var weapon_note := _rro_weapon_note()
		if weapon_note != "":
			notes.append(weapon_note)
	for tier in chances.size():
		var colour: Color = rro_tier_colour(tier)
		# A rarity that cannot roll keeps its colour, faded, so the four rows
		# always read as the four rarities.
		if chances[tier] <= 0.0:
			colour.a = RRO_FADED_ALPHA
		var tier_name: String = tr(ItemService.get_tier_text(tier))
		var share: String = rro_percent(chances[tier])
		lines.append(["%s  %s" % [tier_name, share], colour, tier_name, share])
	for note in notes:
		lines.append([note, RRO_DIM])
	return lines


# The game's own rarity colour (the player can change them in the options);
# Common has none, so white.
func rro_tier_colour(tier: int) -> Color:
	if tier <= 0:
		return Color.white
	return ItemService.get_color_from_tier(tier)


static func rro_percent(p: float) -> String:
	if p <= 0.0:
		return "0%"
	if p >= 1.0:
		return "100%"
	if p < 0.001:
		return "<0.1%"
	return "%.1f%%" % (p * 100.0)


# The level-up container that owns this button, if any: it is the one that
# rolls upgrades by level.
func _rro_level_screen() -> Node:
	var node = get_parent()
	while node != null:
		if node.has_method("show_upgrades_for_level") and node.get("_level") != null:
			return node
		node = node.get_parent()
	return null


# base_shop.fill_shop_items uses the first "+N tier on reroll" effect listed.
func _rro_shop_increase_tier() -> int:
	var effects = RunData.get_player_effect(Keys.increase_tier_on_reroll_hash, rro_player_index)
	if not effects is Array or effects.empty():
		return 0
	var first = effects[0]
	if not first is Array or first.size() < 2:
		return 0
	return int(first[1])


func _rro_weapon_note() -> String:
	var lowest: int = int(RunData.get_player_effect(Keys.min_weapon_tier_hash, rro_player_index))
	var highest: int = int(RunData.get_player_effect(Keys.max_weapon_tier_hash, rro_player_index))
	lowest = int(clamp(lowest, 0, RRO_ODDS.RRO_LEGENDARY))
	highest = int(clamp(highest, lowest, RRO_ODDS.RRO_LEGENDARY))
	if lowest == 0 and highest == RRO_ODDS.RRO_LEGENDARY:
		return ""
	if lowest == highest:
		return RRO_TXT.t("reroll_odds.weapons_only") % tr(ItemService.get_tier_text(lowest))
	return (
		RRO_TXT.t("reroll_odds.weapons_to_only")
		% [tr(ItemService.get_tier_text(lowest)), tr(ItemService.get_tier_text(highest))]
	)


func _rro_wave_text(wave: int) -> String:
	var text: String = Text.text("WAVE", [str(wave)])
	if text == "" or text.find("WAVE") >= 0:
		return RRO_TXT.t("reroll_odds.wave") % wave
	return text
