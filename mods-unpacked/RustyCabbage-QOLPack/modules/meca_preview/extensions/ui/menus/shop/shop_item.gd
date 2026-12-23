extends "res://ui/menus/shop/shop_item.gd"

# meca_preview: a meca weapon offered in the shop (Primal Dread) shows its two
# Mechanize choices on the card. Hovering or focusing a choice shows the
# weapon's stats with that choice taken, and once one is picked the stats stay
# shown with it until the weapon is bought or the card changes. The card's own
# text and the item pop-up showing the offer (co-op hover pop-up, the co-op
# style solo shop's Details panel) are redrawn. weapon_data.gd in this module
# works the stats out from the meta set here.

const MPV_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const MPV_CHOICE_META := "qol_mpv_offer_choice"
const MPV_WRAP_META := "qol_mpv_offer_wrapped"

# The choice under the mouse, -1 for none.
var _mpv_hover := -1


# Connected only while the switch is on: the card listens for switch changes
# (shared/switches.gd) and connects or disconnects by the next frame.
func _ready() -> void:
	MPV_SWITCHES.qsw_listen(self)
	mpv_sync()


func mpv_qsw_changed() -> void:
	mpv_sync()


# [node, signal, method, binds, flags] of every connection the preview uses.
func mpv_links() -> Array:
	var links := []
	for index in [0, 1]:
		var button = _effect_button_0 if index == 0 else _effect_button_1
		if not button is Control:
			continue
		links.append([button, "mouse_entered", "mpv_offer_hover", [index], 0])
		links.append([button, "mouse_exited", "mpv_offer_hover", [-1], 0])
		links.append([button, "focus_entered", "mpv_offer_update", [], CONNECT_DEFERRED])
		links.append([button, "focus_exited", "mpv_offer_update", [], CONNECT_DEFERRED])
		# After a pick the game moves focus to the price, and the layout's
		# Details panel redraws the offer without the player's stats holding
		# the choice: draw it again after that.
		links.append([button, "pressed", "mpv_offer_update", [true], CONNECT_DEFERRED])
	# The price taking focus (after a pick, or by keys) makes the layout's
	# Details panel redraw the offer the plain way; draw the pick again.
	if _button is Control:
		links.append([_button, "focus_entered", "mpv_offer_update", [true], CONNECT_DEFERRED])
		links.append([_button, "mouse_entered", "mpv_offer_update", [true], CONNECT_DEFERRED])
	return links


func mpv_sync() -> void:
	var on: bool = MPV_SWITCHES.qsw_on("meca_preview")
	var err := 0
	for link in mpv_links():
		var linked: bool = link[0].is_connected(link[1], self, link[2])
		if on and not linked:
			err += link[0].connect(link[1], self, link[2], link[3], link[4])
		elif not on and linked:
			link[0].disconnect(link[1], self, link[2])
	if err != OK:
		push_warning("meca_preview: signal connect failed")
	if not on and item_data != null and item_data.has_meta(MPV_CHOICE_META):
		# A choice shown when the switch went off: draw the plain offer.
		_mpv_hover = -1
		mpv_offer_update()


func set_shop_item(p_item_data: ItemParentData, p_wave_value: int = RunData.current_wave) -> void:
	# A new offer (or a locked one in the next shop) starts with no choice.
	_mpv_hover = -1
	# The old offer may stay on show elsewhere (a pop-up): drop its choice.
	if item_data != null and item_data.has_meta(MPV_CHOICE_META):
		item_data.remove_meta(MPV_CHOICE_META)
	if p_item_data != null and p_item_data.has_meta(MPV_CHOICE_META):
		p_item_data.remove_meta(MPV_CHOICE_META)
	.set_shop_item(p_item_data, p_wave_value)


func mpv_offer_hover(index: int) -> void:
	_mpv_hover = index
	mpv_offer_update()


# The choice to preview: under the mouse, else focused, else picked.
func mpv_offer_index() -> int:
	if _mpv_hover >= 0:
		return _mpv_hover
	var focused = get_focus_owner()
	if focused != null and focused == _effect_button_0:
		return 0
	if focused != null and focused == _effect_button_1:
		return 1
	return effect_choice_selected


func mpv_offer_update(force := false) -> void:
	if item_data == null or not item_data is WeaponData:
		return
	var option = null
	if MPV_SWITCHES.qsw_on("meca_preview") and active and item_data.is_meca:
		var index := mpv_offer_index()
		var options := []
		for effect in item_data.effects:
			if effect is EffectOption:
				options.append(effect)
		if index >= 0 and index < options.size():
			option = options[index]
	var old = item_data.get_meta(MPV_CHOICE_META) if item_data.has_meta(MPV_CHOICE_META) else null
	if option == old and not (force and option != null):
		return
	if option == null:
		item_data.remove_meta(MPV_CHOICE_META)
	else:
		item_data.set_meta(MPV_CHOICE_META, option)
	mpv_redraw()


# Redraws with the choice in the player's stats too, so figures other fixes
# read from the player (attack speed in the DPS and cooldown lines) include
# it; weapon_data.gd then adds nothing more.
func mpv_redraw() -> void:
	var option = item_data.mpv_offer_choice() if item_data.has_method("mpv_offer_choice") else null
	if option == null or not item_data.mpv_can_add(option, player_index):
		mpv_draw()
		return
	var effects: Dictionary = RunData.get_player_effects(player_index)
	var amount = item_data.mpv_amount(option, player_index)
	effects[option.key_hash] += amount
	item_data.set_meta(MPV_WRAP_META, true)
	Utils.reset_stat_cache(player_index)
	mpv_draw()
	effects[option.key_hash] -= amount
	item_data.remove_meta(MPV_WRAP_META)
	Utils.reset_stat_cache(player_index)


func mpv_draw() -> void:
	_item_description.set_item(item_data, player_index)
	if effect_choice_replaces_category:
		_item_description.set_effect_choice_under_name(item_data.is_meca)
	var shop = get_parent()
	while shop != null and not shop.has_method("_get_item_popup"):
		shop = shop.get_parent()
	if shop == null:
		return
	var popup = shop._get_item_popup(player_index)
	if popup != null and is_instance_valid(popup) and popup.visible and popup.get("_item_data") == item_data:
		popup._panel.set_data(item_data, player_index)
