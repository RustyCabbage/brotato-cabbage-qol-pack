extends Node

# Entry point of the QOL Pack. Each fix is a module under modules/<key>/ with
# its own on/off toggle. A module that is off runs only the game's vanilla
# code for that feature.
#
# Toggles live in the ModLoader config for this mod (schema in manifest.json).
# On first launch a "user" config is created next to the read-only "default"
# one, at user://configs/RustyCabbage-QOLPack/user.json; that file is the one
# read on every launch. Every module in the build is installed at load and
# checks its switch when it runs (shared/switches.gd), so on/off changes made
# in the game's Options menu apply at once; a screen already open picks a
# change up the next time it is built. The settings_tab module edits the same
# file from the Options menu and is always installed (BUILT_IN).

const MOD_ID := "RustyCabbage-QOLPack"
const LOG_NAME := "RustyCabbage-QOLPack:Main"
const USER_CONFIG_NAME := "user"
# Left in the run's user folder by the native-smoke runner (qol_smoke_run).
const SMOKE_SPEC := "user://smoke/spec.json"

# Toggle key -> script extensions to install, relative to
# modules/<key>/extensions/. Each key must also be a boolean property in
# manifest.json config_schema; scripts/check.py enforces both directions.
const MODULES := {
	"coop_description_scroll":
	[
		"ui/menus/shop/item_description.gd",
		"ui/menus/ingame/coop_upgrades_ui_player_container.gd",
	],
	"weapon_dps":
	[
		"items/global/weapon_data.gd",
	],
	"structure_dps":
	[
		"items/global/effect_line.gd",
	],
	"structure_pierce":
	[
		"items/global/effect_line.gd",
	],
	"item_dps":
	[
		"items/global/effect_line.gd",
	],
	"carbon_bow_odds":
	[
		"items/global/effect_line.gd",
	],
	"candy_bag_stats":
	[
		"main.gd",
		"ui/menus/shop/item_description.gd",
	],
	"character_wave_stats":
	[
		"main.gd",
		"ui/menus/shop/item_description.gd",
	],
	"weapon_accuracy":
	[
		"items/global/weapon_data.gd",
	],
	"weapon_attack_speed":
	[
		"items/global/weapon_data.gd",
	],
	"cooldown_breakpoints":
	[
		"items/global/weapon_data.gd",
	],
	"reroll_odds":
	[
		"ui/menus/shop/reroll_button.gd",
	],
	"wave_damage_counter":
	[
		"main.gd",
		"ui/menus/shop/item_popup.gd",
		"ui/menus/shop/item_description.gd",
		"entities/structures/dart_trap/dart_trap.gd",
		"entities/structures/landmine/landmine.gd",
		"effect_behaviors/enemies/charm_enemy_effect_behavior.gd",
		"global/entity_spawner.gd",
		"entities/units/player/player.gd",
		"global/gpe_spawner.gd",
		"entities/gpe/fire_puddle/fire_puddle.gd",
	],
	"wave_heal_counter":
	[
		"entities/units/player/player.gd",
		"main.gd",
	],
	"lifesteal_sources":
	[
		"main.gd",
	],
	"wave_overkill":
	[
		"main.gd",
	],
	"wave_counters_end_only":
	[
		"main.gd",
	],
	"wave_material_counter":
	[
		"main.gd",
	],
	"mutation_tracker":
	[
		"main.gd",
		"ui/menus/shop/base_shop.gd",
	],
	"wave_stats_gained":
	[
		"main.gd",
	],
	"wave_breakdown_tab":
	[
		"ui/menus/shop/stats_container.gd",
		"ui/menus/shop/coop_shop_player_container.gd",
		"ui/menus/ingame/coop_upgrades_ui_player_container.gd",
		"ui/menus/run/coop_end_run_player_container.gd",
	],
	"coop_levelup_stats":
	[
		"ui/menus/ingame/coop_upgrades_ui_player_container.gd",
	],
	"coop_shop_stats":
	[
		"ui/menus/shop/coop_shop_player_container.gd",
	],
	"curse_indicator":
	[
		"ui/menus/shop/item_description.gd",
		"items/global/inventory_element.gd",
	],
	"meca_parts_count":
	[
		"ui/menus/shop/item_description.gd",
		"items/global/inventory_element.gd",
	],
	"base_price":
	[
		"ui/menus/shop/item_description.gd",
	],
	"reload_indicator":
	[
		"main.gd",
	],
	"hp_regen_display":
	[
		"main.gd",
	],
	"wave_xp":
	[
		"main.gd",
	],
	"wave_damage_bonus":
	[
		"main.gd",
	],
	"solo_wave_layout":
	[
		"ui/menus/ingame/upgrades_ui.gd",
		"ui/menus/ingame/upgrades_ui_player_container.gd",
	],
	"solo_shop_layout":
	[
		"ui/menus/shop/shop.gd",
		"ui/menus/shop/item_popup.gd",
	],
	"bonus_progress":
	[
		"main.gd",
	],
	"step_progress": [],
	"garden_progress":
	[
		"entities/structures/turret/garden/garden.gd",
	],
	"stomach_progress":
	[
		"main.gd",
	],
	"poacher_zone_count":
	[
		"main.gd",
	],
	"coop_shop_hotkeys":
	[
		"ui/menus/shop/coop_shop_player_container.gd",
		"ui/menus/run/coop_end_run_player_container.gd",
		"ui/menus/shop/stats_container.gd",
		"ui/menus/ingame/upgrades_ui_player_container.gd",
		"ui/menus/run/end_run.gd",
	],
	"coop_character_peek":
	[
		"ui/menus/run/weapon_selection.gd",
		"ui/menus/run/coop_show_character_hint.gd",
	],
	"coop_popup_order":
	[
		"ui/menus/shop/coop_item_popup.gd",
	],
	"coop_levelup_fit":
	[
		"ui/menus/ingame/coop_upgrades_ui_player_container.gd",
	],
	"coop_resume_fit":
	[
		"ui/menus/shop/coop_resume.gd",
	],
	"coop_select_lock_back":
	[
		"ui/menus/run/character_selection.gd",
		"ui/menus/run/weapon_selection.gd",
		"ui/menus/run/difficulty_selection/difficulty_selection.gd",
	],
	"character_select_fit":
	[
		"ui/menus/ingame/character_panel_ui.gd",
		"ui/menus/shop/item_description.gd",
	],
	"pet_marker":
	[
		"main.gd",
		"entities/units/pet/pet.gd",
		"entities/structures/turret/garden/garden.gd",
	],
	"fruit_over_planter":
	[
		"entities/structures/turret/garden/garden.gd",
	],
	"evolution_outline":
	[
		"entities/units/player/player.gd",
	],
	"cursed_in_wave":
	[
		"entities/units/player/player.gd",
	],
	"meca_choice_stats":
	[
		"ui/menus/ingame/upgrades_ui_player_container.gd",
		"ui/menus/shop/shop_item.gd",
		"ui/menus/shop/item_popup.gd",
	],
	"combine_preview":
	[
		"ui/menus/shop/item_popup.gd",
	],
	"meca_preview":
	[
		"ui/menus/shop/item_popup.gd",
		"items/global/weapon_data.gd",
		"ui/menus/shop/shop_item.gd",
	],
	"shop_xp":
	[
		"ui/menus/shop/stats_container.gd",
		"ui/menus/shop/shop.gd",
	],
	"fog_reminder":
	[
		"ui/menus/shop/base_shop.gd",
		"ui/menus/shop/item_description.gd",
	],
	"projectile_reminder":
	[
		"ui/menus/shop/base_shop.gd",
	],
	"harder_wave_warning":
	[
		"ui/menus/shop/elite_container.gd",
		"ui/menus/shop/base_shop.gd",
	],
	"item_reminders":
	[
		"ui/menus/shop/base_shop.gd",
	],
	"aoe_size":
	[
		"items/global/effect_line.gd",
	],
	"run_history":
	[
		"main.gd",
		"ui/menus/shop/base_shop.gd",
		"ui/menus/pages/main_menu.gd",
		"ui/menus/run/end_run.gd",
		"ui/menus/run/coop_end_run.gd",
		"ui/menus/ingame/upgrades_ui_player_container.gd",
		"ui/menus/pages/menu_end_run.gd",
	],
	"wave_pick_keys":
	[
		"ui/menus/ingame/upgrades_ui_player_container.gd",
	],
	"pad_triggers":
	[
		"ui/menus/shop/base_shop.gd",
		"ui/menus/ingame/upgrades_ui_player_container.gd",
	],
	"shop_pick_keys":
	[
		"ui/menus/shop/base_shop.gd",
	],
	"weapon_menu_keys":
	[
		"ui/menus/shop/item_popup.gd",
	],
	"coop_reroll_f":
	[
		"ui/menus/shop/coop_shop_player_container.gd",
	],
	"reroll_press":
	[
		"ui/menus/shop/reroll_button.gd",
	],
	"reroll_focus":
	[
		"ui/menus/shop/base_shop.gd",
		"ui/menus/shop/shop.gd",
	],
	"dismantle_hold":
	[
		"ui/menus/shop/shop_item.gd",
		"ui/menus/shop/base_shop.gd",
	],
	"random_pick_key":
	[
		"ui/menus/run/character_selection.gd",
	],
	"records_none_yet":
	[
		"ui/menus/run/character_info_panel.gd",
	],
	"hold_hints":
	[
		"ui/menus/shop/coop_dismantle_shop_hint.gd",
		"ui/menus/shop/coop_ban_shop_hint.gd",
	],
	"number_suffix":
	[
		"ui/hud/ui_gold.gd",
		"ui/menus/run/gold_label.gd",
		"ui/menus/shop/shop_item.gd",
		"ui/menus/shop/reroll_button.gd",
	],
	"inventory_sort":
	[
		"ui/menus/pages/sort_inventory_button.gd",
	],
	"profile_lock_fix":
	[
		"main.gd",
	],
	"codex_class_filter":
	[
		"ui/menus/pages/sort_inventory_button.gd",
	],
	"sort_stats_first":
	[
		"ui/menus/pages/sort_inventory_button.gd",
	],
	"income_payback":
	[
		"ui/menus/shop/shop_item.gd",
		"ui/menus/ingame/upgrades_ui_player_container.gd",
		"ui/menus/upgrades/upgrade_ui.gd",
		"ui/menus/shop/coop_item_popup.gd",
		"ui/menus/shop/item_popup.gd",
	],
	"gray_useless_stats":
	[
		"ui/menus/shop/item_description.gd",
		"ui/menus/shop/stat_container.gd",
	],
	"no_healing_warning":
	[
		"ui/menus/shop/item_description.gd",
	],
	"lost_lifesteal":
	[
		"items/global/weapon_data.gd",
	],
	"clash_warning":
	[
		"ui/menus/shop/item_description.gd",
	],
	"tooltip_fit":
	[
		"ui/menus/shop/item_description.gd",
		"ui/menus/shop/shop_item.gd",
		"ui/menus/ingame/upgrades_ui_player_container.gd",
	],
	"tooltip_columns":
	[
		"ui/menus/shop/item_description.gd",
		"ui/menus/shop/item_popup.gd",
	],
	"character_stat_gains":
	[
		"ui/menus/shop/item_description.gd",
	],
	"fossil_synergy":
	[
		"ui/menus/shop/item_description.gd",
	],
	"stat_synergy":
	[
		"ui/menus/shop/item_description.gd",
	],
	"set_bonus_stats":
	[
		"ui/menus/shop/synergy_panel.gd",
	],
	"tree_spawn_rate":
	[
		"items/global/effect_line.gd",
	],
	"armor_ehp":
	[
		"ui/menus/shop/stat_popup.gd",
		"ui/menus/shop/item_description.gd",
	],
	"regen_gain":
	[
		"ui/menus/shop/item_description.gd",
	],
	"dps_gain":
	[
		"ui/menus/shop/item_description.gd",
		"ui/menus/shop/synergy_panel.gd",
	],
	"xp_bonus":
	[
		"main.gd",
		"ui/menus/shop/item_description.gd",
	],
	"select_set_bonuses":
	[
		"ui/menus/run/weapon_selection.gd",
	],
	"select_tiers":
	[
		"ui/menus/run/weapon_selection.gd",
	],
	"select_character":
	[
		"ui/menus/run/weapon_selection.gd",
	],
	"select_beaten_mark":
	[
		"ui/menus/run/weapon_selection.gd",
	],
	"select_unpick":
	[
		"ui/menus/run/weapon_selection.gd",
	],
}

