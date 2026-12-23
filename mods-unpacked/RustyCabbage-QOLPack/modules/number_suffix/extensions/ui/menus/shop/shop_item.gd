extends "res://ui/menus/shop/shop_item.gd"

# number_suffix: a shop card's price of 10,000 or more shows as 12.3K. Only
# the price button's label changes; its icon and colour (red when the player
# cannot pay) stay as the game set them.

const NSX_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const NSX_TEXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/number_suffix/number_text.gd")


func set_shop_item(p_item_data: ItemParentData, p_wave_value: int = RunData.current_wave) -> void:
	.set_shop_item(p_item_data, p_wave_value)
	if not NSX_SWITCHES.qsw_on("number_suffix"):
		return
	nsx_refresh(false)


# The dismantle price text is written by a method this module does not hook,
# so it is shortened here, at the next colour update. A plain price is left
# to set_shop_item.
func update_color() -> void:
	.update_color()
	if not NSX_SWITCHES.qsw_on("number_suffix"):
		return
	nsx_refresh(true)


func nsx_refresh(only_text: bool) -> void:
	var button = get("_button")
	if button == null or not is_instance_valid(button):
		return
	var label = button.get("_label")
	if label == null or not is_instance_valid(label):
		return
	if only_text and label.text.is_valid_integer():
		return
	var short_text: String = NSX_TEXT.shorten_text(label.text)
	if short_text != label.text:
		label.text = short_text
