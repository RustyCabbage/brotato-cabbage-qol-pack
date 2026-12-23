extends "res://ui/menus/shop/stats_container.gd"

# shop_xp: in the shop, a line under the Level row of the stats panel shows the
# level progress, "Level 7: 34 / 121 XP" (XP now, and the XP the next level
# needs). Solo: the shop's stats panel. Co-op: each player's Primary stats page.
# Other stats panels (level-up screen, pause menu, end of run) stay vanilla.

const SXP_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const SXP_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const SXP_FONT := preload("res://resources/fonts/actual/base/font_22.tres")
const SXP_SOLO_SCENE := "/shop.tscn"
const SXP_COOP_SCENE := "/coop_shop_player_container.tscn"
const SXP_COOP_NODE := "PrimaryStatsContainer"
const SXP_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const SXP_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const SXP_COLOR := SXP_PALETTE.QPL_INFO_COLOR

var sxp_label: Label = null
# The player of the last update_player_stats, for a redraw on a switch change.
var sxp_player_index := -1


# A shop panel listens for switch changes (shared/switches.gd), so the line
# shows or hides by the next frame when the switch changes mid-shop.
func _ready() -> void:
	if not sxp_in_shop():
		return
	SXP_SWITCHES.qsw_listen(self)
	if not SXP_SWITCHES.qsw_on("shop_xp"):
		return
	sxp_attach()


func sxp_qsw_changed() -> void:
	if sxp_player_index >= 0:
		sxp_refresh(sxp_player_index)


# True for the solo shop's panel and the co-op shop's Primary page.
func sxp_in_shop() -> bool:
	if owner == null or owner.filename == "":
		return false
	if owner.filename.ends_with(SXP_SOLO_SCENE):
		return true
	return owner.filename.ends_with(SXP_COOP_SCENE) and name == SXP_COOP_NODE


# Adds the label under the Level row. Safe to call more than once.
func sxp_attach() -> void:
	if sxp_label != null and is_instance_valid(sxp_label):
		return
	if _general_stats == null or not is_instance_valid(_general_stats):
		return
	var parent = _general_stats.get_parent()
	if not parent is BoxContainer:
		return
	sxp_label = Label.new()
	sxp_label.name = "QolShopXp"
	sxp_label.add_font_override("font", SXP_FONT)
	sxp_label.add_color_override("font_color", SXP_COLOR)
	sxp_label.align = Label.ALIGN_CENTER
	sxp_label.clip_text = true
	sxp_label.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child_below_node(_general_stats, sxp_label)


func update_player_stats(player_index: int) -> void:
	.update_player_stats(player_index)
	sxp_refresh(player_index)


# The line belongs to the Primary page: it follows GeneralStats, which the
# Secondary tab (and wave_breakdown_tab's tab, shown through it) hides.
func update_tab(tab: int) -> void:
	.update_tab(tab)
	if sxp_label != null and is_instance_valid(sxp_label):
		sxp_label.visible = _general_stats.visible and SXP_SWITCHES.qsw_on("shop_xp")


# Off (switched in pause > Options, or a switch change heard mid-shop): the
# line hides; on again, it comes back (added now if the shop opened with the
# switch off).
func sxp_refresh(player_index: int) -> void:
	sxp_player_index = player_index
	var on: bool = SXP_SWITCHES.qsw_on("shop_xp")
	if on and (sxp_label == null or not is_instance_valid(sxp_label)) and sxp_in_shop():
		sxp_attach()
	if sxp_label == null or not is_instance_valid(sxp_label):
		return
	sxp_label.visible = on and _general_stats.visible
	if on:
		sxp_label.text = sxp_text(player_index)


func sxp_text(player_index: int) -> String:
	if player_index < 0 or player_index >= RunData.players_data.size():
		return ""
	return (
		SXP_TXT.t("shop_xp.level_xp")
		% [
			RunData.get_player_level(player_index),
			SXP_FIGURES.qfg_int(floor(RunData.get_player_xp(player_index))),
			SXP_FIGURES.qfg_int(ceil(RunData.get_next_level_xp_needed(player_index))),
		]
	)
