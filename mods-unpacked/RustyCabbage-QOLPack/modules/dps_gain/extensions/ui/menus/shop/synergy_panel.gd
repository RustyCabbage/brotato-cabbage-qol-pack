extends "res://ui/menus/shop/synergy_panel.gd"

# dps_gain: each weapon set (class) bonus row that changes the player's total
# DPS ends with a gray figure, "(+3.1 DPS, +4%)" (units option), measured
# against no bonus of that set (rules in dps_total.gd set_row_change): Heavy
# "% Damage", Precise "Crit Chance", Blade "Melee Damage" and so on. A
# % Damage row whose change rounds to nothing says "(0 DPS)". Only with the
# per-line part on; the codex is left alone. set_bonus_stats rebuilds the
# text from scratch and then calls dpg_add_rows itself, so the figures are
# there whichever of the two extensions runs last; a text that already holds
# this fix's figures is left as it is.

const DPG_PANEL_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const DPG_PANEL_SCREEN := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/screen.gd")
const DPG_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const DPG_TOTAL := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/dps_gain/dps_total.gd")
const DPG_TEXT_META := "dpg_rows_text"


func set_data(set: SetData, player_index: int) -> void:
	.set_data(set, player_index)
	if not DPG_SWITCHES.qsw_on("dps_gain"):
		return
	dpg_add_rows(set, player_index)


# Adds the figures; returns the suffixes by row ("" where none). Called by name
# from set_bonus_stats (shared/contracts.gd QCT_DPG_ADD_ROWS).
func dpg_add_rows(set, player_index) -> Array:
	var out := []
	if set == null or not DPG_SWITCHES.qsw_on("dps_gain") or not dpg_applies(player_index):
		return out
	if has_meta(DPG_TEXT_META) and get_meta(DPG_TEXT_META) == _synergy_effects.bbcode_text:
		return out
	if not DPG_TOTAL.PER_LINE in DPG_TOTAL.parts():
		return out
	var now: float = DPG_TOTAL.total(player_index)
	if now <= 0.0:
		return out
	var units: String = DPG_TOTAL.units()
	var any := false
	for i in set.set_bonuses.size():
		var pair: Array = DPG_TOTAL.set_row_change(set, i, player_index, now)
		var suffix: String = DPG_TOTAL.line_text(pair, units)
		if suffix == "" and pair.size() == 2 and dpg_has_percent_damage(set.set_bonuses[i]):
			suffix = DPG_TOTAL.zero_text(units)
		out.append(suffix)
		any = any or suffix != ""
	if not any:
		return out
	var rows: Array = Array(_synergy_effects.bbcode_text.split("\n"))
	var plain: Array = Array(_plain_text.split("\n"))
	if rows.size() != out.size():
		return []
	for i in out.size():
		if out[i] == "":
			continue
		rows[i] += " " + DPG_PANEL_PALETTE.qpl_wrap(DPG_PANEL_PALETTE.QPL_NOTE, out[i])
		if i < plain.size():
			plain[i] += " " + out[i]
	var text: String = PoolStringArray(rows).join("\n")
	_synergy_effects.bbcode_text = text
	set_meta(DPG_TEXT_META, text)
	_plain_text = PoolStringArray(plain).join("\n")
	# The game picks the co-op font from the text length; the text grew.
	if RunData.is_coop_run:
		_synergy_effects.add_font_override("normal_font", small_font if text.length() >= 300 else normal_font)
	_resize_to_text()
	return out


func dpg_has_percent_damage(effects: Array) -> bool:
	for effect in effects:
		if effect != null and effect.key == "stat_percent_damage":
			return true
	return false


func dpg_applies(player_index) -> bool:
	if not DPG_TOTAL.SYN.is_player_valid(player_index):
		return false
	# Not in the Codex nor the item sets page: figures for the current player.
	return DPG_PANEL_SCREEN.qsc_context(self) == DPG_PANEL_SCREEN.QSC_OTHER
