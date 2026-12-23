extends Reference

# mutation_tracker (kept in shared/ so the wave list can read it in a build
# without the module): what each Primal Dread mutation did, for the stats
# panel's wave tab and the end-of-run Run tab (wave_breakdown_tab/wave_list.gd).
# The game mutates items at the end of a wave (RunData.on_wave_end), on a
# bought item (base_shop.gd buy_item) and on an item taken from an item box
# (main.gd on_item_box_take_button_pressed). Each of those calls is wrapped:
# mtk_snapshot before, mtk_record after, which compares the player's items:
# - a new mutant item with more removed effects than the item it replaced:
#   "<item> lost: <effect>", one for each;
# - a new mutant item of another kind and a higher tier: "<old> became <new>";
# - each Tumor effect added by mutation that is new or grew: "Tumor gained:
#   <the gain> (from <item>, N%)", the source found by the effect's
#   mutation_source_hash (the hash of the copied effect's serialized form), N
#   the gain over the source effect's value.
# Only items in the player's recently_mutated list count, so Dino eggs and
# other items that change at the end of a wave are not listed.
# Entries are kept in RunData.tracked_item_effects (saved with the run) under
# a key no vanilla item uses, each [wave, tier, icon path, text, play]. Continue
# and Retry wave pass them through Utils.convert_to_hash_array, which hashes any
# String not starting with "res://", so the text is stored with MTK_TEXT_PREFIX.
# play is the run's count of wave ends when the entry was made (kept by
# character_wave_stats with its switch on or off; it rises before the game's
# end-of-wave mutations), so after an Hourglass replay of a wave number the
# wave tab lists only the replay's mutations. Entries saved before play was
# kept have 4 fields and match their wave number alone.

const QOL_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const MTK_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const MTK_QSV := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/saved_value.gd")
const MTK_KEY := "qol_mutation_log"
const MTK_RUN_KEYS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/run_keys.gd")
const MTK_WAVES_ENDED_KEY := MTK_RUN_KEYS.QRK_WAVES_ENDED
const MTK_TEXT_PREFIX := "res://qol_txt/"
const MTK_DLC := "primal_dread"
# Entries kept per player; the oldest go first in a long endless run.
const MTK_MAX_ENTRIES := 300


# The player's items before a call that may mutate one, or null while the
# switch is off or Primal Dread is missing. added: items the call adds and
# then may mutate (the bought item, the item box's item), so they count as
# the item a mutation replaced.
static func mtk_snapshot(player_index: int, added: Array = []):
	if not MTK_SWITCHES.qsw_on("mutation_tracker"):
		return null
	if player_index < 0 or player_index >= RunData.get_player_count():
		return null
	if ItemService.get_dlc_data_by_id(MTK_DLC) == null:
		return null
	var items: Array = RunData.players_data[player_index].items.duplicate()
	for item in added:
		if item != null:
			items.append(item)
	return {"items": items}


static func mtk_record(player_index: int, snapshot) -> void:
	if not snapshot is Dictionary or player_index < 0 or player_index >= RunData.get_player_count():
		return
	var dlc_data = ItemService.get_dlc_data_by_id(MTK_DLC)
	if dlc_data == null:
		return
	var player_data = RunData.players_data[player_index]
	var before: Array = snapshot.items
	var after: Array = player_data.items
	var recent: Array = player_data.recently_mutated
	var old_tumor = null
	var new_tumor = null
	# Copies of one item can be the same object (the game adds the shop's own
	# resource), so the lists are matched one for one, not by has().
	var removed := []
	var added: Array = after.duplicate()
	for item in before:
		var at: int = added.find(item)
		if at >= 0:
			added.remove(at)
		if dlc_data.is_tumor(item):
			old_tumor = item
		elif at < 0:
			removed.append(item)
	var entries := []
	for item in added:
		if not recent.has(item):
			continue
		if dlc_data.is_tumor(item):
			new_tumor = item
			continue
		entries += _mtk_item_entries(item, removed, player_index)
	if new_tumor != null:
		entries += _mtk_tumor_entries(old_tumor, new_tumor, before, player_index)
	if entries.empty():
		return
	var log_entries: Array = mtk_saved(player_index)
	var play: int = mtk_play(player_index)
	for entry in entries:
		entry.append(play)
		log_entries.append(entry)
	while log_entries.size() > MTK_MAX_ENTRIES:
		log_entries.pop_front()
	RunData.tracked_item_effects[player_index][Keys.generate_hash(MTK_KEY)] = log_entries


