extends Node2D

# Marks the players' pets and turret-type structures (turrets, Planters, the
# Builder's turret, ...) so they stand out from enemies. Enemies use outlines
# for five states (curse, boost, mutant, elite, charm), and a cursed pet
# carries the same purple outline as a cursed enemy. Three styles, set by the
# pet_marker_style option ("Pet/structure visibility"):
# - outline: the game's pet and turret highlight outlines, always on whatever
#   the game's Accessibility settings say, and drawn inside the curse ring
#   (pet.gd extension for pets; for turrets this node, see pmk_mark_structure;
#   it draws nothing).
# - arrow: a small downward arrow just above each one, drawn above the world.
# - ring: a flat ring on the ground under each one, drawn under the entities.
# Colour: cyan, the game's highlight colour, in solo; each owner's player
# colour in co-op; a Pruner's Planter in the Pruner's rarity colour
# (garden.gd extension, pmk_planter_tier).
#
# Reads entity_spawner.gd's `pets` and `structures` lists each frame (game
# 1.2.0.6); dead or freed entries are skipped, and of the structures only
# turrets (the ones with update_highlight) count, not landmines or dart traps.
# Most pets draw their body in a Viewport (150 to 250 px square, mostly empty)
# shown by $Animation/Sprite; arrows and rings are sized and placed from the
# opaque pixels of that texture, read once per entity, not from the square.
# The style is read when the node is made and again on every switch or option
# change (main.gd calls pmk_apply_style), so a new style shows at once;
# leaving the outline style, or the switch going off, takes the outline marks
# off at once (pmk_unmark_all). In the
# arrow and ring styles the node redraws every frame only while there is a
# pet or turret to mark (checked on those calls, on each structure spawn and
# every PMK_RECHECK_S); else it stops processing.

const PMK_SWITCHES := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/switches.gd")
const PMK_OPTIONS := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/options.gd")
const PMK_OPTION := "pet_marker_style"
const PMK_OUTLINE := "outline"
const PMK_ARROW := "arrow"
const PMK_RING := "ring"
const PMK_STYLES := [PMK_OUTLINE, PMK_ARROW, PMK_RING]

const PMK_HALF_WIDTH := 8.0
const PMK_HEIGHT := 10.0
const PMK_GAP := 4.0
const PMK_BORDER_WIDTH := 2.0
const PMK_PALETTE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/palette.gd")
const PMK_RECHECK_S := 0.5
const PMK_FALLBACK_HEIGHT := 48.0
const PMK_RING_FLAT := 0.38
const PMK_RING_MIN := 16.0
const PMK_RING_MAX := 44.0
const PMK_RING_LINE := 3.0
const PMK_RING_FILL_ALPHA := 0.25
const PMK_RING_POINTS := 40
const PMK_SCAN_STEP := 3
const PMK_SCAN_ALPHA := 0.5
# Reads of a blank texture: one every PMK_SCAN_EVERY frames (a read copies the
# texture back from the GPU and checks every third pixel), at most
# PMK_SCAN_TRIES of them.
const PMK_SCAN_TRIES := 12
const PMK_SCAN_EVERY := 10

var pmk_spawner = null
var pmk_mode := PMK_OUTLINE
var _pmk_boxes := {}
var _pmk_tries := {}


func _ready() -> void:
	var timer := Timer.new()
	timer.wait_time = PMK_RECHECK_S
	timer.autostart = true
	add_child(timer)
	var pmk_err = timer.connect("timeout", self, "pmk_recheck")
	pmk_apply_style()


# Reads pet_marker_style and sets the node up for it: arrows above the world,
# rings under the units, outlines on the entities themselves (no drawing).
func pmk_apply_style() -> void:
	var was := pmk_mode
	pmk_mode = pmk_style()
	if was == PMK_OUTLINE and pmk_mode != PMK_OUTLINE:
		pmk_unmark_all()
	z_index = 0
	z_as_relative = true
	if pmk_mode == PMK_ARROW:
		z_index = 100
		z_as_relative = false
	elif pmk_mode == PMK_RING:
		# Same z as the world, drawn just before the Entities YSort: above the
		# floor and materials, under every unit.
		var entities = get_parent().get("_entities_container") if get_parent() != null else null
		if entities != null and entities.get_parent() == get_parent():
			if get_index() != entities.get_index() - 1:
				get_parent().call_deferred("move_child", self, entities.get_index())
		else:
			push_warning("pet_marker: Entities container not found; rings draw above units")
	pmk_watch_structures()
	if pmk_mode == PMK_OUTLINE:
		pmk_mark_all()
	pmk_recheck()


