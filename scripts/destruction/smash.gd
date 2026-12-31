extends RefCounted
## How things break here (docs/tech/destruction.md section 22). One language for every Breakable, driven by its
## material, the blow and its size:
##   - the break reads the blow. It starts at the true contact, the cracks run from there (the small matter along them
##     leaves later the further off it is), and the pieces go the way the blow went;
##   - three strengths. WEAK: it stands with a scar, it shudders and what is on it hops. MIDDLE (just enough to break it):
##     it cracks across its grain, sags and folds, a leg or a shelf gives way. STRONG: the blow goes through it;
##   - three sizes of matter. A few big uneven bodies, welded from the pieces its model was made in (so nothing appears and
##     nothing is lost: same matter, same mass, the fresh inside showing at the break); a few small whole things, bodies too
##     (smash_loose.gd: books, boards, stones, what stood on it), one of which comes down last; splinters, shards, chips and
##     pages (smash_matter.gd: drawn only, too small to be an object); a little low dust;
##   - its sound in the same order: the crack, the body, the small stuff, a breath, the last clink.
## What the fight feels does not change: hit points, when it goes and what stops blocking are Breakable's, before this is
## called. The bodies are the prop's own pieces under the same caps (Debris), thrown from the same blow, no faster than
## they ever were, by a generator seeded with the prop's number: every peer breaks it the same way.
enum { WEAK, MIDDLE, STRONG }
const SmashMatter := preload("res://scripts/destruction/smash_matter.gd")
const Loose := preload("res://scripts/destruction/smash_loose.gd")
const Ground := preload("res://scripts/destruction/smash_ground.gd")
const Shiver := preload("res://scripts/destruction/smash_shiver.gd")
## Per material: how it goes ("grain": boards and staves, "block": a wedge shears off, "brittle": a star, then a rain), the
## shapes of its small matter [shape, share], its colours (outside, fresh inside), and the speed its crack runs (m/s).
const WAYS := {
	"wood": {"way": "grain", "bits": [["splinter", 0.72], ["chip", 0.28]], "out": Color(0.30, 0.18, 0.10), "in": Color(0.85, 0.58, 0.32), "crack": 16.0},
	"straw": {"way": "grain", "bits": [["splinter", 1.0]], "out": Color(0.72, 0.58, 0.25), "in": Color(0.9, 0.78, 0.42), "crack": 14.0},
	"stone": {"way": "block", "bits": [["chip", 1.0]], "out": Color(0.42, 0.41, 0.42), "in": Color(0.66, 0.64, 0.60), "crack": 30.0},
	"marble": {"way": "block", "bits": [["chip", 1.0]], "out": Color(0.68, 0.66, 0.62), "in": Color(0.90, 0.88, 0.83), "crack": 30.0},
	"slate": {"way": "block", "bits": [["chip", 0.5], ["shard", 0.5]], "out": Color(0.25, 0.26, 0.30), "in": Color(0.42, 0.43, 0.48), "crack": 30.0},
	"earth": {"way": "block", "bits": [["chip", 1.0]], "out": Color(0.28, 0.21, 0.14), "in": Color(0.40, 0.30, 0.20), "crack": 30.0},
	"plaster": {"way": "block", "bits": [["chip", 1.0]], "out": Color(0.80, 0.78, 0.73), "in": Color(0.93, 0.92, 0.88), "crack": 30.0},
	"clay": {"way": "brittle", "bits": [["sherd", 0.8], ["chip", 0.2]], "out": Color(0.58, 0.30, 0.18), "in": Color(0.80, 0.52, 0.36), "crack": 22.0},
	"glass": {"way": "brittle", "bits": [["shard", 0.6], ["sliver", 0.4]], "out": Color(0.62, 0.78, 0.78), "in": Color(0.86, 0.95, 0.93), "crack": 34.0},
	"ice": {"way": "brittle", "bits": [["shard", 0.6], ["chip", 0.4]], "out": Color(0.62, 0.80, 0.92), "in": Color(0.88, 0.96, 1.0), "crack": 30.0},
	"iron": {"way": "block", "bits": [["sliver", 1.0]], "out": Color(0.15, 0.15, 0.17), "in": Color(0.45, 0.45, 0.48), "crack": 40.0},
	"bronze": {"way": "block", "bits": [["sliver", 1.0]], "out": Color(0.42, 0.30, 0.14), "in": Color(0.78, 0.60, 0.30), "crack": 40.0},
}

## How much of what the blow met rains, of clay and glass, of a small thing of boards, of a wall's wedge.
const RAIN := {"brittle": 0.65, "grain": 0.55, "block": 0.7}

static var _recent: Array = []   # when the last ones broke (msec, wall clock): crowding thins the looks and the noise
static var _went: Array = []     # the physics steps of the breaks of the last second
static var _beat_at := -9999
static var beats := 0            # (tests)
static var _colours := {}        # "model:piece" -> the colours it is drawn in
static var last := {}            # the last one that broke: {klass, at, groups, seams} (tests, films)


# ------------------------------------------------------------------------------------------------ reading the blow

## How strong a blow that broke it was: a great one goes through anything, and a light one through a thing far weaker.
static func klass_of(b: Breakable, J: float) -> int:
	return STRONG if J >= Tuning.f("smash.through_J") or J * J * Breakable.DAMAGE_K >= b.hp_max * Tuning.f("smash.through_share") else MIDDLE


## Where the blow truly met it. A blow given at its foot or its middle (a blast's, a fire's) is moved to the face it came
## in by; one on its surface stays where it was.
static func contact(b: Breakable, at: Vector3, dir: Vector3, box: AABB) -> Vector3:
	if box.size == Vector3.ZERO:
		return at
	var p := b.to_local(at)
	var inner := box.grow(-minf(0.12, box.size[box.size.min_axis_index()] * 0.3))
	if box.grow(0.05).has_point(p) and not inner.has_point(p) and p.y > box.position.y + 0.04:
		return at
	var d := (b.global_basis.inverse() * dir).normalized()
	p = p.clamp(box.position, box.end)
	if p.y < box.position.y + 0.04:
		p.y = box.position.y + box.size.y * 0.5
	if d.length() < 0.5:
		return b.to_global(p)
	var far := box.size.length()
	var hit: Variant = box.intersects_segment(p - d * far, p + d * far)
	return b.to_global(hit) if hit is Vector3 else b.to_global(p)


static func _box_of(b: Breakable) -> AABB:
	var box := AABB()
	var first := true
	for c: Dictionary in b._chunks:
		if is_instance_valid(c.node):
			var a: AABB = (c.node as MeshInstance3D).mesh.get_aabb()
			box = a if first else box.merge(a)
			first = false
	if first and is_instance_valid(b.whole_shape) and b.whole_shape.shape != null:
		box = b.whole_shape.transform * b.whole_shape.shape.get_debug_mesh().get_aabb()
	return box


static func _calm() -> bool:
	var m := DuelMatch.current
	if is_instance_valid(m) and is_instance_valid(m.court) and m.court.prefers_reduced_motion():
		return true
	return is_instance_valid(VfxDirector.current) and VfxDirector.current.feel.reduce_motion


## How much is made of this one: 1 alone, less when many go at once.
static func _crowd(add := true) -> float:
	var now := Time.get_ticks_msec()
	_recent = _recent.filter(func(t): return now - int(t) < 1000)
	var k := 1.0 / (1.0 + 0.3 * _recent.size())
	if add:
		_recent.append(now)
	return k


# ------------------------------------------------------------------------------------------------ it stands

## A blow it stood: a scar, a shudder, what is on it hops.
static func stood(b: Breakable, at: Vector3, J: float, dir: Vector3) -> void:
	var m := SmashMatter.of(b)
	if m == null or J < Breakable.J_MIN:
		return
	var box := _box_of(b)
	var from := contact(b, at, dir, box)
	var k := clampf(J / 40.0, 0.25, 1.0) * (0.4 if _calm() else 1.0) * _crowd(false)
	var rng := _rng(b, 71)
	var ground := _ground(b, from, dir, box)
	_shed(b, m, from, dir, J, ground, rng, true)
	_fan(b, m, from, dir, [], int(Tuning.arr("smash.bits")[WEAK] * k), 0.6, ground, rng)
	m.kick(from, 0.9, 0.8 + J / 60.0)
	if not b.masonry and not _calm():
		Shiver.start(b, from, dir, clampf(J / 60.0, 0.15, 1.0))