# A mutated item: its lost downsides, or a higher tier in place of another.
# Each removed item pairs once (taken out of removed). More than one mutation
# of an item in a wave lists every downside it lost.
static func _mtk_item_entries(item, removed: Array, player_index: int) -> Array:
	if not item.get("is_mutant"):
		return []
	var lost: int = item.mutation_removed_effects.size()
	var from = null
	for old in removed:
		if old.my_id != item.my_id or old.mutation_removed_effects.size() >= lost:
			continue
		if from == null or old.mutation_removed_effects.size() > from.mutation_removed_effects.size():
			from = old
	if from != null:
		removed.erase(from)
		return _mtk_lost_entries(item, from.mutation_removed_effects.size(), player_index)
	# The game replaces an item that is not a mutant with one of the next tier,
	# sharing a tag when it can (RunData._get_better_tier_mutation).
	var best = null
	for old in removed:
		if old.my_id == item.my_id or old.get("is_mutant") or int(old.tier) + 1 != int(item.tier):
			continue
		if not ItemService.can_item_be_mutated(old):
			continue
		if best == null or (not ItemService.shares_tag(best, item.tags) and ItemService.shares_tag(old, item.tags)):
			best = old
	if best == null:
		return []
	removed.erase(best)
	var entries := [_mtk_entry(item, "%s → %s" % [best.get_name_text(), item.get_name_text()])]
	# The new item can arrive with a downside already removed.
	return entries + _mtk_lost_entries(item, 0, player_index)


# "<item> lost: <effect>" for each removed effect from index first on.
static func _mtk_lost_entries(item, first: int, player_index: int) -> Array:
	var entries := []
	for i in range(first, item.mutation_removed_effects.size()):
		var effect = item.mutation_removed_effects[i]
		var text: String = QOL_TXT.t("shared.lost") % [item.get_name_text(), effect.get_text(player_index, true)]
		entries.append(_mtk_entry(item, text))
	return entries


# Tumor effects added by mutation that are new or changed since the snapshot.
# The game keeps the Tumor's effects in order, appending a new one or merging
# into an equal one in place (dlc_2_data.gd add_effect_to_tumor_effects), so
# effects are compared by position.
static func _mtk_tumor_entries(old_tumor, new_tumor, before: Array, player_index: int) -> Array:
	var old_effects: Array = old_tumor.effects if old_tumor != null else []
	var entries := []
	for i in new_tumor.effects.size():
		var effect = new_tumor.effects[i]
		if not effect.get("added_by_mutation"):
			continue
		var old = old_effects[i] if i < old_effects.size() else null
		if old != null and (old.key_hash != effect.key_hash or old.custom_key_hash != effect.custom_key_hash):
			old = null
		var gain = effect
		var line: String = ""
		if old != null:
			if to_json(old.serialize()) == to_json(effect.serialize()):
				continue
			gain = _mtk_gain(old, effect)
		var text: String = gain.get_text(player_index, true)
		if text == "":
			continue
		if gain == effect and old != null:
			# Merged without a value change (chance, burning, explosion):
			# the effect as it is now.
			line = QOL_TXT.t("shared.tumor_grew") % text
		else:
			line = QOL_TXT.t("shared.tumor_gained") % text
		# A merged effect keeps the first source's hash, so only a new one is
		# looked up by hash; by kind, the Tumor's own effect does not count.
		var source = null
		if old == null and effect.mutation_source_hash != Keys.empty_hash:
			source = _mtk_source_of(effect, true, before)
		if source == null:
			source = _mtk_source_of(effect, false, before)
		var icon_item = new_tumor
		if source != null:
			icon_item = source[0]
			line += QOL_TXT.t("shared.from") % source[0].get_name_text()
			if (
				line.begins_with("Tumor gained")
				and source[1].value != 0
				and gain.value != 0
				and (old == null or effect.value != old.value)
			):
				line += ", %d%%" % int(round(100.0 * gain.value / source[1].value))
			line += ")"
		entries.append(_mtk_entry(icon_item, line))
	return entries


