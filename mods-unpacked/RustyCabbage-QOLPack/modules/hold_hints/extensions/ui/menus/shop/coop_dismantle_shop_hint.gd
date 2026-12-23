extends "res://ui/menus/shop/coop_dismantle_shop_hint.gd"

# hold_hints: the co-op shop popup's hint "Press [key] to dismantle (N)"
# says Hold while a hold is asked: the game's hold option and Hold to
# dismantle (dismantle_hold) both on (hold_word.gd), and the card shown really
# holds: a card made before dismantle_hold went on has no bar and dismantles
# on one press.

const HHT_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const HHT_HINT_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
const HHT_WORD := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/hold_hints/hold_word.gd")


func set_text(new_text: String, shop_item: ShopItem = null) -> void:
	.set_text(new_text, shop_item)
	if hht_applies() and hht_card_holds(shop_item):
		HHT_WORD.apply(get("_label1"))


func hht_applies() -> bool:
	return (
		HHT_SWITCHES.qsw_on("hold_hints")
		and HHT_SWITCHES.qsw_on("dismantle_hold")
		and ProgressData.settings.holding_button
	)


# The card asks for a hold (dismantle_hold's bar is built), or no card is
# known yet.
static func hht_card_holds(shop_item) -> bool:
	if shop_item == null or not is_instance_valid(shop_item):
		return true
	if not shop_item.has_method(HHT_HINT_CONTRACTS.QCT_DSH_ACTIVE):
		return true
	return shop_item.call(HHT_HINT_CONTRACTS.QCT_DSH_ACTIVE) == true
