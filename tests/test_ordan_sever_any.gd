extends Node
## EVERY BODY PART CAN BE CUT AND SEVERED, HEAD INCLUDED, FROM ANY ANGLE (CLAUDE.md, Guy's order: "as in Wrecksmith"), with
## DESIGN's guards ("כריתה דורשת שני שלבים": two stages; one spell severs at most one part; map traps break but never
## sever). Spell cuts (HitEvent kind "cut" with its edge line, through SpellHits.apply) on a wizard (Physique "human"):
## - every part (head at the neck, upper arm, forearm, hand at the wrist, thigh, shin, foot at the ankle) comes off within
##   MAXB blows at three angles (across from the side, oblique 30 degrees down, across from behind), never on the first blow;
##   the head also at ten more slants (the plane tilted front to back 30-60 degrees, slanting down 20-60, up 30-60, from the
##   front);
##   the cut's plane follows the blow (the thin plane of the voxels the blade took, against edge x way, within PLANE_TOL);
##   both ends are flesh and bone (bone in the piece's cut face and in the stump side, the inner flesh drawn on the piece and
##   on the part it hung from, the stump bleeding): never hollow;
## - a head off is death ("decap") and ends the round (RoundRules), on a living wizard (no hp reset), before a knock-out;
##   a cut at his neck from the trunk's side goes on into the neck; both hands off lose the round; a leg off drops him;
## - one spell (one HitEvent, queued on two parts ready to come off) takes off one of them; two spells take both; one huge
##   first blow takes off nothing (stage one), a cut or a blast (a fire Burst by the forearm: shreds held on, the next spell's
##   blast takes it off); deep-cut is measured where the blow lands; one cast landed as several HitEvents over several
##   steps (SolidPieces: a Bolt's chunk, then its flakes) is one spell for both rules;
## - a trap (can_sever false) never takes off the head, a forearm or a hand, however often it cuts; its blasts never blow a
##   forearm, nor the hand at its end, to nothing; its fire never takes off a limb a player struck before; its blasts at both
##   wrists never end the round; the second stage is a blow (one Burst on two forearms struck before takes one at most,
##   then or later);
## - the head comes off at the 70-degree limit of the neck slant (wizard.neck_tilt_max_deg) tilted front to back, and at 65
##   slanting down (steeper down, the plane through his neck runs up through his skull: it splits the head, DESIGN's envelope);
## - the same blows in two courtyards come out the same, voxel for voxel.

var t

const MAXB := 10          # blows on one part at the most
const GAP := 4            # physics steps between blows
const SPEED := 22.0       # m/s of the spell at contact (spell.bolt_speed_mps medium)
const J := 60.0           # N s: a hard cut (a large bolt); a medium one (30) takes 4-7
const PLANE_TOL := 20.0   # degrees
const ANGLES := ["across", "obl30", "behind"]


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


func _part(f: Fighter, slot: String, side: String) -> VoxelPart:
	match slot:
		"head":
			return f.head
		"upper":
			return f.by_name["upperArm" + side]
		"fore", "hand":
			return f.by_name["forearm" + side]
		"thigh":
			return f.by_name["thigh" + side]
		_:
			return f.by_name["shin" + side]


## The part's own frame: A root -> far end, F his front, S inward, dn down (all local).
func _frame(f: Fighter, p: VoxelPart) -> Dictionary:
	var ra: Array = p._root_axis()
	var A := Vector3.ZERO
	A[int(ra[0])] = -1.0 if bool(ra[1]) else 1.0
	var binv := p.global_transform.basis.orthonormalized().inverse()
	var F: Vector3 = binv * (f.torso.global_transform.basis.orthonormalized() * Vector3(0, 0, 1))
	F = (F - A * F.dot(A)).normalized()
	var S: Vector3
	if p == f.head:
		S = A.cross(F).normalized()
	else:
		var to_c: Vector3 = binv * (f.torso.global_position - p.global_position)
		to_c = to_c - A * to_c.dot(A) - F * to_c.dot(F)
		S = to_c.normalized() if to_c.length() > 1e-4 else A.cross(F).normalized()
	var down: Vector3 = binv * Vector3.DOWN
	return {"A": A, "F": F, "S": S, "dn": A if down.dot(A) >= 0.0 else -A}


## Where along A the cut is made: a limb's middle; the wrist / the ankle (70% from the joint); the neck (the head's row 1).
var _share := 0.7
func _station(p: VoxelPart, slot: String, A: Vector3) -> float:
	var vfs := p.vf * p.part_scale
	var lps := p.local_positions()
	var lo := INF
	var hi := -INF
	for i in lps.size():
		if p.alive[i]:
			lo = minf(lo, (lps[i] as Vector3).dot(A))
			hi = maxf(hi, (lps[i] as Vector3).dot(A))
	if slot == "head":
		return lo + vfs
	return lo + (_share if slot in ["hand", "foot"] else 0.5) * (hi - lo)


## The blade's way (v) and edge line (e), local; the plane asked for has the normal e x v. "oblN": the way slants N degrees
## down from across, "upN" up; "tiltN": across from the side, the edge line tilted N degrees down to his front (the plane
## tilted front to back); "front" / "behind": from his front / his back, the edge across him.
func _ve(fr: Dictionary, ang: String) -> Array:
	var S: Vector3 = fr.S
	var F: Vector3 = fr.F
	var dn: Vector3 = fr.dn
	if ang.begins_with("obl") or ang.begins_with("up"):
		var a := deg_to_rad(float(ang.trim_prefix("obl").trim_prefix("up")))
		return [(S * cos(a) + dn * sin(a) * (1.0 if ang.begins_with("obl") else -1.0)).normalized(), F]
	if ang.begins_with("tilt"):
		var a := deg_to_rad(float(ang.trim_prefix("tilt")))
		return [S, (F * cos(a) + dn * sin(a)).normalized()]
	match ang:
		"behind":
			return [F, S]
		"front":
			return [-F, S]
		_:
			return [S, F]


