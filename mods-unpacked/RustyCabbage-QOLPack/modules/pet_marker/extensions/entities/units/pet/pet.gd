extends "res://entities/units/pet/pet.gd"

# pet_marker, style "outline": keeps the pet highlight outline on every pet,
# whatever the game's own Pet highlighting setting says, and keeps it first
# in the outline list so the shader draws it innermost: a cursed pet shows
# the highlight colour against its body with the purple curse ring outside.
# The colour is the one vanilla update_highlight uses (alpha 0.5 included), so
# both refer to the same outline entry and never draw it twice.
# Pet subclasses (Ratzilla, Bonk Dog, ...) pick this up through ModLoader's
# reload of vanilla child classes.

const PMK_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const PMK_STYLE := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/pet_marker/pet_markers.gd")


func update_highlight(_value: bool = true):
	.update_highlight(_value)
	if not PMK_SWITCHES.qsw_on("pet_marker"):
		return
	pmk_outline_first()


func update_data(effect: PetEffect) -> void:
	.update_data(effect)
	if not PMK_SWITCHES.qsw_on("pet_marker"):
		return
	pmk_outline_first()


func pmk_outline_first() -> void:
	if dead or PMK_STYLE.pmk_style() != PMK_STYLE.PMK_OUTLINE:
		return
	var colour: Color = PMK_STYLE.pmk_outline_colour(player_index)
	if not _outline_colors.empty() and _outline_colors[0] == colour:
		return
	# The outline shader has four slots; leave a full list as it is.
	var others: int = _outline_colors.size() - (1 if _outline_colors.has(colour) else 0)
	if others >= 4:
		return
	_outline_colors.erase(colour)
	_outline_colors.push_front(colour)
	_set_outlines()
