extends Node

# solo_shop_layout: builds the co-op style solo shop once the shop's own
# _ready (and every fix's) has run. Game nodes are moved with
# shared/move_node.gd, which keeps their owners so the game's unique names
# (%GearContainer, %BuyButton and the others) still find them.
#
# Shop column: the four cards as rows (icon, name, type, price, then Lock over
# Ban; the card's text is hidden there), then the weapons over the items.
# Details: a bare holder; the game's item pop-up is held over it
# (item_popup.gd) and shows the focused or hovered card, the inventory slot
# the game shows it for, or else the first offer still for sale.

const SSL_MOVE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/move_node.gd")
const SSL_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const SSL_PAGE_KEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/coop_shop_hotkeys/page_keys.gd")
const SSL_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
# Card meta: the card is a row here (meca_choice_stats keeps its choices on
# two lines then; base_price leaves its Base line out of the row).
const ROW_META := SSL_CONTRACTS.QCT_COMPACT_ROW_META
const PIN_META := "ssl_pin"
# The game's MOUSE_SCROLL_STEP (item_description.gd).
const WHEEL_STEP := 70.0
const SHOP_WIDTH := 680.0
const ROW_GAP := 4
# Gap between a list's header (Weapons, Items) and its slots; the game's 25
# left the second row of items cut off at the screen bottom.
const LIST_HEADER_GAP := 8
const COLUMN_GAP := 20
const LEFT_GAP := 8
const ICON_SIZE := 72.0
# A row's name and type lines, never lower than the row's icon. Until the
# polish pass of 2026-12-20 a row also held base_price's Base line (83 px);
# compact rows leave it out, as co-op rows do, and Details shows it.
const ROW_TEXT_HEIGHT := 72.0
# At most a line part more, so four rows still leave the items on screen.
const ROW_TEXT_MAX := 96.0
const GEAR_COLUMNS := 6
# Weapons past 6 (Cybernetic Arm) stay on the one row, right of the 6th:
# up to 8 slots, smaller and closer together to fit the shop column.
const WEAPON_COLUMNS_MAX := 8
const WIDE_WEAPON_GAP := 4
const SIDE_BUTTON_WIDTH := 150.0
# Gap between a meca weapon's Mechanize choices and its Dismantle button.
const DISMANTLE_GAP := 6.0
# Dismantle's key icon (51 px in the game) on the choices line, which has
# about 650 px for two choices and Dismantle.
const DISMANTLE_KEY_WIDTH := 36.0
# Lock's padlock (64 px in the game, drawn over the text's right end).
const LOCK_ICON_WIDTH := 32.0
# Button styles whose left margin clears a key icon drawn over the button.
const KEY_ICON_STYLES := ["normal", "hover", "pressed", "focus", "disabled"]
# The game's left column in its 1920 x 1080 view (stats column from x 1484).
const LEFT_WIDTH := 1434.0
const WEAPON_ROWS := 1
const ITEM_ROWS := 2
# Items run across the whole left side, under the shop column and Details:
# 13 slots of 96 px (about 107 with gaps; 14 made the strip 1494 px and
# pushed the stats column 60 px off screen) in 1434 px, two rows shown, then it scrolls.
const ITEM_COLUMNS := 13
const ITEMS_SCROLL_HEIGHT := 204.0
# One row of slots, while a meca offer's choices line makes its row taller.
const ITEMS_SCROLL_ONE_ROW := 100.0
# Space kept below the items strip.
const SCREEN_MARGIN := 2.0
# Weapons and Items headers: title and sort fonts at 70%, order button 34 px.
const HEADER_FONT_SCALE := 0.7
const HEADER_TITLE_SCALE := 0.55
const HEADER_BUTTON_SIZE := 34.0
const HEADER_BUTTON_MARGIN := 4.0
# Buttons the pop-up or other fixes add for held weapons; hidden for an offer.
# A meca row's choices line: the two Mechanize choices and Dismantle.
const LINE_BUTTONS := ["_effect_button_0", "_effect_button_1", "_dismantle_button"]
const HELD_ONLY_BUTTONS := [
	"_combine_button",
	"_discard_button",
	"_cancel_button",
	"_upgrade_button",
	SSL_CONTRACTS.QCT_COMBINE_PREVIEW_BUTTON,
]

var built := false

var _shop = null
var _cards := []
var _hidden := []
var _details: Control = null
# The game's left column (rows, Details, items strip).
var _left: Control = null
var _popup = null
var _last_mouse := Vector2(-1, -1)
# Wrapping labels of the rows' headers (name, type) and their fonts by size.
var _fit_labels := []
var _fit_fonts := {}
var _fit_base := {}
# Each row's name and type box (see _fit_text_box).
var _text_boxes := []
# Dismantle buttons moved to their weapon's Mechanize choices line.
var _dismantles := []
# The weapons list's slot gap in the game's theme (read once).
var _weapon_gap := -1
# Instance ids of the rows' price and choices-line buttons under the mouse.
var _hovered := {}


func setup(shop) -> void:
	_shop = shop
	# After every _ready of the shop scene, so other fixes find the game's
	# layout as it was, then before the first frame is drawn.
	call_deferred("_build")