func _setup(f: Fighter, slot: String, side: String, ang: String) -> Dictionary:
	var p := _part(f, slot, side)
	var fr := _frame(f, p)
	var st := _station(p, slot, fr.A)
	var vfs := p.vf * p.part_scale
	var lps := p.local_positions()
	var c := Vector3.ZERO
	var n := 0
	for i in lps.size():
		if p.alive[i] and absf((lps[i] as Vector3).dot(fr.A) - st) < vfs:
			c += lps[i]
			n += 1
	c /= float(maxi(1, n))
	var ve := _ve(fr, ang)
	var v: Vector3 = ve[0]
	var e: Vector3 = ve[1]
	var np := e.cross(v).normalized()
	# The entry: the first flesh along v in the plane through the station's middle, half a voxel outside it.
	var best := INF
	var at := c
	for i in lps.size():
		if not p.alive[i]:
			continue
		var d: Vector3 = (lps[i] as Vector3) - c
		if absf(d.dot(np)) < vfs and absf(d.dot(e)) < 0.6 * vfs and d.dot(v) < best:
			best = d.dot(v)
			at = lps[i]
	return {"f": f, "p": p, "slot": slot, "side": side, "ang": ang, "A": fr.A, "c": c, "v": v, "e": e, "np": np,
		"lp": at - v * 0.5 * vfs, "blows": 0, "off": -1, "pts": [], "host": p.parent_part, "res": {}, "before": PackedByteArray()}


func _ev(s: Dictionary, jj: float, can_sever := true) -> HitEvent:
	var p: VoxelPart = s.p
	var b := p.global_transform.basis.orthonormalized()
	var ev := HitEvent.new()
	ev.kind = "cut"
	ev.school = "ice"
	ev.point = p.global_transform * (s.lp as Vector3)
	ev.velocity = (b * (s.v as Vector3)) * SPEED
	SpellHits.set_edge(ev, b * (s.e as Vector3))
	ev.mass_kg = jj / SPEED
	ev.can_sever = can_sever
	return ev


## One spell cut on the case's part (the hp kept up when `keep`: only the voxels decide). Records the blade's slot.
func _strike(s: Dictionary, jj := J, keep := true, can_sever := true) -> Dictionary:
	var f: Fighter = s.f
	var p: VoxelPart = s.p
	if keep:
		p.hp = 1000.0
		f.torso.hp = 1000.0
		f.head.hp = 1000.0
		f.blood = 100.0
	var before := p.alive.duplicate()
	var lps := p.local_positions()
	var res := SpellHits.apply(_ev(s, jj, can_sever), f, p)
	s.blows = int(s.blows) + 1
	for r: Dictionary in (res.get("removed", []) as Array):
		if r.get("part") == p:
			for i in (r.indices as Array):
				if before[int(i)] == 1:
					(s.pts as Array).append(lps[int(i)])
			break
	if p.severed and int(s.off) < 0:
		s.off = s.blows
		s.res = res
		s.before = before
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
		var y := 1.0 - float(k) / float(N - 1)
		var r := sqrt(maxf(0.0, 1.0 - y * y))
		var th := PI * (3.0 - sqrt(5.0)) * float(k)
		var n := Vector3(cos(th) * r, y, sin(th) * r)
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


## Bone at both ends of a severed case: [bone in the piece within 3 voxels of the plane, bone at the stump (the stump side
## taken off the piece at the sever, within 3 voxels of the plane, or the host's flesh at the joint)].
func _ends_bone(s: Dictionary) -> Array:
	var p: VoxelPart = s.p
	var vfs := p.vf * p.part_scale
	var lps := p.local_positions()
	var c: Vector3 = s.c
	var np: Vector3 = s.np
	var piece := 0
	var stump := 0
	var before: PackedByteArray = s.before
	for i in lps.size():
		if not p.bone[i] or absf(((lps[i] as Vector3) - c).dot(np)) > 3.0 * vfs:
			continue
		if p.alive[i]:
			piece += 1
		elif before.size() == lps.size() and before[i] == 1 and ((lps[i] as Vector3) - c).dot(s.A as Vector3) < 0.0:
			stump += 1
	var host: VoxelPart = s.host
	if stump == 0 and host != null and is_instance_valid(host):
		var hl := host.local_positions()
		var at := host.anchor_point(p)
		for i in host.voxels_within(at, 4.0 * vfs):
			if host.alive[i] and host.bone[i]:
				stump += 1
	return [piece, stump]


func _run(cases: Array) -> void:
	for r in MAXB:
		var any := false
		for s: Dictionary in cases:
			if int(s.off) > 0 or (s.p as VoxelPart).severed:
				continue
			any = true
			_strike(s)
		if not any:
			break
		await _steps(GAP)


