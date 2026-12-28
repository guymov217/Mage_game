extends RefCounted
## The common query is cheap when no salt exists. A cast must belong to
## this courtyard, on this floor. No singleton can leak into a later round.
const GROUP := &"pair_salt_crust"


static func here(node: Node, point: Vector3) -> bool:
	if not is_instance_valid(node) or not node.is_inside_tree() or not node.get_tree().has_group(GROUP):
		return false
	for c: Node in node.get_tree().get_nodes_in_group(GROUP):
		if c.court.is_ancestor_of(node) and c.salted(point):
			return true
	return false


static func boots(node: Node, f: Variant) -> bool:
	if not is_instance_valid(node) or not node.is_inside_tree() or not node.get_tree().has_group(GROUP):
		return false
	for c: Node in node.get_tree().get_nodes_in_group(GROUP):
		if c.court.is_ancestor_of(node) and c.dry_steps(f):
			return true
	return false


static func fresh(node: Node, point: Vector3, r: float) -> void:
	if not node.is_inside_tree() or not node.get_tree().has_group(GROUP):
		return
	for c: Node in node.get_tree().get_nodes_in_group(GROUP):
		if c.court.is_ancestor_of(node):
			c.wash(point, r)