func _build() -> void:
	if built or not is_instance_valid(_shop) or not SSL_SWITCHES.qsw_on("solo_shop_layout"):
		return
	var items_container = _shop._get_shop_items_container(0)
	var gear = _shop._get_gear_container(0)
	_popup = _shop._get_item_popup(0)
	if items_container == null or gear == null or _popup == null:
		return
	var row_holder: Node = items_container.get_parent()
	var left: Node = row_holder.get_parent() if row_holder != null else null
	var bottom: Node = gear.get_parent()
	if not left is VBoxContainer or bottom == null or bottom.get_parent() != left:
		return
	if gear.weapons_container == null or gear.items_container == null:
		return
	# The game's start focus (a card's price, given before this runs): a
	# control taken out of the tree loses the focus, so it is given back below.
	var focus_before = get_viewport().gui_get_focus_owner()

	left.add_constant_override("separation", LEFT_GAP)
	_left = left
	# The scene's MarginContainer is wider than the screen; the game's column
	# keeps the stats column on screen through the cards' own width. The
	# Details panel takes that width less the shop column.
	var body := HBoxContainer.new()
	body.name = "SslBody"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_constant_override("separation", COLUMN_GAP)
	left.add_child(body)
	left.move_child(body, row_holder.get_index())

	var column := VBoxContainer.new()
	column.name = "SslShopColumn"
	column.rect_min_size.x = SHOP_WIDTH
	column.add_constant_override("separation", ROW_GAP)
	body.add_child(column)

	var rows := VBoxContainer.new()
	rows.name = "SslRows"
	rows.add_constant_override("separation", ROW_GAP)
	column.add_child(rows)
	for card in items_container._shop_items:
		if card is Control and SSL_MOVE.qmn_move(card, rows):
			_cards.append(card)
			_compact(card)
			_watch_line(card)
	row_holder.hide()

	# Weapons under the rows; items in a strip across the whole left side
	# (the game puts the two side by side in GearContainer).
	var gear_stack := VBoxContainer.new()
	gear_stack.name = "SslGear"
	gear_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gear_stack.add_constant_override("separation", ROW_GAP)
	column.add_child(gear_stack)
	SSL_MOVE.qmn_move(gear.weapons_container, gear_stack)
	var strip := HBoxContainer.new()
	strip.name = "SslItems"
	strip.rect_min_size.x = LEFT_WIDTH
	strip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(strip)
	left.move_child(strip, body.get_index() + 1)
	SSL_MOVE.qmn_move(gear.items_container, strip)
	gear.items_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gear.weapons_container.add_constant_override("separation", LIST_HEADER_GAP)
	gear.items_container.add_constant_override("separation", LIST_HEADER_GAP)
	_shrink_header(gear.weapons_container)
	_shrink_header(gear.items_container)
	bottom.hide()
	_fit_gear()
	_link_gear()

	# No panel of its own: the pop-up brings the game's card panel.
	_details = Control.new()
	_details.name = "SslDetails"
	_details.rect_min_size.x = LEFT_WIDTH - SHOP_WIDTH - COLUMN_GAP
	_details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_details)
	_popup.set_meta(PIN_META, _details)

	var err: int = items_container.connect("shop_item_focused", self, "_on_card_focused")
	err += items_container.connect("shop_item_unfocused", self, "_on_card_unfocused", [], CONNECT_DEFERRED)
	if err != OK:
		push_warning("solo_shop_layout: could not watch the shop cards")

	built = true
	_hide_card_text()
	link_rows()
	_restore_focus(focus_before)


# Focus back on the control that had it before the moves, else on the game's
# own default; the game's focused offer then names the card that holds the
# focus, or none, so the lock and ban keys act on what the player sees.
func _restore_focus(focus_before) -> void:
	var target = focus_before
	if not (target is Control and is_instance_valid(target) and target.is_visible_in_tree()):
		target = _shop._get_default_focus_control(0)
	if target is Control and is_instance_valid(target) and target.is_visible_in_tree():
		target.grab_focus()
	var focused = get_viewport().gui_get_focus_owner()
	var holder = null
	for card in _cards:
		if focused != null and is_instance_valid(card) and (card == focused or card.is_a_parent_of(focused)):
			holder = card
	var record = _shop.get("_focused_shop_item")
	if record is Array and not record.empty():
		record[0] = holder


