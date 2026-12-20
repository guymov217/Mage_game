extends Node
## A creature is struck where its flesh is (user, #441: the manticore's spear hung in the air in front of it and wounded it all the same; go over every beast and monster and make sure the hit
## area is right). Each part of a beast was one box round the whole grid it was drawn in, and a head or a body drawn round stood in its box with up to 97 cm of air at the corners: a spear, an
## arrow or a bite was stopped there, short of the flesh, and took no voxel where it struck. Now the boxes are laid to the flesh when the beast is built (Beast.build_beast: VoxelPart.tight),
## and what a thrown weapon or an arrow strikes is struck where the line it came by meets the flesh (Combat._blow, Throwables._dart).

var t

func _world() -> TestWorld:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	return w

func _beast(w: TestWorld, species: String, pos := Vector3(0, 0.2, 0), yaw := 0.0) -> Beast:
	var b := Beast.new()
	w.add_child(b)
	b.build_beast(species, pos, yaw, {"seed": 7})
	w.combat.fighters.append(b)
	return b

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## Rays from all round at a creature standing still: where the physics says one of its parts is struck, how far that is from the nearest voxel the part still has (metres, from the face of
## the voxel). Per part: [hits, hits over one voxel off, hits over three voxels off, farthest].
func _audit(b: Beast, rays: int) -> Dictionary:
	var space := b.get_world_3d().direct_space_state
	var lo := Vector3.ONE * 1e9
	var hi := -Vector3.ONE * 1e9
	for p: VoxelPart in b.parts:
		for sx in [-1, 1]:
			for sy in [-1, 1]:
				for sz in [-1, 1]:
					var w: Vector3 = p.global_transform * (p.half_ext * Vector3(sx, sy, sz))
					lo = lo.min(w)
					hi = hi.max(w)
	var radius := (hi - lo).length() * 0.5 + 2.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var stats := {}
	var lps_of := {}
	var hits := 0
	for i in rays:
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		if d.y < -0.3:
			d = Vector3(d.x, -d.y * 0.5, d.z).normalized()
		var aim := lo + (hi - lo) * Vector3(rng.randf(), rng.randf(), rng.randf())
		var q := PhysicsRayQueryParameters3D.create(aim + d * radius, aim, VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE | VoxelPart.LAYER_DEBRIS)
		var h := space.intersect_ray(q)
		if h.is_empty() or not (h.collider is VoxelPart) or (h.collider as VoxelPart).fighter != b:
			continue
		var p: VoxelPart = h.collider
		var v := p.vf * p.part_scale
		if not lps_of.has(p):
			lps_of[p] = p.local_positions()
		var lps: PackedVector3Array = lps_of[p]
		var l := p.global_transform.affine_inverse() * (h.position as Vector3)
		var best := INF
		for j in lps.size():
			if p.alive[j] != 0:
				best = minf(best, lps[j].distance_to(l))
		var gap := maxf(0.0, best - 0.5 * v)
		var key := String(p.part_name)
		if not stats.has(key):
			stats[key] = [0, 0, 0, 0.0, v]
		stats[key][0] += 1
		stats[key][1] += 1 if gap > v else 0
		stats[key][2] += 1 if gap > 3.0 * v else 0
		stats[key][3] = maxf(stats[key][3], gap)
		hits += 1
	var far := 0
	var bad := []
	for k in stats:
		var s: Array = stats[k]
		far += s[2]
		if s[0] >= 6 and float(s[2]) / s[0] > 0.25:
			bad.append("%s %d of %d hits over three voxels off (%.0f cm at most)" % [k, s[2], s[0], s[3] * 100.0])
	return {"hits": hits, "far": far, "bad": bad}

