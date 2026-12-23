extends "res://ui/menus/shop/base_shop.gd"

# run_history: the run clock (run_clock.gd) keeps counting in the shop, solo
# and co-op. Materials spent on rerolls, buys and dismantles are counted for
# the run's entry, and an endless run's figures are noted in the shop after
# the last regular wave (run_history_store.gd rh_note_last_wave).

const RH_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const RH_CLOCK := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_clock.gd")
const RH_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_store.gd")


func _ready() -> void:
	if not RH_SWITCHES.qsw_on("run_history"):
		# This part of the run goes untimed: the run is saved without a time.
		RH_CLOCK.rh_stop_timing()
		return
	add_child(RH_CLOCK.new())
	RH_STORE.rh_note_last_wave()


func _on_RerollButton_pressed(player_index: int) -> void:
	# The game's own checks, read before it changes anything.
	var price: int = _reroll_price[player_index]
	var pays: bool = (
		RunData.get_player_locked_shop_items(player_index).size() < ItemService.NB_SHOP_ITEMS
		and RunData.get_player_gold(player_index) >= price
	)
	._on_RerollButton_pressed(player_index)
	if pays and RH_SWITCHES.qsw_on("run_history"):
		RH_CLOCK.rh_spend_add(player_index, RH_CLOCK.RH_SPEND_SHOP_REROLL, price)


func on_shop_item_bought(shop_item: ShopItem, player_index: int) -> void:
	var price: int = _rh_gold_price(shop_item.value, player_index)
	.on_shop_item_bought(shop_item, player_index)
	if RH_SWITCHES.qsw_on("run_history"):
		RH_CLOCK.rh_spend_add(player_index, RH_CLOCK.RH_SPEND_SHOP, price)


func on_shop_item_dismantled(shop_item: ShopItem, player_index: int) -> void:
	var price: int = _rh_gold_price(shop_item.get_dismantle_price(), player_index)
	.on_shop_item_dismantled(shop_item, player_index)
	if RH_SWITCHES.qsw_on("run_history"):
		RH_CLOCK.rh_spend_add(player_index, RH_CLOCK.RH_SPEND_SHOP, price)


# A price paid in materials, 0 when the character pays with Max HP.
func _rh_gold_price(value: int, player_index: int) -> int:
	return 0 if RunData.get_player_effect(Keys.hp_shop_hash, player_index) else value