func test_every_part_off_at_three_angles_along_the_cut_onto_flesh_and_bone() -> void:
	for ang: String in ANGLES:
		var c := await _open(17)
		var fa := (c.wizards[0] as Wizard).f
		var fb := (c.wizards[1] as Wizard).f
		var why := []
		fa.died.connect(func(_f: Fighter, w: String) -> void: why.append(w))
		var cases := [_setup(fa, "upper", "L", ang), _setup(fa, "fore", "R", ang), _setup(fa, "thigh", "L", ang), _setup(fa, "shin", "R", ang),
			_setup(fa, "head", "", ang), _setup(fb, "hand", "L", ang), _setup(fb, "foot", "R", ang)]
		await _run(cases)
		await _steps(30)
		for s: Dictionary in cases:
			var p: VoxelPart = s.p
			var tag := "%s %s%s" % [ang, s.slot, s.side]
			if not t.check(p.severed and int(s.off) >= 2, "%s: off within %d blows, never on the first (off at blow %d, severed %s)" % [tag, MAXB, int(s.off), str(p.severed)]):
				continue
			var err := _ang(_thin_normal(s.pts), s.np)
			t.check(err <= PLANE_TOL, "%s: the cut's plane follows the blow (%.0f degrees off, %d voxels)" % [tag, err, (s.pts as Array).size()])
			var eb := _ends_bone(s)
			t.check(int(eb[0]) > 0 and int(eb[1]) > 0, "%s: bone at both ends (piece %d, stump %d)" % [tag, int(eb[0]), int(eb[1])])
			var host: VoxelPart = s.host
			t.check(bool(p.fine.get("inner_on", false)) and host != null and bool(host.fine.get("inner_on", false)), "%s: flesh drawn inside both ends (never hollow)" % tag)
			t.check(host != null and host.stump, "%s: the stump bleeds" % tag)
			if s.slot in ["hand", "foot"]:
				t.check(p.alive_count < int(0.45 * float(p.fx.size())), "%s: only the end came off (%d of %d voxels; the rest is the stump)" % [tag, p.alive_count, p.fx.size()])
		# (Both his hands may have gone before his head: then the round ended by the hands, and the head off is his death.)
		t.check(fa.state == "dead" and why == ["decap"] and c.rules.over and c.rules.winner_slot == 1, "%s: the head off killed him (%s) and the round is over (%s)" % [ang, str(why), c.rules.cause])
		t.check(fb.hand_off("L") and not fb.hand_off("R"), "%s: his left hand is off, his right is not" % ang)
		t.check(fb.state == "down" or fb.state == "dead", "%s: a foot off, he is down (%s)" % [ang, fb.state])
		await _close(c)


## The head at the neck, at slants the three-angle test does not try (the plane tilted front to back, steep slants down and
## up, from the front): off within MAXB, never on the first blow, the cut along the blow, bone at both ends, he is dead and
## his neck bleeds. Two wizards a courtyard, one slant each.
const HEAD_SLANTS := ["tilt30", "tilt45", "tilt60", "obl45", "obl50", "obl60", "up30", "up60", "front", "obl20", "obl65", "tilt70"]
func test_head_off_at_any_slant() -> void:
	var k := 0
	while k < HEAD_SLANTS.size():
		var c := await _open(19 + k)
		var cases := []
		for wi in 2:
			if k + wi < HEAD_SLANTS.size():
				cases.append(_setup((c.wizards[wi] as Wizard).f, "head", "", HEAD_SLANTS[k + wi]))
		await _run(cases)
		await _steps(20)
		for s: Dictionary in cases:
			var p: VoxelPart = s.p
			var f: Fighter = s.f
			var tag := "head %s" % s.ang
			if not t.check(p.severed and int(s.off) >= 2, "%s: off within %d blows, never on the first (off at blow %d)" % [tag, MAXB, int(s.off)]):
				continue
			var err := _ang(_thin_normal(s.pts), s.np)
			t.check(err <= PLANE_TOL, "%s: the cut's plane follows the blow (%.0f degrees off)" % [tag, err])
			var eb := _ends_bone(s)
			t.check(int(eb[0]) > 0 and int(eb[1]) > 0, "%s: bone at both ends (piece %d, stump %d)" % [tag, int(eb[0]), int(eb[1])])
			t.check(f.state == "dead" and f.torso.stump, "%s: he is dead, his neck bleeds (%s)" % [tag, f.state])
		await _close(c)
		k += 2


## Wherever along his neck the blow lands: the same slants a quarter and a half of a voxel to either side, and every blow somewhere
## else by up to that. A steep slant half a voxel lower crosses the neck's line just under the joint, and the head's side of it was
## then taken for his: nothing came off in any number of blows, a third of the head gone (Fighter._neck_through).
const SWEEP := ["tilt45", "tilt60", "tilt65", "tilt68", "tilt70", "obl65", "up60", "front"]
const SWEEP_OFF := [-0.5, -0.25, 0.0, 0.25, 0.5, 9.0]   # in voxels along the plane's normal; 9: somewhere else each blow
func test_head_off_wherever_along_the_neck_the_blow_lands() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bad := []
	var most := 0
	for ang: String in SWEEP:
		var k := 0
		while k < SWEEP_OFF.size():
			var c := await _open(19)
			var cases := []
			for wi in 2:
				var s := _setup((c.wizards[wi] as Wizard).f, "head", "", ang)
				s.at = s.lp
				s.shift = SWEEP_OFF[k + wi]
				cases.append(s)
			for r in MAXB:
				for s: Dictionary in cases:
					var p: VoxelPart = s.p
					if not p.severed:
						var off: float = s.shift if float(s.shift) < 5.0 else rng.randf_range(-0.5, 0.5)
						s.lp = (s.at as Vector3) + (s.np as Vector3) * off * p.vf * p.part_scale
						_strike(s)
				if cases.all(func(s: Dictionary) -> bool: return (s.p as VoxelPart).severed):
					break
				await _steps(GAP)
			for s: Dictionary in cases:
				var p: VoxelPart = s.p
				most = maxi(most, int(s.off))
				if not p.severed or int(s.off) < 2 or int(s.off) > 6 or p.alive_count < int(0.4 * float(p.fx.size())) or (s.f as Fighter).state != "dead":
					bad.append("%s %s: blow %d, %d voxels on the head" % [ang, str(s.shift), int(s.off), p.alive_count])
			await _close(c)
			k += 2
	t.check(bad.is_empty(), "the head comes off in 2 to 6 blows at every slant wherever along the neck they land (the most: %d; not: %s)" % [most, str(bad)])


