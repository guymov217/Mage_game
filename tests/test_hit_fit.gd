extends Node
## A man's shins and a creature's colliders are kept to the body they are drawn as (user, #444: "do for every character the check you do for the giant: that the hits on the enemies match where
## they are drawn"; the audit is tests/test_hit_match.gd). A man's shins are drawn slimmer than the blocks they are made of (FineBody.fit_man: a calf a hand narrower than its box on screen, the
## foot kept at the block's size), a creature's hull stands out of its sculpt (FineBody.fit_beast, VoxelPart.fit_mask: a third of the blows on a boar struck where nothing was drawn). Here the two
## fits themselves, on one man and one boar made with them and one made without (FineBody.fit_on): the colliders, a line beside the drawn calf, an arrow beside it.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _setup() -> Match:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 3, "decrees": [], "hazards": []})
	m.me.f.teleport(Vector3(0, 0.1, -40.0))
	m.me.drive = func(_e): return {}
	return m

func _man(m: Match, who: String, x: float):
	var spec = m.enemy_spec({"e": who}, 0, 1)
	spec.pos = Vector3(x, 0.1, 6)
	spec.yaw = PI
	var e = m.spawn_fighter(spec)
	e.erase("bot")
	e.drive = func(_e): return {}
	return e

func _part(c, name: String) -> VoxelPart:
	for p in c.parts:
		if p is VoxelPart and String(p.part_name) == name:
			return p
	return null

## What the part's colliders hold, in m3 (its box whole, or the boxes it is cut into).
func _volume(p: VoxelPart) -> float:
	if not p.split:
		return p.half_ext.x * p.half_ext.y * p.half_ext.z * 8.0
	var v := 0.0
	for cs in p.boxes:
		var s: Vector3 = ((cs as CollisionShape3D).shape as BoxShape3D).size
		v += s.x * s.y * s.z
	return v

## A place in a fitted part (own frame) inside the box it is made of and outside everything it is drawn with: in the biggest of its slabs (a shin's calf; its foot keeps the block), on the side of
## its line the slab leaves the most room, half way out to the box's face, at the middle of the slab along the other ways. [point, the way a line through it runs (own frame, across the part,
## at right angles to the side), the room there is (m), the middle of the slab].
func _gap(p: VoxelPart) -> Array:
	var ax: int = p._root_axis()[0]
	var big: AABB = p.fit_slabs[0]
	for sl: AABB in p.fit_slabs:
		if sl.size.x * sl.size.y * sl.size.z > big.size.x * big.size.y * big.size.z:
			big = sl
	var lo := big.position
	var hi := big.end
	var best := -1.0
	var at := Vector3.ZERO
	var along := Vector3.ZERO
	for a in 3:
		if a == ax:
			continue
		var b := 3 - ax - a
		for side in [-1.0, 1.0]:
			var room: float = (p.half_ext[a] - hi[a]) if side > 0.0 else (lo[a] + p.half_ext[a])
			if room > best:
				best = room
				at = (lo + hi) * 0.5
				at[a] = (hi[a] + room * 0.5) if side > 0.0 else (lo[a] - room * 0.5)
				along = Vector3.ZERO
				along[b] = 1.0
	return [at, along, best, big.get_center()]

## Whether a line across the part at `l` (own frame), 30 cm either way, strikes the part: the man's other parts are not in its way (his other leg stands a hand off).
func _line_hits(space: PhysicsDirectSpaceState3D, p: VoxelPart, l: Vector3, along: Vector3) -> bool:
	var a: Vector3 = p.global_transform * (l - along * 0.3)
	var b: Vector3 = p.global_transform * (l + along * 0.3)
	var prm := PhysicsRayQueryParameters3D.create(a, b, VoxelPart.LAYER_BODY)
	var skip: Array[RID] = []
	for q in p.fighter.parts:
		if q is VoxelPart and q != p:
			skip.append((q as VoxelPart).get_rid())
	prm.exclude = skip
	var hit := space.intersect_ray(prm)
	return not hit.is_empty() and hit.collider == p