# ------------------------------------------------------------------------------------------------ it goes

## Everything it does as it goes, from the blow that broke it. (Breakable.collapse, already marked broken.)
static func breaks(b: Breakable, at: Vector3, dir: Vector3, J: float) -> void:
	var box := _box_of(b)
	var klass := klass_of(b, J)
	var from := contact(b, at, dir, box)
	var d := dir.normalized() if dir.length() > 0.01 else (b.to_global(box.get_center()) - from).normalized()
	if b.crowd == 0:
		b.crowd = crowd_now()
	_went.append(Engine.get_physics_frames())
	var m := SmashMatter.of(b)
	var ground: Ground = _ground(b, from, d, box) if m != null else null
	Loose.last_s = 0.0
	var seams := []
	var groups := []
	var rained := []
	if b._assembled:
		if b.get_script() != Breakable:
			# (A prop with a script of its own comes apart by its own joints: PartyFurniture.)
			for i in b._chunks.size():
				if b._chunks[i].alive:
					b._release(i, from, d, J, 1.0)
		else:
			var books := Loose.rows(b, b.to_local(from), klass == STRONG, b.crowd)
			Loose.laid_off(b, from, d, klass == STRONG, b.crowd, _rng(b, 17))
			groups = divide(b, b.to_local(from), (b.global_basis.inverse() * d).normalized(), klass, box, books)
			seams = _seams(b, groups)
			var rain := _rain(b, groups, from, klass, box)
			for g: Dictionary in rain:
				groups.erase(g)
				rained.append_array(g.ids)
			_throw(b, groups, from, d, J, klass)
			_spill(b, m, ground, books, from, d, klass)
			if b.kind != "clay" and b.kind != "straw":
				Loose.bits(b, rained, from, d, Loose.many(6, b.crowd), _rng(b, 19), func(i: int) -> Color: return _tint(_own(b.model, i), WAYS.get(b.kind, WAYS.stone), _rng(b, 23 + i), 0.3))
			rained.append_array(books)
	last = {"klass": klass, "at": from, "groups": groups, "seams": seams.size(), "rain": rained.size(), "rained": rained.reduce(func(a, i): return a + float(b._chunks[i].litres), 0.0)}
	if m != null:
		_shatter(b, m, ground, rained.filter(func(i): return not Loose.is_row(b, i)), from, d)
		show(b, from, d, J, klass, seams, box, ground)


## The breaks of the last second, this one with them, by the fight's own steps. The host counts, and his word of the blow
## carries it (Breakable.crowd): every peer parts the prop into the same bodies, however late the word comes.
static func crowd_now() -> int:
	var now := Engine.get_physics_frames()
	_went = _went.filter(func(f): return now - int(f) < Engine.physics_ticks_per_second and int(f) <= now)
	return _went.size() + 1


## Rows of books leave their shelves: some of them bodies, small ones and loose pages drawn.
static func _spill(b: Breakable, m: Node3D, ground: Ground, rows: Array, at: Vector3, d: Vector3, klass: int, n := 0) -> void:
	if rows.is_empty():
		return
	var rng := _rng(b, 29)
	var looks := _rng(b, 31)
	var flat := Vector3(d.x, 0, d.z)
	var thin := 0.6 if _calm() else 1.0
	var pages := int((9.0 if klass == STRONG else 5.0) * thin)
	var few := func(i: int, box: AABB) -> void:
		if m == null:
			return
		var own := Loose.bindings(b.model, i)
		var out := b.global_basis.orthonormalized().z * (1.0 if box.get_center().z >= -0.02 else -1.0)
		for q in int((4.0 if klass == STRONG else 3.0) * maxf(1.0, box.size.x / 2.2) * thin) + pages:
			var page := q >= pages
			var from := b.to_global(box.position + box.size * Vector3(looks.randf(), looks.randf_range(0.2, 1.0), looks.randf()))
			var near := exp(-from.distance_to(at) / 0.9)
			var v := out * looks.randf_range(0.5, 2.2) + flat * looks.randf_range(-0.3, 1.0) + out.cross(Vector3.UP) * looks.randfn(0.0, 0.6) + Vector3.UP * (looks.randf_range(0.0, 1.0) + 1.6 * near)
			var late := from.distance_to(at) / 9.0
			if page:
				v *= 0.8
				v.y = looks.randf_range(0.2, 1.5)
				v = ground.lay(from, v, SmashMatter.PAPER_G)
				m.send("page", from, v, ground.floor_y, Vector3(0.17, 0.125, 0.011) * looks.randf_range(0.8, 1.15), looks.randf() * TAU, Color(0.62, 0.55, 0.42) * looks.randf_range(0.75, 1.1), late)
			else:
				v = ground.lay(from, v)
				m.send("book", from, v, ground.floor_y, Vector3(0.19, 0.14, 0.042) * looks.randf_range(0.8, 1.05), looks.randf() * TAU, own[looks.randi() % own.size()], late)
	Loose.spill(b, rows, at, d, n if n > 0 else Loose.many(12 if klass == STRONG else 7, b.crowd), rng, 1.0 if klass == STRONG else 0.6, few, n == 0)


## A row of books knocked off a case that still stands comes off book by book (Breakable._release). True when it was one.
static func row_off(b: Breakable, i: int, at: Vector3, dir: Vector3) -> bool:
	if not Loose.is_row(b, i):
		return false
	var m := SmashMatter.of(b)
	_spill(b, m, _ground(b, at, dir, _box_of(b)) if m != null else null, [i], at, dir, MIDDLE, 4)
	return true


## What is seen and heard of it (nothing where nothing is drawn).
static func show(b: Breakable, from: Vector3, d: Vector3, J: float, klass: int, seams: Array, box: AABB, ground: Ground = null) -> void:
	var m := SmashMatter.of(b)
	if m == null:
		return
	var crowd := _crowd()
	var calm := _calm()
	var rng := _rng(b, 73)
	if ground == null:
		ground = _ground(b, from, d, box)
	var litres := _litres(b, box)
	var size := clampf(pow(litres / 120.0, 0.35), 0.6, 1.5)
	var n := int(float(Tuning.arr("smash.bits")[klass]) * size * crowd * (0.45 if calm else 1.0))
	_shed(b, m, from, d, J, ground, rng)
	m.kick(from, 1.6, 1.4 if klass == MIDDLE else 2.4)
	var downs := _fan(b, m, from, d, seams, n, 0.55 if klass == MIDDLE else 1.0, ground, rng)
	_dust(b, from, d, klass, box, size * crowd, ground)
	_heard(b, m, from, klass, litres, downs, crowd)
	_felt(from, klass, litres, calm)


## A block of a wall, or a column that goes over whole: the chips off the blow and the camera's share (their pieces, their
## dust and their sound are their own: Breakable.burst_now, FallingShaft).
static func scatter(b: Breakable, at: Vector3, dir: Vector3, J: float) -> void:
	var m := SmashMatter.of(b)
	if m == null or not b.is_inside_tree():
		return
	var box := _box_of(b)
	var from := contact(b, at, dir, box) if not b.masonry else at
	var d := dir.normalized() if dir.length() > 0.01 else Vector3.UP
	var klass := klass_of(b, J)
	var litres := _litres(b, box)
	var k := clampf(pow(litres / 120.0, 0.4), 0.4, 1.3) * _crowd() * (0.45 if _calm() else 1.0)
	m.kick(from, 1.6, 2.0)
	_fan(b, m, from, d, [], int(float(Tuning.arr("smash.bits")[klass]) * k), 1.0, _ground(b, from, d, box), _rng(b, 73))
	_felt(from, klass, litres, _calm(), false)


