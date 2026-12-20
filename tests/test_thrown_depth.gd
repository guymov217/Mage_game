extends Node
## What is thrown or shot goes into him by how hard it came and how keen it is, and where it struck (user, #441: the thrown spear is not really stuck in the opponent, a little in the air;
## then: every weapon is to go in by the strength of the throw and the sharpness of the blade, and only if it is sharp at all, as it was, but looking more real). The spear's own are in
## test_spear_sticks; these are the rest: a spear thrown harder goes in further, one with a dulled edge less far, what is not sharp does not stick, a dagger, a sword, an axe and a
## falx are in the flesh of a man and of a bull (they stood 13 to 27 cm off the bull's head, in the air, taking nothing of it), an arrow goes in as far as the bow was drawn.

var t

func _world() -> TestWorld:
	var w := TestWorld.new()
	add_child(w)
	w.ready_arena()
	return w

func _step(w: Node, n: int) -> void:
	for i in n:
		if w is TestWorld:
			for f in w.fighters:
				f.control(1.0 / 120.0, {})
		await get_tree().physics_frame

## Whether the part has a voxel (living or cut out) round that point, as near as the middle of the next cell.
func _solid(lps: PackedVector3Array, inv: Transform3D, p: Vector3, voxel: float) -> bool:
	var l := inv * p
	for i in lps.size():
		if lps[i].distance_to(l) < 0.87 * voxel:
			return true
	return false

## How far, from `tip` back along `dir`, the part is under it (the part as it was made, the wound too), metres.
func _inside(part: VoxelPart, tip: Vector3, dir: Vector3) -> float:
	var v := part.vf * part.part_scale
	var lps := part.local_positions()
	var inv := part.global_transform.affine_inverse()
	var inside := 0.0
	while inside < 1.0 and _solid(lps, inv, tip - dir * (inside + 0.5 * v), v):
		inside += 0.5 * v
	return inside

## A spear thrown from four metres at a man's belly, as hard as `power` and with an edge dulled by `dull`: how far in it is, metres (-1: it did not stick).
func _spear_depth(power: float, dull := 0.0) -> float:
	var w := _world()
	var a := w.fighter(Vector3(0, 0, 0), 0.0, {"main": "spear"}, {"name": "A", "slot": 0})
	if dull > 0.0:
		(a.weapons.R as Weapon).dull = dull
	var b := w.fighter(Vector3(0, 0, 4.0), PI, {}, {"name": "B", "slot": 1})
	await _step(w, 90)
	seed(7)
	var wp: Weapon = a.throw_weapon("R", b.torso.global_position, power)
	var n := 0
	while n < 240 and wp.stuck == null and wp.thrown_t > 0.0:
		await _step(w, 1)
		n += 1
	var out := -1.0
	if wp.stuck != null:
		out = _inside(wp.stuck.part, wp.tip_world(), (wp.global_transform.basis * Vector3(0, 1, 0)).normalized())
	w.queue_free()
	return out

func test_a_harder_throw_goes_in_further() -> void:
	var rows := []
	for pw in [1.0, 0.6, 0.3]:
		rows.append(await _spear_depth(pw))
	print("   a spear thrown at full, six tenths and three tenths: %s cm in" % str(rows.map(func(d): return snappedf(d * 100.0, 1.0))))
	t.check(rows.all(func(d): return d >= 0.03), "it sticks and is in him, the weakest too (%s)" % str(rows))
	t.check(rows[0] > rows[1] + 0.015 and rows[1] > rows[2] + 0.015, "and the harder it was thrown the further in (%.0f, %.0f, %.0f cm)" % [rows[0] * 100.0, rows[1] * 100.0, rows[2] * 100.0])

func test_an_edge_gone_dull_goes_in_less_far() -> void:
	var keen: float = await _spear_depth(1.0)
	var dull: float = await _spear_depth(1.0, 0.4)
	print("   the same throw with the edge sharp and dulled by two fifths: %.0f and %.0f cm in" % [keen * 100.0, dull * 100.0])
	t.check(dull >= 0.03, "a dull one sticks yet (%.0f cm)" % (dull * 100.0))
	t.check(dull < keen - 0.03, "but not as far in as a keen one (%.0f against %.0f cm)" % [dull * 100.0, keen * 100.0])