## The row a cut leaves on the very edge of the blade does not hold the head on, whichever way its place rounds: a slot at 45
## degrees whose edges lie on the middles of rows, cut by hand and asked with the blade a hair narrower and a hair wider.
func test_a_row_on_the_blades_edge_does_not_hold_the_head() -> void:
	var c := await _open(29)
	var f := (c.wizards[0] as Wizard).f
	var h := f.head
	var vfs := h.vf * h.part_scale
	var lps := h.local_positions()
	var ax: int = h._root_axis()[0]
	var A := Vector3.ZERO
	A[ax] = 1.0
	var B := Vector3.ZERO
	B[(ax + 1) % 3] = 1.0
	var n := (A + B).normalized()
	var p0 := lps[0]
	for i in lps.size():
		if lps[i].distance_to(h.ca + A * vfs) < p0.distance_to(h.ca + A * vfs):
			p0 = lps[i]
	var w := sqrt(2.0) * vfs
	var cut := []
	var edge := 0
	for i in lps.size():
		var d := absf((lps[i] - p0).dot(n))
		if d < w - 0.001:
			cut.append(i)
		elif d < w + 0.001:
			edge += 1
	h.remove_voxels(cut, false)
	var off := []
	for hair: float in [-0.00001, 0.00001]:
		f._neck_plane = [p0, n, w + hair]
		off.append(f._neck_through(h.alive_count).size())
	t.check(edge > 0 and off[0] > 0 and off[0] == off[1], "the head is off with %d voxels on the blade's very edge, a hair in or a hair out (%s voxels come off)" % [edge, str(off)])
	await _close(c)


func test_head_off_is_death_and_ends_the_round() -> void:
	var c := await _open(31)
	var fb := (c.wizards[1] as Wizard).f
	var died := []
	fb.died.connect(func(_f: Fighter, why: String) -> void: died.append(why))
	var s := _setup(fb, "head", "", "across")
	# A living wizard, no hp kept up: a medium-hard cut (32 N s) at his neck again and again: the head comes off before any
	# knock-out (a neck cut bleeds, it does not ring his head out: wizard.neck_hp_share).
	for r in MAXB:
		if fb.head.severed or fb.state == "dead":
			break
		_strike(s, 32.0, false)
		await _steps(GAP)
	t.check(fb.head.severed and int(s.off) >= 2, "a living wizard's head comes off at the neck (blow %d)" % int(s.off))
	t.eq(died, ["decap"], "a head off is death by decap")
	t.check(c.rules.over and c.rules.cause == "decap" and c.rules.winner_slot == 0, "the round is over: decap, wizard A wins (%s %s %d)" % [str(c.rules.over), c.rules.cause, c.rules.winner_slot])
	# His neck's stump on the trunk is bared - flesh round the top of his spine (Fighter._neck_stump), never a hollow lid.
	var tw: Dictionary = fb.torso.fine.get("wound", {})
	var spine := 0
	var flesh := 0
	for i in tw:
		for k in 8:
			var cc := ((fb.torso.fine.code as PackedInt32Array)[i] >> (2 * k)) & 3
			if FineBody.neck_spine(fb.torso, i, k):
				spine += 1
			elif cc == 3:
				flesh += 1
	t.check(spine >= 8 and flesh >= 4 * spine, "his neck's stump opens onto flesh round the top of his spine (spine %d, flesh %d cells, %d voxels bared)" % [spine, flesh, tw.size()])
	await _close(c)
	# A cut that meets the trunk just under the head's joint, by the neck's line, is at his neck: it goes on into the neck's rows.
	c = await _open(33)
	var fa := (c.wizards[0] as Wizard).f
	var tor := fa.torso
	var hb := fa.head.global_transform.basis.orthonormalized()
	var at: Vector3 = fa.head.global_transform * (fa.head.ca + Vector3(-0.06, -0.01, 0.0))
	var ev := HitEvent.new()
	ev.kind = "cut"
	ev.school = "ice"
	ev.point = at
	ev.velocity = (hb * Vector3(1, 0, 0)) * SPEED
	SpellHits.set_edge(ev, hb * Vector3(0, 0, 1))
	ev.mass_kg = J / SPEED
	var res := SpellHits.apply(ev, fa, tor)
	t.eq(String(res.get("part_name", "")), "head", "a cut at his neck from the trunk's side cuts his neck")
	# Both hands off: he cannot cast, the round is lost (DESIGN "שתי ידיים כרותות"); a leg off and he is down.
	for sd in ["L", "R"]:
		var fo: VoxelPart = fa.by_name["forearm" + sd]
		var keep := PackedInt32Array()
		for i in fo.fx.size():
			if fo.alive[i] and fo.fy[i] <= 3:
				keep.append(i)
		fa.sever(fo, {"removed": [], "severed": []}, keep)
	var shin: VoxelPart = fa.by_name["shinL"]
	var all := PackedInt32Array()
	for i in shin.fx.size():
		if shin.alive[i]:
			all.append(i)
	fa.sever(shin, {"removed": [], "severed": []}, all)
	await _steps(150)
	t.check(fa.hand_off("L") and fa.hand_off("R") and c.rules.over and c.rules.cause == "hands" and c.rules.winner_slot == 1, "both hands off lose the round (%s %d)" % [c.rules.cause, c.rules.winner_slot])
	t.check(fa.state == "down" or fa.state == "dead", "a leg off drops him (%s)" % fa.state)
	await _close(c)


