extends Node

# Shows a solo shop card's full description in the shop's item pop-up while
# the card is hovered (mouse over the card's panel) or its Buy button has
# focus (keyboard, gamepad; the cursor is then hidden), and only when the card's scroll view cannot show
# all of its text. The pop-up grows to the text (fit_watcher.gd) and the game
# places it next to the card, as it does for an owned item.
#
# The pop-up's own buttons (Combine, Recycle, Cancel) are for owned weapons,
# so they are hidden while it shows a card. Hovering an owned item takes the
# pop-up over as usual; the card then leaves it alone. Nothing runs in co-op,
# where the game already shows shop items in each player's pop-up.

const TTF_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CPK_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
const TOLERANCE := 1.0
const META := "ttf_peek_card"
const LEVEL_META := "ttf_peek_level"

# Set by smoke checks that build the shop layout without the shop script.
var popup_override = null

var _card: Control = null
# The last answer of text_overflows, kept while a text fit runs.
var _overflowed := false
# True after this card put its text in the pop-up, until it is taken back.
var _peeked := false


func setup(card: Control) -> void:
	_card = card
	# In solo the game hides the pop-up when the mouse or focus leaves the Buy
	# button (popup_manager.gd), even with the mouse still on the card. A
	# deferred call shows it again before the frame is drawn, so it does not
	# blink.
	if card.has_signal("shop_item_unfocused"):
		var result: int = card.connect("shop_item_unfocused", self, "_on_unfocused", [], CONNECT_DEFERRED)
		if result != OK:
			push_warning("tooltip_fit: could not watch a shop card's focus")


func _on_unfocused(_card_arg) -> void:
	update_peek()


func _process(_delta: float) -> void:
	update_peek()


# A hovered card wins over a focused one (an unaffordable Buy button keeps its
# focus after a click, while the mouse moves on to another card). An owned
# item the game shows in the pop-up is never replaced.
func update_peek() -> void:
	if not TTF_SWITCHES.qsw_on("tooltip_fit"):
		# Off (switched in pause > Options): a peek shown is taken back once.
		if _peeked:
			_peeked = false
			var shown = get_popup()
			if shown != null and shown.has_meta(META) and shown.get_meta(META) == _card:
				_clear(shown)
				shown.hide()
		return
	if not is_instance_valid(_card):
		return
	var popup = get_popup()
	if popup == null:
		return
	var level: int = get_peek_level()
	var mine: bool = popup.has_meta(META) and popup.get_meta(META) == _card
	if mine and not is_peek_shown(popup):
		# The game showed something else in the pop-up, or hid it.
		mine = false
		_clear(popup)
	if level == 0:
		if mine:
			_clear(popup)
			popup.hide()
		return
	var other_level: int = 0
	if popup.visible:
		if not is_peek_shown(popup):
			return
		if not mine:
			other_level = popup.get_meta(LEVEL_META) if popup.has_meta(LEVEL_META) else 0
	if not mine and other_level >= level:
		return
	if not mine or popup._item_data != _card.item_data or not popup.visible:
		popup.display_item_data(_card.item_data, _card)
		hide_popup_buttons(popup)
		_peeked = true
	popup.set_meta(META, _card)
	popup.set_meta(LEVEL_META, level)


# True while the pop-up shows a card peek (this card's or another's), not an
# owned item the game showed since.
func is_peek_shown(popup) -> bool:
	if not popup.visible or not popup.has_meta(META):
		return false
	var card = popup.get_meta(META)
	return is_instance_valid(card) and popup._attachment == card


func _clear(popup) -> void:
	if popup.has_meta(META):
		popup.remove_meta(META)
	if popup.has_meta(LEVEL_META):
		popup.remove_meta(LEVEL_META)


# 2 hovered, 1 Buy button focused, 0 no peek wanted.
func get_peek_level() -> int:
	if RunData.is_coop_run or not _card.is_visible_in_tree() or not _card.active:
		return 0
	if _card.item_data == null or not text_overflows():
		return 0
	var panel: Control = _card._panel
	# The game hides the cursor on keyboard or gamepad input and leaves it
	# where it was, so a hidden cursor hovers nothing.
	if Input.get_mouse_mode() != Input.MOUSE_MODE_HIDDEN:
		if panel.get_global_rect().has_point(panel.get_global_mouse_position()):
			return 2
	return 1 if _card._button.has_focus() else 0


func text_overflows() -> bool:
	var description = _card._item_description
	var scroll: ScrollContainer = description._scroll_container
	if not scroll.is_visible_in_tree():
		return false
	# While character_select_fit is still shrinking the text, keep the last
	# answer, so the pop-up does not flash open or shut for a few frames.
	if description.has_method(CPK_CONTRACTS.QCT_TEXT_FIT_GETTER):
		var fit = description.call(CPK_CONTRACTS.QCT_TEXT_FIT_GETTER)
		if fit != null and fit.is_fitting():
			return _overflowed
	_overflowed = false
	for child in scroll.get_children():
		if child is Control and not (child is ScrollBar) and child.visible:
			_overflowed = child.get_combined_minimum_size().y > scroll.rect_size.y + TOLERANCE
			break
	return _overflowed


# The solo shop's item pop-up, or null outside the solo shop.
func get_popup():
	if popup_override != null:
		return popup_override if is_instance_valid(popup_override) else null
	var scene = get_tree().current_scene if is_inside_tree() else null
	if scene == null or not scene.has_method("_get_item_popup"):
		return null
	var popup = scene._get_item_popup(0)
	if popup == null or not popup.has_method("display_item_data"):
		return null
	return popup


# combine_preview's Upgrades button (_cpv_button) goes too; the game's next
# display_item_data shows each again as it applies (cpv_update_button).
func hide_popup_buttons(popup) -> void:
	var buttons := [popup._combine_button, popup._upgrade_button, popup._discard_button, popup._cancel_button]
	buttons.append(popup.get(CPK_CONTRACTS.QCT_COMBINE_PREVIEW_BUTTON))
	for button in buttons:
		if button != null and is_instance_valid(button):
			button.hide()
			button.focus_mode = Control.FOCUS_NONE
