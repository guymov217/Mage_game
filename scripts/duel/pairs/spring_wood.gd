extends RefCounted
## Live growth only. The graph and the stand keep their own clock, owner,
## wall slot and end conditions. A breeze never creates a new field.
const Graph := preload("res://scripts/duel/pairs/growth.gd")
const Timber := preload("res://scripts/duel/pairs/grove_wood.gd")
const UP := Vector3.UP
var spent := {}
var firebreaks := []


func scorch(at: Vector3, r: float) -> void:
	for row: Dictionary in firebreaks:
		if (row.at as Vector3).distance_squared_to(at) < 0.25:
			row.r = maxf(float(row.r), r + 0.23)
			return
	if firebreaks.size() < 32:
		firebreaks.append({"at":at, "r":r + 0.23})


func _open(c: Node, at: Vector3, width: float) -> bool:
	for row: Dictionary in firebreaks:
		if (row.at as Vector3).distance_to(at) < float(row.r):
			return false
	return c.over_plant(at, width)


func _canopy(c: Node, forest: Node, share: float) -> void:
	var stand: Timber = forest.stand
	if stand == null or stand.cover == null or stand.cover.done or forest.age >= stand.expires:
		return
	for tree: Dictionary in stand.trees:
		if not is_instance_valid(tree.body) or tree.body.broken or tree.has("spring_k") or float(tree.burn) > 0.0:
			continue
		var body: Breakable = tree.body
		if body.hp >= body.hp_max or spent.has(body.get_instance_id()):
			continue
		if is_instance_valid(Matter.current) and Matter.current.prop_state(body).burning:
			continue
		if _open(c, tree.at, float(tree.width)):
			body.hp = minf(body.hp_max, body.hp + body.hp_max * share)
			spent[body.get_instance_id()] = true
			c.greened(tree.at, "mended")
	for stump: Dictionary in stand.stumps.duplicate():
		if not _open(c, stump.at, float(stump.width)):
			continue
		# Free space is tested both by seed() and by the stand when the
		# trunk actually emerges, so it cannot cage someone in the gap.
		var before := stand.trees.size()
		stand.seed(stump.at, float(stump.width) / float(stand.cfg.width_m))
		if stand.trees.size() == before:
			continue
		stand.trees.back()["spring_k"] = share
		stand.stumps.erase(stump)
		c.greened(stump.at, "resown")


func _roots(c: Node, forest: Node, g: Graph, share: float) -> void:
	if forest.spec.subject == "nature" and forest.spec.payload == "":
		if forest.state == "dead":
			return
	elif forest.spec.subject == "fire" or forest.spec.payload == "fire":
		if forest._withered:
			return
	var id := g.get_instance_id()
	var repaired := {}
	for i in g.pos.size():
		if g.state[i] != Graph.CHAR and g.state[i] != Graph.GONE:
			continue
		var key := Vector2i(int(forest.cast_id), i)
		if spent.has(key) or not _open(c, g.pos[i], 0.2):
			continue
		# A fallen trunk has already been replaced with a physical log.
		# Never rebuild a cosmetic collider in its old position.
		if forest.spec.subject == "fire" or forest.spec.payload == "fire":
			var fallen := false
			for post: Dictionary in forest.posts:
				if not post.up and (post.nodes as PackedInt32Array).has(i):
					fallen = true
					break
			if fallen:
				continue
		if g.state[i] == Graph.GONE:
			g.cut_n = maxi(0, g.cut_n - 1)
		g.state[i] = Graph.GREEN
		g.lit_at[i] = -1.0
		g.girth[i] = maxf(0.024, float(g.girth[i]) * sqrt(share))
		g.changed[i] = g.age
		g.born[i] = g.age
		repaired[i] = true
		spent[key] = true
		if not spent.has(id) or float(c.age) > float(spent[id]) + 0.14:
			spent[id] = c.age
			c.greened(g.pos[i], "regrown")
	if repaired.is_empty():
		return
	# Only original parent edges. Unrelated shoots close together
	# cannot gain a shortcut for spreading flame.
	for i in g.parent.size():
		var parent := g.parent[i]
		if parent < 0 or not (repaired.has(i) or repaired.has(parent)):
			continue
		if g.state[i] == Graph.GREEN and g.state[parent] == Graph.GREEN:
			g.join(i, parent)


func pass_over(c: Node) -> void:
	var share := Tuning.f("combo.air_life.regrow_frac")
	for forest: Node in c.home._alive():
		if forest == c or forest.retired:
			continue
		if forest.spec.subject == "nature" and forest.spec.payload == "water":
			_canopy(c, forest, share)
		else:
			var g: Graph = forest.burning_roots()
			if is_instance_valid(g):
				_roots(c, forest, g, share)