# A card as a row: the price button, then Lock over Ban (Steal and Dismantle
# when the game shows them) join the icon and name.
func _compact(card: Control) -> void:
	var panel = card.get("_panel")
	var description = card.get("_item_description")
	var buy = card.get("_button")
	if panel == null or description == null or buy == null:
		return
	panel.rect_min_size.y = 0
	card.set_meta(ROW_META, true)
	# The card was filled before it became a row: base_price's line, if it
	# drew one, goes (it leaves rows alone from the next fill on).
	var base_line = description.find_node(SSL_CONTRACTS.QCT_BASE_PRICE_NODE, true, false)
	if base_line is CanvasItem:
		base_line.hide()
	var header: Node = description.get_node_or_null("HBoxContainer")
	if header == null:
		return
	var icon = header.get_node_or_null("IconPanel")
	if icon is Control:
		icon.rect_min_size = Vector2(ICON_SIZE, ICON_SIZE)
	# The name and type box. A name that wrapped before its font
	# stepped down left the box's cached height at two lines in some shops
	# (row 147 px, items past the screen bottom): with vertical scroll on its
	# height no longer follows the text; _fit_text_box sets it to the text
	# summed by hand, 72 to 96 px.
	var text_box = header.get_node_or_null("ScrollContainer")
	if text_box is ScrollContainer:
		text_box.scroll_vertical_enabled = true
		text_box.rect_min_size.y = ROW_TEXT_HEIGHT
		text_box.get_v_scrollbar().modulate.a = 0.0
		_text_boxes.append(text_box)
	SSL_MOVE.qmn_move(buy, header)
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var side := VBoxContainer.new()
	side.name = "SslSideButtons"
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	side.add_constant_override("separation", 4)
	header.add_child(side)
	for path in ["TopButtonsContainer", "BottomButtonsContainer"]:
		var buttons: Node = card.get_node_or_null(path)
		if buttons is Control:
			SSL_MOVE.qmn_move(buttons, side)
			buttons.size_flags_horizontal = Control.SIZE_FILL
			# The game's 20 px spacers centre the buttons under a card.
			for spacer in ["empty_space_l", "empty_space_r"]:
				var gap = buttons.get_node_or_null(spacer)
				if gap is CanvasItem:
					gap.hide()
	for name in ["_lock_button", "_ban_button", "_steal_button"]:
		var button = card.get(name)
		if button is Control:
			button.rect_min_size.x = SIDE_BUTTON_WIDTH
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_clear_key_icon(button)
	_fit_lock_icon(card.get("_lock_button"))
	_move_dismantle(card)
	_collect_labels(header, [buy, side])
	for path in ["VBoxContainer", "ScrollContainer", "bottom_container"]:
		var node = description.get_node_or_null(path)
		if node is CanvasItem:
			_hidden.append(node)
	var filler = card.get_node_or_null("PanelContainer/MarginContainer/VBoxContainer/EmptySpace")
	if filler is CanvasItem:
		_hidden.append(filler)


# Lock and Ban draw their key icon (51 px) over the button's left edge and
# centre the text on the whole button: in a 150 px button the icon covers
# the text's first letter. The text is centred right of the icon instead.
func _clear_key_icon(button: Button) -> void:
	var icon_width := 0.0
	for child in button.get_children():
		if child is TextureRect and child.visible and child.get("input_string") != null:
			icon_width = max(icon_width, child.rect_min_size.x)
	if icon_width <= 0.0:
		return
	for style_name in KEY_ICON_STYLES:
		var style = button.get_stylebox(style_name)
		if not style is StyleBox:
			continue
		var cleared: StyleBox = style.duplicate()
		cleared.content_margin_left = max(style.get_margin(MARGIN_LEFT), icon_width + 4.0)
		button.add_stylebox_override(style_name, cleared)


# A locked offer's padlock covered "Lock": it gets narrower and the text
# keeps clear of it (the button grows to fit when it must).
func _fit_lock_icon(button) -> void:
	if not button is Button:
		return
	var padlock = button.get_node_or_null("LockIcon")
	if not padlock is Control:
		return
	padlock.rect_min_size.x = LOCK_ICON_WIDTH
	padlock.margin_left = -LOCK_ICON_WIDTH
	for style_name in KEY_ICON_STYLES:
		var style = button.get_stylebox(style_name)
		if style is StyleBox:
			if not button.has_stylebox_override(style_name):
				style = style.duplicate()
			style.content_margin_right = max(style.get_margin(MARGIN_RIGHT), LOCK_ICON_WIDTH)
			button.add_stylebox_override(style_name, style)


# A meca weapon's Dismantle (key icon, "Dismantle 37", gold, "+1" and a part)
# is wider than the side column and ran past the row's edge. It goes on the
# line of the weapon's Mechanize choices (shown for the same weapons), right
# of them, at the width of its content.
func _move_dismantle(card: Control) -> void:
	var dismantle = card.get("_dismantle_button")
	var choices = card.get_node_or_null(
		"PanelContainer/MarginContainer/VBoxContainer/EffectChoiceContainer/HBoxContainer"
	)
	if not dismantle is Control or not choices is HBoxContainer:
		return
	var gap := Control.new()
	gap.name = "SslDismantleGap"
	gap.rect_min_size.x = DISMANTLE_GAP
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	choices.add_child(gap)
	if not SSL_MOVE.qmn_move(dismantle, choices):
		gap.queue_free()
		return
	dismantle.size_flags_horizontal = Control.SIZE_FILL
	# The game sizes it from its content's widths alone, without the content's
	# 51 px start or the gaps between its parts.
	if dismantle.get("resize_x") != null:
		dismantle.resize_x = false
	var key = dismantle.get_node_or_null("ShortcutIcon")
	var content = dismantle.get_node_or_null("HBoxContainer")
	if key is Control and content is Control:
		key.rect_min_size.x = DISMANTLE_KEY_WIDTH
		key.rect_size.x = DISMANTLE_KEY_WIDTH
		content.margin_left = DISMANTLE_KEY_WIDTH + 2.0
	_dismantles.append(dismantle)
	_fit_dismantle(dismantle)


func _fit_dismantle(dismantle: Control) -> void:
	var content = dismantle.get_node_or_null("HBoxContainer")
	if not content is Control:
		return
	var width: float = ceil(content.margin_left + content.get_combined_minimum_size().x + 8.0)
	if dismantle.rect_min_size.x != width:
		dismantle.rect_min_size.x = width
	var gap = dismantle.get_parent().get_node_or_null("SslDismantleGap")
	if gap is CanvasItem and gap.visible != dismantle.visible:
		gap.visible = dismantle.visible


