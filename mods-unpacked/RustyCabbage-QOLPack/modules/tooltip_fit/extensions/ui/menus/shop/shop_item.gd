extends "res://ui/menus/shop/shop_item.gd"

# tooltip_fit: a solo shop card has almost no room to grow, since the
# inventory sits right under it. card_peek.gd shows the card's full text in
# the shop's item pop-up while the card is hovered or its Buy button has focus,
# and only when the card's own text does not fit.
#
# Godot 3 calls the vanilla _ready as well as this one; do not call it here.

const TTF_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const TTF_CARD_PEEK := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/tooltip_fit/card_peek.gd")

var _ttf_peek = null


func _ready() -> void:
	if not TTF_SWITCHES.qsw_on("tooltip_fit"):
		return
	_ttf_peek = TTF_CARD_PEEK.new()
	_ttf_peek.name = "TooltipFitCardPeek"
	add_child(_ttf_peek)
	_ttf_peek.setup(self)


func ttf_get_peek() -> Node:
	return _ttf_peek
