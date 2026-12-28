extends RefCounted
## A small gate on actual material conversions. Ordinary Ice projectiles
## still land and deal their damage, regardless of an active field.
const GROUP := &"pair_supercooled"


static func holds(node: Node, at: Vector3) -> bool:
	if not is_instance_valid(node) or not node.is_inside_tree() or not node.get_tree().has_group(GROUP):
		return false
	for c: Node in node.get_tree().get_nodes_in_group(GROUP):
		if c.court.is_ancestor_of(node) and c.holds_water(at):
			return true
	return false
