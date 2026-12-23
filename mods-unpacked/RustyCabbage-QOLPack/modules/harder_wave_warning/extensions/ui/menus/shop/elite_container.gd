extends "res://ui/menus/shop/elite_container.gd"

# harder_wave_warning: when an item bought in this shop makes the next wave
# harder (Peacock, Celery Tea, Scarf, Bait, or an elite from a caught steal),
# one extra icon with a red frame shows before the elite/horde/boss icons,
# numbered with the next wave. Hovering it, or selecting it with keyboard or
# controller, lists each effect and its source in the pack's info panel
# (shared/info_spot.gd, which also links it into the focus paths). The
# effects are team-wide, so in co-op it lists every player's.

const HWW_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const HWW_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const HWW_PANEL := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/info_panel.gd")
const HWW_SPOT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/info_spot.gd")
# Loaded on first use, never preloaded: a preload runs while ModLoader
# installs extensions, before the pack extends inventory_element.gd.
const HWW_ELEMENT_SCENE := "res://items/global/inventory_element.tscn"
const HWW_NODE_NAME := "QolHarderWave"
const HWW_ELITE_GROUP := "res://zones/common/elite/group_elite.tres"
const HWW_BAIT_GROUP := "res://zones/common/bait/group_bait.tres"
# stats_next_wave stat key -> [item id, text key]; these three items are the only
# sources of these stats for one wave.
const HWW_STATS := [
	["enemy_damage", "item_peacock", "harder_wave_warning.enemy_damage"],
	["enemy_health", "item_celery_tea", "harder_wave_warning.enemy_hp"],
	["enemy_speed", "item_scarf", "harder_wave_warning.enemy_speed"],
]

var hww_element = null
var hww_base_columns := -1


func update_waves(next_wave: int) -> void:
	.update_waves(next_wave)
	hww_refresh(next_wave)


# Each entry: {"item": item id or "" , "text": line, "player": index}.
static func hww_get_effects() -> Array:
	var result := []
	for player_index in RunData.get_player_count():
		var effects: Dictionary = RunData.get_player_effects(player_index)
		if effects.has(Keys.stats_next_wave_hash):
			for row in HWW_STATS:
				var total := 0
				for entry in effects[Keys.stats_next_wave_hash]:
					if entry is Array and entry.size() >= 2 and entry[0] == Keys.generate_hash(row[0]):
						total += int(entry[1])
				if total > 0:
					result.append({"item": row[1], "text": HWW_TXT.t(row[2]) % total, "player": player_index})
		if effects.has(Keys.extra_enemies_next_wave_hash):
			var elites := 0
			var bait := 0
			var other := 0
			for entry in effects[Keys.extra_enemies_next_wave_hash]:
				if not entry is Array or entry.size() < 2:
					continue
				var count := int(entry[1])
				if count <= 0:
					continue
				if str(entry[0]) == HWW_ELITE_GROUP:
					elites += count
				elif str(entry[0]) == HWW_BAIT_GROUP:
					bait += count
				else:
					other += count
			if bait > 0:
				result.append(
					{
						"item": "item_bait",
						"text":
						(
							(
								HWW_TXT.t("harder_wave_warning.enemy_group_one")
								if bait == 1
								else HWW_TXT.t("harder_wave_warning.enemy_group")
							)
							% bait
						),
						"player": player_index
					}
				)
			if elites > 0:
				result.append(
					{
						"item": "",
						"text":
						(
							(
								HWW_TXT.t("harder_wave_warning.elite_stealing_one")
								if elites == 1
								else HWW_TXT.t("harder_wave_warning.elite_stealing")
							)
							% elites
						),
						"player": player_index
					}
				)
			if other > 0:
				result.append(
					{
						"item": "",
						"text":
						(
							(
								HWW_TXT.t("harder_wave_warning.enemy_group_stolen_items_one")
								if other == 1
								else HWW_TXT.t("harder_wave_warning.enemy_group_stolen_items")
							)
							% other
						),
						"player": player_index
					}
				)
	return result


static func hww_get_tooltip(next_wave: int, effects: Array) -> String:
	var lines := [HWW_TXT.t("harder_wave_warning.wave_harder") % next_wave]
	var coop: bool = RunData.get_player_count() > 1
	for effect in effects:
		var source := []
		if effect.item != "":
			var data = ItemService.get_element_safe(ItemService.items, effect.item)
			if data != null:
				source.append(hww_tr(data.name))
		if coop:
			source.append(HWW_TXT.t("harder_wave_warning.player") % (effect.player + 1))
		var line: String = effect.text
		if not source.empty():
			line += " (%s)" % ", ".join(PoolStringArray(source))
		lines.append(line)
	return "\n".join(PoolStringArray(lines))


static func hww_tr(key: String) -> String:
	return TranslationServer.translate(key)


func hww_refresh(next_wave: int) -> void:
	var effects := []
	if HWW_SWITCHES.qsw_on("harder_wave_warning"):
		effects = hww_get_effects()
	if effects.empty():
		# Columns and the icon are touched only if this module showed it before.
		if hww_element != null and is_instance_valid(hww_element) and hww_element.visible:
			hww_element.hide()
			if hww_base_columns > 0:
				columns = hww_base_columns
		return
	if hww_base_columns < 0:
		hww_base_columns = columns
	if not is_inside_tree():
		return
	if hww_element == null or not is_instance_valid(hww_element):
		hww_element = load(HWW_ELEMENT_SCENE).instance()
		hww_element.name = HWW_NODE_NAME
		# The spot finds the mouse by position and links the focus.
		hww_element.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(hww_element)
		if element_size != Utils.BASE_INVENTORY_ELEMENT_SIZE:
			hww_element.set_element_size(element_size)
			if element_size.x <= 80 and element_size.y <= 80:
				hww_element.call_deferred("set_font", element_font_small)
	move_child(hww_element, 0)
	var icon: Texture = null
	for effect in effects:
		if effect.item != "":
			var data = ItemService.get_element_safe(ItemService.items, effect.item)
			if data != null:
				icon = data.icon
				break
	if icon == null:
		icon = ItemService.get_icon(Keys.icon_elite_hash)
	hww_element.set_icon(icon)
	hww_element.set_number(next_wave)
	HWW_PANEL.qip_set_text(hww_element, hww_get_tooltip(next_wave, effects))
	hww_element.add_stylebox_override("normal", null)
	var stylebox = hww_element.get_stylebox("normal").duplicate()
	ItemService.change_inventory_element_stylebox_from_tier(stylebox, Tier.DANGER_0, 0.25)
	hww_element.add_stylebox_override("normal", stylebox)
	hww_element.show()
	# Each time: the spot frees itself while the icon is hidden.
	HWW_SPOT.qis_for(self, hww_player_index())
	displays_something = true
	var shown := 0
	for child in get_children():
		if child is Control and child.visible:
			shown += 1
	columns = int(max(hww_base_columns, shown))


# The player whose panel holds the row (the row shows in player 1's panel in
# co-op).
func hww_player_index() -> int:
	var node: Node = get_parent()
	while node != null:
		var index = node.get("player_index")
		if index is int:
			return index
		node = node.get_parent()
	return 0
