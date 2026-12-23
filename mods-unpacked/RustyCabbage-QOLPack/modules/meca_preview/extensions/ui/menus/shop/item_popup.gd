extends "res://ui/menus/shop/item_popup.gd"

# meca_preview: while a Mechanize choice is open (Upgrade on an owned weapon,
# Primal Dread), hovering or focusing a choice shows the weapon after that
# choice: the power boost (vanilla's preview) plus the chosen stat, so Damage,
# DPS, Cooldown, Crit and Range show their values after the pick, green or red
# against the weapon now. Leaving the choice shows vanilla's preview again.
#
# The chosen stat is a ModularEffect, a plain stat sum on the player, so the
# preview adds its value to the player's effects for one redraw and takes it
# off again (no signal, stat caches reset both times). The held weapon's stats
# from before are frozen on it for that redraw (weapon_data.gd in this module).

const MPV_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const MPV_META := "qol_mpv_frozen_stats"


# Connected only while the switch is on: the pop-up listens for switch
# changes (shared/switches.gd) and connects or disconnects by the next frame.
func _ready() -> void:
	MPV_SWITCHES.qsw_listen(self)
	mpv_sync()


func mpv_qsw_changed() -> void:
	mpv_sync()


func mpv_sync() -> void:
	var on: bool = MPV_SWITCHES.qsw_on("meca_preview")
	var err := 0
	for index in [0, 1]:
		var button = _effect_button_0 if index == 0 else _effect_button_1
		if button == null:
			continue
		var links := [
			["focus_entered", "mpv_show_option", [index]],
			["mouse_entered", "mpv_show_option", [index]],
			["mouse_exited", "mpv_show_boost", []],
		]
		for link in links:
			var linked: bool = button.is_connected(link[0], self, link[1])
			if on and not linked:
				err += button.connect(link[0], self, link[1], link[2])
			elif not on and linked:
				button.disconnect(link[0], self, link[1])
	if err != OK:
		push_warning("meca_preview: signal connect failed")
	if not on and visible and _pending_upgrade != null and _item_data is WeaponData:
		# A choice shown when the switch went off: draw vanilla's preview.
		_display_upgrade_preview(_pending_upgrade)


func mpv_show_option(index: int) -> void:
	if not MPV_SWITCHES.qsw_on("meca_preview"):
		return
	if _pending_upgrade == null or not visible or _item_data == null or not _item_data is WeaponData:
		return
	if player_index < 0 or player_index >= RunData.get_player_count():
		return
	var options: Array = _get_effect_options(_pending_upgrade)
	if index >= options.size():
		return
	var option = options[index]
	var effects: Dictionary = RunData.get_player_effects(player_index)
	if not effects.has(option.key_hash) or not typeof(effects[option.key_hash]) in [TYPE_INT, TYPE_REAL]:
		_display_upgrade_preview(_pending_upgrade)
		return

	# The amount Effect.apply adds (meca_choice_text.gd uses the same).
	var amount = option.get_applied_value(player_index) if option.has_method("get_applied_value") else option.value
	var before: WeaponStats = _item_data.get_current_stats(player_index)
	_item_data.set_meta(MPV_META, before)
	effects[option.key_hash] += amount
	Utils.reset_stat_cache(player_index)
	_display_upgrade_preview(_pending_upgrade)
	effects[option.key_hash] -= amount
	Utils.reset_stat_cache(player_index)
	_item_data.remove_meta(MPV_META)


func mpv_show_boost() -> void:
	if not MPV_SWITCHES.qsw_on("meca_preview"):
		return
	if _pending_upgrade == null or not visible:
		return
	# Co-op focus is the player's emulator's, not Godot's.
	var focused = Utils.get_player_focused_control(self, player_index)
	if focused == _effect_button_0 or focused == _effect_button_1:
		# Keys or a controller still hold a choice: keep showing it.
		mpv_show_option(0 if focused == _effect_button_0 else 1)
		return
	_display_upgrade_preview(_pending_upgrade)