# Always installed, with no toggle: the Options tab that holds the toggles.
# Same layout as MODULES (modules/<key>/extensions/<path>).
const BUILT_IN := {
	"settings_tab":
	[
		"ui/menus/pages/menu_options.gd",
	],
	"freeze_guard":
	[
		"ui/menus/shop/item_description.gd",
		"ui/menus/ingame/upgrades_ui_player_container.gd",
		"ui/menus/ingame/character_panel_ui.gd",
	],
}

# Options stored under a new key: old key, new key, and each old value's new
# value. An old value not listed is dropped (the new key keeps what it holds,
# else gets its default). The old key is removed once moved. Same list as
# scripts/toggles.py RENAMED_OPTIONS.
const RENAMED_OPTIONS := [
	[
		"poacher_zone_count_style",
		"poacher_zone_count_parts",
		{"ring": "ring+number", "grow": "grow", "number": "number"}
	],
	[
		"wave_pick_keys_mode",
		"wave_pick_cards",
		{"on": "on", "quick": "quick", "quick_pick": "quick", "quick_reroll": "on"}
	],
	[
		"wave_pick_keys_mode",
		"wave_pick_reroll",
		{"on": "on", "quick": "quick", "quick_pick": "on", "quick_reroll": "quick"}
	],
	["shop_pick_keys_mode", "shop_pick_offers", {"on": "on", "quick": "quick"}],
	["overkill_detail", "wave_overkill_mode", {"true": "per_row"}],
]
# Keys that no longer exist, dropped from a stored config. Same list as
# scripts/toggles.py RETIRED_KEYS.
# - wave_counter_fade: the fade is part of the counters now.
# - settings_tab: the Options tab is built in.
# - auto_recycle_crates, auto_levelup, auto_levelup_stat: fixes taken out.
# - fog_light: now fog_reminder, under Next wave reminders, so a stored off
#   does not stay hidden.
# - planter_rarity: merged into pet_marker (Pet and turret marker).
# - controls_coop_reroll_bind: the co-op reroll key is coop_reroll_f's.
const RETIRED_KEYS := [
	"wave_counter_fade",
	"settings_tab",
	"auto_recycle_crates",
	"auto_levelup",
	"auto_levelup_stat",
	"fog_light",
	"planter_rarity",
	"controls_coop_reroll_bind"
]

