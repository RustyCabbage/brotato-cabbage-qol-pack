extends "res://ui/menus/shop/item_popup.gd"

# Weapon popups (shop and wave-end, solo and co-op; the co-op popup extends
# this script):
# - An Upgrades button above Combine. Each press shows the weapon one tier
#   higher (up to the player's top tier), its stats compared with the weapon
#   now, the way vanilla previews the Primal Dread Upgrade button
#   (_display_upgrade_preview); the press after the top tier shows the weapon
#   now again.
# - Hovering or focusing Combine shows the weapon the combine gives; leaving
#   it shows what the Upgrades button had shown.

const CPV_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const CPV_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CPV_TRACKED_META := "qol_tracked_extra"
const CPV_TIER_NAMES := ["I", "II", "III", "IV", "V", "VI"]
# Shift of the DLC curse fields during a preview roll, a multiple of 10.
const CPV_SHIFT := 200

var _cpv_combine_hover := false
var _cpv_step := 0
var _cpv_button: Button = null
# Combine partner, looked up once per shown weapon: the lookup draws a random
# number in a run with both Evolution kinds (get_preferred_flavor).
var _cpv_partner = null
var _cpv_partner_known := false


# No switch check here: the button and signals are made whatever the switch,
# and the handlers and visibility check it, so turning the switch on applies
# to popups already built.
func _ready() -> void:
	if _combine_button == null:
		return
	CPV_SWITCHES.qsw_listen(self)
	var err := 0
	for sig in ["focus_entered", "mouse_entered"]:
		err += _combine_button.connect(sig, self, "cpv_show_combine")
	for sig in ["focus_exited", "mouse_exited"]:
		err += _combine_button.connect(sig, self, "cpv_hide_combine")
	err += connect("meca_upgrade_choice_toggled", self, "cpv_on_meca_choice")
	if _upgrade_button != null:
		# Vanilla's meca preview puts the weapon now back on leaving; show the
		# tier the Upgrades button is on instead, so label and panel agree.
		for sig in ["focus_exited", "mouse_exited"]:
			err += _upgrade_button.connect(sig, self, "cpv_after_meca_hover")
	# Same look, sounds and focus style as Combine; without DUPLICATE_SIGNALS
	# so the copy does not combine when pressed, without groups so nothing
	# that walks Combine's groups finds it.
	_cpv_button = _combine_button.duplicate(DUPLICATE_SCRIPTS)
	_cpv_button.name = "CpvUpgradesButton"
	_cpv_button.unique_name_in_owner = false
	_cpv_button.visible = false
	_cpv_button.text = CPV_TXT.t("combine_preview.upgrades")
	var box: Node = _combine_button.get_parent()
	box.add_child(_cpv_button)
	box.move_child(_cpv_button, _combine_button.get_index())
	err += _cpv_button.connect("pressed", self, "cpv_on_upgrades_pressed")
	if err != OK:
		push_warning("combine_preview: popup signals not connected")
	cpv_update_button()


# Switched off with a higher tier showing: back to the weapon now.
func cpv_qsw_changed() -> void:
	if not CPV_SWITCHES.qsw_on("combine_preview") and (_cpv_step > 0 or _cpv_combine_hover):
		_cpv_step = 0
		_cpv_combine_hover = false
		cpv_show_step(0)
	cpv_update_button()


func display_item_data(item_data: ItemParentData, attachment: Control, is_inventory_element := false) -> void:
	_cpv_step = 0
	_cpv_combine_hover = false
	_cpv_partner = null
	_cpv_partner_known = false
	.display_item_data(item_data, attachment, is_inventory_element)


func _update_button_visibilities() -> void:
	._update_button_visibilities()
	cpv_update_button()