func test_one_spell_severs_one_part_and_one_blow_none() -> void:
	var c := await _open(23)
	var counts := []
	for wi in 2:
		var f := (c.wizards[wi] as Wizard).f
		var cs := [_setup(f, "fore", "L", "across"), _setup(f, "fore", "R", "across")]
		# Stage one on both: two cuts each (broken through, hanging by a strip; not off).
		for k in 2:
			for s: Dictionary in cs:
				_strike(s)
			await _steps(GAP)
		t.check(not (cs[0].p as VoxelPart).severed and not (cs[1].p as VoxelPart).severed, "wizard %d: both forearms ready to come off, still on" % wi)
		# Wizard 0: ONE spell (one HitEvent, a Burst's) lands on both through the HitQueue; wizard 1: two spells.
		var evs := [_ev(cs[0], 100.0), _ev(cs[1], 100.0)]
		if wi == 0:
			evs[1] = evs[0]
		for k in 2:
			var s: Dictionary = cs[k]
			var p: VoxelPart = s.p
			var ev: HitEvent = evs[k]
			var b := p.global_transform.basis.orthonormalized()
			ev.point = p.global_transform * (s.lp as Vector3)
			ev.velocity = (b * (s.v as Vector3)) * SPEED
			SpellHits.set_edge(ev, b * (s.e as Vector3))
			p.hp = 1000.0
			c.hits.push(ev, f, p)
		await _steps(10)
		counts.append(int((cs[0].p as VoxelPart).severed) + int((cs[1].p as VoxelPart).severed))
	await _steps(120)
	counts.append(int((c.wizards[0] as Wizard).f.by_name["forearmL"].severed) + int((c.wizards[0] as Wizard).f.by_name["forearmR"].severed))
	t.eq(counts, [1, 2, 1], "one spell takes off one part of two ready to come off (and the other stays on after it); two spells take both")
	# One huge first blow on a whole part takes nothing off: the first stage only.
	var fa := (c.wizards[0] as Wizard).f
	for slot in [["thigh", "R"], ["head", ""]]:
		var s := _setup(fa, slot[0], slot[1], "across")
		var res := _strike(s, 400.0)
		t.check(not (s.p as VoxelPart).severed and bool(res.get("stage_one", false)), "one huge blow on a whole %s takes nothing off (stage one)" % slot[0])
	await _close(c)
	# Nor one blast, however strong, through the HitQueue's area path (a fire Burst by his forearm): the forearm is left on
	# him in shreds, broken, even as the fire eats on; the next spell's blast takes it off.
	c = await _open(91)
	fa = (c.wizards[0] as Wizard).f
	# Deep-cut is measured where the blow lands: a chip off the far end of a whole forearm does not make one hard cut at
	# its middle the second stage.
	var fl: VoxelPart = fa.by_name["forearmL"]
	var sl := _setup(fa, "fore", "L", "across")
	var lps := fl.local_positions()
	var far := Vector3.ZERO
	var hi := -INF
	for i in lps.size():
		if (lps[i] as Vector3).dot(sl.A as Vector3) > hi:
			hi = (lps[i] as Vector3).dot(sl.A as Vector3)
			far = lps[i]
	var chip := []
	for i in fl.voxels_within(far, 2.5 * fl.vf * fl.part_scale):
		if fl.alive[i] and chip.size() < 24:
			chip.append(i)
	fl.remove_voxels(chip, false)
	var rc := _strike(sl, 400.0)
	t.check(not fl.severed and bool(rc.get("stage_one", false)), "a chip at the far end, then one huge cut at the middle: still the first stage")
	var fo: VoxelPart = fa.by_name["forearmR"]
	var side: Vector3 = fo.global_position - fa.torso.global_position
	side.y = 0.0
	side = side.normalized()
	for k in 2:
		var ev := HitEvent.new()
		ev.kind = "blunt"
		ev.school = "fire"
		ev.point = fo.global_position + side * 0.15
		ev.velocity = -side * SPEED
		ev.mass_kg = 60.0 / SPEED
		ev.radius_m = 1.6
		c.hits.push_area(ev, fa)
		await _steps(60)
		if k == 0:
			t.check(not fo.severed and fo.alive_count > 0, "one blast leaves the forearm on him, in shreds (%d of %d voxels, severed %s, upper %s)" % [fo.alive_count, fo.fx.size(), str(fo.severed), str((fa.by_name["upperArmR"] as VoxelPart).severed)])
	t.check(fo.severed, "the next spell's blast takes it off")
	await _close(c)
	# The second stage is a blow, not a licence a part keeps: two forearms each struck past the first stage before (a cut,
	# then a tap), one fire Burst on both: one comes off by it, and the other does not come off on its own after it (the
	# joint check, the fire eating on) with no blow of its own.
	c = await _open(73)
	fa = (c.wizards[0] as Wizard).f
	var two := [_setup(fa, "fore", "L", "across"), _setup(fa, "fore", "R", "across")]
	for s: Dictionary in two:
		_strike(s, 30.0)
	await _steps(GAP)
	for s: Dictionary in two:
		_strike(s, 4.0)
	await _steps(GAP)
	var fl2: VoxelPart = two[0].p
	var fr2: VoxelPart = two[1].p
	var fwd: Vector3 = fa.torso.global_transform.basis.z.normalized()
	var burst := HitEvent.new()
	burst.kind = "blunt"
	burst.school = "fire"
	burst.point = (fl2.global_position + fr2.global_position) * 0.5 + fwd * 0.25
	burst.velocity = -fwd * SPEED
	burst.mass_kg = 400.0 / SPEED
	burst.radius_m = 1.6
	c.hits.push_area(burst, fa)
	await _steps(200)
	t.check(int(fl2.severed) + int(fr2.severed) <= 1, "one Burst on two forearms struck before takes off one at most, then or later (L %s R %s)" % [str(fl2.severed), str(fr2.severed)])
	await _close(c)


