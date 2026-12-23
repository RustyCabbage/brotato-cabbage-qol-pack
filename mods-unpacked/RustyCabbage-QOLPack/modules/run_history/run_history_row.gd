extends Reference

# run_history: one row of the run list: the characters' pictures, their names,
# then the date and the result.

const RH_STORE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_store.gd")
const RH_STYLE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/run_history/run_history_style.gd")
const RH_PAD := 10.0
const RH_PORTRAIT := 54.0


static func rhr_build(screen: Control, run: Dictionary) -> Button:
	var row: Button = screen.rh_make_button()
	row.toggle_mode = true
	row.clip_text = true
	RH_STYLE.rhs_button(row, null)
	var margin := MarginContainer.new()
	margin.anchor_right = 1.0
	margin.anchor_bottom = 1.0
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_constant_override("margin_" + side, int(RH_PAD))
	row.add_child(margin)
	var across := RH_STYLE.rhs_row(10)
	margin.add_child(across)
	across.add_child(RH_STYLE.rhs_portraits(run, RH_PORTRAIT))
	var lines := RH_STYLE.rhs_column(2)
	lines.alignment = BoxContainer.ALIGN_CENTER
	across.add_child(lines)
	var characters: Label = screen._rh_label(RH_STORE.rh_characters_text(run), Color.white, false)
	characters.clip_text = true
	lines.add_child(characters)
	var under := RH_STYLE.rhs_row(8)
	lines.add_child(under)
	var date: Label = screen._rh_label(str(run.get("date", "")), screen.RH_GRAY, false)
	date.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tiny: Font = screen._rh_tiny_font
	if tiny != null:
		date.add_font_override("font", tiny)
	under.add_child(date)
	var colour: Color = screen.RH_WON if RH_STORE.rh_run_won(run) else screen.RH_LOST
	var result: Label = screen._rh_label(RH_STORE.rh_result_text(run), colour, false)
	under.add_child(result)
	# Names past the row's width (3-4 players) get the smaller font.
	var room: float = screen.RH_LIST_WIDTH - 2 * RH_PAD - RH_PORTRAIT - 10 - 20
	var small: Font = screen._rh_small_font
	if small != null and tiny != null and small.get_string_size(characters.text).x > room:
		characters.add_font_override("font", tiny)
		if tiny.get_string_size(characters.text).x > room:
			row.hint_tooltip = characters.text
	var font = characters.get_font("font")
	var height: float = (font.get_height() if font != null else 24.0) * 2 + 22.0
	row.rect_min_size = Vector2(0, max(height, RH_PORTRAIT + 14.0))
	row.set_meta("rh_labels", [date, result, characters])
	row.connect("pressed", screen, "_rh_on_row_pressed", [row])
	row.connect("focus_entered", screen, "_rh_on_row_focus", [row])
	return row
