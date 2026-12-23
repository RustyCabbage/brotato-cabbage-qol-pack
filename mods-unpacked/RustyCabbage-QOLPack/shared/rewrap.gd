extends Reference

# Lays out a text block now, ahead of the deferred container sort, so its
# height can be asked for at its current width.


# Sorts a container, then the containers inside it, as the deferred sort
# would. Lines queued for deletion are still children until the frame ends;
# they are hidden so they take no room.
static func qrw_sort(node: Node) -> void:
	for child in node.get_children():
		if child is CanvasItem and child.is_queued_for_deletion() and child.visible:
			child.hide()
	if node is Container and node.has_method("_sort_children"):
		node.call("_sort_children")
	for child in node.get_children():
		if child is Control and child.visible and not child is ScrollBar:
			qrw_sort(child)


# Wraps each shown label of the text at its current width (after qrw_sort
# every shown label has its width; an empty one may have none).
static func qrw_rewrap(node: Node) -> void:
	for child in node.get_children():
		if child is Control and not child.visible:
			continue
		if child is RichTextLabel and child.rect_size.x > 1.0:
			child.get_content_height()
		if child.get_child_count() > 0:
			qrw_rewrap(child)
