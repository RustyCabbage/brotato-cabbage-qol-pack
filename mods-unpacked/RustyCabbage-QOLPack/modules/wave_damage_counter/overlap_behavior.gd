extends "res://effect_behaviors/enemy_effect_behavior.gd"

# wave_damage_counter: on each enemy while a player holds Giant Belt, Greek
# Fire or Scared Sausage. get_bonus_damage runs at the start of every hit's
# damage (unit.gd get_damage_value, before enemy.gd adds the belt and Greek
# Fire bonuses), on_taken_damage after it: the growth of those two items'
# tracked values in between is the item damage inside the hit. A burn tick's
# Sausage part is tracked after this call (unit.gd _on_BurningTimer_timeout),
# so it is measured at the next call of any enemy's behaviour
# (overlap_split.gd wdc_resolve). Each part is recorded against what the game
# credits the hit to, at most the damage the hit dealt.
# The game also tracks every Engineering-scaled burn tick under Flame Turret
# (unit.gd _on_BurningTimer_timeout), whatever spawned the turret: a tick
# from a turret a weapon spawned (Wrench tier 2, on the pack's
# wdc_weapon_spawned_* key) moves to that key here, just before the game adds
# it to Flame Turret, so the item's figure keeps only the item's own turrets.
# Damage-amp bonus (Lute, Ice Cube, Bleeding Turret...) is moved from the
# hitter to the source that applied it (amp_split.gd). The game adds the belt,
# Greek Fire and current-health (Chainsaw) bonuses after the damage-taken
# percent (enemy.gd get_damage_value), so the amp part is reckoned on the hit
# without them.
# Hits the game credits to nobody (hit_source.gd) are credited here, and the
# burn of the Chef's blasts, which has no source, gets the Chef's key. The
# same behaviour sits on trees (overlap_split.gd wdc_watch_tree), whose burn
# ticks the game splits the same way.

# On the Brachiosaurus's body: the frame its foot last took a hit, which it
# passes on at once. The foot's own hit is settled after the game tracks it,
# so the body's copy must not settle it first.
const WDC_PASSED_META := "wdc_passed_on"
# On a Chef's burn whose Sausage mark was taken off.
const WDC_GLOBAL_META := "wdc_chef_global"
const WDC_HIT := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/hit_source.gd")
const WDC_STATS := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/damage_stats.gd")
const WDC_SPLIT := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/overlap_split.gd")
const WDC_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const WDC_AMP := preload("res://mods-unpacked/RustyCabbage-QOLPack/modules/wave_damage_counter/amp_split.gd")

var _wdc_belt := []
var _wdc_greek := []
var _wdc_health := 0
# Whether the enemy was charmed as the hit started: a Virus charm on a killing
# hit (charm_enemy_effect_behavior.gd on_taken_damage) sets health back to
# max, maybe before this behaviour's on_taken_damage runs.
var _wdc_was_charmed := false
# Current-health bonus inside this hit (enemy.gd get_damage_value), not amped.
var _wdc_flat := 0
# Set by on_burned: the next damage without a hitbox is that burn tick.
var _wdc_ticking := false
# A hit with a burn and no source being handled: [the Chef's player for a
# Chef's blast else -1, its burn, whether the enemy burned before it].
var _wdc_chef_hit := []
# Set by the enemy's one_shot_effect signal (Vorpal Sword): this hit takes all
# the health left whatever the percent, so none of it is amp.
var _wdc_one_shot := false
# Amp: {source hash: [player index, row id]} who applied each source last;
# candidates [source, player, row id, percent] noted this frame by on_hurt /
# on_burned; percents at hit start.
var _wdc_amp_from := {}
var _wdc_amp_cands := []
var _wdc_amp_frame := -1
var _wdc_amp := {}


func should_add_on_spawn() -> bool:
	return WDC_SWITCHES.qsw_on("wave_damage_counter") and (WDC_SPLIT.wdc_wanted() or WDC_AMP.possible())