# Hold to dismantle sat under Controls up to v0.2.x and has no parent since
# v0.3.0, so a v0.2.x file with Controls off would turn it on. Such a file has
# none of these keys (added in v0.3.0; every file written since lists them):
# there, Controls off keeps Hold to dismantle off. Same list as
# scripts/toggles.py PRE_030_MARKERS.
const PRE_030_MARKERS := [
	"text_fixes", "records_none_yet", "hold_hints", "wave_pick_keys", "reroll_press", "random_pick_key"
]

const FAST_INSTALL := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/fast_install.gd")
const QOL_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")

# Module state at launch, {module key: bool}: on when its own switch and every
# switch above it (x-parent in the schema) are on. Since every module follows
# its switch live (shared/switches.gd), this is only the launch value; the
# live one is QOL_SWITCHES.qsw_on(key).
var qol_launch_toggles := {}
# Every switch as stored at launch, {key: bool}, parents included.
var qol_launch_config := {}


func _init() -> void:
	var switches: Dictionary = _qol_load_toggles()
	qol_launch_config = switches.duplicate()
	var properties: Dictionary = ModLoaderConfig.get_config_schema(MOD_ID).get("properties", {})
	var modules_dir: String = ModLoaderMod.get_unpacked_dir().plus_file(MOD_ID).plus_file("modules")

	# One line naming the switches stored off. A smoke run (its runner checks
	# every switch against "Module on/off: <key>" lines, native-smoke
	# project.json toggle_log) gets one such line per switch, parents
	# included, and a line per module whose parent is off.
	var smoke := qol_smoke_run()
	var stored_off := []
	for key in switches:
		if smoke:
			ModLoaderLog.info(("Module on: %s" if switches[key] else "Module off: %s") % key, LOG_NAME)
		elif not switches[key]:
			stored_off.append(key)
	if not smoke:
		var off_text := ", ".join(PoolStringArray(stored_off)) if not stored_off.empty() else "none"
		ModLoaderLog.info("Switches: %d on; off: %s" % [switches.size() - stored_off.size(), off_text], LOG_NAME)
	var extensions := []
	for key in BUILT_IN:
		for path in BUILT_IN[key]:
			extensions.append(modules_dir.plus_file(key).plus_file("extensions").plus_file(path))
	qol_launch_toggles = qol_live_state(switches, properties)
	QOL_SWITCHES.qsw_publish(qol_launch_toggles.duplicate())
	for key in MODULES:
		# A module with no switch in the schema is not in this build (the
		# Workshop build leaves out fixes marked x-workshop false): never
		# installed, whatever an older stored config says. Every other module
		# is installed, on or off, and follows its switch while the game runs.
		if not properties.has(key):
			continue
		if smoke and not qol_launch_toggles[key] and switches.get(key, false) == true:
			ModLoaderLog.info("Off, a parent switch is off: %s" % key, LOG_NAME)
		var extensions_dir: String = modules_dir.plus_file(key).plus_file("extensions")
		for path in MODULES[key]:
			extensions.append(extensions_dir.plus_file(path))
	FAST_INSTALL.qfi_install(extensions)


