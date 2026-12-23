extends Reference

# Installs the pack's script extensions in ModLoader's own order, without its
# slowest step. ModLoader sorts extensions by loading each one and the game
# script under it, then lets go of both, so main.gd (with every scene it
# names) was read again for each fix that extends it: 9 s of a 16 s start,
# measured 2026-12-22. Here the game scripts stay loaded while sorting. They
# are let go before the first install, as in ModLoader: a scene still loaded
# from before keeps the game's own script and never sees an extension.

# Mods that install no script extension.
const HARMLESS := ["RustyCabbage-QOLPack", "Smoke-LiveCheck"]


# With another mod present ModLoader must sort all extensions together (a
# script's parent before the script), so the pack hands its list over.
static func qfi_install(paths: Array) -> void:
	for mod in ModLoaderStore.mod_load_order:
		if mod.is_active and not HARMLESS.has(mod.dir_name):
			for path in paths:
				ModLoaderMod.install_script_extension(path)
			return
	var ordered := _qfi_sorted(paths)
	# ModLoader's own list of a mod's extensions, read when it unloads a mod.
	ModLoaderStore.saved_extension_paths["RustyCabbage-QOLPack"] = paths.duplicate()
	for path in ordered:
		var script: Script = _ModLoaderScriptExtension.apply_extension(path)
		_ModLoaderScriptExtension._reload_vanilla_child_classes_for(script)


static func _qfi_sorted(paths: Array) -> Array:
	var held := {}
	for path in paths:
		var base: String = "res://" + str(path).get_slice("/extensions/", 1)
		if not held.has(base):
			held[base] = load(base)
	var ordered := paths.duplicate()
	ordered.sort_custom(_ModLoaderScriptExtension.InheritanceSorting.new(), "_check_inheritances")
	return ordered