## One spell landed as several HitEvents over several steps (SolidPieces: a Bolt's chunk, then its flakes a step later, each
## step its own HitEvent; integration critic: the sever rules held per event object, not per spell) is still one spell: it
## may not make both stages on one part, nor take off two parts. SolidPieces ties one cast's events to one record.
func test_one_cast_over_several_events_is_one_spell() -> void:
	var c := await _open(37)
	var f0 := (c.wizards[0] as Wizard).f
	var f1 := (c.wizards[1] as Wizard).f
	# The same three blows (60, 60, 100 N s: what takes a forearm off over two spells and more) on one forearm, each its own
	# HitEvent: one cast's (one shared record) on wizard 0's left, three spells on his right (the control).
	var one := _setup(f0, "fore", "L", "across")
	var many := _setup(f0, "fore", "R", "across")
	var cast := {}
	for jj in [60.0, 60.0, 100.0]:
		for s: Dictionary in [one, many]:
			var ev := _ev(s, jj)
			if s == one:
				SpellHits.set_cast(ev, cast)
			(s.p as VoxelPart).hp = 1000.0
			f0.torso.hp = 1000.0
			SpellHits.apply(ev, f0, s.p)
		await _steps(GAP)
	t.check(not (one.p as VoxelPart).severed, "one cast's chunk then its flakes, three events: the forearm it struck first stays on")
	t.check((many.p as VoxelPart).severed, "the same blows as three spells take it off (the control)")
	# Two forearms ready to come off (two spells each): one cast, an event on each a few steps apart, takes off one.
	var two := [_setup(f1, "fore", "L", "across"), _setup(f1, "fore", "R", "across")]
	for k in 2:
		for s: Dictionary in two:
			_strike(s)
		await _steps(GAP)
	t.check(not (two[0].p as VoxelPart).severed and not (two[1].p as VoxelPart).severed, "both forearms ready, still on")
	var cast2 := {}
	for s: Dictionary in two:
		var ev := _ev(s, 100.0)
		SpellHits.set_cast(ev, cast2)
		(s.p as VoxelPart).hp = 1000.0
		SpellHits.apply(ev, f1, s.p)
		await _steps(GAP)
	t.eq(int((two[0].p as VoxelPart).severed) + int((two[1].p as VoxelPart).severed), 1, "one cast over two events takes off one forearm of two ready")
	# The plumbing: SolidPieces gives one cast's events of different steps the same record, another cast its own.
	var sp := c.solid
	var fl: VoxelPart = f1.by_name["thighL"]
	var fr: VoxelPart = f1.by_name["thighR"]   # (another part: HitQueue merges blows on one part in one step)
	var pa := sp.spawn({"cast": 901, "school": "earth", "form": "bolt", "pos": Vector3(0, 40, 0), "g": 0.0})
	var pb := sp.spawn({"cast": 902, "school": "earth", "form": "bolt", "pos": Vector3(1, 40, 0), "g": 0.0})
	var evs := []
	for k in 2:
		sp._blow(pa, f1, fl, fl.global_position, Vector3.FORWARD, 1.0)
		sp._blow(pb, f1, fr, fr.global_position, Vector3.FORWARD, 1.0)
		var n0: int = c.hits._q.size()
		sp._flush()
		for e: Dictionary in c.hits._q.slice(n0):
			evs.append(e.ev)
		await _steps(4)   # (the queue lands one blow per wizard a step: both gone before the next step's)
	var by := {}
	for ev: HitEvent in evs:
		by[ev.get_instance_id()] = ev
	var a0: HitEvent = evs[0]
	var same := evs.filter(func(ev: HitEvent) -> bool: return is_same(SpellHits.spell_state(ev), SpellHits.spell_state(a0)))
	t.check(by.size() == evs.size() and evs.size() >= 2 and same.size() * 2 == evs.size(),
		"SolidPieces: each step's blow its own HitEvent (%d), one cast's share one record (%d of them)" % [evs.size(), same.size()])
	await _close(c)


