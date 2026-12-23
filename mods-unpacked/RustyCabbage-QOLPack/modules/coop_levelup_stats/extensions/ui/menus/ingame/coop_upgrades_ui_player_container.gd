extends "res://ui/menus/ingame/coop_upgrades_ui_player_container.gd"

# In co-op the level-up screen shows each player's stats only on the third
# page of that player's carousel, away from the upgrade choices. This module
# draws a copy of the primary stats on the choices page while a player picks
# an upgrade: a column beside the choices, which move left to make room. The
# column takes what room the player count leaves (cls_density): full names (2
# players), short names (3), or icons and values only (4). No room, or one
# player: vanilla.
# Hovering or focusing a choice shows, beside each stat it changes, by how
# much (for example "+9").
# The same panel shows while the player looks at an item box. For a
# mechanized item (Primal Dread), the stat choice hovered, focused or else
# selected shows its change the same way.
#
# The rows copy their icon, name, value text and colour from the vanilla
# primary stats container, which vanilla keeps up to date, so caps and DLC
# stats read exactly as on the stats page.

const CLS_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
const CLS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CLS_STAT_CHANGE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/stat_change.gd")
const CLS_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const CLS_NAMES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/stat_names.gd")
const CLS_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const CLS_MAX_PLAYERS := 4
# Above 2 players, full names need this much or they are cut short.
const CLS_FULL_MIN_CROWDED := 300.0
# The column's widest, and per density its least width, the gap to the cards,
# the page margin and the panel's padding.
const CLS_SIDE_MAX_WIDTH := 380.0
const CLS_DENSITIES := {
	"full": {"min": 220.0, "gap": 12.0, "margin": 8.0, "padding": 8.0},
	"short": {"min": 220.0, "gap": 12.0, "margin": 8.0, "padding": 8.0},
	"icons": {"min": 100.0, "gap": 8.0, "margin": 4.0, "padding": 4.0},
}
const CLS_ICON_SIZE := 22.0

# The upgrade whose stat changes are shown, or null.
var cls_hovered_upgrade = null
# "full", "short" or "icons" (CLS_DENSITIES).
var cls_density := ""
var _cls_style: StyleBoxFlat = null

var _cls_panel: PanelContainer = null
var _cls_grid: GridContainer = null
var _cls_rows := []
var _cls_page: MarginContainer = null
var _cls_page_margins := Vector2(-1.0, -1.0)
var _cls_room := 0.0
var _cls_margin := 0.0
var _cls_preview_for = null


# Godot 3 also calls the vanilla _ready, before this one; do not call it here.
func _ready() -> void:
	if not _cls_applies():
		return
	_cls_build()


func update_stats() -> void:
	.update_stats()
	_cls_refresh_values()


# Godot 3 also calls the vanilla _process; do not call it from here.
func _process(_delta: float) -> void:
	if _cls_panel == null or not is_instance_valid(_cls_panel):
		return
	# Off (switched in pause > Options): hidden, the page's margins given back.
	var show: bool = CLS_SWITCHES.qsw_on("coop_levelup_stats") and cls_should_show()
	if not show:
		_cls_panel.visible = false
		_cls_set_page_room(0.0)
		return
	if not _cls_layout():
		_cls_panel.visible = false
		return
	_cls_panel.visible = true
	_cls_update_preview()


func _cls_applies() -> bool:
	if not CLS_SWITCHES.qsw_on("coop_levelup_stats"):
		return false
	if not RunData.is_coop_run or cls_get_layout() == "":
		return false
	if player_index < 0 or player_index >= RunData.get_player_count():
		return false
	return primary_stats_container != null and carousel != null


# True while this player is picking an upgrade or looking at an item box on
# the first carousel page.
func cls_should_show() -> bool:
	if not is_visible_in_tree():
		return false
	if not (_upgrades_container.visible or _items_container.visible):
		return false
	if _checkmark_group.visible or carousel.index != 0:
		return false
	return _cls_get_page() != null


# "side", or "" when this player count stays vanilla.
func cls_get_layout() -> String:
	var count: int = RunData.get_player_count()
	return "side" if count >= 2 and count <= CLS_MAX_PLAYERS else ""


func cls_get_panel() -> PanelContainer:
	return _cls_panel


# Each row: {stat, key_hash, icon, name, value, cap, preview}.
func cls_get_rows() -> Array:
	return _cls_rows


func _cls_build() -> void:
	var overlay = get_node_or_null("MarginContainer/Control")
	if not (overlay is Control):
		return

	_cls_panel = PanelContainer.new()
	_cls_panel.name = "ClsStatsPanel"
	_cls_panel.visible = false
	_cls_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cls_panel.theme = primary_stats_container.theme
	_cls_style = StyleBoxFlat.new()
	_cls_style.bg_color = CLS_PALETTE.QPL_SHADE
	_cls_style.set_corner_radius_all(8)
	_cls_panel.add_stylebox_override("panel", _cls_style)

	_cls_grid = GridContainer.new()
	_cls_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cls_grid.add_constant_override("vseparation", 2)
	_cls_panel.add_child(_cls_grid)

	for stat in primary_stats_container.primary_stats:
		_cls_rows.append(_cls_make_row(stat))

	overlay.add_child(_cls_panel)
	_cls_set_density("full")