func init(parent: Enemy) -> EnemyEffectBehavior:
	.init(parent)
	if is_instance_valid(parent) and not parent.is_connected("one_shot_effect", self, "_wdc_on_one_shot"):
		parent.connect("one_shot_effect", self, "_wdc_on_one_shot")
	return self


# init() for a tree, which is no Enemy.
func wdc_init_tree(neutral: Neutral) -> void:
	_parent = neutral


func _wdc_on_one_shot(_unit) -> void:
	_wdc_one_shot = true


func on_moved(_delta_position: Vector2) -> void:
	pass


func on_burned(burning_data: BurningData, from_player_index: int) -> void:
	_wdc_ticking = true
	_wdc_amp_resolve()
	_wdc_chef_resolve()
	if not WDC_SWITCHES.qsw_on("wave_damage_counter"):
		_wdc_unmark_chef(burning_data)
		return
	_wdc_fix_sausage_mark(burning_data)
	_wdc_mark_chef(burning_data, from_player_index)
	if from_player_index >= 0:
		_wdc_amp_items(from_player_index, burning_data.scaling_stats)


# A burn that takes over another keeps the first one's is_global_burn (unit.gd
# apply_burning replaces the source, player and scaling only), so the game
# would track a Flamethrower's whole ticks for Scared Sausage, or a Sausage
# burn's for its weapon. The mark is read only for that tracking: just before
# each tick it is set to what the burn's source now sets. A source that says
# nothing (none, freed, no burn in its stats) leaves it alone.
func _wdc_fix_sausage_mark(burn: BurningData) -> void:
	var from = burn.from
	if not is_instance_valid(from):
		return
	# The pack's fire puddle stand-in: the puddle's own burn.
	if from.get("wdc_key") != null:
		burn.is_global_burn = false
		return
	for property in ["current_stats", "stats", "_current_weapon_stats"]:
		var source_stats = from.get(property)
		var set_burn = source_stats.get("burning_data") if source_stats is Object else null
		if not set_burn is BurningData:
			continue
		if set_burn.chance <= 0.0:
			return
		# Carbon Bow and Molotov set a stronger burn of their own beside the
		# Sausage's: theirs is the Sausage's damage plus their own.
		burn.is_global_burn = (
			set_burn.is_global_burn
			and not (_wdc_has_burn_effect(from) and burn.damage > set_burn.damage)
		)
		return


# The Chef's fruit blast sets a burn with no source and no key, so its ticks
# count nowhere. A burn it set or took over is marked with the Chef's player
# (_wdc_chef_resolve). Ticking for that player, it gets the Chef's key, which
# the game then tracks; for another (co-op), on_taken_damage credits the Chef.
# A burn another source took over since loses both.
func _wdc_mark_chef(burn: BurningData, burn_index: int) -> void:
	var chef: int = Keys.generate_hash(WDC_HIT.WDC_CHEF_ID)
	if burn.tracking_key_hash == chef:
		burn.tracking_key_hash = Keys.empty_hash
	if is_instance_valid(burn.from):
		if burn.has_meta(WDC_HIT.WDC_CHEF_META):
			burn.remove_meta(WDC_HIT.WDC_CHEF_META)
		return
	if not burn.has_meta(WDC_HIT.WDC_CHEF_META):
		return
	# A Sausage burn it took over keeps the Sausage's mark in the game.
	if burn.is_global_burn:
		burn.set_meta(WDC_GLOBAL_META, true)
		burn.is_global_burn = false
	if int(burn.get_meta(WDC_HIT.WDC_CHEF_META)) == burn_index:
		burn.tracking_key_hash = chef


