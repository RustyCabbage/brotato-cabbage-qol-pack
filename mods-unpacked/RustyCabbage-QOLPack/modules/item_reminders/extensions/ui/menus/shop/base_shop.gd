extends "res://ui/menus/shop/base_shop.gd"

# item_reminders: puts a reminder row (reminder_strip.gd) right after each
# player's materials count in the shop, solo and co-op, and redraws it when
# that player's materials or stats change (purchase, reroll, recycling,
# combining) and after each purchase. The shop listens for switch changes
# (shared/switches.gd), so turning the switch on or off mid-shop draws or
# hides the rows by the next frame.

const IRM_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const IRM_STRIP := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/item_reminders/reminder_strip.gd")

var irm_strips := {}


func _ready() -> void:
	IRM_SWITCHES.qsw_listen(self)
	if not IRM_SWITCHES.qsw_on("item_reminders"):
		return
	call_deferred("irm_refresh_all")


func irm_qsw_changed() -> void:
	irm_refresh_all()


func _refresh_currency_dependent_buttons(player_index: int) -> void:
	._refresh_currency_dependent_buttons(player_index)
	irm_refresh(player_index)


func on_shop_item_bought(shop_item: ShopItem, player_index: int) -> void:
	.on_shop_item_bought(shop_item, player_index)
	irm_refresh(player_index)


func irm_refresh_all() -> void:
	for player_index in RunData.get_player_count():
		irm_refresh(player_index)


func irm_refresh(player_index: int) -> void:
	var strip = irm_strips.get(player_index)
	if strip != null and not is_instance_valid(strip):
		strip = null
	if not IRM_SWITCHES.qsw_on("item_reminders"):
		if strip != null:
			strip.hide()
		return
	if strip == null:
		strip = irm_attach(player_index)
		if strip == null:
			return
	strip.irm_refresh()


func irm_attach(player_index: int):
	var gold_label = _get_gold_label(player_index)
	if gold_label == null or not is_instance_valid(gold_label):
		return null
	var row = gold_label.get_parent()
	if row == null:
		return null
	var strip = IRM_STRIP.new()
	strip.irm_setup(player_index, gold_label.get_font("font"))
	row.add_child(strip)
	row.move_child(strip, gold_label.get_index() + 1)
	irm_strips[player_index] = strip
	return strip
