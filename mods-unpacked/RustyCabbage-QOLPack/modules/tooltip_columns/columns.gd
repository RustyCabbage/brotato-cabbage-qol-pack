extends Reference

# Two-column layout of a description's effect lines (tooltip_columns).
#
# Blocks: each line starts a block, except an indented line with no game
# effect (stat_synergy, fossil_synergy, candy_bag_stats and the like put
# those right under their stat line), which joins the block above it so a
# column never parts it from its line. A block goes into the columns when it
# starts with a game effect line (EffectLine.effect set; lines a mutation
# removed included) and each of its shown lines fits half the panel without
# wrapping. Everything else stays in the effects box, full width.
#
# Width: the half a line must fit is (limit - gap) / 2, the limit being the
# pop-up's room: in the solo shop, the Details panel beside the side column
# (solo_shop_layout widens the panel that far anyway when the text is
# tall); elsewhere at most WIDEN times the game's effects box width. The columns
# box asks for twice the widest moved line plus the gap, so the panel grows
# only as far as those lines need.
#
# Columns are used only with MIN_LINES shown lines or more to move. The left
# column takes blocks until it holds half the rows (the extra row of an odd
# count), the right one the rest.

const MOVE := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/move_node.gd")
const FIT := preload("res://mods-unpacked/RustyCabbage-QOLPack/shared/popup_fit.gd")
const BOX_NAME := "QolTwoColumns"
const MIN_LINES := 10
const WIDEN := 2.0
const GAP := 12.0
# Room a label needs past its measured text, so it does not wrap at the edge.
const SLACK := 3.0
# The effects box's width in the game's item pop-up scene.
const SCENE_WIDTH := 321.0
# Room kept for the description's scroll bar.
const SCROLL_BAR := 12.0
# Meta on the effects box: why the last arrange made no columns, or the
# columns it made (smoke checks read it).
const REASON_META := "tcl_reason"
# Meta on the effects box: the room the last arrange was given (smoke checks).
const ROOM_META := "tcl_room"
const IMG_PATTERN := "\\[img(?:=(\\d+)x\\d+)?\\][^\\[]*\\[/img\\]"
const TAG_PATTERN := "\\[[^\\]]*\\]"


# The widest the effects box may get inside its pop-up.
static func room_for(popup: Control, effects: Control) -> float:
	var effects_w: float = effects.rect_size.x
	# A pop-up held over a panel (solo_shop_layout's Details): the room it
	# registered with shared/popup_fit.gd, beside its side column.
	var held_room: float = FIT.qpf_room(popup)
	var held_panel = popup.get("_panel")
	if held_room >= 0.0 and held_panel is Control:
		return max(0.0, held_room - panel_chrome(held_panel))
	if popup.has_method("_get_parent_rect"):
		var parent_rect: Rect2 = popup._get_parent_rect()
		var panel = popup.get("_panel")
		if panel is Control:
			return clamp(parent_rect.size.x - side_width(popup) - panel_chrome(panel), 0.0, SCENE_WIDTH * WIDEN)
		return clamp(parent_rect.size.x - (popup.rect_size.x - effects_w), 0.0, SCENE_WIDTH * WIDEN)
	return SCENE_WIDTH * WIDEN


# The pop-up's side column (set bonus, tags, last-wave box) with the
# separation before it, counting only boxes that show something, as
# solo_shop_layout does.
static func side_width(popup: Control) -> float:
	var synergy = popup.get("_synergy_container")
	var side = synergy.get_parent() if synergy is Node else null
	if not side is Control or not side.visible:
		return 0.0
	var width := 0.0
	for child in side.get_children():
		if child is Control and child.visible and child.get_combined_minimum_size().y > 4.0:
			width = max(width, child.get_combined_minimum_size().x)
	return width + popup.get_constant("separation") if width > 0.0 else 0.0


# The item panel's width around its effects box: the panel's stylebox, its
# MarginContainer's margins and a scroll bar. Taken from the nodes, not from
# their sizes, which can still be the last item's when a new one is set.
static func panel_chrome(panel: Control) -> float:
	var width := SCROLL_BAR
	var style: StyleBox = panel.get_stylebox("panel")
	if style != null:
		width += style.get_minimum_size().x
	var margin = panel.get_node_or_null("MarginContainer")
	if margin is MarginContainer:
		width += margin.get_constant("margin_left") + margin.get_constant("margin_right")
	return width