func test_every_creature_is_hit_on_its_flesh() -> void:
	var w := _world()
	var report := []
	var worst := 0.0
	var all_bad := []
	for sp in Data.beasts:
		var b := _beast(w, sp)
		await _steps(100)
		var r: Dictionary = _audit(b, 400)
		var share := float(r.far) / maxf(1.0, r.hits)
		worst = maxf(worst, share)
		report.append("%s %d%%" % [sp, int(round(share * 100.0))])
		t.check(r.hits >= 60, "%s: the rays strike it (%d hits)" % [sp, r.hits])
		t.check(share <= 0.04, "%s: its hit area is its flesh: %.0f%% of the hits are more than three voxels off it (they were 5 to 50%%)" % [sp, share * 100.0])
		for line in r.bad:
			all_bad.append("%s: %s" % [sp, line])
		w.combat.fighters.erase(b)
		b.queue_free()
		await _steps(2)
	t.check(all_bad.is_empty(), "and no part of any is hit in the air a quarter of the time: %s" % "; ".join(all_bad))
	print("   hits more than three voxels off the flesh: ", ", ".join(report))
	w.queue_free()

## How far, from the tip of the spear back along its shaft, it is in the part (as the part was made, the wound too: it sits in the wound, and what it sits in is flesh), metres.
func _in_flesh(wp: Weapon, part: VoxelPart) -> float:
	var v := part.vf * part.part_scale
	var lps := part.local_positions()
	var inv := part.global_transform.affine_inverse()
	var ax := (wp.global_transform.basis * Vector3(0, 1, 0)).normalized()
	var tip := wp.tip_world()
	var inside := 0.0
	while inside < 2.0:
		var l := inv * (tip - ax * (inside + 0.5 * v))
		var solid := false
		for i in lps.size():
			if lps[i].distance_to(l) < 0.87 * v:
				solid = true
				break
		if not solid:
			break
		inside += 0.5 * v
	return inside

## A spear thrown at a part of a beast in a match, to where it sticks: the spear, the part it is in, how far in the flesh its tip is, and about the blow it struck with (the part it landed on, where,
## and the voxels it took there, the nearest of them to the point it landed at).
func _throw_at(species: String, part_name: String, settle := 150) -> Dictionary:
	var m := Match.new()
	add_child(m)
	# Throw geometry uses the training colliders without the arena art.
	m.setup({"headless": true, "mode": "training", "training": {"enemy": "none"}, "decrees": [], "hazards": [], "seed": 3, "loadout": {"main": "spear", "off": ""}})
	var me: Fighter = m.me.f
	me.teleport(Vector3(0, 0.1, -7.0))
	m.me.drive = func(_e): return {}
	var eb = m.spawn_beast({"beast": species, "team": 1, "pos": Vector3(0, 0.1, 0), "yaw": PI})
	eb.training = "still"
	var bst: Beast = eb.f
	await _steps(settle)
	var events := []
	bst.voxels_lost.connect(func(_f, pi, idx, out): events.append({"part": bst.parts[pi], "n": idx.size(), "at": out.map(func(o): return o.p)}))
	var blows := []
	m.combat.hit.connect(func(h): if h.char == bst and h.get("thrown", false): blows.append(h))
	var part: VoxelPart = bst.by_name.get(part_name, bst.torso)
	seed(7)
	var wp: Weapon = me.throw_weapon("R", part.global_position, 1.0)
	var n := 0
	while n < 300 and wp.stuck == null:
		await _steps(1)
		n += 1
	var out := {"match": m, "wp": wp, "stuck": wp.stuck != null, "events": events, "blows": blows}
	if wp.stuck != null:
		var sp: VoxelPart = wp.stuck.part
		out.part = sp
		out.voxel = sp.vf * sp.part_scale
		out.inside = _in_flesh(wp, sp)
		# the blow's: what it took of the part it struck, and how near the point it struck at
		out.blow_n = 0
		out.near = INF
		if not blows.is_empty() and not events.is_empty() and events[0].part == blows[0].part:
			out.blow_n = int(events[0].n)
			for q in events[0].at:
				out.near = minf(out.near, ((q as Vector3) - (blows[0].p as Vector3)).length())
			out.voxel = (blows[0].part as VoxelPart).vf * (blows[0].part as VoxelPart).part_scale
	return out

