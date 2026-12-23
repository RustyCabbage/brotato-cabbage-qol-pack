extends Reference

# The pack's options, read the one way: qop_get(key) is the value stored in
# the "user" config (user://configs/RustyCabbage-QOLPack/user.json, the file
# mod_main.gd loads and the Options tab and Fixes.bat write) when the schema
# (manifest.json config_schema) offers it, else the schema default. "Offers":
# the stored value has the default's type and, for a picker, is one of its
# "enum" values. A key the schema lacks reads null.
#
# Read at run time, so a change in the Options tab applies the next time a
# fix asks. No cache: a read is a few dictionary lookups, and the smoke checks
# set values in the config in memory and expect the next read to see them.
# Switches are read through shared/switches.gd (qsw_on), not here.

const QOP_MOD_ID := "RustyCabbage-QOLPack"
const QOP_CONFIG := "user"


static func qop_get(key: String):
	var prop = qop_property(key)
	if not prop is Dictionary:
		return null
	var fallback = prop.get("default")
	var config = ModLoaderConfig.get_config(QOP_MOD_ID, QOP_CONFIG)
	if config == null or not config.data is Dictionary or not config.data.has(key):
		return fallback
	var value = config.data[key]
	if value == null or (fallback != null and not _qop_same_type(value, fallback)):
		return fallback
	var choices = prop.get("enum")
	if choices is Array and not value in choices:
		return fallback
	return value


# The stored values as the file holds them (keys never set are missing), or
# an empty dictionary. For a listing (debug_mode's log); a fix reads one
# option with qop_get.
static func qop_stored() -> Dictionary:
	var config = ModLoaderConfig.get_config(QOP_MOD_ID, QOP_CONFIG)
	if config == null or not config.data is Dictionary:
		return {}
	return config.data


# The schema's default for key, or null.
static func qop_default(key: String):
	var prop = qop_property(key)
	return prop.get("default") if prop is Dictionary else null


# The schema entry of key, or null.
static func qop_property(key: String):
	var schema: Dictionary = ModLoaderConfig.get_config_schema(QOP_MOD_ID)
	var props = schema.get("properties", {})
	return props.get(key) if props is Dictionary else null


static func _qop_same_type(a, b) -> bool:
	if typeof(a) == typeof(b):
		return true
	return typeof(a) in [TYPE_INT, TYPE_REAL] and typeof(b) in [TYPE_INT, TYPE_REAL]