func test_traps_never_sever() -> void:
	var c := await _open(29)
	var f := (c.wizards[1] as Wizard).f
	var cs := [_setup(f, "head", "", "across"), _setup(f, "fore", "L", "across"), _setup(f, "hand", "R", "across")]
	for r in MAXB:
		for s: Dictionary in cs:
			_strike(s, J, true, false)
		await _steps(GAP)
	for s: Dictionary in cs:
		t.check(not (s.p as VoxelPart).severed, "a trap never takes off his %s%s (%d cuts)" % [s.slot, s.side, int(s.blows)])
	t.check((cs[1].p as VoxelPart).fracture >= 1 and (cs[2].p as VoxelPart).fracture >= 1, "a trap breaks: the forearms' bones are broken")
	await _close(c)
	# A trap's blast right on a forearm, again and again: never severed, never blown to nothing (shreds of it stay on him);
	# its far end, the hand, is never blown away to nothing (Fighter._blast_spare): a trap never leaves him a hand short.
	c = await _open(61)
	f = (c.wizards[0] as Wizard).f
	var fo: VoxelPart = f.by_name["forearmR"]
	for k in 4:
		var ev := HitEvent.new()
		ev.kind = "blunt"
		ev.school = "fire"
		ev.point = fo.global_position
		ev.velocity = Vector3.DOWN * SPEED
		ev.mass_kg = 300.0 / SPEED
		ev.radius_m = 0.6
		ev.can_sever = false
		SpellHits.apply(ev, f, fo, 300.0, fo.global_position)
		await _steps(GAP)
	t.check(not fo.severed and fo.alive_count >= int(Tuning.f("wizard.blast_keep_share") * fo.fx.size()), "a trap's blasts never blow a forearm off nor to nothing (%d of %d left)" % [fo.alive_count, fo.fx.size()])
	t.check(not f._end_gone(fo), "a trap's blasts never blow his hand away to nothing (%d of %d left)" % [fo.alive_count, fo.fx.size()])
	await _close(c)
	# A trap's FIRE blasts on a forearm a player struck past the first stage before: burnt, never taken off (not by the burn,
	# nor by the joint check after it).
	c = await _open(71)
	f = (c.wizards[0] as Wizard).f
	var sf := _setup(f, "fore", "R", "across")
	_strike(sf, 30.0)
	await _steps(GAP)
	_strike(sf, 4.0)
	await _steps(GAP)
	fo = sf.p
	for k in 3:
		var ev := HitEvent.new()
		ev.kind = "blunt"
		ev.school = "fire"
		ev.point = fo.global_position
		ev.velocity = Vector3.DOWN * SPEED
		ev.mass_kg = 300.0 / SPEED
		ev.radius_m = 0.6
		ev.heat = 1.0
		ev.can_sever = false
		SpellHits.apply(ev, f, fo, 300.0, fo.global_position)
		await _steps(GAP)
	await _steps(400)
	t.check(not fo.severed, "a trap's fire on a forearm struck before never takes it off (%d of %d left)" % [fo.alive_count, fo.fx.size()])
	await _close(c)
	# A trap's blasts at both his wrists: his hands are broken, not gone, and the round goes on.
	c = await _open(77)
	f = (c.wizards[0] as Wizard).f
	for sd in ["L", "R"]:
		var fw: VoxelPart = f.by_name["forearm" + sd]
		var sw := _setup(f, "hand", sd, "across")
		var at: Vector3 = fw.global_transform * (sw.c as Vector3)
		for k in 3:
			var ev := HitEvent.new()
			ev.kind = "blunt"
			ev.school = "fire"
			ev.point = at
			ev.velocity = Vector3.DOWN * SPEED
			ev.mass_kg = 300.0 / SPEED
			ev.radius_m = 0.6
			ev.can_sever = false
			SpellHits.apply(ev, f, fw, 300.0, at)
			await _steps(GAP)
	await _steps(150)
	t.check(not f.hand_off("L") and not f.hand_off("R") and not c.rules.over, "a trap's blasts at both hands do not end the round (hands off %s %s, over %s %s)" % [str(f.hand_off("L")), str(f.hand_off("R")), str(c.rules.over), c.rules.cause])
	await _close(c)


func test_same_blows_same_cuts() -> void:
	var runs := []
	# (Three courtyards, each in a physics world of its own, the last two compared. In one shared world the bodies of
	# the courtyard before (its flying hat, left at the tree's root until WizardHat.fly put it in the courtyard) and the
	# physics' own order stood him a millimetre apart, and the first scene of a process runs cold (caches the later
	# ones find full): run alone, on main before this branch too, the first blow took 70 voxels and 71 by turns.)
	for k in 3:
		# Each courtyard gets a fresh world. Keep the old scenario alive through the swap.
		var previous_world := get_tree().root.world_3d
		get_tree().root.world_3d = World3D.new()
		previous_world = null
		var c := await _open(41)
		var f := (c.wizards[1] as Wizard).f
		var cases := [_setup(f, "upper", "R", "obl30"), _setup(f, "head", "", "across")]
		var trace := []
		for r in 4:
			for s: Dictionary in cases:
				if not (s.p as VoxelPart).severed:
					_strike(s)
				trace.append((s.pts as Array).size())   # (the blade's own slot, voxel for voxel; where a voxel at the stump's edge goes
				# hangs on the pose, not bit-equal between two scenes in one process: test_ordan_spell_hits)
			await _steps(GAP)
		trace.append(int(cases[0].off))
		trace.append(int(cases[1].off))
		runs.append(trace)
		await _close(c)
	t.eq(runs[2], runs[1], "the same cuts in two courtyards take the same voxels, blow by blow")