# Takes the Chef's mark and key off a burn and gives the Sausage's mark back,
# for a tick with the switch off.
func _wdc_unmark_chef(burn: BurningData) -> void:
	if burn.tracking_key_hash == Keys.generate_hash(WDC_HIT.WDC_CHEF_ID):
		burn.tracking_key_hash = Keys.empty_hash
	if burn.has_meta(WDC_HIT.WDC_CHEF_META):
		burn.remove_meta(WDC_HIT.WDC_CHEF_META)
	if burn.has_meta(WDC_GLOBAL_META):
		burn.remove_meta(WDC_GLOBAL_META)
		if not is_instance_valid(burn.from):
			burn.is_global_burn = true


# Before a hit whose burn will have no source (the Chef's blast, Bull's).
func _wdc_chef_note(hitbox: Hitbox) -> void:
	_wdc_chef_hit = []
	if hitbox.burning_data == null or _parent == null:
		return
	var index := -1
	if hitbox.damage_tracking_key_hash == Keys.generate_hash(WDC_HIT.WDC_CHEF_ID):
		if is_instance_valid(hitbox.from) and hitbox.from.get("player_index") != null:
			index = int(hitbox.from.player_index)
	_wdc_chef_hit = [index, hitbox.burning_data, _parent.get("_burning") != null]


# After the hit's burn was applied (unit.gd apply_burning, before the hit's
# damage). If it set the burn or took it over with no source, the burn is the
# Chef's only when the hit was. A take-over between two burns with no source
# shows only in scaling_stats, then the same array as the hit's own.
func _wdc_chef_resolve() -> void:
	if _wdc_chef_hit.empty():
		return
	var hit: Array = _wdc_chef_hit
	_wdc_chef_hit = []
	var burning = _parent.get("_burning")
	if burning == null or is_instance_valid(burning.from):
		return
	if hit[2]:
		var size: int = burning.scaling_stats.size()
		hit[1].scaling_stats.append(null)
		var taken_over: bool = burning.scaling_stats.size() != size
		hit[1].scaling_stats.pop_back()
		if not taken_over:
			return
	if burning.has_meta(WDC_GLOBAL_META):
		burning.remove_meta(WDC_GLOBAL_META)
	if int(hit[0]) >= 0:
		burning.set_meta(WDC_HIT.WDC_CHEF_META, int(hit[0]))
	elif burning.has_meta(WDC_HIT.WDC_CHEF_META):
		burning.remove_meta(WDC_HIT.WDC_CHEF_META)
		burning.is_global_burn = hit[1].is_global_burn


func _wdc_has_burn_effect(from) -> bool:
	var list = from.get("effects")
	if not list is Array:
		return false
	for effect in list:
		if effect != null and effect.get("burning_data") is BurningData:
			return true
	return false


func on_hurt(hitbox: Hitbox) -> void:
	_wdc_amp_resolve()
	if WDC_SWITCHES.qsw_on("wave_damage_counter"):
		_wdc_chef_note(hitbox)
	if not WDC_AMP.possible() or not WDC_SWITCHES.qsw_on("wave_damage_counter"):
		return
	var target: Array = _wdc_hit_target(hitbox)
	if target.empty():
		return
	_wdc_amp_items(target[0], hitbox.scaling_stats)
	for effect in hitbox.effects:
		if effect.custom_key_hash == Keys.enemy_percent_damage_taken_hash:
			_wdc_amp_note(
				effect.source_id_hash, target[0], WDC_AMP.source_row(target, effect.source_id), int(effect.value)
			)


# Item and character sources of one player (Ice Cube, Smelly Rafflesia,
# Diver) that the game tries on this hit or burn.
func _wdc_amp_items(player_index: int, scaling_stats: Array) -> void:
	for effect in RunData.get_player_effect(Keys.enemy_percent_damage_taken_hash, player_index):
		if WeaponService.find_scaling_stat(effect[1], scaling_stats) or effect[1] == Keys.stat_all_hash:
			var row: String = str(Keys.hash_to_string.get(effect[0], ""))
			_wdc_amp_note(int(effect[0]), player_index, row, int(effect[2]))