func _ready() -> void:
	ModLoaderLog.info("Ready", LOG_NAME)


# {module key: bool} for every module: in this build, its switch and every
# switch above it on in `switches`.
static func qol_live_state(switches: Dictionary, properties: Dictionary) -> Dictionary:
	var state := {}
	for key in MODULES:
		state[key] = properties.has(key) and qol_switch_on(key, switches, properties)
	return state


# Publishes the live module state from the stored config in memory, missing
# keys at their schema default. The settings tab calls it after each save.
static func qol_refresh_switches() -> void:
	var schema: Dictionary = ModLoaderConfig.get_config_schema(MOD_ID)
	var properties: Dictionary = schema.get("properties", {})
	var switches := {}
	for key in properties:
		var prop = properties[key]
		if prop is Dictionary and prop.get("type") == "boolean":
			switches[key] = prop.get("default", false) == true
	var config = ModLoaderConfig.get_config(MOD_ID, USER_CONFIG_NAME)
	if config != null and config.data is Dictionary:
		for key in switches:
			if config.data.get(key) is bool:
				switches[key] = config.data[key]
	QOL_SWITCHES.qsw_publish(qol_live_state(switches, properties))


# True when `key` and every switch above it are on in `switches`. A parent
# chain longer than the schema is a loop: off.
static func qol_switch_on(key: String, switches: Dictionary, properties: Dictionary) -> bool:
	var at := key
	for _i in properties.size() + 1:
		if switches.get(at, false) != true:
			return false
		var prop = properties.get(at, {})
		var parent = prop.get("x-parent", "") if prop is Dictionary else ""
		if not parent is String or parent == "":
			return true
		at = parent
	return false


