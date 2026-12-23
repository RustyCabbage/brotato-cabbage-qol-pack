extends "res://main.gd"

# pet_marker: once the wave's players exist, adds one node that marks the
# players' pets in the arrow or ring style (pet_markers.gd); in the outline
# style the node draws nothing and the pet.gd extension does the work. The
# node exists only while the switch is on: the wave listens for switch and
# option changes (shared/switches.gd) and adds it, frees it or applies a new
# pet_marker_style at once.

const PMK_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const PMK_MARKERS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/pet_marker/pet_markers.gd")
const PMK_MARKERS_NAME := "PmkPetMarkers"


func _on_EntitySpawner_players_spawned(players: Array) -> void:
	._on_EntitySpawner_players_spawned(players)
	PMK_SWITCHES.qsw_listen(self)
	pmk_sync()


func pmk_qsw_changed() -> void:
	pmk_sync()


# Adds the markers (or applies the style again) while the switch is on and the
# wave runs; else frees them.
func pmk_sync() -> void:
	if PMK_SWITCHES.qsw_on("pet_marker") and not _players.empty() and not _cleaning_up:
		pmk_add_markers()
		return
	var markers = get_node_or_null(PMK_MARKERS_NAME)
	if markers != null:
		# The outline style's marks go with the node.
		if markers.pmk_mode == PMK_MARKERS.PMK_OUTLINE:
			markers.pmk_unmark_all()
		remove_child(markers)  # qol-own-node
		markers.queue_free()


func pmk_add_markers() -> void:
	if has_node(PMK_MARKERS_NAME):
		get_node(PMK_MARKERS_NAME).pmk_spawner = _entity_spawner
		get_node(PMK_MARKERS_NAME).pmk_apply_style()
		return
	var markers = PMK_MARKERS.new()
	markers.name = PMK_MARKERS_NAME
	markers.pmk_spawner = _entity_spawner
	add_child(markers)
