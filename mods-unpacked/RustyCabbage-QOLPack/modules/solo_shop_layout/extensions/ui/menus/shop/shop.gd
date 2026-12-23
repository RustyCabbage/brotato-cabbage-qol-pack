extends "res://ui/menus/shop/shop.gd"

# solo_shop_layout: the solo shop in the shape of a 2-player co-op shop
# column (shop_layout.gd builds it): the four offers as rows one under the
# other with the weapons and items below them, a Details panel that shows the
# full text of the focused offer or inventory slot (the game's item pop-up,
# held in place there by item_popup.gd), and the stats column as before.
# Up and down move between the rows, right from a row's price reaches Lock.
#
# Godot 3 calls the vanilla _ready as well as this one; do not call it here.

const SSL_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const SSL_LAYOUT_PATH := "res://mods-unpacked/RustyCabbage-QOLPack/modules/solo_shop_layout/shop_layout.gd"
const SSL_PAGE_KEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/coop_shop_hotkeys/page_keys.gd")

var ssl_layout = null
# The offers the game's set bonus and tags pop-ups were last shown for.
var ssl_synergy_offer = null
var ssl_tags_offer = null
# The item each of those offers held when its pop-up was shown.
var ssl_synergy_data = null
var ssl_tags_data = null


func _ready() -> void:
	if RunData.is_coop_run or not SSL_SWITCHES.qsw_on("solo_shop_layout"):
		return
	ssl_layout = load(SSL_LAYOUT_PATH).new()
	ssl_layout.name = "SoloShopLayout"
	add_child(ssl_layout)
	ssl_layout.setup(self)


# Once built, the layout stays until the shop closes whatever the switch (the
# game's links do not fit the moved cards), so this follows the layout.
func _update_shop_items_focus_neighbours() -> void:
	._update_shop_items_focus_neighbours()
	if ssl_built():
		ssl_layout.link_rows()


func ssl_built() -> bool:
	return ssl_layout != null and is_instance_valid(ssl_layout) and ssl_layout.built


# A reroll by key (F) left the focus on the offer it had, which now shows a
# new item in Details: the focus leaves the offers, so
# Details shows the first offer as with nothing focused. A reroll by a click
# or Enter on Reroll keeps the focus on Reroll; a gamepad keeps its focus. A
# reroll the game refuses (gold short, four locks) leaves the offers as they
# were, and the focus with them. With reroll_focus on, that fix moves the
# focus to the first offer instead.
func _on_RerollButton_pressed(player_index: int) -> void:
	var rerolls_before: int = _reroll_count[player_index]
	._on_RerollButton_pressed(player_index)
	if ssl_built() and _reroll_count[player_index] > rerolls_before:
		ssl_clear_offer_focus()
		call_deferred("ssl_clear_offer_focus")


func ssl_clear_offer_focus() -> void:
	if not ssl_built() or not SSL_SWITCHES.qsw_on("solo_shop_layout"):
		return
	# reroll_focus puts the focus on the first offer after a reroll instead.
	if SSL_SWITCHES.qsw_on("reroll_focus"):
		return
	# The keyboard's F only: a gamepad player keeps the focus to move from.
	if InputService.using_gamepad:
		return
	var focused = get_focus_owner()
	if focused == null or not is_instance_valid(focused):
		return
	var container = _get_shop_items_container(0)
	var items = container.get("_shop_items") if is_instance_valid(container) else null
	if not items is Array:
		return
	for shop_item in items:
		if is_instance_valid(shop_item) and (shop_item == focused or shop_item.is_a_parent_of(focused)):
			focused.release_focus()
			return


# Keys 1 and 2 with coop_shop_hotkeys on, in the game's own solo layout (the
# co-op style layout reads them in shop_layout.gd): 1 focuses the first offer
# still for sale, 2 the first weapon (else the first item), as they show the
# Shop and Inventory pages of a co-op panel and as on the solo level-up screen.
func _unhandled_input(event: InputEvent) -> void:
	if not SSL_SWITCHES.qsw_on("coop_shop_hotkeys") or RunData.is_coop_run or ssl_built():
		return
	if not is_inside_tree() or get_tree().paused:
		return
	var key: int = SSL_PAGE_KEYS.page_for_event(event)
	if key == 0 or key == 1:
		ssl_page_key(key)


