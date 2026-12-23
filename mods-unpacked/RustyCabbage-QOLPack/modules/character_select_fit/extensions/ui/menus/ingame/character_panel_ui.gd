extends "res://ui/menus/ingame/character_panel_ui.gd"

# character_select_fit: the character panel (character, weapon and difficulty
# selection, solo and co-op) fits its text instead of scrolling it.
# - A name wider than the panel ("Beast Master" in a co-op panel) gets a
#   smaller copy of its font, sized to the panel width; the name row keeps its
#   height so the panel does not jump between characters.
# - A description taller than its box gets a smaller font: text_fit.gd, a
#   child of every item description (extensions/ui/menus/shop/
#   item_description.gd of this module).
# The game's font size setting is followed: sizes start from the shared font's
# current size.

const CSF_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CSF_NAME_MIN_RATIO := 0.5

var _csf_token := 0
var _csf_name_base: Font = null
var _csf_name_font: DynamicFont = null


func set_data(p_item_data: ItemParentData, _player_index: int) -> void:
	.set_data(p_item_data, _player_index)
	if not CSF_SWITCHES.qsw_on("character_select_fit"):
		return
	csf_refit()


func _show_random():
	._show_random()
	if not CSF_SWITCHES.qsw_on("character_select_fit"):
		return
	csf_refit()


func _small(small):
	._small(small)
	if not CSF_SWITCHES.qsw_on("character_select_fit"):
		return
	csf_refit()


func csf_refit() -> void:
	_csf_token += 1
	call_deferred("csf_fit", _csf_token)


func csf_fit(token: int) -> void:
	if token != _csf_token or not is_inside_tree():
		return
	csf_fit_name()
	if _rightPanel != null and _rightPanel.visible and item_data != null:
		csf_fit_description()


func csf_fit_name() -> void:
	if _characterName == null or _scroll_name == null:
		return
	if _csf_name_base == null:
		_csf_name_base = _characterName.get_font("font")
		if _csf_name_base == null:
			return
		_characterName.rect_min_size.y = _csf_name_base.get_height()
		_characterName.valign = Label.VALIGN_CENTER
	var base: Font = _csf_name_base
	var avail: float = _scroll_name.rect_size.x
	var text: String = tr(_characterName.text)
	var width: float = base.get_string_size(text).x
	if avail <= 0.0 or width <= avail or not base is DynamicFont:
		_characterName.add_font_override("font", base)
		return
	if _csf_name_font == null:
		_csf_name_font = base.duplicate()
	var min_size := int(max(1, ceil(base.size * CSF_NAME_MIN_RATIO)))
	var size := int(max(min_size, floor(base.size * avail / width)))
	_csf_name_font.size = size
	while size > min_size and _csf_name_font.get_string_size(text).x > avail:
		size -= 1
		_csf_name_font.size = size
	_characterName.add_font_override("font", _csf_name_font)


func csf_fit_description() -> void:
	# The description's own scroll box asks for 265 px, more than a small
	# co-op panel has; let it take what the panel gives. The text itself is
	# sized by the description's TextFit (text_fit.gd).
	var scroll: ScrollContainer = _item_description.get_scroll_container()
	if scroll != null and scroll.visible and scroll != _scroll_container:
		scroll.rect_min_size.y = 0
