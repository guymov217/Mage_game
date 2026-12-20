extends Node
## THE BODY CAN BE CUT IN TWO BY A SPELL (CLAUDE.md, Guy's order; DESIGN "גוף נחתך לשניים"): a great cut (a spell's blade,
## HitEvent kind "cut" with its edge line, through SpellHits.apply) through a wizard's trunk splits him in two along the line
## it cut, Wrecksmith's halving (Fighter._drop_half): the hips with both legs a body of their own (a Chunk, the thighs pinned
## to it), he keeps the head and the arms.
## - level at the waist, slanting down across the chest, from the front tilted: in two within MAXB blows, never on the first;
##   the cut's plane follows the blade (within PLANE_TOL); bone (the spine) and the inside (flesh, organs) at both faces,
##   the half drawn of its fine cells (flesh and bone at its face), the trunk's face drawn from inside and bleeding; death
##   "bisect" and the round is over; the halves come apart and he goes down;
## - one huge first cut never; medium cuts (30 N s) never however many (what they cut loose stays on him), the next great one
##   does (wizard.bisect_min_J);
## - a trap (can_sever false) never, however often it cuts;
## - one spell severs at most one part: one HitEvent on a trunk and a forearm both ready to come off takes one.

var t

const MAXB := 10
const GAP := 4
const SPEED := 22.0
const J := 60.0           # a large cut (a large bolt's momentum)
const PLANE_TOL := 25.0   # degrees


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _open(sd: int) -> Courtyard:
	seed(sd)
	var c := Courtyard.open(self, true)
	await _steps(60)
	return c


func _close(c: Courtyard) -> void:
	c.queue_free()
	Physique.forced = ""
	await _steps(2)


## A cut on the trunk of `f` at height `y` (trunk-local) by angle `ang`: "across" from his side, level; "oblN" from his side
## slanting N degrees down; "frontN" from his front, the edge tilted N degrees.
func _setup(f: Fighter, y: float, ang: String) -> Dictionary:
	var p := f.torso
	var S := Vector3(1, 0, 0)
	var F := Vector3(0, 0, 1)
	var dn := Vector3(0, -1, 0)
	var v := S
	var e := F
	if ang.begins_with("obl"):
		var a := deg_to_rad(float(ang.trim_prefix("obl")))
		v = (S * cos(a) + dn * sin(a)).normalized()
	elif ang.begins_with("front"):
		var a := deg_to_rad(float(ang.trim_prefix("front")))
		v = -F
		e = (S * cos(a) + dn * sin(a)).normalized()
	var np := e.cross(v).normalized()
	var vfs := p.vf * p.part_scale
	var c := Vector3(0.0, y, 0.0)
	var lps := p.local_positions()
	var best := INF
	var at := c
	for i in lps.size():
		if not p.alive[i]:
			continue
		var d: Vector3 = lps[i] - c
		if absf(d.dot(np)) < vfs and absf(d.dot(e)) < 0.6 * vfs and d.dot(v) < best:
			best = d.dot(v)
			at = lps[i]
	return {"f": f, "p": p, "ang": ang, "c": c, "v": v, "e": e, "np": np, "lp": at - v * 0.5 * vfs, "blows": 0, "off": -1,
		"pts": [], "res": {}}


func _ev(s: Dictionary, jj: float, can_sever := true) -> HitEvent:
	var p: VoxelPart = s.p
	var b := p.global_transform.basis.orthonormalized()
	var ev := HitEvent.new()
	ev.kind = "cut"
	ev.school = "air"
	ev.point = p.global_transform * (s.lp as Vector3)
	ev.velocity = (b * (s.v as Vector3)) * SPEED
	SpellHits.set_edge(ev, b * (s.e as Vector3))
	ev.mass_kg = jj / SPEED
	ev.can_sever = can_sever
	return ev


## One spell cut on the trunk (the hp kept up: only the voxels decide). Records the slot the blades took (not the half).
func _strike(s: Dictionary, jj := J, can_sever := true) -> Dictionary:
	var f: Fighter = s.f
	var p: VoxelPart = s.p
	p.hp = 1000.0
	f.head.hp = 1000.0
	f.blood = 100.0
	var lps := p.local_positions()
	var res := SpellHits.apply(_ev(s, jj, can_sever), f, p)
	s.blows = int(s.blows) + 1
	var half: Variant = res.get("half_idx")
	for r: Dictionary in (res.get("removed", []) as Array):
		if r.get("part") == p and not (half != null and (r.indices as Array).size() == (half as PackedInt32Array).size()):
			for i in (r.indices as Array):
				(s.pts as Array).append(lps[int(i)])
	if res.has("half_piece") and int(s.off) < 0:
		s.off = s.blows
		s.res = res
	return res