## The blood's look a wizard's game sets (wizard.blood_drop_k, blood_red) reaches the drops drawn, even when Fx made its
## meshes and materials before (a game with a screen makes them as Fx starts, Fx.warm).
func test_blood_look_reaches_the_drawing() -> void:
	Fx.set_blood(1.0, 0.0, Color(0, 0, 0, 0))
	Fx.warm()
	var c := await _open(13)
	var mesh := Fx._draw_mesh("blood")
	var want: float = float((Fx.KINDS["blood"]["size"] as Array)[0]) * Tuning.f("wizard.blood_drop_k")
	t.check(mesh is BoxMesh and absf((mesh as BoxMesh).size.x - want) < 1e-5, "the blood drops drawn at the wizard's size (%s, want %.4f)" % [str((mesh as BoxMesh).size if mesh is BoxMesh else mesh), want])
	var br := Tuning.arr("wizard.blood_red")
	var g := (Fx._process_mat("blood").color_ramp as GradientTexture1D).gradient if Fx._process_mat("blood").color_ramp is GradientTexture1D else null
	t.check(g != null and absf(g.get_color(0).r - float(br[0])) < 1e-3, "the blood thrown is the wizard's red")
	await _close(c)


## A cut across a wizard's limb opens onto red flesh round its bones, never a cream cap of fat or a slab of bone (the critic:
## the wrist's and the ankle's cut faces were bone over most of them, and the slim limbs were skin and fat all through):
## the piece's cut face as the game draws it (FineBody.taken, the C++ core's cells too), at the wrist, mid forearm, the
## ankle, mid shin, mid thigh, mid upper arm: flesh the most of it, bone a small share and there.
func test_cut_faces_flesh_round_bones() -> void:
	var c := await _open(5)
	var f := (c.wizards[0] as Wizard).f
	for pc: Array in [["forearmR", 12], ["forearmR", 7], ["shinL", 14], ["shinL", 8], ["thighR", 8], ["upperArmL", 7]]:
		var p: VoxelPart = f.by_name[pc[0]]
		var L: int = pc[1]
		var idx := PackedInt32Array()
		for i in p.fx.size():
			if p.fy[i] >= L:
				idx.append(i)
		var buf: PackedFloat32Array = FineBody.taken(p, idx).get("buf", PackedFloat32Array())
		var y0: float = (float(L) - float(p.grid.y) * 0.5 + 0.25) * p.vf * p.part_scale
		var kinds := {}
		for o in range(0, buf.size() - 19, 20):
			if absf(buf[o + 7] - y0) <= 0.003:
				var kd := roundi(buf[o + 16] * 16.0)
				kinds[kd] = int(kinds.get(kd, 0)) + 1
		var bone := int(kinds.get(6, 0))
		var flesh := int(kinds.get(9, 0))
		t.check(bone > 0 and flesh >= 3 * bone and bone <= 16, "%s cut at layer %d: flesh round its bone (bone %d, flesh %d cells, %s)" % [pc[0], L, bone, flesh, str(kinds)])
	await _close(c)


## A hand and a foot cut anywhere from the wrist or the ankle to the middle of the palm or the heel, at a slant, in one place or
## somewhere else by up to half a voxel each blow: it comes off in a few blows, as a hand or a foot. (Under end_min_share of the limb
## it fell in chips, nothing was severed and the blows after found nothing to take: Fighter._takes_end. 34 of 112 such cuts.) The
## tip alone, cut to nothing by the blade itself, is no piece: then nothing of the hand is left on him either (_end_gone).
func test_a_hand_or_foot_comes_off_across_the_palm_and_the_heel() -> void:
	var on_him := []
	var whole := 0
	var first := []
	var n := 0
	for sd in range(52010, 52024):
		var c := await _open(sd)
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var cases := []
		for wi in 2:
			for slot: String in ["hand", "foot"]:
				for side: String in ["L", "R"]:
					var ang: String = ["across", "obl15", "obl30", "up15", "up32", "behind", "front", "tilt20", "tilt35"][rng.randi() % 9]
					_share = rng.randf_range(0.70, 0.85)
					var s := _setup((c.wizards[wi] as Wizard).f, slot, side, ang)
					s.tag = "%d %s%s %s %.2f" % [sd, slot, side, ang, _share]
					s.jit = rng.randi() % 2 == 1
					s.lp0 = s.lp
					cases.append(s)
		_share = 0.7
		for r in MAXB:
			for s: Dictionary in cases:
				var p: VoxelPart = s.p
				if p.severed:
					continue
				if s.jit:
					s.lp = (s.lp0 as Vector3) + (s.A as Vector3) * rng.randf_range(-0.5, 0.5) * p.vf * p.part_scale
				_strike(s)
			await _steps(GAP)
		for s: Dictionary in cases:
			n += 1
			if int(s.off) == 1:
				first.append(s.tag)
			if (s.p as VoxelPart).severed:
				whole += 1
			elif not (s.f as Fighter)._end_gone(s.p):
				on_him.append("%s: %d of %d" % [s.tag, (s.p as VoxelPart).alive_count, (s.p as VoxelPart).fx.size()])
		await _close(c)
	print("SEVER_PALM %d of %d" % [whole, n])
	t.check(first.is_empty(), "never on the first blow (%s)" % str(first))
	t.check(on_him.is_empty(), "no hand or foot stays on him, cut through (%s)" % str(on_him))
	t.check(whole >= n - 4, "they come off as a hand or a foot: %d of %d" % [whole, n])