func _update_button_focus_neighbours() -> void:
	._update_button_focus_neighbours()
	if _cpv_button == null or not _cpv_button.visible:
		return
	# Vanilla's chain, with the Upgrades button in its place.
	var shown := []
	for button in [_combine_button, _cpv_button, _upgrade_button, _discard_button, _cancel_button]:
		if button != null and button.visible:
			shown.push_back(button)
	shown.sort_custom(self, "_is_above_in_container")
	for i in shown.size():
		var button: Control = shown[i]
		var above: Control = shown[i - 1] if i > 0 else button
		var below: Control = shown[i + 1] if i < shown.size() - 1 else button
		button.focus_neighbour_top = button.get_path_to(above)
		button.focus_neighbour_bottom = button.get_path_to(below)


func cpv_update_button() -> void:
	if _cpv_button == null:
		return
	var show: bool = (
		CPV_SWITCHES.qsw_on("combine_preview")
		and _item_data != null
		and _pending_upgrade == null
		and should_show_buttons(_item_data, _focused)
		and cpv_max_steps() > 0
	)
	_cpv_button.visible = show
	_cpv_button.focus_mode = _cancel_button.focus_mode
	if not show:
		_cpv_step = 0
	cpv_set_label()
	_update_button_focus_neighbours()


func cpv_set_label() -> void:
	if _cpv_button == null:
		return
	if _cpv_step == 0 or _item_data == null:
		_cpv_button.text = CPV_TXT.t("combine_preview.upgrades")
		return
	var tier: int = _item_data.tier + _cpv_step
	var tier_name: String = CPV_TIER_NAMES[tier] if tier < CPV_TIER_NAMES.size() else str(tier + 1)
	_cpv_button.text = CPV_TXT.t("combine_preview.upgrades_2") % tier_name


func cpv_on_meca_choice(choosing: bool) -> void:
	if _cpv_button == null:
		return
	if choosing:
		_cpv_button.hide()
	else:
		cpv_update_button()


func cpv_after_meca_hover() -> void:
	if _cpv_step > 0 and not _cpv_combine_hover and CPV_SWITCHES.qsw_on("combine_preview"):
		cpv_show_step(_cpv_step)


func cpv_on_upgrades_pressed() -> void:
	if not CPV_SWITCHES.qsw_on("combine_preview") or _pending_upgrade != null:
		return
	var most: int = cpv_max_steps()
	_cpv_step = _cpv_step + 1 if _cpv_step < most else 0
	cpv_set_label()
	cpv_show_step(_cpv_step)


func cpv_show_combine() -> void:
	if not CPV_SWITCHES.qsw_on("combine_preview"):
		return
	if _pending_upgrade != null or not visible or not _combine_button.visible:
		return
	var preview = cpv_get_preview(1, true)
	if preview == null:
		return
	cpv_display(preview, true)
	_cpv_combine_hover = true


func cpv_hide_combine() -> void:
	if not _cpv_combine_hover:
		return
	_cpv_combine_hover = false
	cpv_show_step(_cpv_step)


# Shows the weapon now (step 0) or the weapon `step` tiers higher.
func cpv_show_step(step: int) -> void:
	if _pending_upgrade != null or not visible or _item_data == null:
		return
	var preview = cpv_get_preview(step, _combine_button.visible) if step > 0 else null
	if preview == null:
		# The game's own way back, so the fixes that fit or arrange the
		# pop-up after a preview (Details, columns) run too.
		_hide_upgrade_preview()
		return
	cpv_display(preview, _combine_button.visible)


# The game adds both weapons' tracked figures on a combine (run_data.gd), so
# for the one redraw the held weapon carries its partner's figure in a meta
# that meca_preview's weapon_data.gd adds to the preview's tracking line
# (Thief's Dagger "Materials gained").
func cpv_display(preview, with_partner: bool) -> void:
	var extra := 0
	if with_partner and _cpv_partner_known and _cpv_partner != null and "tracked_value" in _cpv_partner:
		extra = int(_cpv_partner.tracked_value)
	if extra != 0:
		_item_data.set_meta(CPV_TRACKED_META, extra)
	_display_upgrade_preview(preview)
	if _item_data.has_meta(CPV_TRACKED_META):
		_item_data.remove_meta(CPV_TRACKED_META)


