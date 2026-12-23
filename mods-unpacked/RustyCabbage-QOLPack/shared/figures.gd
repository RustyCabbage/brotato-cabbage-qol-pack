extends Reference

# How the pack writes a number, one rule per kind, so two fixes never show the
# same quantity in two shapes.
# - Whole figures (damage, healing, materials, XP, EHP and DPS totals):
#   qfg_int, with the game's thousands separator, or the short form (12.3K)
#   from 10,000 while "Short large numbers" is on.
# - Decimal figures (DPS, EHP and HP/s changes, rates): qfg_dec, rounded to the
#   given places with trailing zeros dropped ("+1", never "+1.0").
# - Small rates (HP/s): qfg_small, one place, two below 0.1 so a small regen
#   does not read as 0.
# qfg_signed puts "+" before a figure that is not negative.
# - A note on a line is "(+2.6 EHP)", "(+17 DPS)", "(+0.4 HP/s)" (qfg_note);
#   a whole-item total is "EHP 120 → 135" (qfg_total). The units are the
#   text/en.txt entries [shared] dps, ehp, hps, read through qfg_dps,
#   qfg_ehp and qfg_hps: shared/line_notes.gd ranks notes by the same calls.
# - A figure beside its unmodified value is green or red only when the
#   printed figures differ (qfg_against).

const QFG_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const QFG_SHORT := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/number_suffix/number_text.gd")
const QFG_TXT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/text.gd")
const QFG_ARROW := " → "
# Inline icons in tooltip text, at the size item descriptions use (scaled by
# the game's font size setting).
const QFG_ICON_SIZE := 20


# The units, one source for the producers and shared/line_notes.gd.
static func qfg_dps() -> String:
	return QFG_TXT.t("shared.dps")


static func qfg_ehp() -> String:
	return QFG_TXT.t("shared.ehp")


static func qfg_hps() -> String:
	return QFG_TXT.t("shared.hps")


# The sign is put on here: the game's formatter may put a separator right
# after a minus ("-,234").
static func qfg_int(value) -> String:
	var whole: int = int(round(float(value)))
	if whole < 0:
		return "-" + qfg_int(-whole)
	if QFG_SWITCHES.qsw_on("number_suffix") and abs(whole) >= QFG_SHORT.MIN_VALUE:
		return QFG_SHORT.short(whole)
	return Text.get_formatted_number(whole)


# The before and after of one total: when texts (their printed forms) match
# for two different whole figures of 10,000 or more, the long form of both.
static func qfg_apart(before, after, texts: Array) -> Array:
	var a: int = int(round(float(before)))
	var b: int = int(round(float(after)))
	if texts[0] != texts[1] or a == b or max(a, b) < QFG_SHORT.MIN_VALUE:
		return texts
	return [Text.get_formatted_number(a), Text.get_formatted_number(b)]


# Rounded as "%.1f" rounds (the figure a check or the game's own "%.1f"
# would print), never through stepify, whose float steps can land a half
# step the other way (1.15 to 1.1 where "%.1f" gives 1.2).
static func qfg_dec(value: float, places: int = 1) -> String:
	var text: String = ("%." + str(places) + "f") % value
	if places > 0:
		while text.ends_with("0"):
			text = text.left(text.length() - 1)
		if text.ends_with("."):
			text = text.left(text.length() - 1)
	if text == "-0":
		return "0"
	return text


static func qfg_small(value: float) -> String:
	if abs(value) < 0.1:
		return qfg_dec(value, 2)
	return qfg_dec(value, 1)


static func qfg_signed(text: String) -> String:
	if text.begins_with("-"):
		return text
	return "+" + text


# A signed change, "" when it rounds to 0: "+2.6", "-17".
static func qfg_change(value: float, places: int = 1) -> String:
	var text: String = qfg_dec(value, places)
	if text == "0":
		return ""
	return qfg_signed(text)


# qfg_change for a small rate (qfg_small's places).
static func qfg_small_change(value: float) -> String:
	var text: String = qfg_small(value)
	if text == "0":
		return ""
	return qfg_signed(text)


# "(+2.6 EHP)" from a figure and a unit (qfg_dps...); "" for an empty figure.
static func qfg_note(figure: String, unit: String) -> String:
	if figure == "":
		return ""
	return "(" + figure + " " + unit + ")"


# "EHP 120 → 135" from a unit (qfg_dps...) and two printed figures.
static func qfg_total(unit: String, before: String, after: String) -> String:
	return unit + " " + before + QFG_ARROW + after


# now_text coloured against the unmodified figure, as the game colours a
# stat: green above, red below, white when the printed figures are the same
# (so "142" is never green beside a base "142").
static func qfg_against(now: float, base: float, now_text: String, base_text: String) -> String:
	var color := "white"
	if now_text != base_text:
		if now > base:
			color = "#" + ProgressData.settings.color_positive
		elif now < base:
			color = "#" + ProgressData.settings.color_negative
	return "[color=" + color + "]" + now_text + "[/color]"


# An icon inline in tooltip text at QFG_ICON_SIZE.
static func qfg_icon(path: String) -> String:
	var w := int(QFG_ICON_SIZE * ProgressData.settings.font_size)
	return "[img=%dx%d]%s[/img]" % [w, w, path]
