extends Reference

# coop_shop_hotkeys: the keys and the carousel turning shared by the co-op
# panels. Keys 1 to 6 (top row or keypad) name the same page on every
# screen: 1 the cards (end of wave) or shop, 2 Inventory, 3 Stats, 4
# Secondary Stats, 5 Wave and 6 Run (both added by wave_breakdown_tab; at
# the end of a run, 5 is the last wave). The shop and end-of-run carousels
# have no Inventory page of their own (their first page holds it), so 1 and
# 2 both show it there (shared_page). On the end-of-wave and end-of-run
# screens and in the shops 2 also focuses the first weapon (first_slot). Physical keys, so the same keys work
# on any keyboard layout. The six keys are rebindable (controls_page_bind,
# shared/hotkeys.gd); a top-row digit also answers on the keypad.

const HOTKEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/hotkeys.gd")
const PAGE_BIND := "controls_page_bind"

# The key (0 for key 1) of the Stats page; solo stats tab = key - this.
const STATS_KEY := 2
# The Inventory key (0 for key 1): on the end-of-wave and end-of-run screens
# and in the shops it also puts the focus on the first weapon.
const INVENTORY_KEY := 1


# The first weapon slot shown, else the first item slot, or null. weapons
# and items are the game's InventoryContainers (either may be null).
static func first_slot(weapons, items):
	for container in [weapons, items]:
		if container == null or not is_instance_valid(container) or not container.is_visible_in_tree():
			continue
		if container.get_element_count() > 0:
			return container.get_element(0)
	return null


# Carousel page for a key on a screen whose first page also holds the
# inventory (co-op shop, co-op end of run): keys 1 and 2 show it, 3 the
# second page and so on. -1 for no key.
static func shared_page(key: int) -> int:
	if key < 0:
		return -1
	return int(max(0, key - 1))


# Returns the key (0 for key 1) of a key press, or -1. Keys with Shift,
# Ctrl, Alt or Meta held, releases and held-down repeats name none.
static func page_for_event(event: InputEvent) -> int:
	if not event is InputEventKey or not event.pressed or event.echo:
		return -1
	var code: int = HOTKEYS.qhk_event_code(event)
	if not HOTKEYS.qhk_plain(event, code):
		return -1
	return HOTKEYS.qhk_slot(PAGE_BIND, code)


# True when the panel belongs to the mouse-and-keyboard player of a co-op run
# and its carousel can turn now.
static func can_turn(panel: Control, carousel, player_index: int) -> bool:
	if not RunData.is_coop_run or not panel.is_inside_tree() or not panel.is_visible_in_tree():
		return false
	if panel.get_tree().paused:
		return false
	if player_index < 0 or player_index != HOTKEYS.qhk_keyboard_player():
		return false
	return carousel != null and carousel.active and not carousel.locked


# True when the carousel has the page (a page past the last one is ignored,
# so 5 and 6 do nothing without the wave and run pages).
static func has_page(carousel, page: int) -> bool:
	return page >= 0 and page <= carousel._get_max_index()


# Shows the page as the carousel's own arrows do, so the panel's vanilla
# handler runs. Returns whether the page changed.
static func turn_to(carousel, page: int) -> bool:
	if not has_page(carousel, page) or page == carousel.index:
		return false
	carousel.index = page
	carousel.emit_signal("index_changed", carousel.index)
	return true


# A click on an arrow leaves the player's focus on that arrow. Does the same
# off the first page, so a hidden control there cannot keep the focus and
# take its keys (lock E and ban R in the shop). Back on the first page the
# panel's vanilla handler restores the stored focus.
static func focus_arrow(panel: Control, carousel, player_index: int) -> void:
	if not panel.is_inside_tree() or carousel == null or carousel.index == 0:
		return
	# The co-op shop and end-of-run scenes hold one FocusEmulator per player.
	var emulator = Utils.get_focus_emulator(player_index)
	if emulator == null:
		return
	var arrow = carousel.arrow_left if carousel.arrow_right.disabled else carousel.arrow_right
	Utils.focus_player_control(arrow, player_index, emulator)