# Returns {switch key: bool} for every boolean property. Keys missing from the
# stored config fall back to the schema default, so a toggle added in a later
# version starts at its default.
func _qol_load_toggles() -> Dictionary:
	var defaults: Dictionary = _qol_schema_defaults()
	var config = _qol_get_user_config(_qol_with_option_defaults(defaults))
	var toggles := defaults.duplicate()
	if config == null:
		ModLoaderLog.warning("No config found; every module uses its default.", LOG_NAME)
		return toggles
	for key in toggles:
		if config.data.has(key) and typeof(config.data[key]) == TYPE_BOOL:
			toggles[key] = config.data[key]
	return toggles


func _qol_schema_defaults() -> Dictionary:
	var defaults := {}
	var schema: Dictionary = ModLoaderConfig.get_config_schema(MOD_ID)
	var properties: Dictionary = schema.get("properties", {})
	for key in properties:
		var prop = properties[key]
		if prop is Dictionary and prop.get("type") == "boolean":
			defaults[key] = prop.get("default", false) == true
	return defaults


# `defaults` plus each option's default. Options are string properties with
# an "enum" (such as pet_marker_style); the module that owns one reads it at
# run time with shared/options.gd qop_get.
func _qol_with_option_defaults(defaults: Dictionary) -> Dictionary:
	var out := defaults.duplicate()
	var schema: Dictionary = ModLoaderConfig.get_config_schema(MOD_ID)
	var properties: Dictionary = schema.get("properties", {})
	for key in properties:
		var prop: Dictionary = properties[key]
		if prop.get("type") == "string" and prop.has("enum") and prop.has("default"):
			out[key] = prop["default"]
	return out