func test_what_is_not_sharp_does_not_stick() -> void:
	# (As it always was: only a point or an edge that is keen enough and lands the right way stays in him.)
	for kind in ["hammer", "rudis", "warhammer"]:
		var w := _world()
		var a := w.fighter(Vector3(0, 0, 0), 0.0, {"main": kind}, {"name": "A", "slot": 0})
		var b := w.fighter(Vector3(0, 0, 4.0), PI, {}, {"name": "B", "slot": 1})
		await _step(w, 90)
		var wp: Weapon = a.throw_weapon("R", b.torso.global_position, 1.0)
		await _step(w, 120)
		t.check(wp != null and wp.stuck == null, "%s does not stick in him" % kind)
		w.queue_free()

## A weapon of `kind` thrown at a man four metres off, or a bull six (`dist`: or as far as this), at its middle: how it sits in him, {stuck, in (its keen voxels that are in the part), gap (metres from its keen
## voxel nearest to flesh that lives), took (the voxels his parts lost, in the order)}.
func _throw_kind(kind: String, target: String, seed_ := 7, off := Vector3.ZERO, dist := -1.0) -> Dictionary:
	var m := Match.new()
	add_child(m)
	# Throw geometry uses the training colliders without the arena art.
	m.setup({"headless": true, "mode": "training", "training": {"enemy": "none"}, "decrees": [], "hazards": [], "seed": 3, "loadout": {"main": kind, "off": ""}})
	var me: Fighter = m.me.f
	me.teleport(Vector3(0, 0.1, -(dist if dist > 0.0 else (4.0 if target == "man" else 6.0))))
	m.me.drive = func(_e): return {}
	var tf: Fighter
	if target == "bull":
		var eb = m.spawn_beast({"beast": "bull", "team": 1, "pos": Vector3(0, 0.1, 0), "yaw": PI})
		eb.training = "still"
		tf = eb.f
	else:
		var v = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": Vector3(0, 0.1, 0), "yaw": PI})
		v.erase("bot")
		v.drive = func(_e): return {}
		tf = v.f
	for i in 150:
		await get_tree().physics_frame
	var took := []
	tf.voxels_lost.connect(func(_f, pi, idx, _o): took.append("%s -%d" % [tf.parts[pi].part_name, idx.size()]))
	var aim: VoxelPart = tf.by_name.get("beastBody" if target == "bull" else "torso", tf.torso)
	seed(seed_)
	var wp: Weapon = me.throw_weapon("R", aim.global_position + off, 1.0)
	var n := 0
	while n < 300 and wp.stuck == null and wp.thrown_t > 0.0:
		await get_tree().physics_frame
		n += 1
	for i in 60:
		await get_tree().physics_frame
	var out := {"m": m, "stuck": wp.stuck != null, "in": 0, "keen": 0, "gap": INF, "took": took}
	if wp.stuck != null:
		var sp: VoxelPart = wp.stuck.part
		var v0 := sp.vf * sp.part_scale
		var lps := sp.local_positions()
		var inv := sp.global_transform.affine_inverse()
		for i in wp.vox.size():
			if wp.alive.size() > i and wp.alive[i] == 0:
				continue
			var vv: Array = wp.vox[i]
			if vv[4] != "edge" and vv[4] != "point":
				continue
			out.keen += 1
			var l: Vector3 = inv * (wp.global_transform * (Vector3(vv[0], vv[1], vv[2]) * wp.vs))
			var near := INF
			var nearl := INF
			for j in lps.size():
				var d := lps[j].distance_to(l)
				near = minf(near, d)
				if sp.alive[j] != 0:
					nearl = minf(nearl, d)
			if near < 0.87 * v0:
				out["in"] += 1
			out.gap = minf(out.gap, nearl)
	return out