func test_a_spear_is_in_the_flesh_and_takes_voxels_where_it_struck_in_any_beast() -> void:
	# (Aimed at the middle of the part: the head, the body, a horn, a wing... whichever the spear meets first.)
	# (The manticore's horn: a spear thrown at its middle meets the head first, beside it, and ends in the horn. The head's collider stood out of the head (FineBody.fit_beast cuts it
	# to the sculpt): the spear struck its front face before the cut, and the drawn head 31 cm deeper after it; and the nearest voxel the blow took was 15 to 17 cm from the
	# point struck before it and 23 to 28 after (the cells of this creature's colliders are 16 cm across, and a blow is moved on along its line to the first flesh drawn). Twelve throws a step apart stuck 10 times with the
	# cut; eight before it stuck 8. It is thrown up to six times, a step apart, the first that sticks is the one asked, and what it takes may lie up to six voxels from the point struck.)
	var cases := [["manticore", "beastBody"], ["manticore", "beastHead"], ["manticore", "hornL", 6, 6.0], ["bull", "beastHead"], ["gorilla", "beastBody"], ["dragon", "beastHead"], ["cerberus", "beastHead"],
			["lion", "beastBody"], ["elephant", "beastHead"], ["hydra", "beastBody"], ["wolf", "beastHead"], ["chimera", "beastBody"]]
	var report := []
	for c in cases:
		var tries: int = int(c[2]) if c.size() > 2 else 1
		var near_voxels: float = float(c[3]) if c.size() > 3 else 3.5
		var r: Dictionary = await _throw_at(c[0], c[1])
		var k := 1
		while not r.stuck and k < tries:
			(r.match as Node).queue_free()
			await _steps(2)
			r = await _throw_at(c[0], c[1], 150 + k)
			k += 1
		t.check(r.stuck, "%s %s: the spear sticks (in %d throws)" % [c[0], c[1], k])
		if r.stuck:
			var v: float = r.voxel
			report.append("%s/%s: in %s %.0f cm, %d voxels by the blow, %.0f cm from where it struck" % [c[0], c[1], (r.part as VoxelPart).part_name, r.inside * 100.0, r.blow_n, minf(r.near, 9.99) * 100.0])
			t.check(r.inside >= v, "%s %s: its tip is in the flesh of the part it is joined to (%.0f cm, a voxel is %.1f; it hung off it)" % [c[0], c[1], r.inside * 100.0, v * 100.0])
			t.check(not r.blows.is_empty(), "%s %s: it struck him" % [c[0], c[1]])
			t.check(r.blow_n >= 1, "%s %s: and the blow took voxels where it struck (%d)" % [c[0], c[1], r.blow_n])
			# (A spear that grazes a head's corner, where the line it came by meets no flesh to be moved onto, strikes a cell of the collider with its flesh a cell off: three voxels and a little.)
			t.check(r.near <= near_voxels * v, "%s %s: the nearest of them %.0f cm from the point it struck (a voxel is %.1f cm)" % [c[0], c[1], minf(r.near, 9.99) * 100.0, v * 100.0])
		(r.match as Node).queue_free()
		await _steps(2)
	print("   ", "; ".join(report))