func _cls_make_row(stat) -> Dictionary:
	var box := HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_constant_override("separation", 6)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var icon := TextureRect.new()
	icon.rect_min_size = Vector2(CLS_ICON_SIZE, CLS_ICON_SIZE)
	icon.expand = true
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(icon)

	var name_label := Label.new()
	name_label.clip_text = true
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(name_label)

	# The cap part (gray_useless_stats) sits flush against the value, in its
	# own gray.
	var figures := HBoxContainer.new()
	figures.mouse_filter = Control.MOUSE_FILTER_IGNORE
	figures.add_constant_override("separation", 0)
	box.add_child(figures)
	var value_label := Label.new()
	figures.add_child(value_label)
	var gray_label := Label.new()
	gray_label.visible = false
	figures.add_child(gray_label)

	var preview_label := Label.new()
	preview_label.visible = false
	box.add_child(preview_label)

	_cls_grid.add_child(box)
	return {
		"stat": stat,
		"key_hash": stat.key_hash,
		"box": box,
		"icon": icon,
		"name": name_label,
		"value": value_label,
		"cap": gray_label,
		"preview": preview_label,
	}


func _cls_set_density(density: String) -> void:
	if density == cls_density:
		return
	cls_density = density
	var padding: float = CLS_DENSITIES[density].padding
	_cls_style.content_margin_left = padding
	_cls_style.content_margin_right = padding
	_cls_style.content_margin_top = CLS_DENSITIES.full.padding
	_cls_style.content_margin_bottom = CLS_DENSITIES.full.padding
	for row in _cls_rows:
		row.name.visible = density != "icons"
		row.box.add_constant_override("separation", 5 if density == "icons" else 6)
	_cls_refresh_values()


func _cls_refresh_values() -> void:
	for row in _cls_rows:
		var stat = row.stat
		if not is_instance_valid(stat):
			continue
		row.icon.texture = stat._icon.texture
		var short: bool = cls_density == "short" and CLS_NAMES.QSN_SHORT.has(stat.key)
		row.name.text = CLS_TXT.t(CLS_NAMES.QSN_SHORT[stat.key]) if short else stat._label.text
		row.value.text = stat._value.text
		# gray_useless_stats puts an over-cap stat's second figure beside it.
		var cap_label = stat._value.get_parent().get_node_or_null(CLS_CONTRACTS.QCT_GUS_CAP_LABEL)
		# No room for it beside the icons alone.
		row.cap.visible = cap_label != null and cap_label.visible and cls_density != "icons"
		if row.cap.visible:
			row.cap.text = cap_label.text
			row.cap.add_color_override("font_color", cap_label.get_color("font_color"))
		row.value.add_color_override("font_color", stat._value.get_color("font_color"))
		row.name.add_color_override("font_color", stat._label.get_color("font_color"))
	# Values changed, so any preview shown is stale.
	_cls_preview_for = null


func _cls_get_page() -> MarginContainer:
	if _cls_page != null and is_instance_valid(_cls_page):
		return _cls_page
	var page = carousel.get_content_element(0)
	if not (page is MarginContainer):
		return null
	_cls_page = page
	_cls_page_margins = Vector2(page.get_constant("margin_left"), page.get_constant("margin_right"))
	return _cls_page


# Width of the widest upgrade card, or of the item box and its buttons: the
# space the page content needs.
func _cls_card_width() -> float:
	if _items_container.visible:
		return _items_container.get_combined_minimum_size().x
	var width := 0.0
	for upgrade_ui in _get_upgrade_uis():
		width = max(width, upgrade_ui.get_combined_minimum_size().x)
	return width


# Moves the choices left by `room` pixels (0 restores the vanilla margins),
# with `margin` pixels of page left at each side.
func _cls_set_page_room(room: float, margin := 8.0) -> void:
	var page := _cls_get_page()
	if page == null or _cls_page_margins.x < 0.0:
		return
	# A theme override relayouts the page and its parents, and this runs every
	# frame (also all wave long, while the screen is hidden): only on change.
	room = max(room, 0.0)
	if is_equal_approx(room, _cls_room) and is_equal_approx(margin, _cls_margin):
		return
	_cls_room = room
	_cls_margin = margin
	if room <= 0.0:
		page.add_constant_override("margin_left", int(_cls_page_margins.x))
		page.add_constant_override("margin_right", int(_cls_page_margins.y))
		return
	page.add_constant_override("margin_left", int(min(_cls_page_margins.x, margin)))
	page.add_constant_override("margin_right", int(margin + room))


# The widest density that fits beside choices `card` wide in `width`, or "".
func _cls_fitting_density(width: float, card: float) -> String:
	for density in CLS_DENSITIES:
		var d: Dictionary = CLS_DENSITIES[density]
		var least: float = d.min
		if density == "full" and RunData.get_player_count() > 2:
			least = CLS_FULL_MIN_CROWDED
		if width - card - d.gap - 2.0 * d.margin >= least:
			return density
	return ""