func test_every_sharp_weapon_thrown_is_in_the_flesh_of_a_man_and_of_a_bull() -> void:
	var report := []
	for target in ["man", "bull"]:
		for kind in ["dagger", "gladius", "axe", "falx"]:
			# (A sword or an axe turns end over end, and stays in him only where its edge or its point lands first, the flat of it or its haft glances off: which it does depends on how far it has
			# turned when it arrives, and so on where the first of the box round him stands. A few throws, each at a place a little off the last, and it sticks in one of them.
			# And the bull's head, cut to the sculpt it is drawn as (#444: 58% of the blows on it struck air), is a narrower mark: a gladius thrown at it from 4 to 6 m stuck in 10 of 33 throws, where it stuck in
			# every one of the 33 into the box it stood out of (what it touched first was its flat or its guard and not its edge, at 5 m, and by how far it had flown). So at a bull the three throws at the height
			# of its head are tried too, and three nearer places to throw from.)
			var r: Dictionary = {}
			var offs := [Vector3.ZERO, Vector3(0, -0.35, 0), Vector3(0.3, 0, 0), Vector3(-0.3, 0, 0), Vector3(0, 0.3, 0), Vector3(0.3, -0.3, 0), Vector3(-0.3, -0.3, 0)]
			if target == "bull":
				offs += [Vector3(0, -0.4, 0), Vector3(-0.2, -0.4, 0), Vector3(0.2, -0.4, 0)]
			for dist in ([-1.0] if target == "man" else [-1.0, 5.8, 5.2, 4.6]):
				for off in offs:
					r = await _throw_kind(kind, target, 7, off, dist)
					if r.stuck:
						break
					(r.m as Node).queue_free()
				if r.stuck:
					break
			t.check(r.stuck, "%s: the %s sticks in the %s" % [kind, kind, target])
			if r.stuck:
				report.append("%s/%s: %d of %d keen voxels in, %.1f cm off living flesh, took %s" % [target, kind, r["in"], r.keen, r.gap * 100.0, str(r.took)])
				t.check(r["in"] >= 3, "%s in the %s: its keen part is in him (%d of %d voxels)" % [kind, target, r["in"], r.keen])
				t.check(r.gap <= 0.05, "%s in the %s: and not in the air before him (%.1f cm from living flesh; 13 to 27 cm off the bull before)" % [kind, target, r.gap * 100.0])
				t.check(not r.took.is_empty(), "%s in the %s: and it took voxels of him (%s)" % [kind, target, str(r.took)])
			(r.m as Node).queue_free()
	print("   ", "\n   ".join(report))

