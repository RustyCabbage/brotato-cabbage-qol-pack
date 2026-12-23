extends "res://ui/menus/shop/item_description.gd"

# xp_bonus: an owned item with XP Gain lines gets an
# amber line under its effects, like the game's tracking lines: "Bonus XP: 412",
# the extra XP its XP Gain gave this run (xp_bonus_math.gd).

const XPB_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const XPB_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const XPB_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const XPB_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const XPB_MATH := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/xp_bonus/xp_bonus_math.gd")
const XPB_SYN := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/stat_synergy/synergy_math.gd")
const XPB_TEXT := "xp_bonus.bonus_xp"


func _generate_description_effects(
	player_index, effects: Array, colored: bool = true, activate_tab: bool = true, removed_effects: Array = []
):
	._generate_description_effects(player_index, effects, colored, activate_tab, removed_effects)
	if not XPB_SWITCHES.qsw_on("xp_bonus"):
		return
	xpb_add_line(player_index, effects)


func xpb_add_line(player_index, effects: Array) -> void:
	if item == null or effects != item.effects or not XPB_MATH.xpb_valid(player_index):
		return
	if XPB_MATH.xpb_lines(item) <= 0.0 or not "my_id" in item:
		return
	# Items only: character select cards and the codex show characters with
	# RunData left over from another run.
	if item is CharacterData or not XPB_SYN.is_owned_in(self, item, player_index):
		return
	var amount: int = int(round(XPB_MATH.xpb_amount(player_index, str(item.my_id))))
	var line = effect_line.instance()
	var container = get_effects()
	container.add_child(line)
	line._display_special_text(
		XPB_PALETTE.qpl_wrap(XPB_PALETTE.QPL_LABEL, XPB_TXT.t(XPB_TEXT) % XPB_FIGURES.qfg_int(amount)), null
	)
	container.visible = true