# The "user" config, created from the defaults on first launch. It is read
# directly by name rather than through the profile's current config, because
# the user profile is not ready yet during _init. New toggle keys are written
# into an existing user config so the file always lists every module.
func _qol_get_user_config(defaults: Dictionary):
	var configs: Dictionary = ModLoaderConfig.get_configs(MOD_ID)
	if configs.has(USER_CONFIG_NAME):
		var user = configs[USER_CONFIG_NAME]
		var properties: Dictionary = ModLoaderConfig.get_config_schema(MOD_ID).get("properties", {})
		var migrated := qol_normalize_config(user.data, properties)
		_qol_add_missing_keys(user, defaults, migrated)
		return user
	if configs.empty():
		return null
	return ModLoaderConfig.create_config(MOD_ID, USER_CONFIG_NAME, defaults.duplicate())


# The chain run on a stored config, here at launch and by the settings tab
# on a file reread from disk (scripts/toggles.py normalize is the Python
# mirror; scripts/check.py compares them): renamed options, bad values,
# missing parents, retired keys. Returns true when `data` changed.
static func qol_normalize_config(data: Dictionary, properties: Dictionary) -> bool:
	var changed := qol_rename_options(data)
	# Repair first, so a parent switch is filled in from repaired children.
	changed = qol_repair_values(data, properties) or changed
	changed = qol_migrate_parents(data, properties) or changed
	if not qol_smoke_run():
		changed = qol_pin_hidden(data, properties) or changed
	changed = qol_migrate_coop_reroll(data) or changed
	for key in RETIRED_KEYS:
		changed = data.erase(key) or changed
	return changed


# One co-op reroll option: a file that still holds the
# retired controls_coop_reroll_bind predates it. Its coop_reroll_f off was
# the old default, so it turns on; a co-op reroll key the player had (the
# solo shop's, while the switch was on) moves to coop_reroll_f_bind. Same as
# scripts/toggles.py migrate_coop_reroll. Returns true when `data` changed.
static func qol_migrate_coop_reroll(data: Dictionary) -> bool:
	if not data.has("controls_coop_reroll_bind"):
		return false
	var reroll_key = data.get("shop_pick_reroll_bind")
	if data.get("coop_reroll_f") == true and reroll_key is String:
		data["coop_reroll_f_bind"] = reroll_key
	data["coop_reroll_f"] = true
	return true


# True inside a native-smoke run: its runner leaves this file in the run's
# own user folder, and its `--set child=off` must reach hidden switches.
static func qol_smoke_run() -> bool:
	return File.new().file_exists(SMOKE_SPEC)


# A hidden switch (no row of its own) that a stored config holds away from
# its default could never be switched back: no menu shows it. Each one goes
# back to its default, except a picker's x-switch (its Off choice shows it)
# and while debug_mode is on (for tests by hand). Returns true when `data`
# changed. scripts/toggles.py pin_hidden is the Python mirror.
static func qol_pin_hidden(data: Dictionary, properties: Dictionary) -> bool:
	var debug = data.get("debug_mode")
	if debug is bool and debug:
		return false
	var picker_switches := {}
	for key in properties:
		var prop = properties[key]
		if prop is Dictionary and str(prop.get("x-switch", "")) != "":
			picker_switches[prop["x-switch"]] = true
	var changed := false
	for key in properties:
		var prop = properties[key]
		if not prop is Dictionary or prop.get("type") != "boolean" or prop.get("x-hidden", false) != true:
			continue
		if picker_switches.has(key) or not data.has(key) or not prop.has("default"):
			continue
		if typeof(data[key]) != typeof(prop["default"]) or data[key] != prop["default"]:
			data[key] = prop["default"]
			changed = true
	return changed