## Something long and heavy came down along `line` (world points, from its foot out) and split (FallingShaft): out from under
## it on both sides its own rubble and chips, a low bank of dust that rolls away from it, and the ground's kick. It runs
## from the foot out, as the fall did.
static func landed(holder: Node3D, line: Array, kind: String, litres: float) -> void:
	var m := SmashMatter.of(holder)
	if m == null or line.is_empty():
		return
	var way: Dictionary = WAYS.get(kind, WAYS.stone)
	var info: Dictionary = Breakable.KINDS.get(kind, Breakable.KINDS.stone)
	var foot: Vector3 = line[0]
	var along := ((line[-1] as Vector3) - foot).slide(Vector3.UP)
	var long := along.length()
	along = along.normalized() if long > 0.05 else Vector3.RIGHT
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([foot.snappedf(0.01), kind])
	var low := is_instance_valid(Fx.current) and Fx.current.quality == "low"
	var much := _crowd() * (0.45 if _calm() else 1.0) * clampf(sqrt(litres / 500.0), 0.4, 1.2)
	var each := int(ceilf(float(Tuning.arr("smash.bits")[STRONG]) * 1.6 * much / line.size()))
	var tint := (info.dust as Color).lerp(Color(0.5, 0.49, 0.48), 0.45).srgb_to_linear() * 0.5
	var thick := (info.dust as Color).a * 0.4
	var high: float = line.reduce(func(a, p): return maxf(a, (p as Vector3).y), -INF)
	var ground: Ground = Ground.of(holder.get_world_3d(), high + 0.1, high - 0.3)
	for p: Vector3 in line:
		var floor_y := ground.under(p)
		ground.look(Vector3(p.x, floor_y + 0.35, p.z), along)
		var out := (p - foot).slide(Vector3.UP).length()
		var after := out * 0.03
		var hard := 0.75 + 0.6 * out / maxf(long, 0.5)   # (its head came down the fastest)
		m.kick(Vector3(p.x, floor_y, p.z), 2.0, 2.2)
		for k in each:
			var side := along.cross(Vector3.UP) * (1.0 if k % 2 == 0 else -1.0)
			var v := (side * rng.randf_range(0.5, 3.6) + along * rng.randf_range(-0.7, 1.5) + Vector3.UP * rng.randf_range(0.5, 3.4)) * hard
			var from := Vector3(p.x, floor_y + rng.randf_range(0.08, 0.3), p.z) + side * rng.randf_range(0.1, 0.3) + along * rng.randf_range(-0.25, 0.25)
			var tone := ((way.in if rng.randf() < 0.62 else way.out) as Color).srgb_to_linear() * rng.randf_range(0.78, 1.12)
			var big := pow(rng.randf(), 2.2)
			if way.way == "block" and k % 4 == 0:
				var a := rng.randf_range(0.09, 0.16)
				v = ground.lay(from, v * 0.62)
				m.send("rubble", from, v, ground.floor_y, Vector3(a * 1.3, a, a * 0.8), rng.randf() * TAU, tone, after)
			else:
				v = ground.lay(from, v)
				m.send(way.bits[0][0], from, v, ground.floor_y, Vector3(lerpf(0.025, 0.12, big), lerpf(0.02, 0.10, big), lerpf(0.015, 0.07, big)), rng.randf() * TAU, tone, after)
		for k in int((3 if low else 8) * clampf(much, 0.5, 1.0)):
			var side := along.cross(Vector3.UP) * (1.0 if k % 2 == 0 else -1.0)
			m.puff(Vector3(p.x, floor_y + 0.15, p.z) + side * 0.2, (side * rng.randf_range(1.2, 5.5) + along * rng.randf_range(-0.8, 1.6) + Vector3.UP * rng.randf_range(0.1, 1.3)) * hard, floor_y,
				rng.randf_range(0.4, 0.95), rng.randf_range(1.1, 2.2), tint, thick, after + k * 0.008)
	_felt(line[line.size() / 2], STRONG, litres, _calm(), false)


static func _litres(b: Breakable, box: AABB) -> float:
	if b.litres_total > 0.0:
		return b.litres_total
	var n := 0.0
	for c: Dictionary in b._chunks:
		n += float(c.litres)
	return n if n > 0.0 else box.get_volume() * 400.0


