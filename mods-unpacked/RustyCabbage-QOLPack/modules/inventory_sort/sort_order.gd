extends Reference

# inventory_sort_order ("Co-op item order"): the order the co-op item
# inventories open in. Read by inventory_sort (sort_inventory_button.gd) and
# by run_history (a co-op run's items in the stored order).

const IVS_OPTIONS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/options.gd")
const IVS_OPTION := "inventory_sort_order"
const IVS_RARITY := "rarity"
const IVS_NAME := "name"
const IVS_NEWEST := "newest"
const IVS_STATS := "stats"


# The option; its schema default (rarity) when missing or unknown.
static func ivs_order() -> String:
	var value = IVS_OPTIONS.qop_get(IVS_OPTION)
	return value if typeof(value) == TYPE_STRING else IVS_RARITY