# Saves `config` through ModLoader. A value the file holds that the schema
# does not offer (a later version's choice, which qol_repair_values replaced
# with the default in memory only) is put back in the file unless `written`
# lists its key, so going back a version and forward again keeps the choice.
# Returns false when ModLoader did not save or that second write failed.
static func qol_save_config(config, written: Array = []) -> bool:
	var properties: Dictionary = ModLoaderConfig.get_config_schema(MOD_ID).get("properties", {})
	qol_keep_unreadable(config.save_path)
	var kept := qol_later_values(config.save_path, properties, written)
	if ModLoaderConfig.update_config(config) == null:
		return false
	if kept.empty():
		return true
	var data: Dictionary = config.data.duplicate()
	for key in kept:
		data[key] = kept[key]
	# A temporary file renamed over the saved one, so a failed write never
	# leaves user.json half written. Windows refuses a rename over a file,
	# so the target goes first.
	var temp: String = config.save_path + ".tmp"
	var file := File.new()
	if file.open(temp, File.WRITE) != OK:
		push_warning("QOL Pack: can't write %s" % temp)
		return false
	file.store_string(JSON.print(data, "\t"))
	file.close()
	var dir := Directory.new()
	if dir.file_exists(config.save_path) and dir.remove(config.save_path) != OK:
		push_warning("QOL Pack: can't replace %s" % config.save_path)
		dir.remove(temp)
		return false
	if dir.rename(temp, config.save_path) != OK:
		push_warning("QOL Pack: can't rename %s" % temp)
		return false
	return true


# A saved file that holds something other than a JSON object reads as empty
# and is about to be written over: a copy is left beside it as <name>.bad.
static func qol_keep_unreadable(path: String) -> void:
	var file := File.new()
	if file.open(path, File.READ) != OK:
		return
	var text := file.get_as_text()
	file.close()
	if text == "" or (validate_json(text) == "" and parse_json(text) is Dictionary):
		return
	if Directory.new().copy(path, path + ".bad") != OK:
		ModLoaderLog.warning("%s can't be read and can't be copied to .bad" % path, LOG_NAME)
		return
	ModLoaderLog.warning("%s can't be read; kept as %s.bad" % [path, path.get_file()], LOG_NAME)


# {key: value} of the strings in the file at `path` that their option's
# enum does not offer, leaving out the keys in `written`.
static func qol_later_values(path: String, properties: Dictionary, written: Array) -> Dictionary:
	var out := {}
	var file := File.new()
	if file.open(path, File.READ) != OK:
		return out
	var text := file.get_as_text()
	file.close()
	# validate_json first: JSON.parse logs an engine error on damaged text.
	if validate_json(text) != "":
		return out
	var parsed := JSON.parse(text)
	if parsed.error != OK or not parsed.result is Dictionary:
		return out
	for key in parsed.result:
		var prop = properties.get(key)
		var value = parsed.result[key]
		if key in written or not prop is Dictionary or not prop.get("enum") is Array:
			continue
		if typeof(value) == TYPE_STRING and not value in prop["enum"]:
			out[key] = value
	return out


# Moves each RENAMED_OPTIONS old key's value to its new key (the old key wins
# over a new key a menu script wrote first). One old key may move to several
# new keys, so old keys go only after every entry. Returns true when `data`
# changed.
static func qol_rename_options(data: Dictionary) -> bool:
	var moved := []
	for rename in RENAMED_OPTIONS:
		if not data.has(rename[0]):
			continue
		var old_value = data[rename[0]]
		# An old switch maps "true" and "false".
		if typeof(old_value) == TYPE_BOOL:
			old_value = "true" if old_value else "false"
		if typeof(old_value) == TYPE_STRING and rename[2].has(old_value):
			data[rename[1]] = rename[2][old_value]
		if not rename[0] in moved:
			moved.append(rename[0])
	for key in moved:
		data.erase(key)
	return not moved.empty()


