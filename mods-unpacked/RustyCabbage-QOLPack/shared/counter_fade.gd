extends Reference

# Counter fade, part of wave_counters with no switch of its own: a HUD
# counter panel (damage, healing, materials) and wave_damage_bonus's box
# beside the life bar turn translucent while a living
# player stands in that HUD corner (the corner's container: life bar and
# every counter panel) or close to it, and back to full opacity once they
# move away. The panels of one corner test the same
# area, so they fade together. They call wcf_alpha every frame; a node that
# is not a child of the corner's container passes the container as corner.

# Opacity while a player is near, and how far around the panel counts as near
# (px, screen space).
const WCF_FADED := 0.3
const WCF_MARGIN := 60.0
# Opacity change per second.
const WCF_SPEED := 4.0


# True when a living player's screen position is inside the corner's rect
# (the panel's container) grown by WCF_MARGIN. The HUD layer has no offset or
# scale, so its rects are in the same screen space as the players.
static func wcf_player_near(panel: Control, corner: Control = null) -> bool:
	if not panel.is_visible_in_tree():
		return false
	var scene = panel.get_tree().current_scene
	var players = scene.get("_players") if scene != null else null
	if not players is Array:
		return false
	# The end-of-wave screen (solo_wave_layout keeps the HUD panels on it): the
	# player stands still there, so no fade.
	var upgrades = scene.get("_upgrades_ui")
	if upgrades is CanvasItem and upgrades.visible:
		return false
	if corner == null and panel.get_parent() is Control:
		corner = panel.get_parent()
	var rect: Rect2 = corner.get_global_rect() if corner != null else panel.get_global_rect()
	var area := rect.grow(WCF_MARGIN)
	for player in players:
		if not is_instance_valid(player) or not player is Node2D or player.get("dead") == true:
			continue
		if area.has_point(player.get_global_transform_with_canvas().origin):
			return true
	return false


# The panel's next opacity, moving from `current` towards faded or full.
static func wcf_alpha(panel: Control, current: float, delta: float, corner: Control = null) -> float:
	var target := WCF_FADED if wcf_player_near(panel, corner) else 1.0
	return move_toward(current, target, WCF_SPEED * delta)
