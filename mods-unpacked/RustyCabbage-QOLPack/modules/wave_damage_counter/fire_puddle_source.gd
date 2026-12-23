extends Node

# wave_damage_counter: stands in as the source of a burn a fire puddle set
# (gpe_spawner.gd and fire_puddle.gd extensions), so each burn tick
# (unit.gd _on_BurningTimer_timeout calls on_weapon_hit_something of the
# burn's source) tracks under the key of the item or character whose effect
# made the puddle. One node per player and source, freed with the wave scene.
#
# A burn passes its source on when it spreads (burning_particles.gd, in its
# _physics_process), which would change the spread burn's player and, with
# Pyromaniac, its stack. So every physics frame, before any other node
# (process_priority -1000), a burn of this source that is set to spread gets
# the game's empty source for the frame, and the enemy the particles would
# spread it to is noted (the first body in reach that is alive and not
# burning, as the particles pick; with none, the burn is left alone). After every other node (a child at
# process_priority 1000) the burn gets this source back, and when it spread,
# so does the noted enemy's new burn, if it still has none: spread burns
# (Snake, Torch) then count for the puddle's source too. Burn ticks run on an
# idle-mode Timer, never inside that window. Only burns that can still spread
# are looked at each frame; a burn whose spread rises later (another burn's,
# unit.gd apply_burning) joins at its next tick.
# With the counter switched off, burns that already have this source keep it
# (and keep spreading as the game's) but their ticks count for nothing, as the
# game's own puddle burns.

const WDC_STATS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/damage_stats.gd")
const WDC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WDC_AFTER := preload(
	"res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/fire_puddle_source_after.gd"
)

# Read by the game's burn code (unit.gd apply_burning) as the burn's player.
var player_index := -1
var wdc_key := 0
# Units whose burn has this source and can still spread.
var _wdc_spreaders := []
# This frame's handed-back burns: [unit, burn, spread before, candidates].
var _wdc_held := []


func _ready() -> void:
	process_priority = -1000
	var after = WDC_AFTER.new()
	after.name = "WdcAfter"
	add_child(after)


# Called when a burn gets this source and at each of its ticks.
func wdc_watch(unit: Node) -> void:
	if _wdc_can_spread(unit) and not unit in _wdc_spreaders:
		_wdc_spreaders.append(unit)


func _wdc_can_spread(unit) -> bool:
	return is_instance_valid(unit) and unit._burning != null and unit._burning.from == self and unit._burning.spread > 0


func _physics_process(_delta: float) -> void:
	_wdc_held.clear()
	if _wdc_spreaders.empty():
		return
	var kept := []
	for unit in _wdc_spreaders:
		if not _wdc_can_spread(unit):
			continue
		kept.append(unit)
		# With no body in reach the particles cannot spread this step.
		var candidates: Array = _wdc_candidates(unit)
		if candidates.empty():
			continue
		_wdc_held.append([unit, unit._burning, unit._burning.spread, candidates])
		unit._burning.from = null
	_wdc_spreaders = kept


# Bodies the unit's burn particles could spread to this frame, in their order.
func _wdc_candidates(unit: Node) -> Array:
	var out := []
	var particles = unit.get("_burning_particles")
	if particles == null or not is_instance_valid(particles) or not "bodies" in particles:
		return out
	for body in particles.bodies:
		if is_instance_valid(body) and body.get("dead") == false and body.get("_is_burning") == false:
			out.append(body)
	return out


# Called by the child after every other node's physics step.
func wdc_after_physics() -> void:
	for held in _wdc_held:
		var unit = held[0]
		var burn = held[1]
		if not is_instance_valid(unit) or unit._burning != burn or is_instance_valid(burn.from):
			continue
		burn.from = self
		if burn.spread >= held[2]:
			continue
		# It spread: the first noted enemy now burning with no source and this
		# burn's spread less one (another source's spread in the same step can
		# still match; then the credit may land on the wrong enemy).
		for body in held[3]:
			if not is_instance_valid(body) or body.get("dead") != false:
				continue
			var spread = body.get("_burning")
			if spread != null and not is_instance_valid(spread.from) and spread.spread == held[2] - 1:
				spread.from = self
				wdc_watch(body)
				break
	_wdc_held.clear()


func on_weapon_hit_something(thing_hit, damage_dealt: int, _hitbox) -> void:
	# The game counts a kill by a burn that has a source towards the Will-o'-
	# the-wisp challenge (unit.gd, right after this call), which a puddle burn
	# (no source) never did: take that step back so progress stays the game's.
	if (
		is_instance_valid(thing_hit)
		and thing_hit.get("_pending_die") == true
		and player_index >= 0
		and player_index < RunData.players_data.size()
		and not ChallengeService.is_challenge_completed(ChallengeService.chal_will_o_the_wisp_hash)
	):
		RunData.players_data[player_index].chal_will_o_the_wisp -= 1
	if is_instance_valid(thing_hit) and thing_hit.get("_burning") != null:
		wdc_watch(thing_hit)
	if not WDC_SWITCHES.qsw_on("wave_damage_counter"):
		return
	if damage_dealt <= 0:
		return
	if player_index < 0 or player_index >= RunData.tracked_item_effects.size():
		return
	var tracked: Dictionary = RunData.tracked_item_effects[player_index]
	tracked[wdc_key] = WDC_STATS.stored_int(tracked.get(wdc_key, 0)) + damage_dealt
