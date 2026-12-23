extends HBoxContainer

# item_reminders: a row of small reminders beside a player's materials count
# in the shop, one per rule in reminder_rules.gd: the source item's icon and a
# short figure ("+12", "-56", "1 HP"). Hovering one, or selecting it with
# keyboard or controller, shows the full reminder in the pack's info panel
# (shared/info_spot.gd, one per materials row: it links the entries into the
# focus paths and keeps the row inside its room). fog_reminder and
# projectile_reminder use this script for their own strips.

const IRM_RULES := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/item_reminders/reminder_rules.gd")
const IRM_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const IRM_PANEL := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/info_panel.gd")
const IRM_SPOT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/info_spot.gd")
const IRM_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
const IRM_NODE_NAME := IRM_CONTRACTS.QCT_ITEM_REMINDERS_STRIP
const IRM_TONES := {
	"good": IRM_PALETTE.QPL_GOOD,
	"bad": IRM_PALETTE.QPL_BAD,
	"plain": IRM_PALETTE.QPL_INFO_COLOR,
}

var irm_font: Font = null
var irm_player_index := 0


func irm_setup(player_index: int, base_font: Font) -> void:
	name = IRM_NODE_NAME
	irm_player_index = player_index
	mouse_filter = MOUSE_FILTER_IGNORE
	add_constant_override("separation", 6)
	if base_font is DynamicFont:
		var font: DynamicFont = base_font.duplicate()
		font.size = int(max(12, round(base_font.size * 0.6)))
		irm_font = font
	else:
		irm_font = base_font


func irm_refresh() -> void:
	irm_show(IRM_RULES.irm_get(irm_player_index))


func irm_show(reminders: Array) -> void:
	for child in get_children():
		remove_child(child)  # qol-own-node
		child.queue_free()
	for reminder in reminders:
		add_child(irm_make_entry(reminder))
	visible = not reminders.empty()
	var row = get_parent()
	if visible and row is Control:
		IRM_SPOT.qis_for(row, irm_player_index, true)


func irm_make_entry(reminder: Dictionary) -> Control:
	var entry := HBoxContainer.new()
	entry.name = "Reminder_" + str(reminder.kind)
	IRM_PANEL.qip_set_text(entry, reminder.tooltip)
	# The spot finds the mouse by position; ignoring it here keeps a click
	# from leaving the focus on the entry.
	entry.mouse_filter = MOUSE_FILTER_IGNORE
	entry.focus_mode = FOCUS_ALL
	entry.add_constant_override("separation", 2)
	var height := 24.0
	if irm_font != null:
		height = irm_font.get_height()
	if reminder.icon != null:
		var icon := TextureRect.new()
		icon.texture = reminder.icon
		icon.expand = true
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.rect_min_size = Vector2(height, height)
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		var material = reminder.get("material")
		if material is Material:
			icon.material = material
		entry.add_child(icon)
	if reminder.text == "":
		return entry
	var label := Label.new()
	label.text = reminder.text
	label.valign = Label.VALIGN_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	if irm_font != null:
		label.add_font_override("font", irm_font)
	label.add_color_override("font_color", IRM_TONES.get(reminder.tone, IRM_TONES.plain))
	entry.add_child(label)
	return entry