# A stored value the schema does not allow (a switch that is not true/false,
# an option outside its list) goes back to its default. ModLoader refuses to
# save a config that fails its schema, so one bad value would otherwise block
# every later change. Keys the schema does not have are left alone. Returns
# true when `data` changed and the file should be rewritten: a string that
# the option's list lacks (a later version's choice) gets its default in
# memory only, and qol_save_config keeps it in the file.
static func qol_repair_values(data: Dictionary, properties: Dictionary) -> bool:
	var changed := false
	for key in properties:
		var prop = properties[key]
		if not prop is Dictionary or not data.has(key):
			continue
		var value = data[key]
		var ok := true
		if prop.get("type") == "boolean":
			ok = typeof(value) == TYPE_BOOL
		elif prop.get("type") == "string":
			ok = typeof(value) == TYPE_STRING and (not prop.get("enum") is Array or value in prop["enum"])
		if ok:
			continue
		var later: bool = typeof(value) == TYPE_STRING and prop.get("enum") is Array
		if prop.has("default"):
			data[key] = prop["default"]
		else:
			data.erase(key)
		changed = changed or not later
	return changed


# A config saved before a parent switch existed (details, smart,
# wave_counters) has its children but not the parent: the parent starts on
# when any child is on, and children hidden from the menus are all turned on,
# since only the parent switches them now. Returns true when
# `data` changed. Nested parents (details under tooltips) migrate bottom up.
static func qol_migrate_parents(data: Dictionary, properties: Dictionary) -> bool:
	var changed := qol_migrate_pre_030(data)
	# Again until nothing changes (a safety net; deepest-first order needs one).
	for _pass in properties.size() + 1:
		if not _qol_migrate_pass(data, properties):
			break
		changed = true
	return changed


# A v0.2.x file (no PRE_030_MARKERS key) with Controls stored off: Hold to
# dismantle, then under Controls, stays off. Returns true when `data` changed.
static func qol_migrate_pre_030(data: Dictionary) -> bool:
	var controls = data.get("controls")
	var hold = data.get("dismantle_hold")
	if not (controls is bool and hold is bool) or controls or not hold:
		return false
	for key in PRE_030_MARKERS:
		if data.has(key):
			return false
	data["dismantle_hold"] = false
	return true


# Deepest parents first (details before tooltips), so a parent sees the
# nested parents under it already migrated.
static func _qol_migrate_pass(data: Dictionary, properties: Dictionary) -> bool:
	var changed := false
	# A hidden switch that a picker turns off (pet_marker under its style's
	# Off choice) keeps its stored value: the picker still shows it.
	var picker_switches := {}
	for key in properties:
		var prop = properties[key]
		if prop is Dictionary and str(prop.get("x-switch", "")) != "":
			picker_switches[prop["x-switch"]] = true
	var order := []
	for depth in range(properties.size(), -1, -1):
		for key in properties:
			if _qol_depth(key, properties) == depth:
				order.append(key)
	for parent in order:
		if data.has(parent):
			continue
		var children := []
		for key in properties:
			var prop = properties[key]
			if prop is Dictionary and prop.get("type") == "boolean" and prop.get("x-parent", "") == parent:
				children.append(key)
		var stored := []
		for key in children:
			if data.has(key):
				stored.append(key)
		if stored.empty():
			continue
		var on := false
		for key in stored:
			on = on or (typeof(data[key]) == TYPE_BOOL and data[key])
		data[parent] = on
		for key in children:
			if properties[key].get("x-hidden", false) == true and not picker_switches.has(key):
				data[key] = true
		changed = true
	return changed


# How many switches `key` sits under (x-parent chain).
static func _qol_depth(key: String, properties: Dictionary) -> int:
	var depth := 0
	var prop = properties.get(key, {})
	while prop is Dictionary and prop.get("x-parent", "") is String and prop.get("x-parent", "") != "":
		depth += 1
		if depth > properties.size():
			break
		prop = properties.get(prop["x-parent"], {})
	return depth


func _qol_add_missing_keys(config, defaults: Dictionary, changed: bool = false) -> void:
	for key in defaults:
		if not config.data.has(key):
			config.data[key] = defaults[key]
			changed = true
	if changed:
		qol_save_config(config)
