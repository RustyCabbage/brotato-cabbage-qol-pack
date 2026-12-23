extends Reference

# wave_damage_counter_text_size: the sizes of the damage and healing panels,
# in the HUD and on the end-of-wave screen. The heal panel of
# wave_heal_counter reads the same option.

const WDC_OPTIONS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/options.gd")
const WDC_OPTION := "wave_damage_counter_text_size"
const WDC_DEFAULT := "medium"
# Total line font, row font and row icon, in px.
const WDC_SIZES := {
	"small": {"total": 22, "row": 24, "icon": 32.0},
	"medium": {"total": 28, "row": 30, "icon": 40.0},
	"large": {"total": 32, "row": 36, "icon": 48.0},
}


# The option's sizes; medium when the value is missing or unknown.
static func wdc_sizes() -> Dictionary:
	return WDC_SIZES[wdc_size_name()]


static func wdc_size_name() -> String:
	var value = WDC_OPTIONS.qop_get(WDC_OPTION)
	if typeof(value) != TYPE_STRING or not WDC_SIZES.has(value):
		return WDC_DEFAULT
	return value