# The part of a merged Tumor effect added since old: a copy of effect with
# each field dlc_2_data.gd add_effect_to_tumor_effects sums (value, and chance
# or value2 beside it; value3 alone for a burning-kill effect) set to new minus
# old. effect itself when none changed (sub-effects, explosions and burning
# merge otherwise and show as the effect as it is now).
static func _mtk_gain(old, effect):
	var fields := ["value"]
	if effect is GainStatForKilledEnemiesWhileBurning:
		fields = ["value3"]
	elif effect is EffectWithSubEffects or effect is ItemExplodingEffect:
		return effect
	elif effect is ChanceStatDamageEffect:
		fields.append("chance")
	elif effect is DoubleValueEffect:
		fields.append("value2")
	var gain = effect
	for field in fields:
		var now = effect.get(field)
		var was = old.get(field)
		if not (MTK_QSV.qsv_is_num(now) and MTK_QSV.qsv_is_num(was)) or now == was:
			continue
		if gain == effect:
			gain = effect.duplicate()
		gain.set(field, now - was)
	return gain


# [item, effect] the Tumor effect was copied from, or null when unknown.
# by_hash: the source's serialized form hashes to the effect's
# mutation_source_hash (right for a new effect; a merged one keeps the first
# source's hash). Otherwise any effect of the same kind. Only one item (by id)
# may match; the Tumor itself never does.
static func _mtk_source_of(effect, by_hash: bool, items: Array):
	var dlc_data = ItemService.get_dlc_data_by_id(MTK_DLC)
	var found = null
	for item in items:
		if item.get("effects") == null or (dlc_data != null and dlc_data.is_tumor(item)):
			continue
		for source in item.effects:
			var is_match := false
			if by_hash:
				is_match = Keys.generate_hash(to_json(source.serialize())) == effect.mutation_source_hash
			else:
				is_match = (
					source.key_hash == effect.key_hash
					and source.custom_key_hash == effect.custom_key_hash
					and source.get_script() == effect.get_script()
				)
			if not is_match:
				continue
			if found != null and found[0].my_id != item.my_id:
				return null
			if found == null:
				found = [item, source]
	return found


static func _mtk_entry(item, text: String) -> Array:
	var icon_path := ""
	if item.icon != null:
		icon_path = item.icon.resource_path
	return [RunData.current_wave, int(item.tier), icon_path, MTK_TEXT_PREFIX + text]


static func mtk_saved(player_index: int) -> Array:
	if player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return []
	return MTK_QSV.qsv_array(RunData.tracked_item_effects[player_index].get(Keys.generate_hash(MTK_KEY))).duplicate()


# The player's wave ends counted so far, -1 when none is kept yet.
static func mtk_play(player_index: int) -> int:
	if player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return -1
	return MTK_QSV.qsv_int(
		RunData.tracked_item_effects[player_index].get(Keys.generate_hash(MTK_WAVES_ENDED_KEY), -1), -1
	)


# The rows to show: [{"wave", "tier", "icon", "text"}], this wave's only
# unless whole_run, oldest first. Empty while the switch is off. This wave:
# the wave number and, for entries that keep it, the current play.
static func mtk_read(player_index: int, whole_run: bool) -> Array:
	if not MTK_SWITCHES.qsw_on("mutation_tracker"):
		return []
	var rows := []
	var play: int = mtk_play(player_index)
	for entry in mtk_saved(player_index):
		if not entry is Array or entry.size() < 4:
			continue
		var wave: int = MTK_QSV.qsv_int(entry[0], -1)
		if not whole_run and wave != RunData.current_wave:
			continue
		if not whole_run and entry.size() >= 5 and MTK_QSV.qsv_int(entry[4], -1) != play:
			continue
		var text: String = str(entry[3])
		if not text.begins_with(MTK_TEXT_PREFIX):
			continue
		var icon = null
		var path: String = str(entry[2])
		if path.begins_with("res://") and ResourceLoader.exists(path):
			icon = load(path)
		rows.append(
			{
				"wave": wave,
				"tier": MTK_QSV.qsv_int(entry[1], 0),
				"icon": icon,
				"text": text.substr(MTK_TEXT_PREFIX.length()),
			}
		)
	return rows
