extends "res://ui/menus/shop/stat_container.gd"

# gray_useless_stats: in the stats panel, a stat over its cap (dodge, max HP,
# speed, crit chance) shows the cap, which is what the character gets, as the
# game colours the value, then the uncapped stat (" | 7") in gray, in a label
# added after the value. The game writes them the other way round. Under the
# cap, or for other stats, the panel stays vanilla.

const GUS_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const GUS_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const GUS_RULES := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/gray_useless_stats/useless_stats.gd")
const GUS_CONTRACTS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/contracts.gd")
const GUS_SEPARATOR := " | "

var gus_cap_label: Label = null


func update_player_stat(player_index: int) -> void:
	.update_player_stat(player_index)
	if not GUS_SWITCHES.qsw_on("gray_useless_stats"):
		# Off: the game's value is whole again, so the old cap part goes.
		if gus_cap_label != null and is_instance_valid(gus_cap_label):
			gus_cap_label.hide()
		return
	gus_split_cap(player_index)


# Writes the cap as the value and the stat in the gray label when the stat is
# over its cap; hides that label otherwise. Returns true when it split.
func gus_split_cap(player_index: int) -> bool:
	var text: String = _value.text
	var at: int = text.find(GUS_SEPARATOR)
	var over := false
	var stat_key: String = key.to_lower()
	if at > 0 and GUS_RULES.CAP_KEYS.has(stat_key):
		var cap = RunData.get_player_effect(Keys.generate_hash(GUS_RULES.CAP_KEYS[stat_key]), player_index)
		over = (
			(typeof(cap) == TYPE_INT or typeof(cap) == TYPE_REAL)
			and int(Utils.get_stat(key_hash, player_index)) > int(cap)
		)
	if not over:
		if gus_cap_label != null and is_instance_valid(gus_cap_label):
			gus_cap_label.hide()
		return false
	if gus_cap_label == null or not is_instance_valid(gus_cap_label):
		gus_cap_label = _value.duplicate()
		gus_cap_label.name = GUS_CONTRACTS.QCT_GUS_CAP_LABEL
		gus_cap_label.size_flags_horizontal = SIZE_FILL
		gus_cap_label.align = Label.ALIGN_LEFT
		# The value's 45 px minimum would leave the pair short of the other
		# rows' right edge.
		gus_cap_label.rect_min_size.x = 0
		_value.get_parent().add_child_below_node(_value, gus_cap_label)
	_value.text = text.substr(at + GUS_SEPARATOR.length())
	gus_cap_label.text = GUS_SEPARATOR + text.substr(0, at)
	gus_cap_label.add_color_override("font_color", Color(GUS_PALETTE.QPL_NOTE))
	gus_cap_label.show()
	return true
