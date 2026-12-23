extends Reference

# text_fit_min_size ("Smallest text", under "Fit long text"): how small long
# text may get, as a share of the game's size. Read by character_select_fit
# (text_fit.gd, descriptions shrunk to fit their box) and solo_shop_layout (the
# Details pop-up scaled to fit the panel). Read at run time, so a change in the
# Options tab applies the next time the text is fitted.

const TFL_OPTIONS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/options.gd")
const TFL_OPTION := "text_fit_min_size"
const TFL_DEFAULT := "70%"
const TFL_RATIOS := {
	"50%": 0.5,
	"60%": 0.6,
	"70%": 0.7,
	"80%": 0.8,
	"90%": 0.9,
}


static func tfl_ratio() -> float:
	return tfl_ratio_of(tfl_value())


# The stored choice, or the default when it is missing or unknown.
static func tfl_value() -> String:
	var value = TFL_OPTIONS.qop_get(TFL_OPTION)
	if typeof(value) != TYPE_STRING or not TFL_RATIOS.has(value):
		return TFL_DEFAULT
	return value


static func tfl_ratio_of(value: String) -> float:
	return float(TFL_RATIOS.get(value, TFL_RATIOS[TFL_DEFAULT]))
