extends Reference

# Moves a game node to another parent in the same scene. Godot clears the
# owner of every node in the moved branch whose owner is outside the branch;
# without it the scene's unique names (%Name) no longer find those nodes. The
# owners are put back after the move. index -1 adds the node last.
# Returns false when the node or the new parent is missing.


static func qmn_move(node: Node, parent: Node, index: int = -1) -> bool:
	if node == null or parent == null or not is_instance_valid(node) or not is_instance_valid(parent):
		return false
	var owners := []
	_qmn_collect(node, node, owners)
	var old_parent: Node = node.get_parent()
	if old_parent != null:
		old_parent.remove_child(node)
	parent.add_child(node)
	if index >= 0:
		parent.move_child(node, index)
	for pair in owners:
		var moved: Node = pair[0]
		var node_owner = pair[1]
		if not is_instance_valid(moved) or not is_instance_valid(node_owner) or moved.owner == node_owner:
			continue
		# A node moved out of its owner's branch (a list taken out of the
		# scene it came with) keeps no owner; its scene reaches it by variable.
		if node_owner.is_a_parent_of(moved):
			moved.owner = node_owner
	return true


# Nodes in the branch whose owner sits outside it, as [node, owner].
static func _qmn_collect(branch: Node, node: Node, owners: Array) -> void:
	var node_owner: Node = node.owner
	if node_owner != null and node_owner != branch and not branch.is_a_parent_of(node_owner):
		owners.append([node, node_owner])
	for child in node.get_children():
		_qmn_collect(branch, child, owners)