# Places the panel. Returns false when it does not fit.
func _cls_layout() -> bool:
	var page := _cls_get_page()
	var content = page.get_parent()
	if not (content is Control):
		return false
	var overlay: Control = _cls_panel.get_parent()
	var area: Rect2 = content.get_global_rect()
	var origin: Vector2 = overlay.rect_global_position

	var card: float = _cls_card_width()
	var density := _cls_fitting_density(area.size.x, card)
	if density == "":
		# Too narrow (an item box with 4 players, a smaller window): vanilla.
		_cls_set_page_room(0.0)
		return false
	_cls_set_density(density)
	var d: Dictionary = CLS_DENSITIES[density]
	var side_width: float = min(area.size.x - card - d.gap - 2.0 * d.margin, CLS_SIDE_MAX_WIDTH)
	var room: float = side_width + d.gap
	_cls_set_page_room(room, d.margin)
	_cls_panel.rect_size = Vector2(side_width, 0.0)
	# Beside the centred cards, so the pair sits mid-column, its top level with
	# theirs. The item box fills the whole page width left of the margin, so
	# there the panel stays at the column's right.
	var middle: float = area.position.x + d.margin + (area.size.x - 2.0 * d.margin - room) / 2.0
	var left: float = middle + card / 2.0 + d.gap
	if _items_container.visible:
		left = area.end.x - side_width
	var height: float = _cls_panel.get_combined_minimum_size().y
	var top: float = clamp(
		_cls_choices_top(area.position.y), area.position.y, max(area.position.y, area.end.y - height)
	)
	_cls_panel.rect_position = Vector2(left - origin.x, top - origin.y)
	return true


# The top of the choices (or of the item box and its buttons) on screen;
# `fallback` when none shows.
func _cls_choices_top(fallback: float) -> float:
	var nodes: Array = _items_container.get_children() if _items_container.visible else _get_upgrade_uis()
	var top := INF
	for node in nodes:
		if node is Control and node.visible and node.rect_size.y > 0.0:
			top = min(top, node.get_global_rect().position.y)
	return fallback if top == INF else top


# The upgrade under the mouse (mouse-and-keyboard player only), else the one
# this player's cursor is on. On an item box: the mechanized item's stat
# choice (an EffectOption) picked the same way, else the selected one.
func _cls_get_hovered_upgrade():
	if _items_container.visible:
		return _cls_get_hovered_meca_option()
	if _cls_uses_mouse():
		for upgrade_ui in _get_upgrade_uis():
			if upgrade_ui.visible and upgrade_ui.button.is_hovered():
				return upgrade_ui.upgrade_data
	if focus_emulator != null and is_instance_valid(focus_emulator):
		var focused = focus_emulator.focused_control
		for upgrade_ui in _get_upgrade_uis():
			if upgrade_ui.visible and focused == upgrade_ui.button:
				return upgrade_ui.upgrade_data
	return null


func _cls_get_hovered_meca_option():
	if _item_data == null or not _item_data.is_meca or not _meca_effect_container.visible:
		return null
	var options := []
	for effect in _item_data.effects:
		if effect is EffectOption:
			options.append(effect)
	if options.size() < 2:
		return null
	var buttons := [_meca_effect_button_0, _meca_effect_button_1]
	if _cls_uses_mouse():
		for i in 2:
			if buttons[i].is_hovered():
				return options[i]
	if focus_emulator != null and is_instance_valid(focus_emulator):
		for i in 2:
			if focus_emulator.focused_control == buttons[i]:
				return options[i]
	if _meca_effect_choice_selected == 0 or _meca_effect_choice_selected == 1:
		return options[_meca_effect_choice_selected]
	return null


func _cls_uses_mouse() -> bool:
	if player_index >= CoopService.connected_players.size():
		return false
	return not CoopService.is_player_using_gamepad(player_index)


func _cls_update_preview() -> void:
	var upgrade = _cls_get_hovered_upgrade()
	cls_hovered_upgrade = upgrade
	if upgrade == _cls_preview_for and upgrade != null:
		return
	_cls_preview_for = upgrade
	for row in _cls_rows:
		var shown: int = cls_get_shown_change(upgrade, row.key_hash)
		row.preview.visible = shown != 0
		if shown == 0:
			continue
		row.preview.text = CLS_STAT_CHANGE.qch_text(shown)
		row.preview.add_color_override("font_color", CLS_STAT_CHANGE.qch_color(shown))


# The change on the stats page (shared/stat_change.gd, which the solo
# end-of-wave screen uses too).
func cls_get_shown_change(upgrade, key_hash: int) -> int:
	return CLS_STAT_CHANGE.qch_shown_change(upgrade, key_hash, player_index, _item_data)


# How much `upgrade` would add to the shown value of a stat
# (shared/stat_change.gd).
func cls_get_stat_change(upgrade, key_hash: int) -> float:
	return CLS_STAT_CHANGE.qch_stat_change(upgrade, key_hash, player_index, _item_data)