# The game shows a card's text parts again each time it fills the card, and
# sets the gear columns again after each buy, combine or recycle. Once built,
# the layout stays until the shop closes, whatever the switch: the game's own
# placement does not fit the moved nodes.
func _process(_delta: float) -> void:
	if built:
		_hide_card_text()
		_fit_gear()
		_follow_mouse()
		if is_instance_valid(_shop) and _shop.has_method("ssl_check_type_popups"):
			_shop.ssl_check_type_popups()
		if is_instance_valid(_popup) and _popup.visible and _popup.has_method("ssl_fit"):
			_popup.ssl_fit()


# The mouse wheel while the Details text can scroll (solo_shop_layout caps
# it to the panel). The game's description scrolls on any wheel event in solo,
# wherever the mouse is, so over a scrolling items strip it would take the
# strip's wheel. This node runs its _input first (it is the shop's last
# child; Godot calls _input last node first): over a strip that can scroll,
# the strip scrolls as its own wheel would (a page / 8 per notch); anywhere
# else the Details text scrolls by the game's step. The event is then
# handled, so neither scrolls twice.
func _input(event: InputEvent) -> void:
	if not built or not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index != BUTTON_WHEEL_UP and event.button_index != BUTTON_WHEEL_DOWN:
		return
	# Over the stats panel's Wave or Run list, the list scrolls: the game's
	# description would take the wheel first.
	var list = _wheel_list()
	if list != null:
		list._input(event)
		if get_tree().is_input_handled():
			return
	if not is_instance_valid(_popup) or not _popup.is_visible_in_tree() or not _popup.has_method("ssl_scroll_view"):
		return
	var view = _popup.ssl_scroll_view()
	if not view is ScrollContainer or not view.is_visible_in_tree():
		return
	if view.get_v_scrollbar().max_value <= view.rect_size.y:
		return
	var direction: float = -1.0 if event.button_index == BUTTON_WHEEL_UP else 1.0
	var strip: ScrollContainer = _strip_scroll()
	if (
		strip != null
		and strip.is_visible_in_tree()
		and strip.get_global_rect().has_point(strip.get_global_mouse_position())
		and strip.get_v_scrollbar().max_value > strip.rect_size.y
	):
		var notch: float = strip.get_v_scrollbar().page / 8.0 * max(1.0, event.factor)
		strip.scroll_vertical += int(direction * notch)
	else:
		view.scroll_vertical += int(direction * WHEEL_STEP)
	get_viewport().set_input_as_handled()


# The pack's list on the stats panel's shown tab (wave_breakdown_tab), or null.
func _wheel_list() -> ScrollContainer:
	var stats = _shop.get("_stats_container") if is_instance_valid(_shop) else null
	if stats == null or not stats.has_method(SSL_CONTRACTS.QCT_WAVE_TAB_LIST):
		return null
	var list = stats.call(SSL_CONTRACTS.QCT_WAVE_TAB_LIST, stats.focused_tab)
	return list if list != null and list.is_visible_in_tree() else null


# The items strip's scroll view, or null.
func _strip_scroll() -> ScrollContainer:
	if not is_instance_valid(_shop):
		return null
	var gear = _shop._get_gear_container(0)
	if gear == null:
		return null
	var node = gear.items_container.get_node_or_null("ScrollSizeContainer")
	while node is Node and not node is ScrollContainer:
		var found = null
		for child in node.get_children():
			if child is ScrollContainer:
				found = child
		node = found
	return node if node is ScrollContainer else null


# With nothing focused (the mouse took it away), an arrow key focuses the
# first offer's price instead of doing nothing. With coop_shop_hotkeys on, key 1 focuses the first offer and
# key 2 the first weapon (else the first item), as they show the Shop and
# Inventory pages of a co-op panel.
func _unhandled_input(event: InputEvent) -> void:
	if not built or not is_instance_valid(_shop) or get_tree().paused:
		return
	var key: int = SSL_PAGE_KEYS.page_for_event(event)
	if (key == 0 or key == 1) and SSL_SWITCHES.qsw_on("coop_shop_hotkeys"):
		# The shop's own handler, shared with the game's layout.
		_shop.ssl_page_key(key)
		return
	if get_viewport().gui_get_focus_owner() != null:
		return
	for action in ["ui_up", "ui_down", "ui_left", "ui_right"]:
		if event.is_action_pressed(action):
			var first = _first_offer()
			if first != null:
				first.grab_focus()
				get_viewport().set_input_as_handled()
			return


# The first offer's price button still for sale, or null.
func _first_offer():
	return _shop.ssl_first_offer()


# The game hears the mouse on a card's panel and price button only; in a row
# the name and icon cover most of the panel. When the mouse moves over a row,
# Details shows that row.
func _follow_mouse() -> void:
	if Input.get_mouse_mode() == Input.MOUSE_MODE_HIDDEN or not is_instance_valid(_popup):
		return
	var mouse: Vector2 = _details.get_global_mouse_position()
	if mouse == _last_mouse:
		return
	_last_mouse = mouse
	for card in _cards:
		if is_instance_valid(card) and card.active and card._panel.get_global_rect().has_point(mouse):
			if not _popup.visible or _popup._item_data != card.item_data:
				_show_card(card)
			return


