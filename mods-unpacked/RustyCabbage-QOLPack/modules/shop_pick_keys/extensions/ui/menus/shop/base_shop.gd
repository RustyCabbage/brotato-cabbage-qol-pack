extends "res://ui/menus/shop/base_shop.gd"

# shop_pick_keys: in the shop (solo and co-op), keys for the
# mouse-and-keyboard player:
# - Z, X, C, V: the first press moves the focus to shop offer 1 to 4 (its
#   price button), a press while that offer has the focus buys it. With the
#   "quick" choice the first press buys.
# - Shift: the first press moves the focus to Go, a press while Go has the
#   focus presses it (co-op: ready). Two presses by default, so a stray Shift
#   does not start the wave. Godot 3.5 gives
#   both Shift keys the same code, so either works.
# - F (solo): Reroll (Off/On/Quick as on the level-up
#   screen). The game's own F stays the game's in every mode; a rebound
#   reroll key is the pack's: "on" moves the focus to Reroll first, then it
#   fills the button's bar as the game's F does (shared/reroll_hold.gd).
#   Co-op: coop_reroll_f has its own key (coop_reroll_f_bind).
# Each group has its own picker (shop_pick_offers, shop_pick_go,
# shop_pick_reroll: Off, On or Quick) and rebindable keys (shared/hotkeys.gd).
# The press emits the button's own pressed signal, so the game's buy checks
# (materials, weapon slots, Mechanize choice) and its Go handler run. Keys are
# read by physical position (W X C V on AZERTY). The co-op Go key works from
# every page of the panel. Keys with Ctrl, Alt, Meta (or
# Shift, for Z to V) held, held-down repeats, a paused tree, a co-op panel off
# its Shop page (offers) or locked (Mechanize choice), and the solo pop-up block (a
# pressed weapon's pop-up) are left alone.
# The offers' price buttons and Go show their key as a small cap in the
# corner (shared/key_hint.gd) for the mouse-and-keyboard player (co-op: that
# player's panel) while the keyboard is in use.
#
# A relay node (shared/key_relay.gd), the last child of the shop, hears each
# key before the co-op focus emulators. It exists only while the switch is
# on.

const SPK_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const SPK_RELAY := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/key_relay.gd")
const SPK_KEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/hotkeys.gd")
const SPK_HOLD := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/reroll_hold.gd")
const SPK_HINT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/key_hint.gd")
const SPK_PAGE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/shop_page.gd")
const SPK_OFFERS := "shop_pick_offers"
const SPK_OFFERS_BIND := "shop_pick_offers_bind"
const SPK_GO := "shop_pick_go"
const SPK_GO_BIND := "shop_pick_go_bind"
const SPK_REROLL := "shop_pick_reroll"
const SPK_REROLL_BIND := "shop_pick_reroll_bind"
const SPK_CAP_NAME := "SpkKeyCap"

var _spk_relay: Node = null
# The pack's held reroll key (solo, a rebound key): its scancode, or 0.
var _spk_reroll_scancode := 0
# shared/hotkeys.gd qhk_rev() when the Reroll cap was last set.
var _spk_keys_rev := -1
# What the offer and Go hints last showed: [keyboard player, offers, Go,
# qhk_rev()], or [] for none.
var _spk_hints := []


# The relay exists only while the switch is on: the shop listens for switch
# changes (shared/switches.gd) and adds or frees it. Deferred: after
# the scene's focus emulators.
func _ready() -> void:
	SPK_SWITCHES.qsw_listen(self)
	call_deferred("spk_sync")


func spk_qsw_changed() -> void:
	spk_sync()


func spk_sync() -> void:
	spk_update_cap()
	spk_update_hints()
	if not SPK_SWITCHES.qsw_on("shop_pick_keys"):
		spk_end_reroll_hold()
		SPK_RELAY.qrl_free(_spk_relay)
		_spk_relay = null
		return
	if not is_inside_tree() or SPK_RELAY.qrl_live(_spk_relay):
		return
	SPK_RELAY.qrl_free(_spk_relay)
	_spk_relay = SPK_RELAY.qrl_make(self, "SpkKeyRelay", self, "spk_handle_input")