func test_a_mans_shin_is_struck_where_it_is_drawn_not_where_the_block_it_is_made_of_stands() -> void:
	var m := _setup()
	FineBody.fit_on = false
	var plain = _man(m, "recruit", 0.0)
	FineBody.fit_on = true
	var fitted = _man(m, "recruit", 5.0)
	await _steps(150)
	var space: PhysicsDirectSpaceState3D = m.me.f.torso.get_world_3d().direct_space_state
	for side in ["shinL", "shinR"]:
		var a: VoxelPart = _part(plain.f, side)
		var b: VoxelPart = _part(fitted.f, side)
		t.check(a != null and b != null, "%s: both men have it" % side)
		if a == null or b == null:
			continue
		t.check(a.fit_slabs.is_empty() and not a.split, "%s: the man made without the fit has the shin's block whole" % side)
		t.check(not b.fit_slabs.is_empty(), "%s: the man made with it has the shin cut to what he is drawn with (%d slabs)" % [side, b.fit_slabs.size()])
		var vol_a := _volume(a)
		var vol_b := _volume(b)
		t.check(vol_b < 0.75 * vol_a, "%s: the collider holds under three quarters of the block (%.4f of %.4f m3)" % [side, vol_b, vol_a])
		var g := _gap(b)
		t.check(float(g[2]) > 0.02, "%s: the drawn shin leaves more than 2 cm of its block free on a side (%.1f cm)" % [side, float(g[2]) * 100.0])
		var l: Vector3 = g[0]
		var w: Vector3 = b.global_transform * l
		t.check(not b.drawn_at(l), "%s: the place beside the drawn shin is not where it is drawn" % side)
		# a line across the place beside the shin: the man made with the fit is missed, the other is struck (the block stands there)
		t.check(not _line_hits(space, b, l, g[1]), "%s: a line across the place beside the drawn shin misses him (it struck a block of air)" % side)
		t.check(_line_hits(space, a, l, g[1]), "%s: the same line strikes the man made without the fit (the block stands there)" % side)
		# an arrow, a dart: stopped by the drawn shin, not by the air beside it
		t.check(not Social.box_reaches(b, w, 0.0), "%s: an arrow in the place beside the drawn shin is not at him" % side)
		t.check(Social.box_reaches(a, a.global_transform * l, 0.0), "%s: it was, with the block whole" % side)
		# a line through the middle of what is drawn strikes it
		var inside: Vector3 = g[3]
		t.check(_line_hits(space, b, inside, g[1]), "%s: a line through the middle of what is drawn still strikes it" % side)
	# the parts that are drawn as made keep their blocks
	t.check(fitted.f.torso.fit_slabs.is_empty(), "his trunk is drawn as it is made: its block stays")
	m.queue_free()
	await get_tree().process_frame

func test_a_boars_collider_is_kept_to_the_body_its_sculpt_draws() -> void:
	var m := _setup()
	FineBody.fit_on = false
	var plain = m.spawn_beast({"beast": "boar", "team": 2, "pos": Vector3(0, 0.1, 6), "yaw": PI})
	FineBody.fit_on = true
	var fitted = m.spawn_beast({"beast": "boar", "team": 2, "pos": Vector3(6, 0.1, 6), "yaw": PI})
	for e in [plain, fitted]:
		e.erase("bot")
		e.drive = func(_e): return {}
	await _steps(150)
	var a: VoxelPart = plain.f.torso
	var b: VoxelPart = fitted.f.torso
	var da := FineBody.beast_data("boar", String(a.part_name))
	var out_a := FineBody.differ(a, FineBody.mask_of(a, da))
	var out_b := FineBody.differ(b, FineBody.mask_of(b, da))
	t.check(a.fit_mask.is_empty(), "the boar made without the fit has no mask on its trunk")
	t.check(not b.fit_mask.is_empty(), "the boar made with it has its trunk's collider kept to the cells its sculpt draws in")
	t.check(out_a >= 0.1, "without it a tenth or more of the trunk's collider lies where nothing is drawn (%.0f%%)" % (out_a * 100.0))
	t.check(out_b <= 0.02, "with it hardly any does (%.1f%%)" % (out_b * 100.0))
	t.check(_volume(b) < 0.9 * _volume(a), "the trunk's collider holds under nine tenths of what it held (%.3f of %.3f m3)" % [_volume(b), _volume(a)])
	# the place a cell the sculpt does not draw in is not where the trunk is drawn, and the middle of the body is
	var he := b.half_ext
	var undrawn := Vector3.ZERO
	var found := false
	var k := he * 2.0 / Vector3(b.dims)
	for z in b.dims.z:
		for y in b.dims.y:
			for x in b.dims.x:
				if not found and b.fit_mask[x + b.dims.x * (y + b.dims.y * z)] == 0:
					undrawn = (Vector3(x + 0.5, y + 0.5, z + 0.5) * k) - he
					found = true
	t.check(found and not b.drawn_at(undrawn), "a place in a cell its sculpt draws nothing in is not where it is drawn")
	t.check(b.drawn_at(Vector3.ZERO), "the middle of its trunk is")
	m.queue_free()
	await get_tree().process_frame