func _wdc_amp_note(source: int, player_index: int, row_id: String, percent: int) -> void:
	if row_id == "" or not WDC_AMP.possible():
		return
	var frame: int = Engine.get_idle_frames()
	if frame != _wdc_amp_frame:
		_wdc_amp_cands = []
		_wdc_amp_frame = frame
	_wdc_amp_cands.append([source, player_index, row_id, percent])


# {source hash: [player index, row id]}: who applied each amp source on this
# enemy last. shared/overkill.gd splits a killing blow's overkill by it.
func wdc_amp_appliers() -> Dictionary:
	_wdc_amp_resolve()
	return _wdc_amp_from


# A candidate applied its source when the game set or refreshed that source on
# this enemy in the same frame with its own percent: a lower one (Blowgun tier
# 1 after tier 3, one source id for all tiers) only resets the timer and keeps
# the higher percent (add_active_effect), so the source stays with its applier.
func _wdc_amp_resolve() -> void:
	if _wdc_amp_cands.empty():
		return
	var cands: Array = _wdc_amp_cands
	_wdc_amp_cands = []
	if _wdc_amp_frame != Engine.get_idle_frames():
		return
	var fresh: Dictionary = WDC_AMP.refreshed(_parent)
	for cand in cands:
		if fresh.has(cand[0]) and int(cand[3]) >= int(fresh[cand[0]]):
			_wdc_amp_from[cand[0]] = [cand[1], cand[2]]


# Moves a hit's amp part from the hitter (target) to the sources; returns
# the amount of the hit counted as amp (moved, or the source's own). base is
# the part of dealt the damage-taken percent multiplied.
func _wdc_amp_move(target: Array, dealt: int, base: int) -> int:
	var pcts: Dictionary = _wdc_amp
	_wdc_amp = {}
	if pcts.empty() or target.size() != 3:
		return 0
	var hitter_row: String = WDC_AMP.source_row(target, str(Keys.hash_to_string.get(target[2], "")))
	var shares: Dictionary = WDC_AMP.shares(base, pcts)
	var used := 0
	for source in shares:
		var from = _wdc_amp_from.get(source)
		if from == null:
			continue
		var index: int = int(from[0])
		var row: String = str(from[1])
		if index == int(target[0]) and row == hitter_row:
			# Its own hits (or a copy of the same weapon tier): stays on its
			# row; a weapon's is kept for its Amp bonus line.
			if target[1] != null:
				var own: int = WDC_AMP.whole(index, row, "self", float(shares[source]), dealt - used)
				WDC_AMP.add_self(index, row, own)
				used += own
			continue
		if not WDC_AMP.held(index, row):
			continue
		var amount: int = WDC_AMP.whole(index, row, "moved", float(shares[source]), dealt - used)
		if amount <= 0:
			continue
		WDC_SPLIT.wdc_take(target[0], target[1], target[2], amount)
		WDC_AMP.add(index, row, amount)
		used += amount
	return used


func get_bonus_damage(_hitbox: Hitbox, _from_player_index: int) -> int:
	if not (_parent.has_meta(WDC_PASSED_META) and int(_parent.get_meta(WDC_PASSED_META)) == Engine.get_idle_frames()):
		WDC_SPLIT.wdc_resolve()
	_wdc_amp_resolve()
	_wdc_amp = {}
	_wdc_flat = 0
	_wdc_chef_resolve()
	if WDC_SWITCHES.qsw_on("wave_damage_counter"):
		if WDC_AMP.possible():
			_wdc_amp = WDC_AMP.active(_parent)
			_wdc_flat = _wdc_health_bonus(_hitbox, _from_player_index)
		_wdc_belt = WDC_SPLIT.wdc_tracked(Keys.item_giant_belt_hash)
		_wdc_greek = WDC_SPLIT.wdc_tracked(Keys.item_greek_fire_hash)
		_wdc_health = int(_parent.current_stats.health)
		_wdc_was_charmed = _parent.get("_is_charmed") == true
	return 0