# Moves the focus for key 1 (0) or 2 (1); true when it did.
func ssl_page_key(key: int) -> bool:
	# Not while a pressed weapon's pop-up holds focus (the game's block
	# background shows): the pop-up's own Cancel ends that.
	var block = get("_block_background")
	if block is CanvasItem and block.visible:
		return false
	if key == 0:
		# Focus on an inventory slot turns the offers' focus off.
		enable_shop_buttons_focus()
		enable_shop_lock_buttons_focus()
	var target = ssl_first_offer() if key == 0 else ssl_first_slot()
	if target == null:
		return false
	target.grab_focus()
	get_viewport().set_input_as_handled()
	return true


# The first offer's price button still for sale, from the game's offers
# container (the same cards in either layout), or null.
func ssl_first_offer():
	var container = _get_shop_items_container(0)
	var cards = container.get("_shop_items") if is_instance_valid(container) else null
	if not cards is Array:
		return null
	for card in cards:
		if is_instance_valid(card) and card.active and card._button.is_visible_in_tree():
			return card._button
	return null


# The first weapon slot, else the first item slot, or null.
func ssl_first_slot():
	var gear = _get_gear_container(0)
	if gear == null:
		return null
	for list in [gear.weapons_container, gear.items_container]:
		if list == null or list._elements == null:
			continue
		for element in list._elements.get_children():
			if element is Control and element.is_visible_in_tree() and element.focus_mode != Control.FOCUS_NONE:
				return element
	return null


# The game's set bonus and tags pop-ups shown while the mouse is on an offer's
# type line hide on leaving it only if the offer still holds a weapon (an
# item, for tags). An offer bought or rerolled under the mouse left a weapon's
# set bonus pop-up on screen, over Details, until another weapon's type line
# was hovered. Here each pop-up remembers the offer it
# was shown for: it hides when the mouse leaves that offer, or once the offer
# no longer holds that item or is hidden (shop_layout.gd asks each
# frame).


func show_shop_item_synergies(shop_item: ShopItem) -> void:
	.show_shop_item_synergies(shop_item)
	if shop_item.item_data is WeaponData:
		ssl_synergy_offer = shop_item
		ssl_synergy_data = shop_item.item_data


func show_shop_item_tags(shop_item: ShopItem) -> void:
	.show_shop_item_tags(shop_item)
	if shop_item.item_data is ItemData:
		ssl_tags_offer = shop_item
		ssl_tags_data = shop_item.item_data


func hide_synergies(shop_item: ShopItem) -> void:
	.hide_synergies(shop_item)
	if shop_item == ssl_synergy_offer:
		ssl_synergy_offer = null
		if ssl_built() and SSL_SWITCHES.qsw_on("solo_shop_layout"):
			_synergy_popup.hide()


func hide_tags(shop_item: ShopItem) -> void:
	.hide_tags(shop_item)
	if shop_item == ssl_tags_offer:
		ssl_tags_offer = null
		if ssl_built() and SSL_SWITCHES.qsw_on("solo_shop_layout"):
			_tags_popup.hide()


# Called each frame by shop_layout.gd while the layout is built.
func ssl_check_type_popups() -> void:
	if not SSL_SWITCHES.qsw_on("solo_shop_layout"):
		return
	if _synergy_popup.visible and not ssl_offer_shows(ssl_synergy_offer, ssl_synergy_data):
		_synergy_popup.hide()
		ssl_synergy_offer = null
	if _tags_popup.visible and not ssl_offer_shows(ssl_tags_offer, ssl_tags_data):
		_tags_popup.hide()
		ssl_tags_offer = null


func ssl_offer_shows(offer, data) -> bool:
	if offer == null or not is_instance_valid(offer) or not offer.is_visible_in_tree():
		return false
	return offer.get("active") and data != null and offer.item_data == data
