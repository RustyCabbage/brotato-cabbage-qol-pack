extends Reference

# The pack's colours, one value per meaning, so two fixes never draw the same
# idea in two shades. Every fix reads its text and drawing colours from here;
# `scripts/check.py` refuses a colour literal anywhere else in the mod. The
# game's own colours that have no constant here (tier colours, player colours,
# the player's positive/negative colours from the game options, CURSE_COLOR,
# GOLD_COLOR on icons) are still read from the game.
#
# Text colours are BBCode strings ("#rrggbb"); drawing colours are Color.
# `qpl_hex(color)` turns a Color into the BBCode form.

# A figure or note that is secondary to the line it sits on: "(+0.5 DPS)",
# a base value, a useless stat. The game's own gray, Utils.GRAY_COLOR_STR.
const QPL_NOTE := "#555555"
# A label the pack adds in the game's secondary text colour ("DPS:", totals,
# tracking lines). The game's Utils.SECONDARY_FONT_COLOR.
const QPL_LABEL := "#eae2b0"
# Quiet information on a dark panel that must stay readable: shares, hints,
# "+N more", empty states.
const QPL_INFO := "#b8b8b8"
# Names the item that gives a stat its only use.
const QPL_SOURCE := "#ffa500"

const QPL_INFO_COLOR := Color(0.72, 0.72, 0.72)
# Light body text on a dark box: a setting's description, the letter on a
# key cap.
const QPL_BODY := Color(0.86, 0.86, 0.86, 1.0)
# Arrows over a scrollbar (co-op item descriptions): the game's text cream,
# with a dark outline.
const QPL_ARROW := Color(0.98, 0.957, 0.8, 1.0)
const QPL_ARROW_OUTLINE := Color(0.0, 0.0, 0.0, 0.9)
# Healing, a gain, a met condition.
const QPL_GOOD := Color(0.55, 1.0, 0.55)
# A loss, a warning, a key clash.
const QPL_BAD := Color(1.0, 0.4, 0.4)
# Materials totals and labels (icons keep the game's Utils.GOLD_COLOR).
const QPL_GOLD := Color(1.0, 0.85, 0.35)
# A notice line on the settings page ("applies at once"): the materials gold.
const QPL_NOTICE := QPL_GOLD
# Mutations and kill bonuses.
const QPL_MUTATION := Color(0.78, 0.55, 1.0)
# Max HP progress.
const QPL_HP := Color(0.95, 0.33, 0.33)
# A weapon reloading; Extra Stomach progress.
const QPL_BUSY := Color(1.0, 0.67, 0.16)
# World-space bars under the player and weapons.
const QPL_BAR_BORDER := Color(0.0, 0.0, 0.0, 0.75)
const QPL_BAR_EMPTY := Color(0.25, 0.25, 0.25, 0.75)
# A bar's ready part (reload_indicator: shots left before the long reload).
const QPL_BAR_READY := Color(0.96, 0.96, 0.96)
# White drawn in the world: counts beside bars, Poacher circle numbers in
# solo, Extra Stomach's border once capped.
const QPL_WORLD_WHITE := Color(1.0, 1.0, 1.0, 0.9)
# A dark see-through ground: the Poacher ring's track, the co-op level-up
# stats panel.
const QPL_SHADE := Color(0.0, 0.0, 0.0, 0.3)
# An ally's row in a counter list (its owner's mark beside it): faded gray.
const QPL_ALLY_FADE := Color(0.6, 0.6, 0.6, 0.7)
# The Reroll fill bar the pack copies onto co-op Reroll buttons (the solo
# scene's own bar colours): fill and track.
const QPL_KEY := Color(1.0, 0.796, 0.0, 1.0)
const QPL_KEY_BACK := Color(1.0, 1.0, 1.0, 0.18)
# A full screen the pack draws over the title menu (Run History).
const QPL_SCREEN_BACK := Color(0.06, 0.06, 0.08, 0.97)
# A panel on such a screen (a player's box, a table), a box inside one, its
# edge, and the picked row of a list.
const QPL_PANEL := Color(1.0, 1.0, 1.0, 0.04)
const QPL_PANEL_INNER := Color(0.0, 0.0, 0.0, 0.3)
const QPL_PANEL_EDGE := Color(1.0, 1.0, 1.0, 0.09)
const QPL_PANEL_PICKED := Color(1.0, 1.0, 1.0, 0.13)
# QPL_LABEL as a drawing colour: section titles and the picked row's edge.
const QPL_ACCENT := Color(0.918, 0.886, 0.69)
# Popup lists and tooltips (the info panel, shared/info_panel.gd): opaque,
# so what is behind never shows through.
const QPL_POPUP_BACK := Color(0.08, 0.08, 0.08, 1.0)
const QPL_POPUP_BORDER := Color(1.0, 1.0, 1.0, 0.25)
# The light bar behind a hovered or focused flat choice.
const QPL_HIGHLIGHT := Color(1.0, 1.0, 1.0, 0.12)
# A cursed item's mark where the game's own curse colour is not at hand.
const QPL_CURSED := Color(0.73, 0.33, 0.93)
# Key caps the pack draws (key hints, rebound keys over the game's key
# pictures): the face where no picture gives one, and the letter.
const QPL_KEY_FACE := Color(0.27, 0.27, 0.27, 1.0)
const QPL_KEY_LETTER := QPL_BODY
# The bold border of a character that has beaten Nightmare on the map, in the
# orange-brown of the game's own thin frame.
const QPL_BEATEN := Color(0.86, 0.46, 0.30)
# A key the game itself also uses on that screen (options key rows): works,
# but one press may do two things. Softer than a clash (QPL_BAD).
const QPL_CAUTION := Color(1.0, 0.72, 0.25)

# The settings page's sidebar layout (settings_tab/look.gd): a switch pill on
# and off, the ink on an off pill, the described row and its ink, a value box
# (picker, key cap) and its edge, the panels, and lines between rows.
const QPL_ON := Color(0.37, 0.55, 0.31)
const QPL_OFF := Color(0.23, 0.23, 0.23)
const QPL_OFF_INK := Color(0.66, 0.66, 0.66)
const QPL_ROW_HOT := Color(0.91, 0.91, 0.91)
const QPL_ROW_HOT_INK := Color(0.07, 0.07, 0.07)
const QPL_BOX := Color(0.17, 0.17, 0.17)
const QPL_BOX_EDGE := Color(0.4, 0.4, 0.4)
const QPL_SIDE_BACK := Color(0.03, 0.03, 0.03, 0.82)
const QPL_LINE := Color(0.4, 0.4, 0.4)


# "#rrggbb" for BBCode, without the alpha Godot's to_html() puts first.
static func qpl_hex(color: Color) -> String:
	return "#" + color.to_html(false)


# text wrapped in a BBCode colour tag.
static func qpl_wrap(hex: String, text: String) -> String:
	return "[color=%s]%s[/color]" % [hex, text]