# The current-health bonus enemy.gd get_damage_value adds to this hit
# (Chainsaw's bonus_current_health_damage), with the game's formula; health
# has not changed since.
func _wdc_health_bonus(hitbox: Hitbox, from_player_index: int) -> int:
	if from_player_index < 0 or hitbox == null or not _parent.has_method("_get_health_effect_percent_factor"):
		return 0
	var divisor = _parent.get("_health_bonus_endless_divisor")
	if divisor == null:
		return 0
	var out := 0
	for effect in hitbox.effects:
		if effect.key_hash == Keys.bonus_current_health_damage_hash:
			var modifier: float = effect.value / float(_parent._get_health_effect_percent_factor())
			out += int((_parent.current_stats.health * modifier) / float(divisor))
	return out


func on_taken_damage(args: TakeDamageArgs) -> int:
	if args.hide_feedback:
		_parent.set_meta(WDC_PASSED_META, -1)
	else:
		WDC_SPLIT.wdc_resolve()
	var body = _parent.get("dino_mom")
	if is_instance_valid(body):
		body.set_meta(WDC_PASSED_META, Engine.get_idle_frames())
	var tick: bool = _wdc_ticking and args.is_burning and args.hitbox == null
	_wdc_ticking = false
	var flat: int = _wdc_flat
	_wdc_flat = 0
	var one_shot: bool = _wdc_one_shot
	_wdc_one_shot = false
	if _wdc_belt.empty():
		return HitType.NORMAL
	var belt_before: Array = _wdc_belt
	var greek_before: Array = _wdc_greek
	_wdc_belt = []
	_wdc_greek = []
	var dealt: int = _wdc_health - int(_parent.current_stats.health)
	# Charmed during this hit (Virus on a killing hit, health set back to max
	# by the game's charm behaviour before this ran): the hit took all the
	# health it had, as unit.gd take_damage credits it.
	if dealt <= 0 and not _wdc_was_charmed and _parent.get("_is_charmed") == true:
		dealt = _wdc_health
	if dealt <= 0:
		return HitType.NORMAL
	var belt: int = WDC_SPLIT.wdc_growth(Keys.item_giant_belt_hash, belt_before)
	var greek: int = WDC_SPLIT.wdc_growth(Keys.item_greek_fire_hash, greek_before)
	# The Brachiosaurus's foot passes each hit it takes on to the body
	# (brachiosaurus_foot.gd). The game credits only the foot's damage, so the
	# body's copy moves nothing; the belt and Greek Fire parts the game tracked
	# a second time come off their own rows.
	if args.hide_feedback:
		_wdc_amp = {}
		WDC_SPLIT.wdc_take(args.from_player_index, null, Keys.item_giant_belt_hash, belt)
		WDC_SPLIT.wdc_take(int(_parent.get("_burning_player_index")), null, Keys.item_greek_fire_hash, greek)
		return HitType.NORMAL
	# The part the damage-taken percent multiplied: the belt, Greek Fire and
	# current-health bonuses come after it (enemy.gd get_damage_value).
	var amp_base: int = int(max(0, dealt - belt - greek - flat))
	if one_shot and args.hitbox != null:
		amp_base = 0
	# A burn tick has no hitbox. The game's shared TakeDamageArgs keeps
	# is_burning from the last burn (its _init does not reset it), so a hit on
	# an enemy that has burned also arrives with is_burning: it is the hitter's.
	if args.is_burning and args.hitbox == null:
		var burning = _parent.get("_burning")
		if burning == null:
			return HitType.NORMAL
		var burn_index: int = int(_parent.get("_burning_player_index"))
		if tick:
			_wdc_move_turret_burn(burning, burn_index, dealt)
		var burn_target: Array = WDC_HIT.wdc_of_burn(burning, burn_index)
		if burning.is_global_burn and burn_index >= 0:
			# Scared Sausage's burn: the game tracks the whole tick for the
			# Sausage, which keeps it (the split takes it all off the source),
			# so the amp part comes off the Sausage.
			_wdc_amp_move([burn_index, null, Keys.item_scared_sausage_hash], dealt, amp_base)
			WDC_SPLIT.wdc_pending(burn_index, burn_target, belt + greek, greek, dealt)
			return HitType.NORMAL
		# A Chef's burn ticking for another player: the game tracks it for none.
		if tick and burn_target.size() == 3 and int(burn_target[0]) != burn_index:
			if burning.has_meta(WDC_HIT.WDC_CHEF_META):
				WDC_HIT.wdc_credit(burn_target, dealt)
		# Amp first; the items' split gets at most what is left.
		var burn_left: int = dealt - _wdc_amp_move(burn_target, dealt, amp_base)
		# The Sausage's count in this tick has no Greek Fire part (0).
		WDC_SPLIT.wdc_pending(burn_index, burn_target, belt + greek, 0, burn_left)
	elif args.hitbox != null:
		var target: Array = _wdc_hit_target(args.hitbox, true)
		if WDC_HIT.wdc_uncredited(args.hitbox):
			WDC_HIT.wdc_credit(target, dealt)
		var left: int = dealt - _wdc_amp_move(target, dealt, amp_base)
		if target.size() == 3:
			WDC_SPLIT.wdc_take(target[0], target[1], target[2], int(min(belt + greek, left)))
	else:
		# No hitbox and no burn: Cyberball, Baby Elephant, Lucky, Lich or
		# Riposte, tracked by the game right after this call.
		var amp: Dictionary = WDC_AMP.shares(amp_base, _wdc_amp)
		_wdc_amp = {}
		WDC_SPLIT.wdc_stat_pending(args.from_player_index, dealt, amp, _wdc_amp_from)
	return HitType.NORMAL