# Processes (redraws each frame) only in the arrow and ring styles while
# there is something to mark; a last redraw clears old marks.
func pmk_recheck() -> void:
	var active: bool = pmk_mode != PMK_OUTLINE and not pmk_targets().empty()
	if active != is_processing():
		set_process(active)
		update()


# Outline style: every pet and turret marked now (a style or switch change
# mid-wave; new ones are marked as they spawn).
func pmk_mark_all() -> void:
	if pmk_spawner == null or not is_instance_valid(pmk_spawner):
		return
	for pet in pmk_spawner.pets:
		if is_instance_valid(pet) and pet.has_method("pmk_outline_first"):
			pet.pmk_outline_first()
	for structure in pmk_spawner.structures:
		pmk_mark_structure(structure)


# Outline style on turrets. turret.gd is not extended: ModLoader's reload of
# its child classes also loads a test double the game ships without source
# (res://tests/partial_doubles/pd_turret.gd) and logs errors. Instead, after
# each structure spawn (entity_spawner structure_respawned, emitted after
# set_data) and after the game's Turret highlighting setting changes (the
# pause menu's turret_highlighting_changed, which runs vanilla
# update_highlight on every turret), the mark is put back, deferred so it
# runs after vanilla.
func pmk_watch_structures() -> void:
	if pmk_spawner != null and is_instance_valid(pmk_spawner):
		if not pmk_spawner.is_connected("structure_respawned", self, "pmk_on_structure"):
			pmk_spawner.connect("structure_respawned", self, "pmk_on_structure", [], CONNECT_DEFERRED)
		for structure in pmk_spawner.structures:
			pmk_mark_structure(structure)
	var pause = get_parent().get("_pause_menu")
	var options = pause.get("_menu_options") if pause != null and is_instance_valid(pause) else null
	if options != null and options.has_signal("turret_highlighting_changed"):
		if not options.is_connected("turret_highlighting_changed", self, "pmk_on_turret_setting"):
			options.connect("turret_highlighting_changed", self, "pmk_on_turret_setting", [], CONNECT_DEFERRED)


# Takes the outline style's marks off every pet and turret (the switch going
# off, or another style chosen): the pack's colours leave each outline list
# (the inverse of pmk_outline_first and pmk_mark_structure), then vanilla
# update_highlight puts the game's highlight back as its own setting says.
func pmk_unmark_all() -> void:
	if pmk_spawner == null or not is_instance_valid(pmk_spawner):
		return
	for pet in pmk_spawner.pets:
		pmk_unmark(pet)
	for structure in pmk_spawner.structures:
		if is_instance_valid(structure) and structure.has_method("update_highlight"):
			pmk_unmark(structure)


static func pmk_unmark(target) -> void:
	if target == null or not is_instance_valid(target) or target.dead:
		return
	var outlines = target.get("_outline_colors")
	if not outlines is Array:
		return
	var colours := [pmk_outline_colour(target.player_index)]
	var tier = target.get("pmk_planter_tier")
	if typeof(tier) == TYPE_INT and tier >= 0:
		colours.append(ItemService.get_color_from_tier(tier))
	var changed := false
	for colour in colours:
		if outlines.has(colour):
			outlines.erase(colour)
			changed = true
	if changed:
		target._set_outlines()
	target.update_highlight()


func pmk_on_structure(structure) -> void:
	pmk_mark_structure(structure)
	pmk_recheck()


func pmk_on_turret_setting(_value: bool) -> void:
	if pmk_spawner == null or not is_instance_valid(pmk_spawner):
		return
	for structure in pmk_spawner.structures:
		pmk_mark_structure(structure)


