extends Reference

# Keeps a HUD corner's counter panels (damage, healing, materials) on screen.
# The panels sit in the corner's LifeContainer beside the game's own bars and
# add a row per source, so a long run could push the last rows off the
# screen (1 or 2 players, top corners only) or into the panels of the corner
# below (3 or 4 players: a top corner's lists hang down, a bottom corner's
# stack up, so each corner keeps to its half of the screen). The room left
# beside the game's bars is shared out in lines: a panel that needs less
# than an equal share keeps every row, the rest is split between the others.
# A panel given fewer lines than it has sources shows its first rows and a
# last line "+N more". A panel takes part when it has a qhf_want member (its
# source count at its last refresh, or the lines it may show at most) and the
# methods qhf_line() (height of one row, separation included) and
# qhf_overhead() (height of the rest of the panel: total line, separation).

# Pixels kept free at the bottom of the screen, or on each side of the
# half-way line with 3 or 4 players.
const QHF_MARGIN := 8.0
# The screen height the pack's fixed page sizes were set for.
const QHF_BASE_HEIGHT := 1080.0
# Any count at or above this means no limit.
const QHF_NO_LIMIT := 1000000


# Lines (rows, "+N more" included) the panel may show now. half: 3 or 4
# players, so the corner ends at the half-way line of the screen; a bottom
# corner (its container set to SIZE_SHRINK_END by the game) measures up from
# its container's bottom edge.
static func qhf_cap(panel: Control, half := false) -> int:
	var room: Array = _qhf_room(panel, half)
	if room.empty():
		return QHF_NO_LIMIT
	return qhf_share(room[0], room[1], panel)


# True when the panels of the panel's corner want more lines than fit, so
# one of them ends in "+N more" (lifesteal_sources then folds its smaller
# Life Steal rows into one, heal_panel.gd).
static func qhf_overflow(panel: Control, half := false) -> bool:
	var room: Array = _qhf_room(panel, half)
	if room.empty():
		return false
	var need := 0.0
	for p in room[1]:
		need += int(p.qhf_want) * max(1.0, p.qhf_line())
	return need > max(0.0, room[0])


# [room in pixels left for the corner's panels' rows, the panels], or []
# when the panel is not in a corner (or not shown).
static func _qhf_room(panel: Control, half: bool) -> Array:
	if panel == null or not panel.is_inside_tree():
		return []
	var container = panel.get_parent()
	if not container is Control:
		return []
	var screen_h: float = panel.get_viewport_rect().size.y
	var to_canvas: Transform2D = container.get_global_transform_with_canvas()
	# Room from the container's fixed edge to the limit, before its children.
	var span: float = screen_h - QHF_MARGIN - to_canvas.origin.y
	if half and container.size_flags_vertical == Control.SIZE_SHRINK_END:
		var bottom: float = to_canvas.xform(Vector2(0.0, container.rect_size.y)).y
		span = bottom - (screen_h / 2.0 + QHF_MARGIN)
	elif half:
		span = screen_h / 2.0 - QHF_MARGIN - to_canvas.origin.y
	var sep := 0.0
	if container is BoxContainer:
		sep = float(container.get_constant("separation"))
	var fixed := 0.0
	var shown := 0
	var panels := []
	for child in container.get_children():
		if not child is Control or not child.visible:
			continue
		shown += 1
		if child.get("qhf_want") != null and child.has_method("qhf_line"):
			panels.append(child)
			fixed += child.qhf_overhead()
		else:
			fixed += child.rect_size.y
	fixed += sep * max(0, shown - 1)
	if not panel in panels:
		return []
	return [span - fixed, panels]


# Height for a scrolling page whose top sits at a fixed distance from the
# top of the screen: the height it has on a 1080 px high screen plus what the
# viewport has beyond that (a 4:3 or 16:10 window gives a taller viewport,
# the game's stretch keeps 1920 wide), at least half of it. Used by the Wave
# and Run lists (wave_breakdown_tab) and solo_wave_layout's side panel.
static func qhf_page_height(node: Node, height_at_1080: float) -> float:
	var screen_h := 1080.0
	if node != null and node.is_inside_tree():
		screen_h = node.get_viewport().get_visible_rect().size.y
	return max(height_at_1080 / 2.0, height_at_1080 + screen_h - QHF_BASE_HEIGHT)


# Shares room (pixels) between panels, smallest need first: each gets its
# need or an equal share of what is left, whichever is less. Returns the
# lines given to panel, at least 1.
static func qhf_share(room: float, panels: Array, panel: Object) -> int:
	var needs := []
	for p in panels:
		var line: float = max(1.0, p.qhf_line())
		needs.append([int(p.qhf_want) * line, line, p])
	needs.sort_custom(QhfByNeed, "less")
	var left: float = max(0.0, room)
	var count: int = needs.size()
	for entry in needs:
		var give: float = min(entry[0], left / count)
		left -= give
		count -= 1
		if entry[2] == panel:
			return int(max(1, floor((give + 0.5) / entry[1])))
	return QHF_NO_LIMIT


class QhfByNeed:
	static func less(a: Array, b: Array) -> bool:
		return a[0] < b[0]