# Moves the short lines into a new columns box in effects and returns it, or
# returns null and leaves the lines as they are.
static func arrange(effects: Control, room: float) -> Control:
	var limit: float = room
	var half: float = (limit - GAP) / 2.0
	effects.set_meta(REASON_META, "no room (%.0f)" % room)
	effects.set_meta(ROOM_META, room)
	if half <= 0.0:
		return null
	var img := RegEx.new()
	img.compile(IMG_PATTERN)
	var tag := RegEx.new()
	tag.compile(TAG_PATTERN)
	var children := live_children(effects)
	var blocks := blocks_of(children)
	var widest := 0.0
	var moved_lines := 0
	var moved_blocks := []
	for block in blocks:
		var rows := 0
		var shown := 0
		var block_widest := 0.0
		for line in block[1]:
			if not line is Control or not line.visible:
				continue
			var width := line_width(line, img, tag)
			block_widest = max(block_widest, width)
			rows += (line.text_descr.bbcode_text.count("\n") + 1 if line.get("text_descr") is RichTextLabel else 1)
			shown += 1
		block[3] = rows
		if block[2] and shown > 0 and block_widest <= half:
			moved_blocks.append(block)
			moved_lines += shown
			widest = max(widest, block_widest)
	var too_wide := 0
	var widest_all := 0.0
	var wide_names := []
	for block in blocks:
		for line in block[1]:
			if line is Control and line.visible:
				var w := line_width(line, img, tag)
				widest_all = max(widest_all, w if w < INF else 0.0)
				if w > half:
					too_wide += 1
					var label = line.get("text_descr")
					var plain: String = tag.sub(label.bbcode_text, "", true) if label is RichTextLabel else "?"
					wide_names.append("%s=%.0f" % [plain.left(24), w])
	effects.set_meta(
		REASON_META,
		(
			"%d short lines in %d blocks of %d, %d lines over half %.0f (room %.0f, widest %.0f): %s"
			% [moved_lines, moved_blocks.size(), blocks.size(), too_wide, half, room, widest_all, str(wide_names)]
		)
	)
	if moved_lines < MIN_LINES or moved_blocks.size() < 2:
		return null
	var left_count := split_at(moved_blocks)
	# The last full-width line before the last moved one: the columns go
	# right after it (the box's index counts the old item's lines, which the
	# game frees at the end of the frame, so it is taken from a live node).
	var last_moved: int = moved_blocks[-1][0]
	var anchor: Node = null
	for i in range(last_moved):
		if not _in_blocks(children[i], moved_blocks):
			anchor = children[i]
	var box := HBoxContainer.new()
	box.name = BOX_NAME
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_constant_override("separation", int(GAP))
	box.rect_min_size.x = ceil(widest * 2.0 + GAP)
	var columns := []
	for _c in range(2):
		var column := VBoxContainer.new()
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_constant_override("separation", effects.get_constant("separation"))
		box.add_child(column)
		columns.append(column)
	for b in moved_blocks.size():
		var column: Control = columns[0] if b < left_count else columns[1]
		for line in moved_blocks[b][1]:
			MOVE.qmn_move(line, column)
	effects.add_child(box)
	if anchor != null:
		effects.move_child(box, anchor.get_index() + 1)
	else:
		# Before every live line that stayed (they all came after).
		for child in effects.get_children():
			if child != box and not child.is_queued_for_deletion():
				effects.move_child(box, child.get_index())
				break
	return box


# The effects box's children that stay (the old item's lines wait to be
# freed until the frame ends).
static func live_children(effects: Control) -> Array:
	var children := []
	for child in effects.get_children():
		if not child.is_queued_for_deletion():
			children.append(child)
	return children


# Each block: [first child index, lines, movable, rows]. An indented line
# joins the block above it; a block is movable when it starts with a game
# effect line.
static func blocks_of(children: Array) -> Array:
	var blocks := []
	for i in children.size():
		var line = children[i]
		if is_indented(line) and not blocks.empty():
			blocks[-1][1].append(line)
		else:
			blocks.append([i, [line], line is EffectLine and line.effect != null, 0])
	return blocks


# The lines arrange counts against MIN_LINES, before any is measured: the
# shown lines of movable blocks, indented lines included. arrange moves only
# those of them that fit half the room, so it never makes columns when this
# is false.
static func could_arrange(effects: Control) -> bool:
	var lines := 0
	var movable := 0
	for block in blocks_of(live_children(effects)):
		if not block[2]:
			continue
		var shown := 0
		for line in block[1]:
			if line is Control and line.visible:
				shown += 1
		if shown > 0:
			lines += shown
			movable += 1
	return lines >= MIN_LINES and movable >= 2


# How many blocks go in the left column: the split whose taller column has
# the fewest rows, the left one taking the extra row.
static func split_at(blocks: Array) -> int:
	var total := 0
	for block in blocks:
		total += block[3]
	var best := 1
	var best_rows := INF
	var left := 0
	for k in range(1, blocks.size()):
		left += blocks[k - 1][3]
		var taller: float = max(left, total - left)
		if taller < best_rows or (taller == best_rows and left >= total - left):
			best_rows = taller
			best = k
	return best


static func _in_blocks(node: Node, blocks: Array) -> bool:
	for block in blocks:
		if node in block[1]:
			return true
	return false


# A line another fix placed under a stat line (left margin, no game effect).
static func is_indented(line: Node) -> bool:
	if not line is EffectLine or line.effect != null:
		return false
	return line.get_constant("margin_left") > 0


# The width a line takes unwrapped, icon and margins included; INF when it
# cannot be measured.
static func line_width(line: Control, img: RegEx, tag: RegEx) -> float:
	var label = line.get("text_descr")
	if not label is RichTextLabel:
		return INF
	var font: Font = label.get_font("normal_font")
	if font == null:
		return INF
	var text_width := 0.0
	for part in label.bbcode_text.split("\n"):
		text_width = max(text_width, text_part_width(part, font, img, tag))
	var width: float = text_width + SLACK
	width += line.get_constant("margin_left") + line.get_constant("margin_right")
	var icon = line.get("effect_icon")
	if icon is Control and icon.visible:
		width += icon.rect_min_size.x
		var row = icon.get_parent()
		if row is Container:
			width += row.get_constant("separation")
	return width


static func text_part_width(part: String, font: Font, img: RegEx, tag: RegEx) -> float:
	var width := 0.0
	for found in img.search_all(part):
		var size: String = found.get_string(1)
		width += float(size) if size != "" else font.get_height()
	var plain: String = tag.sub(img.sub(part, "", true), "", true)
	return width + font.get_string_size(plain).x