# Puts the turret's mark colour first in its outline list, as the pet.gd
# extension does for pets: the game's highlight entry (alpha 0.5, the same one
# vanilla update_highlight adds, so the two never draw twice), or a Pruner's
# Planter's tier colour (garden.gd extension), which then also loses the
# highlight entry if the game's setting added it. Landmines and dart traps
# (no update_highlight) are left alone.
func pmk_mark_structure(structure) -> void:
	if not PMK_SWITCHES.qsw_on("pet_marker") or pmk_style() != PMK_OUTLINE:
		return
	if structure == null or not is_instance_valid(structure) or structure.dead:
		return
	if not structure.has_method("update_highlight"):
		return
	var highlight: Color = pmk_outline_colour(structure.player_index)
	var colour: Color = highlight
	var tier = structure.get("pmk_planter_tier")
	if typeof(tier) == TYPE_INT and tier >= 0:
		colour = ItemService.get_color_from_tier(tier)
	var outlines: Array = structure._outline_colors
	var changed := false
	if colour != highlight and outlines.has(highlight):
		outlines.erase(highlight)
		changed = true
	if outlines.empty() or outlines[0] != colour:
		# The outline shader has four slots; leave a full list as it is.
		if outlines.size() - (1 if outlines.has(colour) else 0) < 4:
			outlines.erase(colour)
			outlines.push_front(colour)
			changed = true
	if changed:
		structure._set_outlines()


func _process(_delta: float) -> void:
	update()


func _draw() -> void:
	if pmk_mode == PMK_OUTLINE or not is_processing():
		return
	# The wave is over once main.gd's clean_up_room runs (entity_spawner
	# kills the pets then; a Dino Egg stays), so no marks from then on.
	if get_parent().get("_cleaning_up") == true:
		return
	for target in pmk_targets():
		var colour: Color = pmk_target_colour(target)
		if pmk_mode == PMK_ARROW:
			pmk_draw_arrow(to_local(pmk_tip(target)), colour)
		else:
			var ring: Array = pmk_ring(target)
			pmk_draw_ring(to_local(ring[0]), ring[1], colour)


# The pet_marker_style option from the pack's user config; outline when the
# value is missing or unknown.
static func pmk_style() -> String:
	var value = PMK_OPTIONS.qop_get(PMK_OPTION)
	if typeof(value) != TYPE_STRING or not value in PMK_STYLES:
		return PMK_OUTLINE
	return value


# Living, visible pets and turrets of every player.
func pmk_targets() -> Array:
	var out := []
	if pmk_spawner == null or not is_instance_valid(pmk_spawner):
		return out
	for pet in pmk_spawner.pets:
		if is_instance_valid(pet) and not pet.dead and pet.is_visible_in_tree():
			out.append(pet)
	for structure in pmk_spawner.structures:
		if (
			is_instance_valid(structure)
			and not structure.dead
			and structure.has_method("update_highlight")
			and structure.is_visible_in_tree()
		):
			out.append(structure)
	return out


# A Pruner's Planter: its rarity colour; anything else: pmk_colour.
static func pmk_target_colour(target) -> Color:
	var tier = target.get("pmk_planter_tier")
	if typeof(tier) == TYPE_INT and tier >= 0:
		return ItemService.get_color_from_tier(tier)
	return pmk_colour(target.player_index)


static func pmk_colour(player_index: int) -> Color:
	if RunData.is_coop_run and player_index >= 0:
		return CoopService.get_player_color(player_index)
	return Utils.HIGHLIGHT_COLOR


# The colour vanilla update_highlight gives its outline entry, alpha included.
static func pmk_outline_colour(player_index: int) -> Color:
	var colour: Color = CoopService.get_player_color(player_index) if RunData.is_coop_run else Utils.HIGHLIGHT_COLOR
	colour.a = 0.5
	return colour


# Global point of the arrow's tip: PMK_GAP above the top of the pet's body.
func pmk_tip(pet) -> Vector2:
	var box = pmk_body_box(pet)
	if box == null:
		return pet.global_position - Vector2(0, PMK_FALLBACK_HEIGHT + PMK_GAP)
	return Vector2(box.position.x + box.size.x / 2.0, box.position.y - PMK_GAP)


