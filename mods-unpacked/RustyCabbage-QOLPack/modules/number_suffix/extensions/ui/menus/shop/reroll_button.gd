extends "res://ui/menus/shop/reroll_button.gd"

# number_suffix: a reroll price of 10,000 or more shows as 12.3K. Only the
# number in the label changes; icon and colour stay as the game set them.

const NSX_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const NSX_TEXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/number_suffix/number_text.gd")


func init(value: int, player_index: int) -> void:
	.init(value, player_index)
	if not NSX_SWITCHES.qsw_on("number_suffix"):
		return
	if _label == null or not is_instance_valid(_label):
		return
	var short_text: String = NSX_TEXT.shorten_text(_label.text)
	if short_text != _label.text:
		_label.text = short_text
