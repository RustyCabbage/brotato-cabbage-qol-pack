extends "res://ui/menus/shop/item_description.gd"

# candy_bag_stats: under the game's "Stats gained: N" line, which stats made
# it up, each as the game's stat icon (written <stat> here). Candy Bag, from
# candy_log.gd: the run (plus "+N not recorded" for rolls made while the
# switch was off, so it adds up to the count) and its last roll:
#   This run: +5<armor> +4<luck> ...
#   Wave 6: +2<armor> +1<luck> ...
# Robot Arm and Grinds Magical Leaf, split from the count by the item's own
# values (cbs_wave_item_totals): +12<melee> +12<engineering> -4<max HP>

const CBS_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const CBS_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const CBS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const CBS_LOG := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/candy_bag_stats/candy_log.gd")
const CBS_SYNERGY := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/stat_synergy/synergy_math.gd")
const CBS_LINE_META := "cbs_line"
const CBS_REST_TEXT := "candy_bag_stats.not_recorded"
const CBS_RUN_TEXT := "candy_bag_stats.this_run"


func _generate_description_effects(
	player_index, effects: Array, colored: bool = true, activate_tab: bool = true, removed_effects: Array = []
):
	._generate_description_effects(player_index, effects, colored, activate_tab, removed_effects)
	if not CBS_SWITCHES.qsw_on("candy_bag_stats"):
		return
	cbs_add_lines(player_index)


# Adds the lines under the game's tracking line ("Stats gained: N").
# Returns their texts.
func cbs_add_lines(player_index) -> Array:
	if item == null:
		return []
	if not player_index is int or player_index < 0 or player_index >= RunData.get_player_count():
		return []
	var texts := []
	if item.get("my_id_hash") == Keys.item_candy_bag_hash:
		var run: String = CBS_LOG.cbs_text(CBS_LOG.cbs_totals(player_index, -1))
		if run == "":
			return []
		var last_play: Array = CBS_LOG.cbs_last_play(player_index)
		var last_wave: int = int(last_play[0])
		var last: String = CBS_LOG.cbs_text(CBS_LOG.cbs_totals(player_index, last_wave, int(last_play[1])))
		# Rolls made while the switch was off are in the game's count but not
		# in the log; the rest keeps the line adding up to "Stats gained: N".
		# Gains dropped from a full log were counted, so they are not in it.
		var rest: int = (
			CBS_LOG.cbs_count(player_index)
			- CBS_LOG.cbs_logged_sum(player_index)
			- CBS_LOG.cbs_dropped(player_index)
		)
		if rest > 0:
			run += " +%d %s" % [rest, CBS_TXT.t(CBS_REST_TEXT)]
		texts.append(CBS_TXT.t(CBS_RUN_TEXT) % run)
		if last != "" and last != run:
			texts.append(CBS_TXT.t("candy_bag_stats.wave") % [last_wave, last])
	else:
		var gains: String = CBS_LOG.cbs_text(CBS_LOG.cbs_wave_item_totals(item, player_index))
		if gains == "":
			return []
		texts.append(gains)
	var anchor = cbs_anchor(player_index)
	if anchor == null:
		return []
	for i in range(texts.size() - 1, -1, -1):
		var text: String = CBS_PALETTE.qpl_wrap(CBS_PALETTE.QPL_LABEL, texts[i])
		CBS_SYNERGY.add_indented_line(get_effects(), anchor, effect_line, text, CBS_LINE_META)
	return texts


# The game's tracking line: the line showing the item's tracking text, else
# the last line no fix added (fixes mark their lines with a meta; another
# fix's line at the end, such as stat_synergy's item-count line, may be
# there already whichever order the extensions run in).
func cbs_anchor(player_index: int):
	var tracking := ""
	if item.get("tracking_text") != null and item.tracking_text != "[EMPTY]" and item.has_method("_get_tracking_text"):
		tracking = item._get_tracking_text(player_index)
	var last_plain = null
	for line in get_effects().get_children():
		if line.is_queued_for_deletion() or not line is EffectLine:
			continue
		if tracking != "" and line.effect == null and line.text_descr.bbcode_text == tracking:
			return line
		if line.get_meta_list().empty():
			last_plain = line
	return last_plain
