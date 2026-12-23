extends "res://ui/menus/shop/coop_ban_shop_hint.gd"

# hold_hints: the co-op shop popup's hint "Press [key] to ban item (N)"
# says Hold while the game's hold option is on, since Ban is then a hold
# in the game (hold_word.gd).

const HHT_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const HHT_WORD := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/hold_hints/hold_word.gd")


func set_text(new_text: String, shop_item: ShopItem = null) -> void:
	.set_text(new_text, shop_item)
	if hht_applies():
		HHT_WORD.apply(get("_label1"))


func hht_applies() -> bool:
	return HHT_SWITCHES.qsw_on("hold_hints") and ProgressData.settings.holding_button
