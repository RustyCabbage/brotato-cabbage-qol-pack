extends "res://entities/units/player/player.gd"

# evolution_outline: during a wave each player has an outline in the colour of
# their Evolution stat (Primal Dread): Meca blue above 0, Mutant green below.
# One ring while the other colour's fruit can still be picked up; a second,
# lighter ring outside it once the game refuses that fruit. For an ordinary
# character that is Evolution +3 or more for Meca, -3 or less for Mutant;
# RunData.can_pick_up_consumable decides, so Meca/Mutant only characters and
# banned fruit can lock earlier.
# No outline at Evolution 0, and none for a dual evolution character (Mad
# Scientist): its Evolution counts as both colours at once, picks up either
# fruit at any value and the game keeps the stat positive, so a Meca ring would
# be wrong. The rings go first in the outline list, so the
# shader draws them innermost and a boost ring stays outside them.

const EVO_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const EVO_POLL_SECONDS := 0.1
const EVO_MECA_FRUIT := "res://items/consumables/meca_fruit/meca_fruit_data.tres"
const EVO_MUTANT_FRUIT := "res://items/consumables/mutant_fruit/mutant_fruit_data.tres"
const EVO_LOCK_LIGHTEN := 0.45

var _evo_wait := 0.0
var _evo_colours := []
var _evo_wanted := []
var _evo_others := -1


# Polls with the switch off too, so outlines already drawn clear when it is
# turned off mid-wave (evo_wanted is then empty).
func _physics_process(delta: float) -> void:
	_evo_wait -= delta
	if _evo_wait > 0.0:
		return
	_evo_wait = EVO_POLL_SECONDS
	evo_update()


# Outline colours this player should have now, innermost first.
func evo_wanted() -> Array:
	if not EVO_SWITCHES.qsw_on("evolution_outline"):
		return []
	if dead or player_index < 0 or player_index >= RunData.get_player_count():
		return []
	if RunData.is_dual_evolution(player_index):
		return []
	var evolution: float = RunData.get_player_effects(player_index).get(Keys.stat_evolution_hash, 0)
	if evolution == 0:
		return []
	var colour: Color = Utils.get_evolution_color(evolution)
	var wanted := [colour]
	if evo_locked(evolution):
		wanted.append(colour.lightened(EVO_LOCK_LIGHTEN))
	return wanted


# True when the player can no longer pick up the other colour's fruit.
func evo_locked(evolution: float) -> bool:
	var other = load(EVO_MUTANT_FRUIT if evolution > 0 else EVO_MECA_FRUIT)
	if other == null:
		return false
	other.get_my_id_hash()
	return not RunData.can_pick_up_consumable(other, player_index)


func evo_update() -> void:
	var wanted := evo_wanted()
	var others: int = _outline_colors.size() - _evo_colours.size()
	# Rebuild only when the wanted rings or the other outlines change, since
	# _set_outlines makes a new material each time.
	if wanted == _evo_wanted and others == _evo_others:
		return
	_evo_wanted = wanted
	for colour in _evo_colours:
		_outline_colors.erase(colour)
	_evo_others = _outline_colors.size()
	# The outline shader has four slots: add what fits and leave the rest of the
	# list as it is.
	_evo_colours = []
	for colour in wanted:
		if _evo_others + _evo_colours.size() < 4:
			_evo_colours.append(colour)
	for i in range(_evo_colours.size() - 1, -1, -1):
		_outline_colors.push_front(_evo_colours[i])
	_set_outlines()
