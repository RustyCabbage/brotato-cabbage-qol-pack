extends "res://ui/menus/shop/base_shop.gd"

# projectile_reminder: before a wave with the Danger 6 projectile event
# (projectile_rule.gd), a reminder beside each player's materials in the shop,
# in the look of item_reminders' row (reminder_strip.gd, its own instance):
# the game's projectile wave icon, as on the wave timeline. Hovering names
# the wave. Redrawn with the materials and after each purchase, as
# fog_reminder (a fog wave has no projectiles, and buying Caveman's fog is not
# possible, but the rule is read again anyway). Follows a switch change
# mid-shop by the next frame (shared/switches.gd).

const PRJ_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const PRJ_RULE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/projectile_reminder/projectile_rule.gd")
const PRJ_FOG := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/fog_reminder/fog_math.gd")
const PRJ_STRIP := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/item_reminders/reminder_strip.gd")
const PRJ_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
const PRJ_NODE_NAME := PRJ_CONTRACTS.QCT_PROJECTILE_REMINDER_STRIP
# Strips that sit before this one, in order, right after the materials.
const PRJ_BEFORE := [PRJ_CONTRACTS.QCT_ITEM_REMINDERS_STRIP, PRJ_CONTRACTS.QCT_FOG_REMINDER_STRIP]

var prj_strips := {}


func _ready() -> void:
	PRJ_SWITCHES.qsw_listen(self)
	if not PRJ_SWITCHES.qsw_on("projectile_reminder"):
		return
	call_deferred("prj_refresh_all")


func prj_qsw_changed() -> void:
	prj_refresh_all()


func _refresh_currency_dependent_buttons(player_index: int) -> void:
	._refresh_currency_dependent_buttons(player_index)
	prj_refresh_all()


func on_shop_item_bought(shop_item: ShopItem, player_index: int) -> void:
	.on_shop_item_bought(shop_item, player_index)
	prj_refresh_all()


func prj_refresh_all() -> void:
	for player_index in RunData.get_player_count():
		prj_refresh(player_index)


func prj_refresh(player_index: int) -> void:
	var strip = prj_strips.get(player_index)
	if strip != null and not is_instance_valid(strip):
		strip = null
	var reminder = null
	if PRJ_SWITCHES.qsw_on("projectile_reminder"):
		reminder = prj_reminder(player_index)
	if reminder == null:
		if strip != null:
			strip.hide()
		return
	if strip == null:
		strip = prj_attach(player_index)
		if strip == null:
			return
	strip.irm_show([reminder])


# The reminder for the coming wave, or null when it has no projectile event.
static func prj_reminder(player_index: int):
	if player_index < 0 or player_index >= RunData.get_player_count():
		return null
	# The game's next wave: one less per Hourglass held (fog_math.gd next_wave).
	var wave: int = PRJ_FOG.next_wave()
	if not PRJ_RULE.projectile_wave(wave):
		return null
	return {
		"kind": "projectile_reminder",
		"icon": ItemService.get_icon(Keys.icon_bullet_hell_hash),
		"material": UIService.projectile_material,
		"text": "",
		"tooltip": PRJ_RULE.tooltip(wave),
		"tone": "bad",
	}


func prj_attach(player_index: int):
	var gold_label = _get_gold_label(player_index)
	if gold_label == null or not is_instance_valid(gold_label):
		return null
	var row = gold_label.get_parent()
	if row == null:
		return null
	var strip = PRJ_STRIP.new()
	strip.irm_setup(player_index, gold_label.get_font("font"))
	strip.name = PRJ_NODE_NAME
	row.add_child(strip)
	# After the item and fog reminders when they are there, so the order is the
	# same whichever attaches first (they place themselves before this one).
	var after: Node = gold_label
	for before_name in PRJ_BEFORE:
		var node = row.get_node_or_null(before_name)
		if node != null and node.get_index() == after.get_index() + 1:
			after = node
	row.move_child(strip, after.get_index() + 1)
	prj_strips[player_index] = strip
	return strip
