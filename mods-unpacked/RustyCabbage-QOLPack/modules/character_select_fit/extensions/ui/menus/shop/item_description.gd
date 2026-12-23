extends "res://ui/menus/shop/item_description.gd"

# character_select_fit: a description whose text does not fit its scroll view
# gets a smaller font (down to 70%) instead of scrolling, wherever the game
# shows one (selection panels, shop cards, pop-ups, item boxes, codex).
# text_fit.gd does the sizing every frame; with tooltip_fit on, the view first
# grows as far as it can.
#
# Godot 3 calls the vanilla _ready as well as this one; do not call it here.

const CSF_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CSF_TEXT_FIT := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/character_select_fit/text_fit.gd")
const CSF_POPUP_FIT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/popup_fit.gd")

var _csf_text_fit = null


func _ready() -> void:
	# The font floor step of the item pop-up's refit (shared/popup_fit.gd);
	# it does nothing without the text fit node.
	CSF_POPUP_FIT.qpf_register(self, CSF_POPUP_FIT.QPF_FONT_FLOOR, "csf_refit_now")
	if not CSF_SWITCHES.qsw_on("character_select_fit"):
		return
	_csf_text_fit = CSF_TEXT_FIT.new()
	_csf_text_fit.name = "TextFit"
	add_child(_csf_text_fit)
	_csf_text_fit.setup(self)


func set_item(item_data: ItemParentData, player_index: int, item_count := 1) -> void:
	.set_item(item_data, player_index, item_count)
	if _csf_text_fit != null and item_data != null:
		_csf_text_fit.refit("%s:%d" % [item_data.my_id, player_index])


func set_custom_data(name: String, icon: Resource) -> void:
	.set_custom_data(name, icon)
	if _csf_text_fit != null:
		_csf_text_fit.refit("custom:%s" % name)


func csf_get_text_fit() -> Node:
	return _csf_text_fit


# Sizes the text again from the game's size (or the size it found before for
# this item at this width), against the view as it is laid out now.
func csf_refit_now() -> void:
	var fit = _csf_text_fit
	if fit == null or not is_instance_valid(fit) or not fit.has_method("refit"):
		return
	fit.refit(str(fit.get("_item_key")))
