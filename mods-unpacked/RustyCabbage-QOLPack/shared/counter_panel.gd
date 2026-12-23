extends Reference

# The parts the three counter panels (damage, healing, materials) share, so
# they build, order and show alike:
# - their place in a HUD corner: a fixed rank per kind (damage nearest the
#   game's bars, then healing, then materials), whatever order the panels
#   are made in; top corners list down from the bars, bottom corners up;
# - whether a panel shows (the solo end-of-wave strip and
#   wave_counters_end_only keep it hidden): from its first frame;
# - one source row: the icon on its rarity colour, then an optional Life
#   Steal badge, the figure and a note (wave_overkill's gray "\u2191N", an
#   ally's player mark). Left corners read icon first; right corners mirror
#   it, so the icons line up on the screen edge;
# - the last line "+N more", in the row font and the quiet info colour.

const QCP_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const QCP_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const QCP_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/wave_breakdown.gd")
const QCP_HUD_FIT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/hud_fit.gd")
const QCP_END := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/end_breakdown.gd")
const QCP_FIGURES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/figures.gd")
const QCP_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
# Every HUD counter panel (not the end-of-wave strip's) is in this group.
const QCP_GROUP := "qol_hud_counters"
const QCP_RANK_META := "qcp_rank"
# Set by wave_counters_end_only on a panel it hid, and by the solo strip
# while it shows (solo_strip_box.gd).
const QCP_END_ONLY_META := "weo_hidden"
const QCP_STRIP_META := "qol_strip_open"
# Panel ranks in a corner, nearest the game's bars first.
const QCP_RANK_DAMAGE := 0
const QCP_RANK_HEAL := 1
const QCP_RANK_MATERIAL := 2
# Alpha of the rarity colour behind each icon (common items get the game's
# translucent black, as change_inventory_element_stylebox_from_tier does).
const QCP_TIER_ALPHA := 0.6
const QCP_ROW_GAP := 6
# Node names inside a row, for checks and readers.
const QCP_ICON_NAME := "Tier"
const QCP_BADGE_NAME := "Badge"
const QCP_FIGURE_NAME := "Figure"
const QCP_NOTE_NAME := "Note"
const QCP_MORE_TEXT := "shared.more"


# Adds a HUD panel to its corner's container in its rank's place. top: a top
# corner, whose panels hang below the game's bars; a bottom corner's stack
# above them, nearest first.
static func qcp_place(container: Control, panel: Control, rank: int, top: bool) -> void:
	panel.set_meta(QCP_RANK_META, rank)
	panel.add_to_group(QCP_GROUP)
	# Hidden from its first frame while the end-only switch hides the panels.
	if qcp_end_only_hides(container):
		panel.hide()
		panel.set_meta(QCP_END_ONLY_META, true)
	container.add_child(panel)
	var ranked := []
	for child in container.get_children():
		if child.has_meta(QCP_RANK_META):
			ranked.append(child)
	ranked.sort_custom(QcpByRank, "less")
	for child in ranked:
		if top:
			container.move_child(child, container.get_child_count() - 1)
		else:
			container.move_child(child, 0)


# True while wave_counters_end_only hides the HUD panels (its switch is on and
# the wave runs).
static func qcp_end_only_hides(node: Node) -> bool:
	return QCP_SWITCHES.qsw_on("wave_counters_end_only") and QCP_STORE.wdc_wave_running(node)


# Shows a HUD panel, unless its own switch is off (each panel answers
# qcp_switched_off()), the solo strip shows, or the end-only switch hides the
# panels now (then marked, so the end-only watcher shows it when the wave
# ends). Called when a panel's switch comes back on, when the strip closes
# and when the end-only watcher lets go.
static func qcp_reveal(panel: Control) -> void:
	if panel.has_method("qcp_switched_off") and panel.qcp_switched_off():
		panel.hide()
		return
	if panel.has_meta(QCP_STRIP_META) and panel.get_meta(QCP_STRIP_META):
		return
	if panel.is_in_group(QCP_GROUP) and qcp_end_only_hides(panel):
		panel.hide()
		panel.set_meta(QCP_END_ONLY_META, true)
		return
	panel.show()


# One source row in grid: [row, icon, figure label, tier panel, badge (null
# without badge_scale), note label]. left: icon first; else figure first and
# the icon at the screen edge.
static func qcp_make_row(grid: Control, font: Font, icon_size: float, left: bool, badge_scale := 0.0) -> Array:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGN_BEGIN if left else BoxContainer.ALIGN_END
	row.add_constant_override("separation", QCP_ROW_GAP)

	var tier_bg := PanelContainer.new()
	tier_bg.name = QCP_ICON_NAME
	tier_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(4)
	tier_bg.add_stylebox_override("panel", style)
	var icon := TextureRect.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand = true
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.rect_min_size = Vector2(icon_size, icon_size)
	tier_bg.add_child(icon)

	var badge: TextureRect = null
	if badge_scale > 0.0:
		badge = TextureRect.new()
		badge.name = QCP_BADGE_NAME
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.expand = true
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.rect_min_size = Vector2.ONE * icon_size * badge_scale
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.hide()

	var label := Label.new()
	label.name = QCP_FIGURE_NAME
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_font_override("font", font)
	label.valign = Label.VALIGN_CENTER

	var note := Label.new()
	note.name = QCP_NOTE_NAME
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_font_override("font", font)
	note.valign = Label.VALIGN_CENTER
	note.hide()

	var order := [tier_bg, badge, label, note]
	if not left:
		order = [label, note, badge, tier_bg]
	for node in order:
		if node != null:
			row.add_child(node)
	row.hide()
	grid.add_child(row)
	return [row, icon, label, tier_bg, badge, note]