func _collect_labels(node: Node, skip: Array) -> void:
	for child in node.get_children():
		if child in skip:
			continue
		if child is Label and child.autowrap:
			_fit_labels.append(child)
			# Before the first layout: a label that wraps once leaves its row
			# a line taller even after its font steps down.
			_set_wrap(child)
		_collect_labels(child, skip)


# A long name ("Lumberjack Shirt") wraps beside the price and Lock and makes
# its row a line taller, which pushes the items past the screen bottom: the
# label's font steps down (to 70% at least) until the text fits one line.
func _set_wrap(label: Label) -> void:
	var wrap: bool = label.text.strip_edges() == ""
	if label.autowrap != wrap:
		label.autowrap = wrap
		label.clip_text = not wrap


func _fit_label(label: Label) -> void:
	var key: String = label.text + "|" + str(int(label.rect_size.x))
	_set_wrap(label)
	if (label.has_meta("ssl_fit") and label.get_meta("ssl_fit") == key) or label.rect_size.x < 10.0:
		return
	label.set_meta("ssl_fit", key)
	# The game sets its own font on these labels: a smaller one made here
	# maps back to the game's, which is never cleared.
	var font = label.get_font("font")
	if _fit_base.has(font):
		font = _fit_base[font]
	if not font is DynamicFont:
		return
	var width: float = font.get_string_size(label.text).x
	# Never a second line: what the smallest size cannot fit is cut off. An
	# empty label keeps its wrap: without it, it would take a line of height.
	_set_wrap(label)
	if width <= label.rect_size.x:
		if label.get_font("font") != font:
			label.add_font_override("font", font)
			label.minimum_size_changed()
		return
	var size: int = int(max(font.size * 0.7, floor(font.size * label.rect_size.x / width)))
	var small_key: String = str(font.get_instance_id()) + ":" + str(size)
	if not _fit_fonts.has(small_key):
		var small: DynamicFont = font.duplicate()
		small.size = size
		_fit_fonts[small_key] = small
		_fit_base[small] = font
	label.add_font_override("font", _fit_fonts[small_key])
	# A font change alone leaves the row's cached minimum height at two lines.
	label.minimum_size_changed()


# The box's text column (its scroll bars are children too), or null.
static func ssl_text_content(text_box: ScrollContainer):
	for child in text_box.get_children():
		if child is Control and not child is ScrollBar:
			return child
	return null


# The text column's height summed by hand, as base_price does (a
# fit_content_height label's cached minimum size is stale until measured).
static func ssl_text_height(content: Control) -> float:
	var total := 0.0
	var shown := 0
	for child in content.get_children():
		if not child is Control or not child.visible:
			continue
		var h: float = child.get_combined_minimum_size().y
		if child is RichTextLabel:
			h = max(h, child.get_content_height())
		total += h
		shown += 1
	return total + max(0, shown - 1) * content.get_constant("separation")


# The box is at least ROW_TEXT_HEIGHT and grows to its text, up to
# ROW_TEXT_MAX: a fixed height set at build cut Fist II's Base line off. Runs each frame; writes only on
# a change. A meca offer's box (the game turns its scroll off) follows its
# content anyway.
func _fit_text_box(text_box: ScrollContainer) -> void:
	var content = ssl_text_content(text_box)
	if content == null:
		return
	var height: float = clamp(ceil(ssl_text_height(content)), ROW_TEXT_HEIGHT, ROW_TEXT_MAX)
	if text_box.rect_min_size.y != height:
		text_box.rect_min_size.y = height


func _hide_card_text() -> void:
	for node in _hidden:
		if is_instance_valid(node) and node.visible:
			node.visible = false
	for label in _fit_labels:
		if is_instance_valid(label) and label.is_visible_in_tree():
			_fit_label(label)
	for dismantle in _dismantles:
		if is_instance_valid(dismantle):
			_fit_dismantle(dismantle)
	for text_box in _text_boxes:
		if is_instance_valid(text_box) and text_box.is_visible_in_tree():
			_fit_text_box(text_box)
	# Details is never empty: with nothing hovered or focused it shows the
	# first offer still for sale.
	# Tried once per offer, so a pop-up that stays hidden is not refilled
	# every frame.
	if is_instance_valid(_popup) and not _popup.visible:
		for card in _cards:
			if is_instance_valid(card) and card.active and card.item_data != null:
				if _popup._item_data != card.item_data:
					_show_card(card)
				return