# Tiers the held weapon can still go up: its upgrade chain, up to the
# player's top tier (max_weapon_tier, lowered by some characters).
func cpv_max_steps() -> int:
	if not _item_data is WeaponData:
		return 0
	var top = RunData.get_player_effect(Keys.max_weapon_tier_hash, player_index)
	var steps := 0
	var weapon = _item_data
	while weapon.upgrades_into != null and weapon.tier < top:
		steps += 1
		weapon = weapon.upgrades_into
	return steps


# The weapon `steps` combines would give, without their random part. The
# first combine uses the partner the game would pick when the Combine button
# shows (with_partner); later ones combine alone, as a weapon that only
# upgrades by itself would. A cursed result uses the lowest curse the combine
# can roll this wave (the higher of the weapons' curse, the floor
# ItemService._curse_upgrade passes, and the wave's curse minus the largest
# random cut), since a random roll here would use the run's random numbers.
# Plain, mutant and mechanized weapons combine without randomness, so the
# game's own function is used.
func cpv_get_preview(steps: int, with_partner: bool) -> WeaponData:
	if not _item_data is WeaponData or steps < 1 or steps > cpv_max_steps():
		return null
	var weapon = _item_data
	for i in steps:
		var partner = null
		if i == 0 and with_partner:
			if not _cpv_partner_known:
				_cpv_partner = RunData.get_combine_partner(_item_data, player_index)
				_cpv_partner_known = true
			partner = _cpv_partner
		weapon = cpv_combine(weapon, partner)
		if weapon == null:
			return null
	return weapon


func cpv_combine(weapon, partner):
	var plain: bool = not (weapon.is_cursed or weapon.is_meca or weapon.is_mutant)
	var cursed: bool = weapon.is_cursed or (plain and partner != null and partner.is_cursed)
	if not cursed:
		return ItemService.get_combined_weapon(weapon, partner, player_index)
	var result = weapon.upgrades_into
	if not ProgressData.is_curse_active():
		return result
	var dlc = ItemService.get_dlc_data_by_id("abyssal_terrors")
	if dlc == null:
		return result
	var factor: float = ItemService._get_curse_factor(weapon)
	if partner != null:
		factor = max(factor, ItemService._get_curse_factor(partner))
	var lowest: float = (
		(
			dlc.cursed_item_base_percent_modifier
			+ dlc.cursed_item_percent_modifier_increase_each_wave * min(20, RunData.current_wave - 1)
			- dlc.cursed_item_random_percent_modifier
		)
		/ 100.0
	)
	return cpv_curse_at(dlc, result, max(factor, lowest))


# Curses `item` at exactly `modifier`. With randomization off the game's
# _get_cursed_item_effect_modifier rolls max(min_modifier, (base - increase) /
# 100), which is 0.38 and hides a lower true roll before wave 15. For the one
# synchronous curse_item call the base drops by CPV_SHIFT so that roll is
# negative and min_modifier wins; the random and increase fields move with it
# so _get_cursed_stat_threshold (the only other reader, through
# WeaponDamageMultiplierIfStatEffect) sees the same min and max. curse_item
# reads the three fields nowhere else and draws no random number for a weapon.
# All three are restored before return.


func cpv_curse_at(dlc, item, modifier: float):
	var base: int = dlc.cursed_item_base_percent_modifier
	var spread: int = dlc.cursed_item_random_percent_modifier
	var increase: int = dlc.cursed_item_percent_modifier_increase_each_wave
	dlc.cursed_item_base_percent_modifier = base - CPV_SHIFT
	dlc.cursed_item_random_percent_modifier = spread - CPV_SHIFT
	dlc.cursed_item_percent_modifier_increase_each_wave = increase + CPV_SHIFT / 10
	var cursed = dlc.curse_item(item, player_index, true, modifier)
	dlc.cursed_item_base_percent_modifier = base
	dlc.cursed_item_random_percent_modifier = spread
	dlc.cursed_item_percent_modifier_increase_each_wave = increase
	return cursed
