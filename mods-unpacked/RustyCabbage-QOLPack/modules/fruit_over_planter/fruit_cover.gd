extends Node2D

# A child of one Planter. The game draws every pickup below every structure, so
# a fruit that lands on a Planter is hidden. This draws a copy of each pickup
# overlapping the Planter's sprite, as part of the Planter: above it, still
# below whatever the Planter itself is below (players in front, fog). The real
# pickup is not touched, so where it lands and how it is picked up are vanilla.

# Centres further apart than this cannot overlap (Planter and pickup sprites
# are well under it); skips the rectangle test.
const FOP_REACH := 160.0

var fop_copies := []


func _process(_delta: float) -> void:
	var used := 0
	var planter := get_parent()
	var body := planter.get_node_or_null("Animation/Sprite") as Sprite
	var scene := get_tree().current_scene
	var pickups = null if scene == null else scene.get("_consumables_container")
	if body != null and body.texture != null and pickups != null and not planter.dead:
		var covered: Rect2 = body.get_global_transform().xform(body.get_rect())
		var centre := covered.position + covered.size / 2.0
		for pickup in pickups.get_children():
			if not pickup.visible:
				continue
			if pickup.global_position.distance_squared_to(centre) > FOP_REACH * FOP_REACH:
				continue
			var sprite: Sprite = pickup.sprite
			if sprite == null or sprite.texture == null:
				continue
			if covered.intersects(sprite.get_global_transform().xform(sprite.get_rect())):
				fop_copy(used, sprite)
				used += 1
	for i in range(used, fop_copies.size()):
		fop_copies[i].hide()


func fop_copy(index: int, sprite: Sprite) -> void:
	if index == fop_copies.size():
		var added := Sprite.new()
		add_child(added)
		fop_copies.append(added)
	var copy: Sprite = fop_copies[index]
	copy.texture = sprite.texture
	copy.offset = sprite.offset
	copy.centered = sprite.centered
	copy.flip_h = sprite.flip_h
	copy.material = sprite.material
	copy.modulate = sprite.modulate
	copy.self_modulate = sprite.self_modulate
	copy.global_transform = sprite.global_transform
	copy.show()