# The game gives items and weapons columns for a side-by-side row (12 in all);
# here the weapons get the shop column's width, the items the whole strip.
func _fit_gear() -> void:
	if not is_instance_valid(_shop):
		return
	var gear = _shop._get_gear_container(0)
	if gear == null:
		return
	_fit_weapon_row(gear.weapons_container)
	_set_if_changed(gear.items_container, "reserve_column_count", ITEM_COLUMNS)
	_set_if_changed(gear.weapons_container, "reserve_row_count", WEAPON_ROWS)
	# A meca offer's choices line makes its row taller (about 57 px). The
	# items strip keeps two rows of slots while they still end on screen
	# (the smaller list headers leave room for one meca row), else one row.
	# It scrolls either way.
	var items_scroll = gear.items_container.get_node_or_null("ScrollSizeContainer")
	if not items_scroll is Control:
		return
	var taller := false
	for card in _cards:
		if is_instance_valid(card) and card.active:
			var line = card.get("_effect_choice_container")
			if line is Control and line.is_visible_in_tree():
				taller = true
	var two_rows := true
	if taller:
		# Where the left column would end with two rows, from its minimum
		# height (not its current size, which spare room or an overflow
		# changes).
		var end: float = 0.0
		if is_instance_valid(_left):
			end = (
				_left.rect_global_position.y
				+ _left.get_combined_minimum_size().y
				+ ITEMS_SCROLL_HEIGHT
				- items_scroll.rect_min_size.y
			)
		two_rows = end <= get_viewport().get_visible_rect().size.y - SCREEN_MARGIN
	_set_if_changed(gear.items_container, "reserve_row_count", ITEM_ROWS if two_rows else 1)
	var height: float = ITEMS_SCROLL_HEIGHT if two_rows else ITEMS_SCROLL_ONE_ROW
	if items_scroll.rect_min_size.y != height:
		items_scroll.rect_min_size.y = height


# One row of weapon slots, as many columns as weapons (at least 6, at most
# WEAPON_COLUMNS_MAX; more scroll). Past 6 the slots shrink to fit the shop
# column, and the gap between them narrows. The game's _resize_weapons_container
# sets 6 columns again after each change; this runs each frame after it.
func _fit_weapon_row(list: Control) -> void:
	var elements = list.get("_elements")
	if not elements is Control:
		_set_if_changed(list, "reserve_column_count", GEAR_COLUMNS)
		return
	var count: int = list.get_element_count()
	var columns: int = int(clamp(count, GEAR_COLUMNS, WEAPON_COLUMNS_MAX))
	if _weapon_gap < 0:
		_weapon_gap = elements.get_constant("hseparation")
	var gap: int = _weapon_gap
	var size: float = Utils.BASE_INVENTORY_ELEMENT_SIZE.x
	if columns > GEAR_COLUMNS:
		gap = int(min(_weapon_gap, WIDE_WEAPON_GAP))
		size = min(size, floor((SHOP_WIDTH - gap * (columns + 1)) / columns))
	var slot := Vector2(size, size)
	var changed: bool = elements.get_constant("hseparation") != gap or list.get("_element_size") != slot
	if elements.get_constant("hseparation") != gap:
		elements.add_constant_override("hseparation", gap)
	elements.element_size = slot
	list.set("_element_size", slot)
	for element in elements.get_children():
		if element is Control and element.has_method("set_element_size") and element.rect_min_size != slot:
			element.set_element_size(slot)
			# The game gives slots spawned at 80 px or less its small font;
			# a slot grown back past that gets the list's own font again.
			if size > 80.0 and element.has_method("set_font") and elements.get("element_font") != null:
				element.set_font(elements.element_font)
	if changed or list.reserve_column_count != columns:
		# The setters size the scroll box from the slot size and gap.
		list.reserve_column_count = columns
		list.reserve_row_count = WEAPON_ROWS


# The ban key dismantles the card the game holds as focused, which only its
# price button sets. A meca row's Mechanize choices and Dismantle sit on the
# line under the price, so focus or the mouse there counts as the card too.
func _watch_line(card) -> void:
	var err := 0
	for name in LINE_BUTTONS + ["_button"]:
		var button = card.get(name)
		if not button is Control:
			continue
		err += button.connect("mouse_entered", self, "_on_hover", [button, true])
		err += button.connect("mouse_exited", self, "_on_hover", [button, false])
		if name == "_button":
			continue
		err += button.connect("focus_entered", self, "_on_line_entered", [card])
		err += button.connect("mouse_entered", self, "_on_line_entered", [card])
		err += button.connect("focus_exited", self, "_on_line_exited", [card], CONNECT_DEFERRED)
		err += button.connect("mouse_exited", self, "_on_line_exited", [card], CONNECT_DEFERRED)
	if err != OK:
		push_warning("solo_shop_layout: could not watch a row's choices line")


# The controls under the mouse, by the buttons' own enter and exit signals
# (the mouse can move from a choice onto the price, whose enter signal comes
# before the choice's deferred exit handler).
func _on_hover(control: Control, inside: bool) -> void:
	if inside:
		_hovered[control.get_instance_id()] = true
	else:
		_hovered.erase(control.get_instance_id())


func _on_line_entered(card) -> void:
	if built and is_instance_valid(_shop) and is_instance_valid(card) and card.active:
		_shop._on_shop_item_focused(card, 0)


func _on_line_exited(card) -> void:
	if not is_instance_valid(_shop) or not is_instance_valid(card):
		return
	if card.active and _on_card_controls(card):
		return
	_shop._on_shop_item_unfocused(card, 0)


# Whether the card's price or a control on its choices line has focus or the
# mouse.
func _on_card_controls(card) -> bool:
	var owner = card.get_focus_owner()
	for name in LINE_BUTTONS + ["_button"]:
		var control = card.get(name)
		if not control is Control or not control.is_visible_in_tree():
			continue
		if owner == control or _hovered.has(control.get_instance_id()):
			return true
	return false


