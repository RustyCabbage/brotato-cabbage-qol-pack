extends "res://ui/menus/shop/item_popup.gd"

# wave_damage_counter: under a weapon's "Damage dealt last wave" line in the
# shop and inventory popups, adds this copy's share of the player's damage that
# wave, of the team's in co-op, and the damage of all its tiers and copies over
# the run so far with that figure's share of the run. The
# damage line includes the structures the weapon spawned. A held item that
# dealt damage last wave gets the same kind of box. Keeps the box
# tall enough for its text.

const WDC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WDC_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const WDC_STATS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/damage_stats.gd")
const WDC_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
# Forced layouts of the last-wave box per item shown, so a layout that never
# settles cannot cost a full sort every frame.
const WDC_MAX_RELAYOUTS := 8

var _wdc_relayouts := 0


func display_item_data(item_data: ItemParentData, attachment: Control, is_inventory_element := false) -> void:
	_wdc_relayouts = 0
	# No height left over from the last item shown.
	if _last_wave_info_container != null:
		_last_wave_info_container._description.rect_min_size.y = 0
	.display_item_data(item_data, attachment, is_inventory_element)
	if not WDC_SWITCHES.qsw_on("wave_damage_counter"):
		return
	if not is_inventory_element:
		return
	# A held item that dealt damage last wave gets the same box weapons have.
	# The Builder's turret's box (the game's) gets this wave's figure and shares.
	if item_data is ItemData:
		var builder: bool = _last_wave_info_container.visible
		var item_lines: String = WDC_STATS.item_tooltip_lines(item_data, player_index, not builder)
		if item_lines == "":
			return
		if builder:
			# The game's figure is one level's key, or a run total when the
			# player holds no ranged weapon; this wave's damage over all levels.
			var damage: int = WDC_STATS.item_wave_damage(player_index, item_data.my_id)
			_last_wave_info_container.display(
				(
					Text.text("DAMAGE_DEALT_LAST_WAVE", [WDC_FIGURES.qfg_int(damage)], [Sign.POSITIVE])
					+ "\n"
					+ WDC_PALETTE.qpl_wrap(WDC_PALETTE.QPL_INFO, item_lines)
				)
			)
		else:
			_last_wave_info_container.display(WDC_PALETTE.qpl_wrap(WDC_PALETTE.QPL_INFO, item_lines))
		call_deferred("set_pos_from", attachment, _panel)
		return
	if not item_data is WeaponData:
		return
	# The game's figure counts the weapon's hits; its structures' damage
	# (Wrench turrets, Screwdriver landmines, Awl dart traps) and that of the
	# enemies it charmed (Flute) and its damage-amp bonus (Lute) are added.
	var extra: int = (
		WDC_STATS.weapon_structure_damage(item_data, player_index)
		+ WDC_STATS.weapon_charm_damage(item_data, player_index)
		+ WDC_STATS.weapon_amp_damage(item_data, player_index)
	)
	# Giant Belt, Greek Fire and Scared Sausage damage inside the game's
	# figure is taken off (overlap_split.gd), so the line matches the shares.
	var total: int = WDC_STATS.weapon_wave_damage(item_data, player_index)
	if extra > 0 or total != item_data.dmg_dealt_last_wave:
		_last_wave_info_container.display(
			Text.text("DAMAGE_DEALT_LAST_WAVE", [WDC_FIGURES.qfg_int(total)], [Sign.POSITIVE])
		)
	if not _last_wave_info_container.visible:
		return
	var lines: String = WDC_STATS.tooltip_lines(item_data, player_index)
	if lines == "":
		return
	var label = _last_wave_info_container._description
	label.bbcode_text += "\n" + WDC_PALETTE.qpl_wrap(WDC_PALETTE.QPL_INFO, lines)
	# Place the popup again once the taller box has its size, so it stays on
	# screen.
	call_deferred("set_pos_from", attachment, _panel)


# The box's text grows after the game sized it; its RichTextLabel does not
# always report the new height, so the box would leave the added lines outside.
# Sets the label's minimum height to its content every frame while shown (the
# popup resizes itself every frame). The label's own minimum
# (fit_content_height) wraps its lines at its current width first; the
# content height alone can be the last width's. If the box still ends above
# the label's text (a container above it kept a stale size; seen in the solo
# shop's Details panel, 2026-12-16), the chain is marked changed and laid out
# at once.
func _process(_delta: float) -> void:
	if not WDC_SWITCHES.qsw_on("wave_damage_counter"):
		return
	if not visible or not _last_wave_info_container.visible:
		return
	var label = _last_wave_info_container._description
	# Before the label has a width its own minimum wraps every word.
	var height: float = label.get_content_height()
	if label.rect_size.x > 1.0:
		height = max(label.get_minimum_size().y, height)
	if height > 0.0 and abs(label.rect_min_size.y - height) > 0.5:
		label.rect_min_size.y = height
	if label.rect_size.x <= 1.0 or _wdc_relayouts >= WDC_MAX_RELAYOUTS or not wdc_box_short(label, height):
		return
	_wdc_relayouts += 1
	var node: Node = label
	while node is Control and node != self:
		node.minimum_size_changed()
		node = node.get_parent()
	rect_size = Vector2.ZERO
	wdc_sort_under(self)


# True when the box's panel ends above the label's text (the panel's bottom
# border and the margin under the label included).
func wdc_box_short(label: Control, height: float) -> bool:
	var panel: Control = _last_wave_info_container._panel_container
	var margin: Node = label.get_parent()
	if not margin is Control or margin.get_parent() != panel:
		return label.rect_size.y + 0.5 < height
	var below: float = panel.rect_size.y - margin.rect_position.y - label.rect_position.y
	var under: float = margin.rect_size.y - label.rect_position.y - label.rect_size.y
	var style: StyleBox = panel.get_stylebox("panel")
	var border: float = style.get_margin(MARGIN_BOTTOM) if style != null else 0.0
	return label.rect_size.y + 0.5 < height or below + 0.5 < height + max(0.0, under) + border


func wdc_sort_under(node: Node) -> void:
	if node is Container and node.has_method("_sort_children"):
		node.call("_sort_children")
	for child in node.get_children():
		if child is Control and child.visible and child.get_child_count() > 0:
			wdc_sort_under(child)
