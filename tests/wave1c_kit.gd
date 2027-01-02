extends RefCounted
## Things to cut, saw and stop: a prop the yard itself builds, set where the test wants it.


## The first whole prop of the yard (not masonry, made of pieces) at least `tall` metres high, moved to `at`.
static func tall_thing(court: Node, at: Vector3, tall := 1.0, kind := "") -> Breakable:
	const Held := preload("res://scripts/duel/pairs/held_cut.gd")
	var best: Breakable = null
	var high = INF
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.broken or not court.is_ancestor_of(b) or not Held.can(b) or (kind != "" and b.kind != kind):
			continue
		var a = Held.box(b)
		if a.size.y >= tall and a.size.y < high and maxf(a.size.x, a.size.z) < 2.4:
			best = b
			high = a.size.y
	if best != null:
		best.global_position = at
		best.reset_physics_interpolation()
	return best


static func names(court: Node) -> String:
	const Held := preload("res://scripts/duel/pairs/held_cut.gd")
	var out = []
	for b: Breakable in Breakable.all:
		if is_instance_valid(b) and not b.masonry and court.is_ancestor_of(b):
			out.append("%s/%s/%.1f%s" % [b.model, b.kind, Held.box(b).size.y if b.has_chunk_model else 0.0, "" if Held.can(b) else "-"])
	return " ".join(out)
