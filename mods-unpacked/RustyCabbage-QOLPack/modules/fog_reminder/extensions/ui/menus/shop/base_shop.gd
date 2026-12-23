extends "res://ui/menus/shop/base_shop.gd"

# fog_reminder: before a fog wave (fog_math.gd fog_wave), a reminder beside each
# player's materials in the shop, in the look of item_reminders' row
# (reminder_strip.gd, its own instance): the fog icon and the next wave's
# light diameter ("Ø615", world units like explosions). Hovering shows the
# diameter, Caveman's loss and what a burn gives. Redrawn when the player's materials or stats change
# (purchase, recycling or burning, combining) and after each purchase; every
# player's, since the burn flag is one for all players. Follows a switch
# change mid-shop by the next frame (shared/switches.gd).

const FGL_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const FGL_MATH := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/fog_reminder/fog_math.gd")
const FGL_STRIP := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/item_reminders/reminder_strip.gd")
const FGL_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
const FGL_NODE_NAME := FGL_CONTRACTS.QCT_FOG_REMINDER_STRIP

var fgl_strips := {}


func _ready() -> void:
	FGL_SWITCHES.qsw_listen(self)
	if not FGL_SWITCHES.qsw_on("fog_reminder"):
		return
	call_deferred("fgl_refresh_all")


func fgl_qsw_changed() -> void:
	fgl_refresh_all()


func _refresh_currency_dependent_buttons(player_index: int) -> void:
	._refresh_currency_dependent_buttons(player_index)
	fgl_refresh_all()


func on_shop_item_bought(shop_item: ShopItem, player_index: int) -> void:
	.on_shop_item_bought(shop_item, player_index)
	fgl_refresh_all()


func fgl_refresh_all() -> void:
	for player_index in RunData.get_player_count():
		fgl_refresh(player_index)


func fgl_refresh(player_index: int) -> void:
	var strip = fgl_strips.get(player_index)
	if strip != null and not is_instance_valid(strip):
		strip = null
	var reminder = null
	if FGL_SWITCHES.qsw_on("fog_reminder"):
		reminder = fgl_reminder(player_index)
	if reminder == null:
		if strip != null:
			strip.hide()
		return
	if strip == null:
		strip = fgl_attach(player_index)
		if strip == null:
			return
	strip.irm_show([reminder])


# The reminder for the coming wave, or null when it has no fog.
static func fgl_reminder(player_index: int):
	if player_index < 0 or player_index >= RunData.get_player_count():
		return null
	var next: int = FGL_MATH.next_wave()
	if not FGL_MATH.fog_wave(next):
		return null
	var after: float = FGL_MATH.next_value(player_index, next)
	var tone := "plain"
	if after < 0.0:
		tone = "bad"
	elif after > 0.0:
		tone = "good"
	return {
		"kind": "fog_reminder",
		"icon": ItemService.get_icon(Keys.icon_fog_of_war_hash),
		"text": FGL_MATH.size_text(after, next),
		"tooltip":
		FGL_MATH.tooltip(
			FGL_MATH.fog_value(player_index), next, FGL_MATH.permanent(player_index), RunData.burned_weapon
		),
		"tone": tone,
	}


func fgl_attach(player_index: int):
	var gold_label = _get_gold_label(player_index)
	if gold_label == null or not is_instance_valid(gold_label):
		return null
	var row = gold_label.get_parent()
	if row == null:
		return null
	var strip = FGL_STRIP.new()
	strip.irm_setup(player_index, gold_label.get_font("font"))
	strip.name = FGL_NODE_NAME
	row.add_child(strip)
	# After item_reminders' row when it is there (it always sits right after
	# the materials), so the order is the same whichever attaches first.
	var after: Node = gold_label
	var items = row.get_node_or_null(FGL_CONTRACTS.QCT_ITEM_REMINDERS_STRIP)
	if items != null and items.get_index() == gold_label.get_index() + 1:
		after = items
	row.move_child(strip, after.get_index() + 1)
	fgl_strips[player_index] = strip
	return strip