# The Weapons and Items headers carry little: a smaller title font, and a
# smaller sort dropdown and order button, leave room for the slots.
func _shrink_header(list: Control) -> void:
	for path in ["%Label", "%Sort_Inventory_button", "%button_reverse_order"]:
		var node = list.get_node_or_null(path)
		if node is Control:
			var font = node.get_font("font")
			if font is DynamicFont:
				var small: DynamicFont = font.duplicate()
				var scale: float = HEADER_TITLE_SCALE if path == "%Label" else HEADER_FONT_SCALE
				small.size = int(round(font.size * scale))
				node.add_font_override("font", small)
	var reverse = list.get_node_or_null("%button_reverse_order")
	if reverse is Control:
		reverse.rect_min_size = Vector2(HEADER_BUTTON_SIZE, HEADER_BUTTON_SIZE)
	# The buttons' styles keep tall top and bottom margins (a 51 px header).
	for path in ["%Sort_Inventory_button", "%button_reverse_order"]:
		var button = list.get_node_or_null(path)
		if button is Control:
			for style_name in KEY_ICON_STYLES:
				var style = button.get_stylebox(style_name)
				if style is StyleBox:
					var thin: StyleBox = style.duplicate()
					thin.content_margin_top = min(style.get_margin(MARGIN_TOP), HEADER_BUTTON_MARGIN)
					thin.content_margin_bottom = min(style.get_margin(MARGIN_BOTTOM), HEADER_BUTTON_MARGIN)
					button.add_stylebox_override(style_name, thin)
	var header = list.get_node_or_null("HBoxContainer")
	if header is Control:
		header.rect_min_size.y = 0
		header.rect_size.y = 0


func _set_if_changed(node: Object, property: String, value: int) -> void:
	if node.get(property) != null and node.get(property) != value:
		node.set(property, value)


# The scene's focus paths on the two lists were relative to their old place.
func _link_gear() -> void:
	var gear = _shop._get_gear_container(0)
	var go = _shop._get_go_button(0)
	var weapons: Control = gear.weapons_container
	var items: Control = gear.items_container
	_shop._set_focus_neighbour(weapons, MARGIN_BOTTOM, items._elements)
	_shop._set_focus_neighbour(items, MARGIN_TOP, weapons._elements)
	_shop._set_focus_neighbour(items, MARGIN_LEFT, go)
	_shop._set_focus_neighbour(weapons, MARGIN_LEFT, go)
	# Right from the items (each row's last slot) goes to the sort options,
	# then Go; the game's nearest-control search went up to the weapons.
	var sort_button = items.get_node_or_null("%Sort_Inventory_button")
	var reverse = items.get_node_or_null("%button_reverse_order")
	if sort_button is Control and sort_button.visible:
		_shop._set_focus_neighbour(items, MARGIN_RIGHT, sort_button)
		items.set_neighbour_right = true
		var last: Control = sort_button
		if reverse is Control and reverse.visible:
			_shop._set_focus_neighbour(sort_button, MARGIN_RIGHT, reverse)
			last = reverse
		_shop._set_focus_neighbour(last, MARGIN_RIGHT, go)
		# Right from the weapons (row ends) goes there too, not up to Ban.
		_shop._set_focus_neighbour(weapons, MARGIN_RIGHT, sort_button)
		weapons.set_neighbour_right = true
	# The scene's paths were forwarded to the slots at _ready, relative to the
	# lists' old places; forward the new ones, sort shown or not.
	items.forward_focus_settings_to_inventory()
	weapons.forward_focus_settings_to_inventory()


func _on_card_focused(card) -> void:
	_show_card(card)


func _on_card_unfocused(_card) -> void:
	# The game hides the pop-up when a card loses focus or the mouse leaves
	# its panel (also when the mouse moves onto the card's own price button).
	# Show the card under the mouse, else the card that still has focus.
	if not is_instance_valid(_popup) or _popup.visible:
		return
	var focused = null
	for card in _cards:
		if not is_instance_valid(card) or not card.active:
			continue
		if Input.get_mouse_mode() != Input.MOUSE_MODE_HIDDEN:
			var panel: Control = card._panel
			if panel.get_global_rect().has_point(panel.get_global_mouse_position()):
				_show_card(card)
				return
		if focused == null and card.get_focus_owner() != null and card.is_a_parent_of(card.get_focus_owner()):
			focused = card
	if focused != null:
		_show_card(focused)


func _show_card(card) -> void:
	if not built:
		return
	if not is_instance_valid(card) or not is_instance_valid(_popup) or card.item_data == null or not card.active:
		return
	if _popup.get("_focused"):
		return
	_popup.display_item_data(card.item_data, card)
	# An offer is bought with its row's price; the pop-up's Combine, Recycle
	# and Cancel are for held weapons only.
	for name in HELD_ONLY_BUTTONS:
		var button = _popup.get(name)
		if button is Control:
			button.hide()


