extends "res://ui/menus/shop/base_shop.gd"

# reroll_focus: once a player's shop is emptied (last offer banned, bought,
# stolen or dismantled), the game makes that player's next reroll free, but
# it picks the focus first: the emptied card's deactivate() moves the focus
# (_get_default_focus_control) before on_shop_item_banned and the others
# reach _refresh_bonus_free_reroll, so the old reroll price still counts and
# the focus lands on Go (solo always, co-op when the old price is not
# affordable). When the free reroll appears and the game has just put the
# player's focus on Go, the focus moves to Reroll.
# A reroll moves the player's focus to the first offer still for sale, unless
# the focus was on Reroll (a click or Enter there keeps it there):
# from Go or an offer, a reroll key (F) lands on offer 1. A
# reroll the game refuses (materials short, four locks) leaves the focus.
# Solo (shop.gd here): Down from Reroll with every offer gone goes to the
# weapons (vanilla links it to nothing).

const RRF_TRIES := 4
const RRF_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")


func _on_RerollButton_pressed(player_index: int) -> void:
	var rrf_before = Utils.get_player_focused_control(self, player_index)
	var rrf_count: int = _reroll_count[player_index]
	._on_RerollButton_pressed(player_index)
	if not RRF_SWITCHES.qsw_on("reroll_focus") or _reroll_count[player_index] <= rrf_count:
		return
	if rrf_before != null and rrf_before == _get_reroll_button(player_index):
		return
	rrf_focus_first_offer(player_index)


# Moves the player's focus to the price of the first offer still for sale.
func rrf_focus_first_offer(player_index: int) -> void:
	var container = _get_shop_items_container(player_index)
	if container == null or not is_instance_valid(container):
		return
	for shop_item in container._shop_items:
		if not is_instance_valid(shop_item) or not shop_item.active:
			continue
		var button = shop_item._button
		if button == null or not is_instance_valid(button) or not button.is_visible_in_tree():
			continue
		# The solo shop turns the offers' focus off while an inventory slot
		# has it.
		if button.focus_mode == Control.FOCUS_NONE:
			shop_item.enable_focus()
		Utils.focus_player_control(button, player_index)
		return


func _refresh_bonus_free_reroll(player_index: int) -> void:
	var rrf_was_free: bool = _has_bonus_free_reroll[player_index]
	._refresh_bonus_free_reroll(player_index)
	if not RRF_SWITCHES.qsw_on("reroll_focus"):
		return
	if rrf_was_free or not _has_bonus_free_reroll[player_index]:
		return
	rrf_focus_reroll(player_index)


# Moves the player's focus from Go to Reroll while the reroll is free. The
# game's own focus move can land a frame late (co-op focus emulators, deferred
# grab_focus), so this looks again for up to a few frames while the focus is
# still on nothing or on the emptied card.
func rrf_focus_reroll(player_index: int) -> void:
	for _i in RRF_TRIES:
		if rrf_try_focus(player_index):
			return
		if not is_inside_tree():
			return
		yield(get_tree(), "idle_frame")
		if not is_instance_valid(self) or not RRF_SWITCHES.qsw_on("reroll_focus"):
			return


# True when done: the focus moved to Reroll, or the player's focus is on
# something else they can use (left alone) or the reroll is no longer free.
func rrf_try_focus(player_index: int) -> bool:
	if _reroll_price[player_index] != 0:
		return true
	var go_button = _get_go_button(player_index)
	var reroll_button = _get_reroll_button(player_index)
	if go_button == null or reroll_button == null or not is_instance_valid(reroll_button):
		return true
	if not reroll_button.is_visible_in_tree() or reroll_button.disabled:
		return true
	var focused = Utils.get_player_focused_control(self, player_index)
	if focused == go_button:
		Utils.focus_player_control(reroll_button, player_index)
		return true
	if focused == reroll_button:
		return true
	if focused == null or not is_instance_valid(focused) or not focused.is_visible_in_tree():
		return false
	if focused is BaseButton and focused.disabled:
		return false
	return true