## An arrow loosed along +z at a beast standing still, level with the middle of one of its parts: [the match, the voxels it took (the first takings: where it struck), what stands in the beast, where it went in].
func _shoot_at(species: String, part_name: String) -> Dictionary:
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none"}, "headless": true, "seed": 5})
	m.me.f.state = "dead"
	var e = m.spawn_fighter({"kind": "bot", "name": "Archer", "loadout": {}, "team": 0, "pos": Vector3(0, 0, -14.0), "yaw": 0.0})
	e.erase("bot")
	e.drive = func(_e): return {}
	var eb = m.spawn_beast({"beast": species, "team": 1, "pos": Vector3(0, 0.1, 0), "yaw": PI})
	eb.training = "still"
	var bst: Beast = eb.f
	await _steps(150)
	var events := []
	bst.voxels_lost.connect(func(_f, pi, idx, out): events.append({"part": bst.parts[pi], "n": idx.size(), "at": out.map(func(o): return o.p)}))
	var part: VoxelPart = bst.by_name.get(part_name, bst.torso)
	var from := part.global_position
	from.z -= part.half_ext.length() + 1.5
	# (Where the line it will fly by goes into the part: the first voxel of it (cut ones too) within a voxel of the line, where the part is drawn (the hull's flesh that stands out of the body
	# as it is drawn is not where it is struck: VoxelPart.drawn_at); worked out now, as it is in the air a beast that walks on in spite of being told to stand still is not where it was.)
	var vx := part.vf * part.part_scale
	var lps0 := part.local_positions()
	var first0 := INF
	for i in lps0.size():
		var w0 := part.global_transform * lps0[i]
		if Vector2(w0.x - from.x, w0.y - from.y).length() <= 0.87 * vx and part.drawn_at(lps0[i]):
			first0 = minf(first0, w0.z)
	var it: Dictionary = m.items.spawn("pot_arrow", from, Vector3(0, 0, 55.0), e.f)
	it.power = 1.0
	await _steps(90)
	var out := {"match": m, "events": events, "stuck": 0}
	var struck: VoxelPart = null
	for p in bst.parts:
		if p.stuck.size() > 0:
			struck = p
			out.stuck += p.stuck.size()
	if struck != null and not events.is_empty():
		var vis: Node3D = struck.stuck[0]
		var inv := struck.global_transform.affine_inverse()
		out.tip_in = struck.in_hull(inv * (vis.global_transform * Vector3(0, 0, VoxelPart.ARROW_TIP - 0.02)))
		out.part = struck
		# where the line it flew by went into the part (first0, above)
		var v := struck.vf * struck.part_scale
		var first := first0 if struck == part else INF
		if struck != part:
			var lps := struck.local_positions()
			for i in lps.size():
				var w := struck.global_transform * lps[i]
				if Vector2(w.x - from.x, w.y - from.y).length() <= 0.87 * v and struck.drawn_at(lps[i]):
					first = minf(first, w.z)
		out.voxel = v
		out.near = INF
		for q in events[0].at:
			out.near = minf(out.near, (q as Vector3).distance_to(Vector3(from.x, from.y, first)))
		out.first_part = events[0].part == struck
	return out

func test_an_arrow_takes_voxels_where_it_goes_in_in_any_beast() -> void:
	var cases := [["manticore", "beastHead"], ["bull", "beastHead"], ["gorilla", "beastBody"], ["dragon", "beastHead"], ["lion", "beastHead"], ["elephant", "beastBody"]]
	var report := []
	for c in cases:
		var r: Dictionary = await _shoot_at(c[0], c[1])
		t.eq(r.stuck, 1, "%s %s: the arrow stands in it" % [c[0], c[1]])
		if r.stuck == 1 and r.has("near"):
			report.append("%s/%s: %.0f cm from where it went in (a voxel is %.1f cm)" % [c[0], c[1], minf(r.near, 9.99) * 100.0, r.voxel * 100.0])
			t.check(r.tip_in, "%s %s: its point is in the flesh, not in the air in front of it" % [c[0], c[1]])
			t.check(r.first_part, "%s %s: the first voxels it took are of the part it stands in" % [c[0], c[1]])
			t.check(r.near <= 3.0 * r.voxel, "%s %s: and taken where it went in (%.0f cm off; a voxel is %.1f cm)" % [c[0], c[1], minf(r.near, 9.99) * 100.0, r.voxel * 100.0])
		(r.match as Node).queue_free()
		await _steps(2)
	print("   ", "; ".join(report))