# Called in the tick before the game adds it to Flame Turret: takes it off
# that figure now and adds it to the turret's key, so after the game's add
# Flame Turret is where it was. dealt is the health the tick took, the
# game's own figure for it.
func _wdc_move_turret_burn(burning, burn_index: int, dealt: int) -> void:
	if not WDC_HIT.wdc_is_engineering(burning):
		return
	var key: int = WDC_HIT.wdc_turret_burn_key(burning, burn_index)
	if key == Keys.empty_hash or burn_index >= RunData.tracked_item_effects.size():
		return
	var tracked: Dictionary = RunData.tracked_item_effects[burn_index]
	var flame = tracked.get(Keys.item_turret_flame_hash)
	var own = tracked.get(key)
	for value in [flame, own]:
		if typeof(value) != TYPE_INT and typeof(value) != TYPE_REAL:
			return
	tracked[Keys.item_turret_flame_hash] = int(flame) - dealt
	tracked[key] = int(own) + dealt


# A hit's row (hit_source.gd wdc_of_hitbox).
# charmed true: a charmed enemy's hit (its player_index is -1) is credited to
# the charm source's key (charm_enemy_effect_behavior.gd), so amp moves off
# that row. on_hurt leaves it out: the game tries no player's amp items on such
# a hit (percent_damage_taken_enemy_effect_behavior.gd uses the dummy player).
func _wdc_hit_target(hitbox: Hitbox, charmed := false) -> Array:
	var from = hitbox.from
	if charmed and is_instance_valid(from) and from != _parent and from.has_meta(WDC_STATS.CHARM_META):
		var mark = from.get_meta(WDC_STATS.CHARM_META)
		if mark is Array and mark.size() >= 2 and int(mark[0]) >= 0:
			return [int(mark[0]), null, int(mark[1])]
		return []
	return WDC_HIT.wdc_of_hitbox(hitbox)