static func _rng(b: Breakable, salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	# (Gone is gone, whichever of the blows before it a peer was told of.)
	rng.seed = hash("%d:%d:%d" % [b.pid, salt, -1 if b.broken else b._hits])
	return rng


# ------------------------------------------------------------------------------------------------ the big pieces

## Its live pieces in a few uneven bodies: [{ids, role, litres}]. `p` and `d`: the contact and the blow's way in its frame.
static func divide(b: Breakable, p: Vector3, d: Vector3, klass: int, box: AABB, but := []) -> Array:
	var ids := []
	var total := 0.0
	for i in b._chunks.size():
		if b._chunks[i].alive and is_instance_valid(b._chunks[i].node) and not i in but:
			ids.append(i)
			total += float(b._chunks[i].litres)
	var out := []
	if ids.size() <= 3:
		return ids.map(func(i): return {"ids": [i], "role": "board", "litres": float(b._chunks[i].litres)})
	var rng := _rng(b, 11)
	var way: String = WAYS.get(b.kind, WAYS.stone).way
	var middle := func(i: int) -> Vector3: return b._chunks[i].c
	var lit := func(i: int) -> float: return b._chunks[i].litres
	# The last small thing: the lightest piece of its upper half.
	var small := ids.filter(func(i): return lit.call(i) < minf(9.0, total * 0.07) and middle.call(i).y > box.position.y + box.size.y * 0.45)
	small.sort_custom(func(i, j): return lit.call(i) < lit.call(j) or (lit.call(i) == lit.call(j) and i < j))
	# (Not where a smaller, whole thing is the last: a book, what stood on it.)
	if not small.is_empty() and ids.size() > 4 and but.is_empty() and not b.model in Loose.LAID:
		out.append(_group(b, [small[0]], "last"))
		ids.erase(small[0])
	var flat := Vector3(d.x, 0, d.z).normalized() if Vector2(d.x, d.z).length() > 0.05 else Vector3.ZERO
	match way:
		"brittle":
			# (Each its own piece, up to the cap; the rest hold on to the nearest.)
			out.append_array(_cells(b, ids, mini(ids.size(), maxi(2, _bodies(b.crowd) - 2)), rng))
		"block":
			# A wedge shears off at the contact and up from it.
			var near := func(i: int) -> float:
				var o: Vector3 = middle.call(i) - p
				return o.length() - 0.55 * maxf(0.0, o.y)
			ids.sort_custom(func(i, j): return near.call(i) < near.call(j) or (near.call(i) == near.call(j) and i < j))
			var wedge := []
			var got := 0.0
			var want := total * (0.24 if klass == MIDDLE else 0.34)
			while ids.size() > 2 and got < want:
				got += lit.call(ids[0])
				wedge.append(ids.pop_front())
			# (Knocked clean off it goes stone by stone; just cracked off, as one.)
			out.append_array(wedge.map(func(i): return _group(b, [i], "wedge")) if klass == STRONG else _pieces_of(b, wedge, "wedge"))
			var ax := _long(box, flat)
			out.append_array(_split(b, ids, ax, p.dot(ax) * 0.5 + box.get_center().dot(ax) * 0.5, 2 if klass == MIDDLE else 3, rng, "stump"))
		_:
			if klass == STRONG:
				# What is in the blow's way goes with it, at most a quarter of the whole.
				var r := 0.17 + 0.05 * rng.randf()
				var line := func(i: int) -> float:
					var o: Vector3 = middle.call(i) - p
					var along := maxf(0.0, o.dot(d))
					return (o - d * along).length() + 0.3 * along
				ids.sort_custom(func(i, j): return line.call(i) < line.call(j) or (line.call(i) == line.call(j) and i < j))
				var got := 0.0
				var through := []
				while ids.size() > 3 and through.size() < 3 and (through.is_empty() or line.call(ids[0]) < r) and got + lit.call(ids[0]) <= total * 0.27:
					got += lit.call(ids[0])
					through.append(ids.pop_front())
				for i in through:
					out.append(_group(b, [i], "through"))
			# Legs: what stands on the floor and is slender comes off by itself (the nearest one only, when it just gives).
			var legs := ids.filter(func(i):
				var a: AABB = (b._chunks[i].node as MeshInstance3D).mesh.get_aabb()
				return b._chunks[i].ground and maxf(a.size.x, a.size.z) < 0.3 and a.size.y > maxf(a.size.x, a.size.z) * 1.2 and lit.call(i) < total * 0.15)
			legs.sort_custom(func(i, j): return (middle.call(i) - p).length() < (middle.call(j) - p).length())
			for i in legs.slice(0, 2 if klass == MIDDLE else 4):
				if ids.size() > 2:
					ids.erase(i)
					out.append(_group(b, [i], "leg"))
			var tall := box.size.y > 0.95 * maxf(box.size.x, box.size.z)
			var round_ := tall and box.size.y < 2.0 * minf(box.size.x, box.size.z)
			if round_ or maxf(box.size.x, box.size.z) < 1.3 * minf(box.size.x, box.size.z) and not tall:
				# A cask or a chest: staves, round the way the blow went.
				out.append_array(_staves(b, ids, box, d, 2 if klass == MIDDLE else 4, rng))
			else:
				var ax := Vector3.UP if tall and klass == MIDDLE else _long(box, flat)
				var span: float = box.size.dot(ax)
				var lo: float = box.position.dot(ax)
				var cut := clampf(p.dot(ax), lo + span * 0.3, lo + span * 0.7)
				out.append_array(_split(b, ids, ax, cut, 2 if klass == MIDDLE else 4, rng, "board"))
	return _within_cap(b, out)


static func _group(b: Breakable, ids: Array, role: String) -> Dictionary:
	var n := 0.0
	for i: int in ids:
		n += float(b._chunks[i].litres)
	return {"ids": ids, "role": role, "litres": n}


## The long way of it along the floor, but never the way of the blow itself.
static func _long(box: AABB, flat: Vector3) -> Vector3:
	var x := box.size.x * (1.0 - 0.8 * absf(flat.x))
	var z := box.size.z * (1.0 - 0.8 * absf(flat.z))
	return Vector3.RIGHT if x >= z else Vector3.BACK


## Cut across `ax` at `cut`, a little askew, then each side again while there are fewer than `n` bodies: 2 to 4 uneven ones.
static func _split(b: Breakable, ids: Array, ax: Vector3, cut: float, n: int, rng: RandomNumberGenerator, role: String) -> Array:
	var other := Vector3.UP if absf(ax.y) < 0.5 else Vector3.RIGHT
	var skew := rng.randf_range(-0.35, 0.35)
	var at := func(i: int) -> float:
		var c: Vector3 = b._chunks[i].c
		return c.dot(ax) + skew * c.dot(other)
	var mean := 0.0
	for i: int in ids:
		mean += (b._chunks[i].c as Vector3).dot(other) / maxf(1.0, ids.size())
	var a := ids.filter(func(i): return at.call(i) < cut + skew * mean)
	var z := ids.filter(func(i): return not i in a)
	if a.is_empty() or z.is_empty():
		var sorted := ids.duplicate()
		sorted.sort_custom(func(i, j): return at.call(i) < at.call(j) or (at.call(i) == at.call(j) and i < j))
		a = sorted.slice(0, maxi(1, sorted.size() / 2))
		z = sorted.slice(a.size())
	var out := _pieces_of(b, a, role) + _pieces_of(b, z, role)
	while out.size() < n:
		var big := 0
		for i in out.size():
			if float(out[i].litres) > float(out[big].litres):
				big = i
		if out.is_empty() or (out[big].ids as Array).size() < 4:
			break
		var g: Dictionary = out.pop_at(big)
		# Not in the middle: one long, one short.
		var list: Array = g.ids.duplicate()
		var way := ax if rng.randf() < 0.65 else other
		list.sort_custom(func(i, j):
			var ci: float = (b._chunks[i].c as Vector3).dot(way)
			var cj: float = (b._chunks[j].c as Vector3).dot(way)
			return ci < cj or (ci == cj and i < j))
		var k := clampi(int(round(list.size() * rng.randf_range(0.28, 0.42))), 1, list.size() - 1)
		if rng.randf() < 0.5:
			k = list.size() - k
		var halves := _pieces_of(b, list.slice(0, k), role) + _pieces_of(b, list.slice(k), role)
		out.append_array(halves)
	return out


## What a blow goes through is no lump any more: the pieces it met rain (on every peer alike). Of clay and glass most, as
## sherds; of a crate or a cask half, as its boards; of a low wall the heart of the breach, as rubble. A table, a shelf or
## any other long thing goes in its own boards (divide). [groups]
static func _rain(b: Breakable, groups: Array, at: Vector3, klass: int, box: AABB) -> Array:
	# (A wall a spell raised is the spell's own matter: solid to the last piece.)
	if klass != STRONG or b.model.begins_with("sp_"):
		return []
	var way: String = WAYS.get(b.kind, WAYS.stone).way
	var role: String = {"brittle": "sherd", "block": "wedge"}.get(way, "board")
	if way == "grain" and (box.get_volume() > Tuning.f("smash.rain_box_m3") or box.size[box.size.max_axis_index()] > 1.0):
		return []
	var p := b.to_local(at)
	var solid := AABB(Vector3(-INF, -INF, -INF), Vector3(INF, INF, INF))
	if is_instance_valid(b.whole_shape) and b.whole_shape.shape is BoxShape3D:
		var size: Vector3 = (b.whole_shape.shape as BoxShape3D).size
		solid = AABB(b.whole_shape.position - size * 0.5, size).grow(0.05)
	var mid := func(g: Dictionary) -> Vector3: return b._chunks[g.ids[0]].c
	# (What grows in a pot is no clay: only what is within its solid.)
	var clay := groups.filter(func(g): return g.role == role and (not is_finite(solid.size.x) or solid.has_point(mid.call(g))))
	clay.sort_custom(func(g, h): return (mid.call(g) as Vector3).distance_squared_to(p) < (mid.call(h) as Vector3).distance_squared_to(p))
	var all := 0.0
	for g: Dictionary in clay:
		all += float(g.litres)
	var out := []
	var got := 0.0
	# (While others break in the same second less of it rains, and what does not stays a body: never less to see than went.)
	var share: float = float(RAIN[way]) / (1.0 + 0.5 * (maxi(b.crowd, 1) - 1.0))
	for g: Dictionary in clay:
		if out.is_empty() and (way == "brittle" or groups.size() > 3) and (b.crowd < 3 or float(g.litres) <= all * share) or got + float(g.litres) <= all * share and (way == "brittle" or groups.size() - out.size() > 2):
			out.append(g)
			got += float(g.litres)
	return out if clay.size() > 1 else []


## What is seen of them: shards all through where they stood, letting go from the contact outward.
static func _shatter(b: Breakable, m: Node3D, ground: Ground, ids: Array, at: Vector3, d: Vector3) -> void:
	if ids.is_empty():
		return
	var way: Dictionary = WAYS.get(b.kind, WAYS.stone)
	var rng := _rng(b, 79)
	var k := 0.6 if _calm() else 1.0
	var flat := Vector3(d.x, 0, d.z)
	for i: int in ids:
		var c: Dictionary = b._chunks[i]
		var a: AABB = (c.node as MeshInstance3D).mesh.get_aabb()
		var own := _own(b.model, i)
		if way.way != "brittle":
			_boards(b, m, i, at, flat, way, own, rng, k, ground)
			continue
		# As much of it as there was: the fewer, the bigger.
		var n := int(clampf(float(c.litres) * (0.9 if b.kind == "clay" else 6.0), 14.0, 70.0) * k)
		var edge := clampf(pow(float(c.litres) * 0.001 / maxf(1.0, n) / (0.35 if b.kind == "clay" else 0.08), 1.0 / 3.0), 0.05, 0.22)
		for q in n:
			var from := b.to_global(a.position + a.size * Vector3(rng.randf(), rng.randf(), rng.randf()))
			var out := (from - at) * Vector3(1, 0.4, 1)
			var far := out.length()
			var v := out.limit_length(1.0) * rng.randf_range(1.2, 2.6) + flat * rng.randf_range(0.4, 3.0) + Vector3.UP * rng.randf_range(-0.2, 1.9)
			var tint := _tint(own, way, rng, 0.35)
			v = ground.lay(from, v)
			m.send(way.bits[0][0] if rng.randf() < 0.75 else way.bits[1][0], from, v, ground.floor_y, Vector3(edge * rng.randf_range(0.7, 1.7), edge * rng.randf_range(0.6, 1.3), edge * (0.55 if b.kind == "clay" else 0.12)),
				rng.randf() * TAU, tint * rng.randf_range(0.78, 1.12), far / float(way.crack))
		if b.kind == "glass":
			# (The glitter: what is too fine to be a shard, high and wide.)
			for q in int(26 * k):
				var from := b.to_global(a.position + a.size * Vector3(rng.randf(), rng.randf(), rng.randf()))
				var v := ground.lay(from, flat * rng.randf_range(0.2, 4.2) + Vector3(rng.randfn(), 0, rng.randfn()) * 0.9 + Vector3.UP * rng.randf_range(0.2, 3.6))
				m.send("sliver", from, v, ground.floor_y, Vector3(0.035, 0.03, 0.006) * rng.randf_range(0.6, 1.5), rng.randf() * TAU, _tint(own, way, rng, 0.7), from.distance_to(at) / float(way.crack))


## One piece of a small wooden thing as the boards it was nailed of, or of a wall as its rubble: they burst out of where it
## stood, those at the contact first and fastest.
static func _boards(b: Breakable, m: Node3D, i: int, at: Vector3, flat: Vector3, way: Dictionary, own: PackedColorArray, rng: RandomNumberGenerator, k: float, ground: Ground) -> void:
	var c: Dictionary = b._chunks[i]
	var a: AABB = (c.node as MeshInstance3D).mesh.get_aabb()
	var wood: bool = way.way == "grain"
	var n := int(clampf(float(c.litres) * (0.9 if wood else 0.42), 12.0 if wood else 24.0, 30.0 if wood else 60.0) * k)
	for q in n:
		var from := b.to_global(a.position + a.size * Vector3(rng.randf(), rng.randf(), rng.randf()))
		var out := (from - at) * Vector3(1, 0.5, 1)
		var far := out.length()
		var near := exp(-far / 0.6)
		var v := out.limit_length(1.0) * rng.randf_range(1.0, 3.0) + flat * rng.randf_range(0.6, 2.4 + 2.4 * near) + Vector3.UP * rng.randf_range(0.2, 2.2 + 2.0 * near)
		var big := pow(rng.randf(), 1.6)
		var size := Vector3(lerpf(0.18, 0.30, big), rng.randf_range(0.06, 0.11), rng.randf_range(0.018, 0.03)) if wood else Vector3(lerpf(0.08, 0.20, big), lerpf(0.07, 0.15, big), lerpf(0.06, 0.13, big))
		m.send("plank" if wood else "rubble", from, ground.lay(from, v), ground.floor_y, size, rng.randf() * TAU, _tint(own, way, rng, 0.4 if wood else 0.5) * rng.randf_range(0.78, 1.12), far / float(way.crack))


## The piece of it nearest a point (world); -1 where it has none.
static func _nearest(b: Breakable, at: Vector3) -> int:
	var c: Array = Breakable.template(b.model).get("c", [])
	var p := b.to_local(at)
	var best := -1
	for i in c.size():
		if best < 0 or (c[i] as Vector3).distance_squared_to(p) < (c[best] as Vector3).distance_squared_to(p):
			best = i
	return best


## The colours a piece is drawn in (linear), a few from all over it, the darkest left out (lead lines, seams): what comes
## off a grey urn is grey, and an amber pane rains amber. Read once for each piece of a model.
static func _own(model: String, i: int) -> PackedColorArray:
	var key := "%s:%d" % [model, i]
	if _colours.has(key):
		return _colours[key]
	var out: Array[Color] = []
	var meshes: Array = Breakable.template(model).get("meshes", [])
	if i >= 0 and i < meshes.size() and meshes[i] is Mesh:
		for s in (meshes[i] as Mesh).get_surface_count():
			var c: Variant = (meshes[i] as Mesh).surface_get_arrays(s)[Mesh.ARRAY_COLOR]
			if c is PackedColorArray:
				for k in range(0, (c as PackedColorArray).size(), maxi(1, (c as PackedColorArray).size() / 40)):
					out.append(c[k])
	out.sort_custom(func(p, q): return p.get_luminance() > q.get_luminance())
	_colours[key] = PackedColorArray(out.slice(0, ceili(out.size() * 0.6)))
	return _colours[key]


## One bit's colour (linear): fresh from inside for a `share` of them (its own colour, paler), or its outside.
static func _tint(own: PackedColorArray, way: Dictionary, rng: RandomNumberGenerator, share: float) -> Color:
	var fresh := (way.in as Color).srgb_to_linear()
	var inside := rng.randf() < share
	if own.is_empty():
		return fresh if inside else (way.out as Color).srgb_to_linear()
	var c := own[rng.randi() % own.size()]
	if not inside:
		return c * 1.15
	# (Wood is pale inside whatever it is painted; stone, clay and glass are one stuff through and through.)
	return fresh if way.way == "grain" else (c * 1.35).lerp(fresh, 0.12)


static func _staves(b: Breakable, ids: Array, box: AABB, d: Vector3, n: int, rng: RandomNumberGenerator) -> Array:
	var mid := box.get_center()
	var face := atan2(-d.x, -d.z)
	var by := {}
	var turn := rng.randf_range(-0.5, 0.5)
	for i: int in ids:
		var o: Vector3 = b._chunks[i].c - mid
		var a := fposmod(atan2(o.x, o.z) - face + turn, TAU) / TAU
		# Uneven staves: the ones by the blow are narrow.
		var k := mini(n - 1, int(pow(a, 0.8) * n))
		if not by.has(k):
			by[k] = []
		by[k].append(i)
	var keys := by.keys()
	keys.sort()
	var out := []
	for k in keys:
		out.append_array(_pieces_of(b, by[k], "board"))
	return out


static func _cells(b: Breakable, ids: Array, n: int, rng: RandomNumberGenerator) -> Array:
	var order := ids.duplicate()
	order.sort_custom(func(i, j): return float(b._chunks[i].litres) > float(b._chunks[j].litres) or (b._chunks[i].litres == b._chunks[j].litres and i < j))
	var seeds := order.slice(0, n)
	var by := {}
	for s: int in seeds:
		by[s] = [s]
	for i: int in order.slice(n):
		var best: int = seeds[0]
		for s: int in seeds:
			if (b._chunks[s].c as Vector3).distance_to(b._chunks[i].c) < (b._chunks[best].c as Vector3).distance_to(b._chunks[i].c):
				best = s
		by[best].append(i)
	return seeds.map(func(s): return _group(b, by[s], "sherd"))


## A set of pieces as what hangs together in it: two lumps that do not touch are two bodies, not one with a gap.
static func _pieces_of(b: Breakable, ids: Array, role: String) -> Array:
	var left := {}
	for i: int in ids:
		left[i] = true
	var out := []
	for i: int in ids:
		if not left.has(i):
			continue
		var got := []
		var queue := [i]
		left.erase(i)
		while not queue.is_empty():
			var j: int = queue.pop_back()
			got.append(j)
			for k: int in b._chunks[j].nb:
				if left.has(k):
					left.erase(k)
					queue.append(k)
		out.append(_group(b, got, role))
	return out


## The bodies one break may make: fewer while others are breaking in the same second (`crowd_now`), or the moving bodies'
## budget would hold them where they stood.
static func _bodies(crowd: int) -> int:
	return maxi(3, roundi(Tuning.f("smash.bodies_max") / (1.0 + 0.35 * maxf(0.0, crowd - 1.0))))


## No more bodies than one break may make (fewer while many already fly): the smallest hold on to what they touch.
static func _within_cap(b: Breakable, groups: Array) -> Array:
	var cap := _bodies(b.crowd)
	while groups.size() > cap:
		var small := -1
		for i in groups.size():
			if groups[i].role != "last" and (small < 0 or float(groups[i].litres) < float(groups[small].litres)):
				small = i
		var g: Dictionary = groups.pop_at(small)
		var c: Vector3 = b._chunks[g.ids[0]].c
		var best: Dictionary = {}
		var bd := INF
		for h: Dictionary in groups:
			if h.role == "last":
				continue
			for i: int in h.ids:
				var far := (b._chunks[i].c as Vector3).distance_to(c) - (1.0 if i in b._chunks[g.ids[0]].nb else 0.0)
				if far < bd:
					bd = far
					best = h
		if best.is_empty():
			groups.append(g)
			break
		best.ids.append_array(g.ids)
		best.litres = float(best.litres) + float(g.litres)
	return groups


## The bodies, each going its own way from the blow.
static func _throw(b: Breakable, groups: Array, at: Vector3, d: Vector3, J: float, klass: int) -> void:
	var info: Dictionary = Breakable.KINDS.get(b.kind, Breakable.KINDS.stone)
	var flat := Vector3(d.x, 0, d.z)
	flat = flat.normalized() if flat.length() > 0.05 else Vector3.ZERO
	var rng := _rng(b, 13)
	var whole := _box_of(b)
	var top := b.to_global(whole.end).y
	var mid := whole.get_center()
	for g: Dictionary in groups:
		var p := weld(b, g, info)
		if p == null:
			continue
		var com := p.global_position
		var s := Breakable._speed_of(J, p.mass)
		var arm := at - com
		var side := Vector3(com.x - at.x, 0, com.z - at.z)
		side -= flat * side.dot(flat)
		side = side.normalized() if side.length() > 0.02 else flat.cross(Vector3.UP) * (1.0 if rng.randf() < 0.5 else -1.0)
		var near := exp(-maxf(0.0, arm.length() - 0.25) / 0.8)
		# The blow turns it as it pushes it: the end that was struck leads.
		var w := arm.cross(d) / maxf(0.12, arm.length_squared()) * s * 0.9
		var v := Vector3.ZERO
		var box := _reach(p)
		match String(g.role):
			"through":
				v = d * clampf(s * 1.2, 5.0, 7.5) + side * 0.8 + Vector3.UP * (1.2 + 1.2 * rng.randf())
				w = Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * 16.0
			"last":
				var up := 1.7 if klass == MIDDLE else 3.9 + 0.5 * rng.randf()
				v = flat * 0.9 + side * 0.5 + Vector3.UP * up
				w = (Vector3.UP.cross(flat + side) + Vector3.UP * 0.4) * (5.0 if klass == MIDDLE else 8.0)
				p.linear_damp = 0.0
				p.angular_damp = 0.3
			"leg":
				var kick := s if klass == MIDDLE else maxf(s, 3.6)
				v = side * kick * 0.5 + flat * kick * 0.45 + Vector3.UP * (0.4 if klass == MIDDLE else 1.6)
				w = Vector3.UP.cross(side + flat * 0.6) * (2.2 if klass == MIDDLE else 7.0)
			"wedge":
				v = d * clampf(s, 1.3, 2.6) + side * 0.5 + Vector3.UP * 0.6 if klass == MIDDLE else d * clampf(s * 1.6, 3.4, 5.0) * (0.7 + 0.3 * near) + side * 0.9 + Vector3.UP * (1.8 + 1.0 * rng.randf())
				w = Vector3.UP.cross(flat) * (1.8 if klass == MIDDLE else 4.6) + Vector3.UP.cross(side) * 0.8
			"stump":
				# The rest goes over its far edge, just past the point it could rock back from.
				var over := _thin(p, box, (flat + side * 0.35).normalized() if flat != Vector3.ZERO else side)
				var turn := over_edge(p, box, over, 1.3 if klass == MIDDLE else 1.9)
				w = turn[1]
				v = turn[0] + (Vector3.ZERO if klass == MIDDLE else flat * 0.4 + side * 0.4)
			"sherd":
				var out := (com - at)
				out = out.normalized() if out.length() > 0.02 else d
				v = (out * 0.6 + d * 0.6).normalized() * (minf(s, 4.5) * 0.6 if klass == MIDDLE else clampf(s, 3.0, 5.5) * (0.6 + 0.5 * near)) + Vector3.UP * (0.5 if klass == MIDDLE else 1.4) * (0.7 + rng.randf())
				w = Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * 9.0
			_:
				if klass == STRONG:
					# It goes with it: the nearer the blow, the higher and the faster it turns.
					var go := maxf(s, 3.2)
					v = d * go * (0.4 + 0.5 * near) + side * go * 0.42 + Vector3.UP * (1.5 + 2.3 * near + 0.6 * rng.randf())
					w = w.limit_length(3.0) + Vector3.UP.cross(flat) * (1.4 + 3.4 * near) + Vector3.UP.cross(side) * (0.8 + 1.6 * rng.randf())
					if box.y > 0.6 and box.y < 1.4:
						# (What still has its legs under it must not come down on them again as if nothing had happened.)
						v.y = maxf(v.y, 2.2)
						var fall := Vector3.UP.cross(v).normalized()
						if maxf(box.x, box.z) > 1.4 * minf(box.x, box.z):
							# (A long one only turns over about its own length: any other way an end digs in and it stands again.)
							var long := p.global_basis.x if box.x > box.z else p.global_basis.z
							fall = long * (1.0 if fall.dot(long) >= 0.0 else -1.0)
						w = w * 0.25 + fall * 5.6
						v.y = maxf(v.y, 2.7)
				else:
					# It sags: the ends at the crack go down; a tall one's upper part comes over forward, its foot kicks back.
					var tall := box.y > 0.9 * maxf(box.x, box.z) or com.y - b.global_position.y > (top - b.global_position.y) * 0.62
					if tall:
						var over := flat if com.y > at.y - 0.1 else -flat
						over = over if over != Vector3.ZERO else side
						# (A chest or a cask falls open: its staves go outward, not along.)
						if box.y < 1.2 and com.y - b.global_position.y < box.y * 0.8:
							var open := com - b.to_global(mid)
							open.y = 0.0
							over = open.normalized() if open.length() > 0.02 else side
						var turn := over_edge(p, box, over, 1.25)
						w = turn[1]
						v = turn[0] + over * 0.15
					else:
						w = Vector3.UP.cross(-side) * 2.4 / maxf(0.5, maxf(box.x, box.z) * 0.5)
						v = flat * 0.4 + side * 0.3
		p.linear_velocity = v.limit_length(7.5)
		p.angular_velocity = w.limit_length(12.0)
		if klass == STRONG and b.kind == "wood" and whole.size.y < 1.4 and p is Breakable.Piece:
			# (Its pieces were cut to lie in one another; let them at each other at once and they stop each other's turning,
			# and half a desk drops back on its legs.)
			(p as Breakable.Piece).free_of(0.3)


## The way it goes over: a wall falls on its broad face, whatever the slant of the blow (world).
static func _thin(p: RigidBody3D, size: Vector3, over: Vector3) -> Vector3:
	var o := p.global_basis.inverse() * over
	if size.x < size.z * 0.6 and absf(o.x) > 0.2:
		o = Vector3(signf(o.x), 0, o.z * 0.15)
	elif size.z < size.x * 0.6 and absf(o.z) > 0.2:
		o = Vector3(o.x * 0.15, 0, signf(o.z))
	return (p.global_basis * o).normalized()


## [velocity, spin] that take it over its edge the way `over` (world), turning on that edge, `gain` times the least it needs.
static func over_edge(p: RigidBody3D, size: Vector3, over: Vector3, gain: float) -> Array:
	var o := (p.global_basis.inverse() * over).normalized()
	var w := Vector3.UP.cross(over) * tip(size, o) * gain
	return [w.cross(Vector3.UP * size.y * 0.5 - over * (absf(o.x) * size.x + absf(o.z) * size.z) * 0.5), w]


## Rad/s that take a body of this size (x, y, z) just over its edge the way `over`.
static func tip(size: Vector3, over: Vector3) -> float:
	var t := (absf(over.x) * size.x + absf(over.z) * size.z) * 0.5
	var h := size.y * 0.5
	var r := sqrt(t * t + h * h)
	return clampf(1.15 * sqrt(2.0 * 9.8 * maxf(0.0, r - h) / maxf(0.02, 1.33 * r * r)), 0.6, 3.2)


static func _reach(p: RigidBody3D) -> Vector3:
	return p.get_meta(&"smash_size", Vector3.ONE * 0.3)


## Pieces that hold together become one body: their own shapes and meshes, their own mass.
static func weld(b: Breakable, g: Dictionary, info: Dictionary) -> Breakable.Piece:
	var kg := 0.0
	var com := Vector3.ZERO
	var box := AABB()
	var first := true
	for i: int in g.ids:
		var c: Dictionary = b._chunks[i]
		var m := maxf(0.05, float(c.litres) * float(info.density))
		kg += m
		com += (c.c as Vector3) * m
		var a: AABB = (c.node as MeshInstance3D).mesh.get_aabb()
		box = a if first else box.merge(a)
		first = false
	if first:
		return null
	com /= kg
	var p := Breakable.Piece.new()
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_CORPSE
	p.mass = maxf(0.3, kg)
	p.continuous_cd = true
	p.linear_damp = 0.15
	p.angular_damp = 0.7
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = 0.16 if WAYS.get(b.kind, WAYS.stone).way == "grain" else 0.06
	p.physics_material_override = pm
	p.set_meta(&"smash_size", box.size)
	p.set_meta(&"smash_role", g.role)
	if b.kind in ["wood", "straw"]:
		p.set_meta(&"smash_wood", true)
	var holder: Node = b._pieces_of if is_instance_valid(b._pieces_of) else b.get_parent()
	holder.add_child(p)
	p.global_transform = b.global_transform * Transform3D(Basis(), com)
	for i: int in g.ids:
		var c: Dictionary = b._chunks[i]
		c.alive = false
		if is_instance_valid(c.shape):
			(c.shape as CollisionShape3D).queue_free()
		var mi: MeshInstance3D = c.node
		mi.get_parent().remove_child(mi)
		p.add_child(mi)
		mi.transform = Transform3D(Basis(), -com)
		var cs := CollisionShape3D.new()
		cs.shape = Breakable._shapes.get("%s:%d" % [b.model, i])
		cs.position = -com
		p.add_child(cs)
	Debris.count(p)
	return p


# ------------------------------------------------------------------------------------------------ the small matter

## The middles of where two of its bodies parted (world): that is where the cracks ran.
static func _seams(b: Breakable, groups: Array) -> Array:
	var of := {}
	for g in groups.size():
		for i: int in groups[g].ids:
			of[i] = g
	var out := []
	for i: int in of:
		for j: int in b._chunks[i].nb:
			if j > i and of.has(j) and of[j] != of[i]:
				out.append(b.global_transform * ((b._chunks[i].c as Vector3).lerp(b._chunks[j].c, 0.5)))
	return out


static func _ground(b: Breakable, at: Vector3, d: Vector3, box: AABB) -> Ground:
	var top := (b.global_transform * box).end.y if box.size != Vector3.ZERO else at.y
	var skip: Array[RID] = [b.get_rid()]
	var g: Ground = Ground.of(b.get_world_3d(), maxf(top, at.y) + 0.02, b.global_position.y, skip)
	g.look(at, Vector3(d.x, 0, d.z))
	return g


## `n` splinters, shards or chips: most along the blow from the contact, the rest out of the cracks as they open. When
## each comes down is returned.
static func _fan(b: Breakable, m: Node3D, at: Vector3, d: Vector3, seams: Array, n: int, power: float, ground: Ground, rng: RandomNumberGenerator) -> Array:
	var way: Dictionary = WAYS.get(b.kind, WAYS.stone)
	var brittle: bool = way.way == "brittle"
	var flat := Vector3(d.x, 0, d.z)
	flat = flat.normalized() if flat.length() > 0.05 else Vector3.BACK.rotated(Vector3.UP, rng.randf() * TAU)
	var downs := []
	var own := _own(b.model, _nearest(b, at))
	for k in n:
		var pick := rng.randf()
		var shape: String = way.bits[0][0]
		if way.bits.size() > 1 and pick > float(way.bits[0][1]):
			shape = way.bits[1][0]
		var from := at
		var far := 0.0
		if not seams.is_empty() and k % 5 >= 2:
			from = seams[rng.randi() % seams.size()]
			far = from.distance_to(at)
		from += Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * (0.12 if far == 0.0 else 0.3)
		from.y = maxf(from.y, ground.under(from) + 0.02)
		# A few great ones, many small.
		var big := pow(rng.randf(), 2.2)
		var size: Vector3
		match shape:
			"splinter": size = Vector3(lerpf(0.07, 0.30, big), lerpf(0.016, 0.05, big), lerpf(0.012, 0.03, big))
			"shard", "sliver": size = Vector3(lerpf(0.045, 0.20, big), lerpf(0.035, 0.15, big), 0.010)
			"sherd": size = Vector3(lerpf(0.05, 0.20, big), lerpf(0.045, 0.16, big), lerpf(0.03, 0.09, big))
			_: size = Vector3(lerpf(0.03, 0.15, big), lerpf(0.028, 0.13, big), lerpf(0.02, 0.09, big))
		var back := k % 6 == 5 and far == 0.0            # (some spit back at whoever struck it)
		var spread := rng.randfn(0.0, 0.42 if far == 0.0 else 0.9)
		var go := flat.rotated(Vector3.UP, spread + (PI if back else 0.0))
		var speed := (lerpf(5.6, 2.0, big) * rng.randf_range(0.45, 1.0) * (0.5 if back or far > 0.0 else 1.0)) * power
		var up := rng.randf_range(0.4, 3.4) * power * (0.8 if far > 0.0 else 1.0)
		if brittle:
			# A rain: less along, more down.
			speed *= 0.62
			up *= 0.7
		var tint := _tint(own, way, rng, 0.62) * rng.randf_range(0.78, 1.12)
		downs.append(m.send(shape, from, ground.lay(from, go * speed + Vector3.UP * up), ground.floor_y, size, rng.randf() * TAU, tint, far / float(way.crack)) - m.clock)
	return downs


## A prop drawn by blocks of its own (a bell, a lamp) has no pieces: its blocks are what falls. So do the ones that only
## dress it (RelicModels.accent: a plaque on a wall), and those already at the first blow (`trim`).
static func _shed(b: Breakable, m: Node3D, at: Vector3, d: Vector3, J: float, ground: Ground, rng: RandomNumberGenerator, trim := false) -> int:
	var from: Array = [b.visual] if is_instance_valid(b.visual) and not trim else []
	if b.has_meta(&"trim"):
		var worn: Variant = b.get_meta(&"trim")
		if is_instance_valid(worn) and (worn as Node).is_inside_tree():
			from.append(worn)
		b.remove_meta(&"trim")
	var n := 0
	for look: Node in from:
		for mi: MultiMeshInstance3D in look.find_children("*", "MultiMeshInstance3D", true, false):
			n += shed_blocks(m, mi, at, d, clampf(J / 40.0, 0.5, 1.3), ground, rng)
	return n


## A thing of the maps' own that is not a Breakable (a flask, a tomb, a glass roof, a sign: ArenaRelics) is spent: what it
## was drawn with falls, out from its middle (`power` 0: it only drops).
static func spent(look: Node3D, power: float, floor_y: float, kind := "") -> void:
	if not look.is_inside_tree():
		return
	var m := SmashMatter.of(look)
	if m == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([kind, look.global_position.snappedf(0.01)])
	var mid := look.global_position + Vector3.UP * (0.5 if power > 0.0 else 0.0)
	# (Its own solid may still stand there: what starts inside it is under it, not on it.)
	var ground: Ground = Ground.of(look.get_world_3d(), look.global_position.y + 0.02, floor_y)
	ground.look(mid, Vector3.RIGHT)
	var k := _crowd()
	for mi: MultiMeshInstance3D in look.find_children("*", "MultiMeshInstance3D", true, false):
		shed_blocks(m, mi, mid, Vector3.UP * 0.4 * power, maxf(0.05, power) * (0.5 if _calm() else 1.0), ground, rng, int(110 * k) + 10)
	if power > 0.0:
		m.kick(mid, 2.4, 2.0 * power)
		_felt(mid, STRONG if power > 1.2 else MIDDLE, 200.0, _calm(), false)


## What held it up is gone and it goes with it, without a blow (Breakable.away says nothing).
static func crumble(b: Breakable) -> void:
	if b.broken or not b.is_inside_tree():
		return
	var box := _box_of(b)
	show(b, b.to_global(box.get_center()), Vector3.DOWN, 20.0, MIDDLE, [], box)
	b.away()


static func shed_blocks(m: Node3D, mi: MultiMeshInstance3D, at: Vector3, d: Vector3, power: float, ground: Ground, rng: RandomNumberGenerator, most := 90) -> int:
	var mm := mi.multimesh
	var total := mm.instance_count
	var every := maxi(1, int(ceil(float(total) / most)))
	var sent := 0
	for i in range(0, total, every):
		var xf := mi.global_transform * mm.get_instance_transform(i)
		var tint := mm.get_instance_color(i) if mm.use_colors else Color(0.5, 0.5, 0.5)
		var size := xf.basis.get_scale().abs()
		# Long plates break up as they go.
		var parts := clampi(int(maxf(size.x, maxf(size.y, size.z)) / 0.24), 1, 5)
		var long := size.max_axis_index()
		for k in parts:
			var off := Vector3.ZERO
			off[long] = (float(k) + 0.5) / parts - 0.5
			var from: Vector3 = xf * off
			var s := size
			s[long] = size[long] / parts * rng.randf_range(0.7, 1.0)
			var dims := [s.x, s.y, s.z]
			dims.sort()
			var out := from - at
			out = out.normalized() if out.length() > 0.03 else d
			var v := (out * rng.randf_range(0.5, 1.5) + d * rng.randf_range(0.4, 1.8)) * power
			v.y = rng.randf_range(0.3, 2.2) * power
			v = ground.lay(from, v)
			m.send("chip" if mm.use_custom_data else "shard", from, v, ground.floor_y, Vector3(minf(dims[2], 0.24), minf(dims[1], 0.2), minf(dims[0], 0.14)), rng.randf() * TAU,
				Color(tint.r, tint.g, tint.b), out.length() * 0.02)
			sent += 1
	return sent


static func _dust(b: Breakable, at: Vector3, d: Vector3, klass: int, box: AABB, k: float, ground: Ground) -> void:
	if is_instance_valid(Fx.current) and Fx.current.quality == "low":
		k *= 0.4
	var info: Dictionary = Breakable.KINDS.get(b.kind, Breakable.KINDS.stone)
	var col: Color = info.dust
	if col.a <= 0.0:
		return
	var m := SmashMatter.of(b)
	if m == null:
		return
	# Low and short: it bursts out with the blow, and wells up along the floor where the weight comes down. In the thing's
	# own light (shaders/smash_dust.gdshader), and gone before the next blow.
	var rng := _rng(b, 83)
	var way: String = WAYS.get(b.kind, WAYS.stone).way
	# (Seen through at its thickest: it never hides a wizard, nor the break itself.)
	var thick := col.a * (0.36 if way == "block" else 0.26)
	var tint := col.lerp(Color(0.5, 0.49, 0.48), 0.45).srgb_to_linear() * 0.5
	var across := Vector3(d.x, 0, d.z).cross(Vector3.UP)
	for i in int((6 if klass == MIDDLE else 13) * k * (1.5 if way == "block" else 1.0)):
		var v := d * rng.randf_range(-0.8, 6.0) + across * rng.randfn(0.0, 1.7) + Vector3.UP * rng.randf_range(-0.4, 2.2)
		var from := at + Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * 0.3
		m.puff(from, v, ground.under(from), rng.randf_range(0.35, 0.85) * k, rng.randf_range(0.8, 1.7), tint, thick, i * 0.006)
	var half := b.global_basis * Vector3(box.size.x * 0.5, 0, 0)
	var wide := b.global_basis * Vector3(0, 0, box.size.z * 0.5)
	if box.get_volume() > 0.15:
		for i in int(clampf(box.get_volume() * 9.0, 7.0, 26.0) * k):
			var o := half * rng.randf_range(-1.2, 1.2) + wide * rng.randf_range(-1.2, 1.2) + Vector3(d.x, 0, d.z) * rng.randf_range(0.1, 0.9)
			var v := (o * 0.9 + Vector3(d.x, 0, d.z) * 0.5).limit_length(1.6) * rng.randf_range(0.6, 1.5) + Vector3.UP * rng.randf_range(0.05, 0.55)
			var y := ground.under(Vector3(b.global_position.x + o.x, b.global_position.y + 0.1, b.global_position.z + o.z))
			m.puff(Vector3(b.global_position.x + o.x, y + 0.12, b.global_position.z + o.z), v, y, rng.randf_range(0.45, 1.0) * k, rng.randf_range(1.0, 2.1), tint, thick * 0.9, rng.randf_range(0.28, 0.62))


# ------------------------------------------------------------------------------------------------ heard and felt

## The crack, its body, the small stuff as it comes down, a breath, and the last clink.
static func _heard(b: Breakable, m: Node3D, at: Vector3, klass: int, litres: float, downs: Array, crowd: float) -> void:
	var info: Dictionary = Breakable.KINDS.get(b.kind, Breakable.KINDS.stone)
	var chunk := String(info.get("chunk", "stone"))
	var way: String = WAYS.get(b.kind, WAYS.stone).way
	var loud := clampf(0.5 + litres / 300.0, 0.55, 1.0) * lerpf(0.55, 1.0, crowd)
	var hard := 1.0 if klass == STRONG else 0.75
	match b.kind:
		"wood", "straw":
			b._sound(at, "crack", 0.85 * loud * hard)
			m.later(0.03, b_sound.bind("chop", at, 0.7 * loud))
		"clay", "glass", "ice":
			b._sound(at, "shatter", 0.8 * loud)
		_:
			b._sound(at, String((info.snd as Array)[0]), 0.9 * loud * hard)
			m.later(0.05, b_sound.bind(String((info.snd as Array)[1]), at, 0.8 * loud))
	if crowd < 0.5:
		return   # (the fourth in a second is its crack alone)
	m.later(0.02, ChunkSound.burst.bind(chunk, clampi(int(litres * (2.0 if way == "brittle" else 1.0)), 8, 300), at, 0.8 * loud * hard))
	if crowd < 0.7 or downs.is_empty():
		return
	downs.sort()
	var grain := "ice" if b.kind in ["glass", "clay"] else chunk
	for k in 4:
		var t: float = downs[int(downs.size() * (0.25 + 0.15 * k))]
		m.later(t, ChunkSound.grain.bind(grain, "s", at, 0.42 - 0.06 * k, 1 + k))
	var over: float = maxf(maxf(downs[-1] + 0.12, 0.85), Loose.last_s)
	for g: Dictionary in last.get("groups", []):
		if g.role == "last":
			over = maxf(over, 1.0 if klass == STRONG else 0.7)
	m.later(over, ChunkSound.grain.bind("ice" if b.kind in ["glass", "clay"] else ("marble" if b.kind in ["stone", "marble"] else "wood"), "m", at + Vector3(0.3, -0.3, 0), 0.5, 2))


static func b_sound(kind: String, at: Vector3, gain: float) -> void:
	if not Breakable.quiet and is_instance_valid(Sfx):
		Sfx.play(kind, at, gain)


## A small kick of the camera by how near and how big; and, alone at one's own screen in a social room, at most one short
## beat for a great one close by. Neither with reduced motion; no beat over a network, ever.
static func _felt(at: Vector3, klass: int, litres: float, calm: bool, beat := true) -> void:
	if calm or not is_instance_valid(VfxDirector.current):
		return
	var feel := VfxDirector.current.feel
	var far := VfxDirector.current.eye_pos().distance_to(at)
	var big := klass + (1 if litres > 250.0 else 0)
	feel.impact_near(mini(big, 3), far)
	var m := DuelMatch.current
	var now := Time.get_ticks_msec()
	if beat and klass == STRONG and far < Tuning.f("smash.beat_m") and is_instance_valid(m) and not m.networked and m.opts.get("party", false) \
			and now - _beat_at > int(Tuning.f("smash.beat_every_s") * 1000.0):
		_beat_at = now
		beats += 1
		feel.hit(Tuning.f("cover.strong_hit_J"))