func _thin_normal(pts: Array) -> Vector3:
	var m := Vector3.ZERO
	for q: Vector3 in pts:
		m += q
	m /= float(maxi(1, pts.size()))
	var best := INF
	var out := Vector3.ZERO
	var N := 900
	for k in N:
		var yy := 1.0 - float(k) / float(N - 1)
		var r := sqrt(maxf(0.0, 1.0 - yy * yy))
		var th := PI * (3.0 - sqrt(5.0)) * float(k)
		var n := Vector3(cos(th) * r, yy, sin(th) * r)
		var lo := INF
		var hi := -INF
		for q: Vector3 in pts:
			lo = minf(lo, q.dot(n))
			hi = maxf(hi, q.dot(n))
		if hi - lo < best:
			best = hi - lo
			out = n
	return out


func _ang(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(acos(clampf(absf(a.normalized().dot(b.normalized())), 0.0, 1.0)))


## What lies within 3 voxels of the cut's plane on each side: [bone on him, inside (organ or flesh, not skin) on him, bone in
## the half, organs in the half].
func _faces(s: Dictionary) -> Array:
	var p: VoxelPart = s.p
	var vfs := p.vf * p.part_scale
	var lps := p.local_positions()
	var m := Vector3.ZERO
	for q: Vector3 in s.pts:
		m += q
	m /= float(maxi(1, (s.pts as Array).size()))
	var np := _thin_normal(s.pts)
	var half: PackedInt32Array = (s.res as Dictionary).get("half_idx", PackedInt32Array())
	var inh := {}
	for i in half:
		inh[i] = true
	var out := [0, 0, 0, 0]
	for i in lps.size():
		if absf(((lps[i] as Vector3) - m).dot(np)) > 3.0 * vfs:
			continue
		if inh.has(i):
			out[2] += int(p.bone[i])
			out[3] += int(p.organ[i] != Anatomy.NONE)
		elif p.alive[i]:
			out[0] += int(p.bone[i])
			out[1] += int(not p.bone[i])
	return out


## The half's drawing (its fine cells, as the game draws the piece): [flesh cells, bone cells].
func _piece_kinds(piece: Node) -> Array:
	var cells := piece.get_node_or_null("cells") as MultiMeshInstance3D if piece != null else null
	if cells == null:
		return [0, 0]
	var buf: PackedFloat32Array = cells.multimesh.buffer
	var flesh := 0
	var bone := 0
	for o in range(0, buf.size() - 19, 20):
		var kd := roundi(buf[o + 16] * 16.0)
		flesh += int(kd == 9)
		bone += int(kd == 6)
	return [flesh, bone]


func _run(cases: Array, jj := J) -> void:
	for r in MAXB:
		var any := false
		for s: Dictionary in cases:
			if int(s.off) > 0:
				continue
			any = true
			_strike(s, jj)
		if not any:
			break
		await _steps(GAP)


func test_cut_in_two_level_slanted_and_from_the_front() -> void:
	var plan := [[[-0.12, "across"], [0.04, "obl30"]], [[-0.08, "front25"]]]
	for k in plan.size():
		var c := await _open(41 + k)
		var cases := []
		var why := {}
		for wi in (plan[k] as Array).size():
			var f := (c.wizards[wi] as Wizard).f
			var pc: Array = plan[k][wi]
			cases.append(_setup(f, float(pc[0]), String(pc[1])))
			why[wi] = []
			f.died.connect(func(_f: Fighter, w: String) -> void: (why[wi] as Array).append(w))
		var y0 := []
		for s: Dictionary in cases:
			y0.append((s.p as VoxelPart).global_position.y)
		await _run(cases)
		var faces := []
		for s: Dictionary in cases:
			faces.append(_faces(s))
		await _steps(180)
		for wi in cases.size():
			var s: Dictionary = cases[wi]
			var f: Fighter = s.f
			var p: VoxelPart = s.p
			var tag := "%s at %.2f" % [s.ang, float(plan[k][wi][0])]
			if not t.check(int(s.off) >= 2, "%s: in two within %d blows, never on the first (at blow %d)" % [tag, MAXB, int(s.off)]):
				continue
			var res: Dictionary = s.res
			t.check((res.get("halved", []) as Array).has("thighL") and (res.get("halved", []) as Array).has("thighR"), "%s: the hips went with both legs (%s)" % [tag, str(res.get("halved"))])
			var err := _ang(_thin_normal(s.pts), s.np)
			t.check(err <= PLANE_TOL, "%s: the cut runs along the blade (%.0f degrees off, %d voxels)" % [tag, err, (s.pts as Array).size()])
			var fc: Array = faces[wi]
			t.check(int(fc[0]) > 0 and int(fc[2]) > 0, "%s: bone at both faces (his %d, the half's %d)" % [tag, int(fc[0]), int(fc[2])])
			t.check(int(fc[1]) > 20 and int(fc[3]) > 0, "%s: the inside at both faces, never hollow (his flesh %d, the half's organs %d)" % [tag, int(fc[1]), int(fc[3])])
			t.check(bool(p.fine.get("inner_on", false)) and p.stump, "%s: his face drawn from inside, bleeding" % tag)
			var piece: Variant = res.get("half_piece")
			var pk := _piece_kinds(piece if piece is Node and is_instance_valid(piece) else null)
			t.check(int(pk[0]) > 50 and int(pk[1]) > 0, "%s: the half is drawn of its own flesh and bone (flesh %d, bone %d cells)" % [tag, int(pk[0]), int(pk[1])])
			t.check(f.state == "dead" and why[wi] == ["bisect"], "%s: cut in two is death by bisect (%s %s)" % [tag, f.state, str(why[wi])])
			if piece is Node3D and is_instance_valid(piece):
				var gap := (piece as Node3D).global_position.distance_to(p.global_position)
				t.check(gap > 0.3, "%s: the halves came apart (%.2f m)" % [tag, gap])
			t.check(p.global_position.y < float(y0[wi]) - 0.4, "%s: his upper half dropped (%.2f m to %.2f)" % [tag, float(y0[wi]), p.global_position.y])
		t.check(c.rules.over and c.rules.cause == "bisect", "the round is over by bisect (%s %s)" % [str(c.rules.over), c.rules.cause])
		await _close(c)


func test_never_on_the_first_blow_nor_by_medium_cuts() -> void:
	var c := await _open(43)
	var fa := (c.wizards[0] as Wizard).f
	var s := _setup(fa, -0.12, "across")
	var r1 := _strike(s, 400.0)
	t.check(not r1.has("half_piece") and bool(r1.get("stage_one", false)), "one huge cut on a whole trunk does not cut him in two (stage one)")
	await _steps(GAP)
	var fb := (c.wizards[1] as Wizard).f
	var m := _setup(fb, 0.04, "across")
	for k in 14:
		_strike(m, 30.0)
		await _steps(GAP)
	t.check(int(m.off) < 0 and fb.state != "dead", "medium cuts (30 N s) never cut him in two, however many (%d; %d loose lump(s) held on)" % [int(m.blows), fb.torso.loose_lumps().size()])
	_strike(m, J)
	await _steps(GAP)
	t.check(int(m.off) > 0, "the next great cut does")
	await _close(c)


func test_traps_never_cut_him_in_two() -> void:
	var c := await _open(47)
	var f := (c.wizards[1] as Wizard).f
	var s := _setup(f, -0.12, "across")
	for k in 14:
		_strike(s, J, false)
		await _steps(GAP)
	t.check(int(s.off) < 0 and f.state != "dead" or (f.state == "dead" and not f.torso.severed and int(s.off) < 0), "a trap's cuts never cut him in two (%d cuts, %s)" % [int(s.blows), f.state])
	t.check(not c.rules.over or c.rules.cause != "bisect", "nor end the round by it")
	await _close(c)


func test_one_spell_one_part() -> void:
	var c := await _open(53)
	var f := (c.wizards[0] as Wizard).f
	var s := _setup(f, -0.12, "across")
	var fo: VoxelPart = f.by_name["forearmL"]
	# The trunk cut deep (stage one done, not through) and the forearm cut most of the way.
	for k in 3:
		_strike(s, J)
		await _steps(GAP)
	t.check(int(s.off) < 0, "three cuts: not yet in two")
	var fb := fo.global_transform.basis.orthonormalized()
	var lps := fo.local_positions()
	var mid := Vector3.ZERO
	var n := 0
	for i in lps.size():
		if fo.alive[i] and fo.fy[i] == fo.grid.y / 2:
			mid += lps[i]
			n += 1
	mid /= float(maxi(1, n))
	var fev := func(jj: float) -> HitEvent:
		var ev := HitEvent.new()
		ev.kind = "cut"
		ev.school = "air"
		ev.point = fo.global_transform * (mid - Vector3(fo.half_ext.x + 0.01, 0, 0))
		ev.velocity = (fb * Vector3(1, 0, 0)) * SPEED
		SpellHits.set_edge(ev, fb * Vector3(0, 0, 1))
		ev.mass_kg = jj / SPEED
		return ev
	for k in 2:
		fo.hp = 1000.0
		SpellHits.apply(fev.call(J), f, fo)
		await _steps(GAP)
	t.check(not fo.severed, "the forearm ready to come off, still on")
	# ONE spell (one HitEvent) through the HitQueue on both: the trunk and the forearm.
	var ev: HitEvent = _ev(s, 120.0)
	f.torso.hp = 1000.0
	fo.hp = 1000.0
	c.hits.push(ev, f, f.torso, -1.0, ev.point)
	c.hits.push(ev, f, fo, -1.0, (fev.call(120.0) as HitEvent).point)
	await _steps(12)
	var halved := f.state == "dead" and c.rules.cause == "bisect"
	t.check(int(halved) + int(fo.severed) <= 1, "one spell takes off one part at most (cut in two %s, forearm off %s)" % [str(halved), str(fo.severed)])
	await _close(c)