# Focuses or presses the offer, Go or (solo) Reroll a key names. Returns
# whether the key was used.
func spk_handle_input(event: InputEvent) -> bool:
	if not event is InputEventKey or event.echo:
		return false
	var code: int = SPK_KEYS.qhk_event_code(event)
	# The release of a held reroll key always ends the hold.
	if not event.pressed:
		if (
			_spk_reroll_scancode != 0
			and (event.scancode == _spk_reroll_scancode or code == SPK_KEYS.qhk_code(SPK_REROLL_BIND))
		):
			spk_end_reroll_hold()
			get_tree().set_input_as_handled()
			return true
		return false
	if not SPK_SWITCHES.qsw_on("shop_pick_keys"):
		return false
	var go_mode: String = SPK_KEYS.qhk_mode(SPK_GO)
	var offers_mode: String = SPK_KEYS.qhk_mode(SPK_OFFERS)
	var reroll_mode: String = SPK_KEYS.qhk_mode(SPK_REROLL)
	var is_go: bool = go_mode != SPK_KEYS.QHK_OFF and code == SPK_KEYS.qhk_code(SPK_GO_BIND)
	var is_reroll: bool = (
		not is_go
		and not RunData.is_coop_run
		and reroll_mode != SPK_KEYS.QHK_OFF
		and code == SPK_KEYS.qhk_code(SPK_REROLL_BIND)
	)
	var slot: int = -1
	if not is_go and not is_reroll and offers_mode != SPK_KEYS.QHK_OFF:
		slot = SPK_KEYS.qhk_slot(SPK_OFFERS_BIND, code)
	if slot < 0 and not is_go and not is_reroll:
		return false
	if not SPK_KEYS.qhk_plain(event, code):
		return false
	if not is_inside_tree() or get_tree().paused:
		return false
	var player_index: int = SPK_KEYS.qhk_keyboard_player()
	if player_index < 0 or not SPK_PAGE.qsp_shows(self, player_index, is_go):
		return false
	if is_reroll:
		return spk_reroll_key(event, code, reroll_mode)
	get_tree().set_input_as_handled()
	var target: Control = null
	var quick := false
	if is_go:
		target = _get_go_button(player_index)
		quick = go_mode == SPK_KEYS.QHK_QUICK
	else:
		var shop_item = spk_offer(player_index, slot)
		if shop_item != null:
			target = shop_item._button
			quick = offers_mode == SPK_KEYS.QHK_QUICK
	if target == null or not is_instance_valid(target) or not target.is_visible_in_tree():
		return true
	if target is BaseButton and target.disabled:
		return true
	var focused = Utils.get_player_focused_control(target, player_index)
	if not is_go and focused != target and spk_has_focus(target, player_index) and spk_is_choice(focused):
		# A Mechanize offer's choice has the focus (the game moved it there
		# after a press with none chosen): the key picks that choice, which
		# moves the focus back to the price for the next press to buy.
		focused.emit_signal("pressed")
	elif quick or spk_has_focus(target, player_index):
		# Co-op: the game clears ready only when Go loses the focus, so a
		# quick press takes the focus there first.
		if is_go and RunData.is_coop_run and focused != target:
			spk_focus(target, player_index)
		target.emit_signal("pressed")
	else:
		spk_focus(target, player_index)
	return true


# The player's shop offer at slot (0 = first) while it is for sale, or null.
func spk_offer(player_index: int, slot: int):
	var container = _get_shop_items_container(player_index)
	if container == null or not is_instance_valid(container):
		return null
	var items = container.get("_shop_items")
	if not items is Array or slot >= items.size():
		return null
	var shop_item = items[slot]
	if shop_item == null or not is_instance_valid(shop_item) or not shop_item.active:
		return null
	return shop_item


# True when the player's focus is on target or, for an offer, anywhere in it
# (its lock, ban or Mechanize choice buttons).
func spk_has_focus(target: Control, player_index: int) -> bool:
	var focused = Utils.get_player_focused_control(target, player_index)
	if focused == null or not is_instance_valid(focused):
		return false
	if focused == target:
		return true
	var shop_item = target.get_parent()
	while shop_item != null and not shop_item is ShopItem:
		shop_item = shop_item.get_parent()
	return shop_item != null and shop_item.is_a_parent_of(focused)


# True when control is one of a Mechanize offer's two choice buttons.
static func spk_is_choice(control) -> bool:
	if control == null or not is_instance_valid(control):
		return false
	var shop_item = control.get_parent()
	while shop_item != null and not shop_item is ShopItem:
		shop_item = shop_item.get_parent()
	if shop_item == null:
		return false
	return control == shop_item.get("_effect_button_0") or control == shop_item.get("_effect_button_1")


# Moves the player's focus to target. The game turns the offers' focus off
# while an inventory slot has it (solo): turn it back on first.
func spk_focus(target: Control, player_index: int) -> void:
	if target.focus_mode == Control.FOCUS_NONE:
		var shop_item = target.get_parent()
		while shop_item != null and not shop_item is ShopItem:
			shop_item = shop_item.get_parent()
		if shop_item != null:
			shop_item.enable_focus()
	if RunData.is_coop_run:
		Utils.focus_player_control(target, player_index)
	else:
		target.grab_focus()


# Solo Reroll by key. The game's own F (ui_info) always goes on to the
# game's button (one press rerolls, as in vanilla). Another key: "on" moves
# the focus to Reroll first; then it presses the button here, as a fill
# while held when the game's hold option is on (and reroll_press off).
# Returns whether the key was used.
func spk_reroll_key(event: InputEventKey, code: int, mode: String) -> bool:
	var button = _get_reroll_button(0)
	if button == null or not is_instance_valid(button) or not button.is_visible_in_tree():
		return false
	if InputMap.event_is_action(event, "ui_info"):
		return false
	get_tree().set_input_as_handled()
	if mode == SPK_KEYS.QHK_ON and button.get_focus_owner() != button:
		if not button.disabled:
			button.grab_focus()
		return true
	if button.disabled:
		return true
	if SPK_HOLD.qrh_holds():
		if not SPK_HOLD.qrh_running(button) and SPK_HOLD.qrh_start(button):
			_spk_reroll_scancode = event.scancode if event.scancode != 0 else code
		return true
	button.emit_signal("pressed")
	return true