# The rows' first nodes, in order (hidden ones included).
static func qcp_row_nodes(rows: Array) -> Array:
	var out := []
	for row in rows:
		out.append(row[0])
	return out


# New sizes (the Text size option changed): icons and badges follow.
static func qcp_resize_rows(rows: Array, icon_size: float, badge_scale := 0.0) -> void:
	for row in rows:
		row[1].rect_min_size = Vector2(icon_size, icon_size)
		if row[4] != null:
			row[4].rect_min_size = Vector2.ONE * icon_size * badge_scale


static func qcp_set_tier(tier_bg: PanelContainer, tier: int) -> void:
	if tier_bg.get_meta("qcp_tier", -1) == tier:
		return
	tier_bg.set_meta("qcp_tier", tier)
	var style = tier_bg.get_stylebox("panel")
	if style is StyleBoxFlat:
		ItemService.change_inventory_element_stylebox_from_tier(style, tier, QCP_TIER_ALPHA)


# The row note's text and colour (overkill gray, a player's colour); hidden
# when text is "".
static func qcp_set_note(row: Array, text: String, color: Color) -> void:
	var note: Label = row[5]
	note.text = text
	note.visible = text != ""
	if text != "":
		note.add_color_override("font_color", color)


# A player's mark for an ally's row: "P2".
static func qcp_player_mark(player_index: int) -> String:
	return QCP_TXT.t("shared.player_mark") % (player_index + 1)


# The "+N more" line of a panel, in the row font and the quiet info colour.
static func qcp_make_more(grid: Control, font: Font, left: bool, strip: bool) -> Label:
	var more := Label.new()
	more.name = "More"
	more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	more.add_font_override("font", font)
	more.add_color_override("font_color", QCP_PALETTE.QPL_INFO_COLOR)
	more.valign = Label.VALIGN_CENTER
	more.hide()
	grid.add_child(more)
	if not strip:
		more.align = Label.ALIGN_LEFT if left else Label.ALIGN_RIGHT
		more.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return more


static func qcp_show_more(more: Label, left_out: int) -> void:
	more.visible = left_out > 0
	more.text = QCP_TXT.t(QCP_MORE_TEXT) % left_out


# Rows a HUD panel shows: as many lines as fit (shared/hud_fit.gd), the last
# one "+N more" when some are left out: 1 or 2 players above the bottom of
# the screen; 3 or 4 players, where a top and a bottom corner share a screen
# edge, within the corner's half and at most max_rows. Sets panel.qhf_want.
static func qcp_hud_shown(panel: Control, grid: Control, more: Label, made: int, sources: int, max_rows: int) -> int:
	var source_count: int = sources
	var shown: int = made
	var half: bool = RunData.get_player_count() > 2
	panel.qhf_want = source_count
	if half:
		panel.qhf_want = int(min(source_count, max_rows))
	var cap: int = QCP_HUD_FIT.qhf_cap(panel, half)
	if half:
		cap = int(min(cap, max_rows))
	if source_count > cap:
		shown = int(min(shown, cap - 1))
	# Rows made after setup come after "+N more"; keep it last.
	if more.get_index() != grid.get_child_count() - 1:
		grid.move_child(more, grid.get_child_count() - 1)
	qcp_show_more(more, source_count - shown)
	return shown


# Rows a solo end-of-wave strip line shows: as many as fit its width after
# the total (total_w), each row widths[i] wide, with room kept for "+N more".
static func qcp_strip_shown(
	panel: Control, more: Label, font: Font, sep: float, total_w: float, widths: Array, source_count: int
) -> int:
	var width: float = panel.get_parent().rect_size.x if panel.get_parent() is Control else 0.0
	if width <= 0.0:
		width = panel.get_viewport_rect().size.x - 2.0 * QCP_END.WDC_MARGIN
	var reserve: float = font.get_string_size(QCP_TXT.t(QCP_MORE_TEXT) % 99).x
	var shown: int = QCP_END.wdc_strip_fit(total_w, widths, source_count - widths.size(), width, sep, reserve)
	qcp_show_more(more, source_count - shown)
	return shown


# A source row's figure: "x2  1,234 (42%)"; a negative amount (a loss) as
# "-12" without a share. count: copies (shown from 2), 0 to leave it out.
static func qcp_figure(amount: int, total: int, count: int, share: bool) -> String:
	var text: String = QCP_FIGURES.qfg_int(amount)
	if amount >= 0 and share:
		text += " (%d%%)" % int(round(100.0 * amount / max(1, total)))
	if count > 1:
		text = "x%d  %s" % [count, text]
	return text


class QcpByRank:
	static func less(a: Node, b: Node) -> bool:
		return int(a.get_meta("qcp_rank")) < int(b.get_meta("qcp_rank"))