# [global centre, half width] of the pet's ring, from one body box: half the
# body's width within PMK_RING_MIN..PMK_RING_MAX, centred on the bottom of the
# box (the pet's shadow for Viewport pets) so it lies around its feet.
func pmk_ring(pet) -> Array:
	var box = pmk_body_box(pet)
	if box == null:
		return [pet.global_position, PMK_RING_MIN]
	var radius: float = clamp(box.size.x / 2.0, PMK_RING_MIN, PMK_RING_MAX)
	return [Vector2(box.position.x + box.size.x / 2.0, box.end.y - radius * PMK_RING_FLAT), radius]


# Global box around the pet's visible body, or null without a sprite.
func pmk_body_box(pet):
	var sprite = pet.get("sprite")
	if sprite == null or not is_instance_valid(sprite) or sprite.texture == null:
		return null
	var rect: Rect2 = sprite.get_rect()
	var opaque = pmk_opaque_box(pet, sprite)
	var size: Vector2 = sprite.texture.get_size()
	if opaque != null and size.x > 0 and size.y > 0:
		var ratio: Vector2 = Vector2(rect.size.x / size.x, rect.size.y / size.y)
		rect = Rect2(rect.position + opaque.position * ratio, opaque.size * ratio)
	var a: Vector2 = sprite.to_global(rect.position)
	var b: Vector2 = sprite.to_global(rect.end)
	return Rect2(Vector2(min(a.x, b.x), min(a.y, b.y)), (b - a).abs())


# Box around the opaque pixels of the pet's sprite texture, in texture
# pixels, read once per pet and kept. The Viewport square most pets draw into
# is mostly empty, and the sprites inside it carry wide transparent margins,
# so only the pixels give the body's real extent. Null until the texture has
# drawn something (a Viewport renders after the pet's first frame); a pet that
# shows nothing after PMK_SCAN_TRIES reads, one every PMK_SCAN_EVERY calls,
# keeps its sprite rectangle.
func pmk_opaque_box(pet, sprite):
	var id: int = pet.get_instance_id()
	if _pmk_boxes.has(id):
		return _pmk_boxes[id]
	var calls: int = _pmk_tries.get(id, 0)
	if calls >= PMK_SCAN_TRIES * PMK_SCAN_EVERY:
		return null
	_pmk_tries[id] = calls + 1
	if calls % PMK_SCAN_EVERY != 0:
		return null
	var image: Image = sprite.texture.get_data()
	if image == null or image.is_empty():
		return null
	# A compressed texture cannot be read pixel by pixel: keep the rectangle.
	if image.is_compressed():
		_pmk_tries[id] = PMK_SCAN_TRIES * PMK_SCAN_EVERY
		return null
	var box = null
	var step := PMK_SCAN_STEP
	image.lock()
	for y in range(0, image.get_height(), step):
		for x in range(0, image.get_width(), step):
			if image.get_pixel(x, y).a > PMK_SCAN_ALPHA:
				var point: Vector2 = Vector2(x, y)
				box = Rect2(point, Vector2.ZERO) if box == null else box.expand(point)
	image.unlock()
	if box == null:
		return null
	box = box.grow(step / 2.0).clip(Rect2(Vector2.ZERO, image.get_size()))
	_pmk_boxes[id] = box
	return box


func pmk_draw_arrow(tip: Vector2, colour: Color) -> void:
	var w := PMK_HALF_WIDTH
	var h := PMK_HEIGHT
	var b := PMK_BORDER_WIDTH
	var border := PoolVector2Array(
		[tip + Vector2(0, b * 1.4), tip + Vector2(-w - b * 1.6, -h - b), tip + Vector2(w + b * 1.6, -h - b)]
	)
	draw_colored_polygon(border, PMK_PALETTE.QPL_BAR_BORDER)
	draw_colored_polygon(PoolVector2Array([tip, tip + Vector2(-w, -h), tip + Vector2(w, -h)]), colour)


func pmk_draw_ring(centre: Vector2, radius: float, colour: Color) -> void:
	var points := PoolVector2Array()
	for i in PMK_RING_POINTS:
		var angle: float = TAU * i / PMK_RING_POINTS
		points.append(centre + Vector2(cos(angle) * radius, sin(angle) * radius * PMK_RING_FLAT))
	var fill := colour
	fill.a = PMK_RING_FILL_ALPHA
	draw_colored_polygon(points, fill)
	points.append(points[0])
	draw_polyline(points, colour, PMK_RING_LINE, true)