# Ends the pack's held reroll: the fill empties without a reroll.
func spk_end_reroll_hold() -> void:
	if _spk_reroll_scancode == 0:
		return
	_spk_reroll_scancode = 0
	if not RunData.is_coop_run:
		SPK_HOLD.qrh_end(_get_reroll_button(0))


# A release that never reached the relay (focus lost) must not let the fill
# reroll.
func _process(_delta: float) -> void:
	if _spk_reroll_scancode != 0 and not Input.is_key_pressed(_spk_reroll_scancode):
		spk_end_reroll_hold()
	# Off and no hint left to take away: nothing to do.
	if _spk_hints.empty() and not SPK_SWITCHES.qsw_on("shop_pick_keys"):
		return
	# A key or picker saved in the Options (pause menu) redraws the cap.
	if _spk_keys_rev != SPK_KEYS.qhk_rev():
		spk_update_cap()
	if spk_hint_state() != _spk_hints or spk_hint_missing():
		spk_update_hints()


# Solo: a rebound reroll key's name drawn over the Reroll key icon (the game's
# F still works too). Updated when the shop opens and when a switch changes.
func spk_update_cap() -> void:
	if RunData.is_coop_run or not is_inside_tree():
		return
	_spk_keys_rev = SPK_KEYS.qhk_rev()
	var button = _get_reroll_button(0)
	if button == null or not is_instance_valid(button):
		return
	var show: bool = SPK_SWITCHES.qsw_on("shop_pick_keys") and SPK_KEYS.qhk_mode(SPK_REROLL) != SPK_KEYS.QHK_OFF
	var rebound: bool = SPK_KEYS.qhk_code(SPK_REROLL_BIND) != SPK_KEYS.qhk_game_code("ui_info")
	SPK_HOLD.qrh_show_key(button, 0, show, SPK_KEYS.qhk_name(SPK_REROLL_BIND), rebound, "", SPK_CAP_NAME)


# What the offer and Go hints should show now: [keyboard player, offers on,
# Go on, qhk_rev()], or [] for none (switch off, no keyboard player, a
# gamepad in use).
func spk_hint_state() -> Array:
	if not SPK_SWITCHES.qsw_on("shop_pick_keys") or not is_inside_tree():
		return []
	var player_index: int = SPK_KEYS.qhk_keyboard_player()
	if player_index < 0 or Utils.is_player_using_gamepad(player_index):
		return []
	var offers: bool = SPK_KEYS.qhk_mode(SPK_OFFERS) != SPK_KEYS.QHK_OFF
	var go: bool = SPK_KEYS.qhk_mode(SPK_GO) != SPK_KEYS.QHK_OFF
	if not offers and not go:
		return []
	return [player_index, offers, go, SPK_KEYS.qhk_rev()]


# True when an offer that should show a hint has none (offers rebuilt).
func spk_hint_missing() -> bool:
	if _spk_hints.size() != 4 or not _spk_hints[1]:
		return false
	var names: Array = SPK_KEYS.qhk_shown_names(SPK_OFFERS_BIND)
	for slot in names.size():
		var shop_item = spk_offer(_spk_hints[0], slot)
		if shop_item != null and SPK_HINT.qkh_name(shop_item.get("_button")) != str(names[slot]):
			return true
	return false


# Puts each offer's key on its price button and the Go key on Go, for the
# mouse-and-keyboard player, or takes them away (shared/key_hint.gd).
func spk_update_hints() -> void:
	var state: Array = spk_hint_state()
	_spk_hints = state
	if not is_inside_tree():
		return
	var count: int = RunData.get_player_count() if RunData.is_coop_run else 1
	var offer_names: Array = SPK_KEYS.qhk_shown_names(SPK_OFFERS_BIND)
	var go_name: String = SPK_KEYS.qhk_name(SPK_GO_BIND)
	for player_index in count:
		var mine: bool = not state.empty() and state[0] == player_index
		var picture: Texture = SPK_HINT.qkh_picture(_get_reroll_button(player_index), player_index) if mine else null
		var container = _get_shop_items_container(player_index)
		var items = container.get("_shop_items") if container != null and is_instance_valid(container) else null
		if items is Array:
			for slot in items.size():
				var shop_item = items[slot]
				if shop_item == null or not is_instance_valid(shop_item):
					continue
				var key: String = str(offer_names[slot]) if slot < offer_names.size() else ""
				SPK_HINT.qkh_set(shop_item.get("_button"), key, mine and state[1], picture, true)
		SPK_HINT.qkh_set(_get_go_button(player_index), go_name, mine and state[2], picture)
