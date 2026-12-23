extends "res://ui/menus/shop/shop_item.gd"

# dismantle_hold: a shop card's Dismantle button must be held until its bar
# fills, as Ban and Recycle are, while the game's "hold button" option is on.
# Materials are taken only when the bar fills; letting go earlier does
# nothing. With the option off, or before the bar is built, one press
# dismantles as in the game.

const DSH_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
# The game's ban bar rate: full after 40 physics frames.
const DSH_STEP := 0.025

var _dsh_progress = null
var _dsh_holding := false
# Set when a hold starts, cleared by the press that follows its release, so
# that press never dismantles (even when the switch went off mid-hold).
var _dsh_swallow := false


func _ready() -> void:
	if not DSH_SWITCHES.qsw_on("dismantle_hold"):
		return
	dsh_build()


# A copy of the ban bar. Solo: laid over the Dismantle button. Co-op: the
# game hides that button (the ban key dismantles) and puts the ban bar over
# the card, so the copy goes beside it there.
func dsh_build() -> void:
	var button = get("_dismantle_button")
	var source = get("_progress_ban")
	if button == null or not is_instance_valid(button) or source == null or not is_instance_valid(source):
		return
	if _dsh_progress != null and is_instance_valid(_dsh_progress):
		return
	var bar = source.duplicate()
	bar.set("unique_name_in_owner", false)
	bar.name = "DshProgress"
	bar.value = 0
	bar.modulate = Color(ProgressData.settings.color_negative)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if RunData.is_coop_run and source.get_parent() != null:
		source.get_parent().add_child(bar)
		source.get_parent().move_child(bar, source.get_index() + 1)
	else:
		button.add_child(bar)
	_dsh_progress = bar
	if button.connect("button_down", self, "dsh_on_button_down") != OK:
		push_warning("dismantle_hold: connect failed")
	if button.connect("button_up", self, "dsh_release") != OK:
		push_warning("dismantle_hold: connect failed")


# Called by name from hold_hints (shared/contracts.gd QCT_DSH_ACTIVE).
func dsh_active() -> bool:
	return (
		DSH_SWITCHES.qsw_on("dismantle_hold")
		and ProgressData.settings.holding_button
		and _dsh_progress != null
		and is_instance_valid(_dsh_progress)
	)


func dsh_on_button_down() -> void:
	_dsh_swallow = false
	if dsh_active():
		dsh_start_hold()


# Fills the bar while the button (or the ban key) stays down, then dismantles
# once. The base_shop extension passes the shop and player for the key: the
# hold then also stops when that player's focus leaves this card, as the
# game dismantles on release only when the same card is still focused. A
# pause (the tree paused) ends the hold with an empty bar.
func dsh_start_hold(shop = null, key_player := -1) -> void:
	var button = get("_dismantle_button")
	if _dsh_holding or not dsh_active() or button == null or not is_instance_valid(button) or button.disabled:
		return
	# Not enough materials: no hold. The game's press answers at once (the
	# materials counter shakes), and the release after it does nothing.
	if RunData.get_player_currency(get("player_index")) < get_dismantle_price():
		_dsh_swallow = true
		._on_DismantleButton_pressed()
		return
	_dsh_holding = true
	_dsh_swallow = true
	_dsh_progress.value = 0
	while true:
		if not is_inside_tree():
			_dsh_holding = false
			return
		yield(get_tree(), "physics_frame")
		# physics_frame comes while paused too: a pause ends the hold.
		if (
			not is_inside_tree()
			or get_tree().paused
			or not _dsh_holding
			or not dsh_active()
			or not is_instance_valid(button)
			or button.disabled
			or not dsh_key_still_here(shop, key_player)
		):
			_dsh_holding = false
			if _dsh_progress != null and is_instance_valid(_dsh_progress):
				_dsh_progress.value = 0
			return
		_dsh_progress.value += DSH_STEP
		if _dsh_progress.value >= 1.0:
			break
	_dsh_holding = false
	_dsh_progress.value = 0
	._on_DismantleButton_pressed()


func dsh_key_still_here(shop, key_player: int) -> bool:
	if shop == null:
		return true
	if not is_instance_valid(shop) or key_player < 0:
		return false
	var focused = shop.get("_focused_shop_item")
	if focused == null or key_player >= focused.size() or focused[key_player] != self:
		return false
	return shop._can_dismantle_with_shortcut(self, key_player)


# Button released. A press may still follow in the same frame (it is held
# back by _dsh_swallow), so the flag clears at the end of the frame, also
# when the mouse was let go off the button and no press comes. The bar
# empties at once, not at the hold loop's next physics frame.
func dsh_release() -> void:
	_dsh_holding = false
	dsh_empty_bar()
	call_deferred("dsh_clear_swallow")


func dsh_empty_bar() -> void:
	if _dsh_progress != null and is_instance_valid(_dsh_progress):
		_dsh_progress.value = 0


func dsh_clear_swallow() -> void:
	_dsh_swallow = false


# The key's release: the game has already made (or skipped) its press.
func dsh_key_released() -> void:
	_dsh_holding = false
	_dsh_swallow = false
	dsh_empty_bar()


# A press (released click, or the key) dismantles only when no hold is asked.
func _on_DismantleButton_pressed():
	if dsh_active() or _dsh_swallow:
		_dsh_swallow = false
		return
	._on_DismantleButton_pressed()
