extends "res://ui/menus/shop/base_shop.gd"

# harder_wave_warning: redraws the upcoming-wave icons after each purchase
# (and each caught steal, which goes through on_shop_item_bought), so the
# next-wave warning shows as soon as Peacock, Celery Tea, Scarf or Bait is bought,
# and after a switch change mid-shop (shared/switches.gd).

const HWW_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")


func on_shop_item_bought(shop_item: ShopItem, player_index: int) -> void:
	.on_shop_item_bought(shop_item, player_index)
	if HWW_SWITCHES.qsw_on("harder_wave_warning"):
		hww_redraw()


func _ready() -> void:
	HWW_SWITCHES.qsw_listen(self)


func hww_qsw_changed() -> void:
	hww_redraw()


# The redraw alone shows the elite row again: shop.gd's Endless button update
# hides it, so run that after, as update_next_wave_ui does.
func hww_redraw() -> void:
	_update_upcoming_waves()
	_update_endless_button()