# Focus links for rows: up and down between the rows' prices (Reroll above
# the first, the weapons below the last), right from a price to its Lock. A
# meca weapon's Mechanize choices (and Dismantle) sit on a line under its
# price, so down from the price goes there, then on to the next row.
func link_rows() -> void:
	if not built or not is_instance_valid(_shop):
		return
	var active := []
	for card in _cards:
		if is_instance_valid(card) and card.active and card._button.is_visible_in_tree():
			active.append(card)
	var reroll = _shop._get_reroll_button(0)
	var go = _shop._get_go_button(0)
	var weapons = _shop._get_gear_container(0).weapons_container._elements
	for i in active.size():
		var card = active[i]
		var buy: Control = card._button
		var above = active[i - 1] if i > 0 else null
		var below = active[i + 1] if i < active.size() - 1 else null
		# The game's rows of one card: effect choices, Buy, Steal and Lock,
		# Ban and Dismantle.
		var rows: Array = card.get_focus_rows()
		var line: Array = _line(card)
		var extra: Array = _extra(card)
		var dismantle = _moved_dismantle(card)
		var buy_above = _bottom(above) if above != null else reroll
		var next_row = below._button if below != null else weapons
		# Lock and Ban (Steal) form their own column on the right; a moved
		# Dismantle is under it.
		var side_above = reroll
		if above != null:
			side_above = _moved_dismantle(above) if _moved_dismantle(above) != null else _side_bottom(above)
		var side_below = _side_top(below) if below != null else weapons
		_shop._set_focus_neighbour(buy, MARGIN_TOP, buy_above)
		_shop._set_focus_neighbour(buy, MARGIN_BOTTOM, line[0] if not line.empty() else next_row)
		_shop._set_focus_neighbour(buy, MARGIN_RIGHT, _side_top(card) if _side_top(card) != buy else go)
		for j in line.size():
			var button: Control = line[j]
			var up = buy
			if button == dismantle and _side_bottom(card) != buy:
				up = _side_bottom(card)
			_shop._set_focus_neighbour(button, MARGIN_TOP, up)
			# Dismantle sits under the side column: down goes to the next
			# row's side column, as up from there comes back here.
			_shop._set_focus_neighbour(button, MARGIN_BOTTOM, side_below if button == dismantle else next_row)
			_shop._set_focus_neighbour(button, MARGIN_LEFT, line[j - 1] if j > 0 else buy)
			_shop._set_focus_neighbour(button, MARGIN_RIGHT, line[j + 1] if j < line.size() - 1 else go)
		var side_next = side_below
		if not extra.empty():
			side_next = extra[0]
		elif dismantle != null:
			side_next = dismantle
		for button in rows[2]:
			_shop._set_focus_neighbour(button, MARGIN_TOP, side_above)
			_shop._set_focus_neighbour(button, MARGIN_BOTTOM, side_next)
			_shop._set_focus_neighbour(button, MARGIN_LEFT, buy)
		if not rows[2].empty():
			_shop._set_focus_neighbour(rows[2][rows[2].size() - 1], MARGIN_RIGHT, go)
		for button in extra:
			_shop._set_focus_neighbour(button, MARGIN_TOP, rows[2][0] if not rows[2].empty() else side_above)
			_shop._set_focus_neighbour(button, MARGIN_LEFT, buy)
			_shop._set_focus_neighbour(button, MARGIN_RIGHT, go)
			_shop._set_focus_neighbour(button, MARGIN_BOTTOM, dismantle if dismantle != null else side_below)
	if reroll != null and not active.empty():
		_shop._set_focus_neighbour(reroll, MARGIN_BOTTOM, active[0]._button)
	_link_weapons_top(_bottom(active[active.size() - 1]) if not active.empty() else reroll)


# Up from the first weapon row goes to the last row still for sale (else
# Reroll), not round to the weapons' last row or past the rows.
func _link_weapons_top(target) -> void:
	var weapons = _shop._get_gear_container(0).weapons_container
	if not weapons is Control or not target is Control:
		return
	var path: NodePath = weapons.get_path_to(target)
	if weapons.focus_neighbour_top == path and weapons.set_neighbour_top:
		return
	weapons.focus_neighbour_top = path
	weapons.set_neighbour_top = true
	weapons.forward_focus_settings_to_inventory()


# A card's Dismantle when it shows on the Mechanize choices line, else null.
func _moved_dismantle(card):
	for button in card.get_focus_rows()[3]:
		if button in _dismantles:
			return button
	return null


# The line under a card's price: Mechanize choices, then a moved Dismantle.
func _line(card) -> Array:
	var line: Array = card.get_focus_rows()[0].duplicate()
	var dismantle = _moved_dismantle(card)
	if dismantle != null:
		line.append(dismantle)
	return line


# Ban (and a Dismantle not moved) under Lock in the side column.
func _extra(card) -> Array:
	var extra := []
	for button in card.get_focus_rows()[3]:
		if not (button in _dismantles):
			extra.append(button)
	return extra


# The lowest stop of a card's left part: its first choice, else its price.
func _bottom(card) -> Control:
	var line: Array = _line(card)
	return line[0] if not line.empty() else card._button


# The top and bottom of a card's side column (Steal or Lock over Ban), or its
# price when it shows none.
func _side_top(card) -> Control:
	var rows: Array = card.get_focus_rows()
	if not rows[2].empty():
		return rows[2][0]
	var extra: Array = _extra(card)
	return extra[0] if not extra.empty() else card._button


func _side_bottom(card) -> Control:
	var extra: Array = _extra(card)
	if not extra.empty():
		return extra[0]
	var rows: Array = card.get_focus_rows()
	return rows[2][0] if not rows[2].empty() else card._button