## An arrow or a bolt shot at a part of a man or a bull from three metres, drawn as `power`: how far its point is in the part it stands in (metres), how far from flesh that lives (metres), and
## what it took of him ({"in", "gap", "took"}); -1 for in when none stands.
func _shoot(type: String, target: String, part_name: String, dy: float, power: float) -> Dictionary:
	var m := Match.new()
	add_child(m)
	m.setup({"headless": true, "mode": "training", "training": {"enemy": "none"}, "decrees": [], "hazards": [], "seed": 3})
	# The tip measurement below uses the projectile mesh, not the scenery.
	m.items.headless = false
	var me: Fighter = m.me.f
	me.teleport(Vector3(0, 0.1, -6.0))
	m.me.drive = func(_e): return {}
	var tf: Fighter
	if target == "bull":
		var eb = m.spawn_beast({"beast": "bull", "team": 1, "pos": Vector3(0, 0.1, 0), "yaw": PI})
		eb.training = "still"
		tf = eb.f
	else:
		var v = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": 1, "pos": Vector3(0, 0.1, 0), "yaw": PI})
		v.erase("bot")
		v.drive = func(_e): return {}
		tf = v.f
	for i in 150:
		await get_tree().physics_frame
	var took := []
	tf.voxels_lost.connect(func(_f, pi, idx, _o): took.append(idx.size()))
	var part: VoxelPart = tf.by_name.get(part_name, tf.torso)
	seed(21)
	var it: Dictionary = m.items.spawn(type, Vector3(part.global_position.x, part.global_position.y + dy, -3.0), Vector3(0, 0, 55.0), me)
	it.power = power
	for i in 60:
		await get_tree().physics_frame
	var out := {"in": -1.0, "gap": INF, "took": took}
	for p: VoxelPart in tf.parts:
		for vis in p.stuck:
			if not is_instance_valid(vis):
				continue
			var best := -INF
			for mi in (vis as Node3D).find_children("*", "MeshInstance3D", true, false):
				var aabb: AABB = (mi as MeshInstance3D).get_aabb()
				var tr: Transform3D = (vis as Node3D).global_transform.affine_inverse() * (mi as Node3D).global_transform
				for k in 8:
					best = maxf(best, (tr * aabb.get_endpoint(k)).z)
			var tip: Vector3 = (vis as Node3D).global_transform * Vector3(0, 0, best)
			var dir: Vector3 = ((vis as Node3D).global_transform.basis.z).normalized()
			out["in"] = _inside(p, tip, dir)
			var lps := p.local_positions()
			var l: Vector3 = p.global_transform.affine_inverse() * tip
			var g := INF
			var gl := INF
			for j in lps.size():
				g = minf(g, lps[j].distance_to(l))
				if p.alive[j] != 0:
					gl = minf(gl, lps[j].distance_to(l))
			out.gap = g
			out.gap_living = gl
	m.queue_free()
	return out

func test_an_arrow_goes_in_as_far_as_the_bow_was_drawn() -> void:
	var rows := []
	for pw in [1.0, 0.5, 0.25]:
		var r: Dictionary = await _shoot("pot_arrow", "man", "torso", 0.05, pw)
		rows.append(r["in"])
	print("   an arrow at a full, a half and a quarter draw: %s cm in" % str(rows.map(func(d): return snappedf(d * 100.0, 1.0))))
	t.check(rows[0] > rows[1] + 0.02 and rows[1] > rows[2] + 0.01, "the harder drawn the further in (%.0f, %.0f, %.0f cm)" % [rows[0] * 100.0, rows[1] * 100.0, rows[2] * 100.0])
	t.check(rows[2] >= 0.03, "and the weakest is in him (%.0f cm)" % (rows[2] * 100.0))
	t.check(rows[0] >= 0.09, "a full draw as far as it always went (%.0f cm; it went 11 to 15)" % (rows[0] * 100.0))
	# (A crossbow's bolt has the whole of the prod behind it however it is loosed.)
	var bolts := []
	for pw in [1.0, 0.25]:
		var r: Dictionary = await _shoot("pot_bolt", "man", "torso", 0.05, pw)
		bolts.append(r["in"])
	t.check(absf(bolts[0] - bolts[1]) < 0.01, "a bolt goes in as far at any draw (%.0f and %.0f cm)" % [bolts[0] * 100.0, bolts[1] * 100.0])

func test_an_arrow_at_a_bull_is_in_its_flesh_not_in_the_air_before_it() -> void:
	# (It struck the box round the bull's head, a hand's breadth or more off its flesh, and stood there with its point 16 to 22 cm from it.)
	for type in ["pot_arrow", "pot_bolt"]:
		var r: Dictionary = await _shoot(type, "bull", "beastBody", 0.0, 1.0)
		t.check(r["in"] >= 0.08, "%s: its point is in the bull (%.0f cm)" % [type, r["in"] * 100.0])
		# (From the flesh as it was made, the hole it cut in it too: the arrow stands in its own wound, the voxels it took where it struck, and what lives is farther off than that.)
		t.check(r.gap <= 0.06, "%s: and not in the air before it (%.1f cm from his flesh, %.1f cm from what lives of it)" % [type, r.gap * 100.0, r.gap_living * 100.0])
		t.check(not r.took.is_empty(), "%s: and it took voxels of the bull where it struck (%s)" % [type, str(r.took)])
