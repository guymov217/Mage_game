extends Node
## SEVER AUDIT (a probe, not a gate suite; the gate's is test_ordan_sever_any). Guy's order (CLAUDE.md): EVERY BODY PART CAN BE CUT AND SEVERED, HEAD INCLUDED,
## FROM ANY ANGLE, as in Wrecksmith, onto flesh, bone and blood at both ends. This measures what the wizard body does TODAY,
## headless, for each part (head at the neck, upper arm, forearm, hand = the forearm's far end past the wrist, thigh, shin,
## foot = the shin's far end past the ankle; both sides), each cut angle (across from the side, oblique 30 and 60 degrees,
## along from above and from below, across from behind) and each kind of hit:
##   ice     a cutting HitEvent (kind "cut", school ice, its edge line in the event's meta: SpellHits.set_edge) through SpellHits.apply
##   air     the same through the air school (an air blade: spell.cut_hardness_min)
##   edge    the same blow given straight to Fighter.apply_hit with "axis" = the spell's edge line (what a Wrecksmith weapon
##           hands it: the cut plane holds the edge and the blow's direction) - the physics layer's own answer
##   blunt   a heavy crush (kind "blunt", school earth) through SpellHits.apply
##   frozen  the part frozen first (SpellHits.element_side, heat -1) and then the same blunt crush
## For each: how many blows of what N s take it off (or how it ends: severed, hanging, fallen as a loose chunk, split,
## nothing), the blow its bone broke, whether the cut plane followed the blow (angle between the plane of the voxels the
## first blows took and the plane asked for, and to the part's own X plane), what lies at both ends (bone in the far piece's
## cut face and in the stump side, FineBody's inner-flesh flag on the piece and on the part it hung from, the stump's
## bleeding), whether a head off kills ("decap"), and whether legs off drop him. Plus: one spell on two parts (DESIGN: one
## spell severs at most one), a trap's nosever on a head and a forearm, and a head struck without the hp reset.
## Every line it prints starts "AUDIT ".
##   $G --headless --fixed-fps 120 --path . -- --probe sever_audit                     # everything (several minutes)
##   $G --headless --fixed-fps 120 --path . -- --probe sever_audit only=ice,edge       # some kinds
##   $G --headless --fixed-fps 120 --path . -- --probe sever_audit only=extra          # the one-spell / trap / real-head cases

const MAXB := 12          # blows on one part at the most
const GAP := 4            # physics steps between blows (Wrecksmith's tests)
const SPEED := 22.0       # m/s of the spell at contact (spell.bolt_speed_mps medium); mass = J / SPEED

## Which parts each wizard of a courtyard takes in one pass (no two on one chain: a forearm under a cut upper arm would go
## with it). Courtyard 1: wizard 0 and wizard 1; courtyard 2: wizard 0.
const PASS1_A := [["upper", "L"], ["upper", "R"], ["thigh", "L"], ["thigh", "R"], ["head", ""]]
const PASS1_B := [["fore", "L"], ["fore", "R"], ["shin", "L"], ["shin", "R"]]
const PASS2_A := [["hand", "L"], ["hand", "R"], ["foot", "L"], ["foot", "R"]]

const ANGLES := ["across", "obl30", "obl60", "along_above", "along_below", "behind"]

var _deaths := {}


func _ready() -> void:
	var only := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("smoke="):   # (smoke=kind/angle/J: one combo)
			var sp := a.substr(6).split("/")
			await _combo(sp[0], sp[1], float(sp[2]))
			get_tree().quit(0)
			return
	var combos := []
	for ang in ANGLES:
		combos.append(["ice", ang, 60.0])
		combos.append(["edge", ang, 60.0])
	for j in [16.0, 32.0, 100.0]:
		combos.append(["edge", "across", j])
	for j in [32.0, 100.0]:
		combos.append(["ice", "across", j])
	for j in [60.0, 100.0]:
		combos.append(["air", "across", j])
		combos.append(["frozen", "across", j])
	for j in [32.0, 60.0, 100.0]:
		combos.append(["blunt", "across", j])
	combos.append(["blunt", "along_above", 60.0])
	combos.append(["blunt", "behind", 60.0])
	var kinds: Array = only.split(",") if only != "" else []
	for cb: Array in combos:
		if not kinds.is_empty() and not kinds.has(cb[0]):
			continue
		await _combo(String(cb[0]), String(cb[1]), float(cb[2]))
	if kinds.is_empty() or kinds.has("extra"):
		await _neck()
		await _legs()
		await _one_spell_two_parts()
		await _trap()
		await _real_head()
	print("AUDIT done")
	get_tree().quit(0)


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _open(sd: int) -> Courtyard:
	seed(sd)
	# Keep the old scenario alive until the viewport detaches it, as in runner.gd.
	var previous_world := get_tree().root.world_3d
	get_tree().root.world_3d = World3D.new()
	previous_world = null
	var c := Courtyard.open(self, true)
	await _steps(60)
	for w: Wizard in c.wizards:
		w.f.died.connect(func(ff: Fighter, cause: String) -> void: _deaths[ff.get_instance_id()] = cause)
	return c


func _close(c: Courtyard) -> void:
	c.queue_free()
	Physique.forced = ""
	await _steps(3)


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


## The part's own frame: A root -> far end, F his front, S inward (from the outside of him toward his middle), dn: down.
func _frame(f: Fighter, p: VoxelPart) -> Dictionary:
	var ra: Array = p._root_axis()
	var ax: int = ra[0]
	var A := Vector3.ZERO
	A[ax] = -1.0 if bool(ra[1]) else 1.0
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
	var dn := A if down.dot(A) >= 0.0 else -A
	return {"A": A, "F": F, "S": S, "dn": dn}


## Where along A (local metres) the cut is made: the middle of a limb; the narrowest row past 55% of a forearm (the wrist) or
## a shin (the ankle); the narrowest row in the bottom 45% of the head (the neck). Returns [station, lo, hi].
func _station(p: VoxelPart, slot: String, A: Vector3) -> Array:
	var vfs := p.vf * p.part_scale
	var lps := p.local_positions()
	var lo := INF
	var hi := -INF
	for i in lps.size():
		if p.alive[i]:
			var tt: float = (lps[i] as Vector3).dot(A)
			lo = minf(lo, tt)
			hi = maxf(hi, tt)
	if slot in ["upper", "fore", "thigh", "shin"]:
		return [lo + 0.5 * (hi - lo), lo, hi]
	if slot == "head":
		return [lo + 1.0 * vfs, lo, hi]   # (the neck: the head's row 1, the middle of wizard.neck_band_m)
	if slot in ["hand", "foot"]:
		return [lo + 0.7 * (hi - lo), lo, hi]   # (the wrist, the ankle: 70% of the way from the joint)
	var rng := [0.0, 0.45] if slot == "head" else [0.55, 0.9]
	var rows := {}
	for i in lps.size():
		if p.alive[i]:
			var k := int(round(((lps[i] as Vector3).dot(A) - lo) / vfs))
			rows[k] = int(rows.get(k, 0)) + 1
	var best := -1
	var bn := 1 << 30
	for k: int in rows:
		var u := float(k) * vfs / maxf(1e-4, hi - lo)
		if u >= float(rng[0]) and u <= float(rng[1]) and int(rows[k]) < bn:
			bn = int(rows[k])
			best = k
	return [lo + float(best) * vfs, lo, hi]


## The blade's way (v) and edge line (e) in the part's frame for `ang`; the plane asked for has the normal e x v.
func _ve(fr: Dictionary, ang: String) -> Array:
	var S: Vector3 = fr.S
	var F: Vector3 = fr.F
	var dn: Vector3 = fr.dn
	match ang:
		"obl30":
			return [(S * cos(deg_to_rad(30.0)) + dn * sin(deg_to_rad(30.0))).normalized(), F]
		"obl60":
			return [(S * cos(deg_to_rad(60.0)) + dn * sin(deg_to_rad(60.0))).normalized(), F]
		"along_above":
			return [dn, F]
		"along_below":
			return [-dn, F]
		"behind":
			return [F, S]
		_:
			return [S, F]


## The blow's entry: the first flesh along v in the plane through the station's middle (local), half a voxel outside it.
func _entry(p: VoxelPart, c: Vector3, v: Vector3, e: Vector3) -> Vector3:
	var vfs := p.vf * p.part_scale
	var np := e.cross(v).normalized()
	var lps := p.local_positions()
	var best := INF
	var at := c
	for i in lps.size():
		if not p.alive[i]:
			continue
		var d: Vector3 = (lps[i] as Vector3) - c
		if absf(d.dot(np)) < vfs and absf(d.dot(e)) < 0.6 * vfs and d.dot(v) < best:
			best = d.dot(v)
			at = lps[i]
	return at - v * 0.5 * vfs


func _centroid_at(p: VoxelPart, A: Vector3, st: float) -> Vector3:
	var vfs := p.vf * p.part_scale
	var lps := p.local_positions()
	var s := Vector3.ZERO
	var n := 0
	for i in lps.size():
		if p.alive[i] and absf((lps[i] as Vector3).dot(A) - st) < vfs:
			s += lps[i]
			n += 1
	return s / float(n) if n > 0 else A * st


## The normal of the plane the voxel cloud `pts` is thinnest across (a search over the half sphere).
func _thin_normal(pts: Array) -> Vector3:
	if pts.size() < 6:
		return Vector3.ZERO
	var m := Vector3.ZERO
	for q: Vector3 in pts:
		m += q
	m /= float(pts.size())
	var best := INF
	var out := Vector3.ZERO
	var N := 900
	for k in N:
		var y := 1.0 - float(k) / float(N - 1)   # (0..1: the upper half sphere)
		var r := sqrt(maxf(0.0, 1.0 - y * y))
		var th := PI * (3.0 - sqrt(5.0)) * float(k)
		var n := Vector3(cos(th) * r, y, sin(th) * r)
		var s := _extent(pts, n)
		if s < best:
			best = s
			out = n
	return out


func _extent(pts: Array, n: Vector3) -> float:
	var lo := INF
	var hi := -INF
	for q: Vector3 in pts:
		lo = minf(lo, q.dot(n))
		hi = maxf(hi, q.dot(n))
	return hi - lo if hi >= lo else 0.0


func _ang(a: Vector3, b: Vector3) -> float:
	if a == Vector3.ZERO or b == Vector3.ZERO:
		return -1.0
	return rad_to_deg(acos(clampf(absf(a.normalized().dot(b.normalized())), 0.0, 1.0)))


func _hit_dict_for(kind: String, p: VoxelPart, at_w: Vector3, v_w: Vector3, e_w: Vector3, J: float, can_sever := true) -> Array:
	var ev := HitEvent.new()
	ev.kind = "blunt" if kind in ["blunt", "frozen"] else "cut"
	ev.school = {"ice": "ice", "air": "air", "edge": "ice", "blunt": "earth", "frozen": "earth"}[kind]
	ev.point = at_w
	ev.velocity = v_w * SPEED
	ev.mass_kg = J / SPEED
	ev.can_sever = can_sever
	if kind in ["ice", "air"]:
		SpellHits.set_edge(ev, e_w)   # (the spell's own edge line: SpellHits.set_edge)
	return [ev, SpellHits.hit_dict(ev, p)]


## One blow of `kind` on part `p` of `f`. Returns apply_hit's result.
func _blow(kind: String, f: Fighter, p: VoxelPart, at_w: Vector3, v_w: Vector3, e_w: Vector3, J: float, can_sever := true) -> Dictionary:
	var pair := _hit_dict_for(kind, p, at_w, v_w, e_w, J, can_sever)
	var ev: HitEvent = pair[0]
	if kind == "edge":
		var h: Dictionary = pair[1]
		h["axis"] = e_w   # (the spell's edge line, as a weapon's blade hands it: the plane holds it and the blow's way)
		return f.apply_hit(p, h)
	if kind == "frozen":
		var cold := HitEvent.new()
		cold.kind = "blunt"
		cold.school = "ice"
		cold.heat = -1.0
		SpellHits.element_side(cold, f, p, at_w)
	return SpellHits.apply(ev, f, p)


func _keep_alive(f: Fighter, p: VoxelPart) -> void:
	p.hp = 1000.0
	f.torso.hp = 1000.0
	if f.head != p:
		f.head.hp = 1000.0
	f.blood = 100.0


## A slot's case: set up in `f`, struck round by round by _run_slots.
func _setup(f: Fighter, slot: String, side: String, ang: String) -> Dictionary:
	var p := _part(f, slot, side)
	var fr := _frame(f, p)
	var st: Array = _station(p, slot, fr.A)
	var c := _centroid_at(p, fr.A, float(st[0]))
	var ve := _ve(fr, ang)
	var v: Vector3 = ve[0]
	var e: Vector3 = ve[1]
	var lp := _entry(p, c, v, e)
	var vfs := p.vf * p.part_scale
	var far0 := 0
	var lps := p.local_positions()
	for i in lps.size():
		if p.alive[i] and (lps[i] as Vector3).dot(fr.A) > float(st[0]) + vfs:
			far0 += 1
	return {"f": f, "p": p, "slot": slot, "side": side, "fr": fr, "station": float(st[0]), "u": (float(st[0]) - float(st[1])) / maxf(1e-4, float(st[2]) - float(st[1])),
		"c": c, "v": v, "e": e, "np": e.cross(v).normalized(), "lp": lp, "far0": far0, "n0": p.alive_count, "blows": 0, "off": -1, "how": "none",
		"broke": -1, "hung": -1, "slot_pts": [], "done": false, "res": {}, "held": 0, "stump_bone": -1, "stump_n": -1, "face_bone": -1,
		"inner_piece": false, "inner_host": false, "stump": false, "artery": false, "died": "", "parent": p.parent_part}


func _far_left(s: Dictionary) -> int:
	var p: VoxelPart = s.p
	var vfs := p.vf * p.part_scale
	var lps := p.local_positions()
	var n := 0
	for i in lps.size():
		if p.alive[i] and (lps[i] as Vector3).dot(s.fr.A) > float(s.station) + vfs:
			n += 1
	return n


func _strike(kind: String, s: Dictionary, J: float, keep := true, can_sever := true) -> void:
	var f: Fighter = s.f
	var p: VoxelPart = s.p
	if keep:
		_keep_alive(f, p)
	var before := p.alive.duplicate()
	var lps := p.local_positions()
	var b := p.global_transform.basis.orthonormalized()
	if OS.get_cmdline_user_args().has("dbg") and int(s.blows) == 0:
		print("AUDIT dbg %s%s A=%s F=%s S=%s v=%s e=%s np=%s lp=%s c=%s ra=%s" % [s.slot, s.side, s.fr.A, s.fr.F, s.fr.S, s.v, s.e, s.np, s.lp, s.c, p._root_axis()])
	var res := _blow(kind, f, p, p.global_transform * (s.lp as Vector3), b * (s.v as Vector3), b * (s.e as Vector3), J, can_sever)
	s.blows = int(s.blows) + 1
	if res.has("sever_held"):
		s.held = int(s.held) + 1
	if OS.get_cmdline_user_args().has("dbg"):
		var nrm := 0
		for r: Dictionary in (res.get("removed", []) as Array):
			if r.get("part") == p:
				nrm += (r.indices as Array).size()
		print("AUDIT dbgblow %s%s b=%d removed=%d alive=%d thin=%.2f hanging=%s frac=%d stage=%s held=%s" % [s.slot, s.side, int(s.blows), nrm, p.alive_count, p.thin_ratio(), str(p.hanging), p.fracture, str(res.get("stage_one", false)), str(res.has("sever_held"))])
	if res.get("artery", false):
		s.artery = true
	# (The blade's own slot: apply_hit's first "removed" entry on this part; the lumps it cut loose come after it.)
	var gone := []
	for r: Dictionary in (res.get("removed", []) as Array):
		if r.get("part") == p:
			for i in (r.indices as Array):
				if before[int(i)] == 1:
					gone.append(lps[int(i)])
			break
	if not p.severed:
		(s.slot_pts as Array).append_array(gone)
	if int(s.broke) < 0 and p.fracture >= 2:
		s.broke = s.blows
	if int(s.hung) < 0 and p.hanging:
		s.hung = s.blows
	if p.severed:
		s.off = s.blows
		s.how = "severed"
		s.done = true
		# The ends: the stump side of the part (what of it stays on him, drawn on the part it hung from: sever's
		# leave_on_stump) and the far piece's cut face.
		var vfs := p.vf * p.part_scale
		var stump_n := 0
		var stump_bone := 0
		var face_bone := 0
		var lo_alive := INF
		for i in before.size():
			if p.alive[i] == 1:
				lo_alive = minf(lo_alive, (lps[i] as Vector3).dot(s.fr.A))
		for i in before.size():
			var tt: float = (lps[i] as Vector3).dot(s.fr.A)
			if before[i] == 1 and p.alive[i] == 0 and tt < float(s.station) - vfs:
				stump_n += 1
				if p.bone[i]:
					stump_bone += 1
			if p.alive[i] == 1 and tt < lo_alive + 2.0 * vfs and p.bone[i]:
				face_bone += 1
		s.stump_n = stump_n
		s.stump_bone = stump_bone
		s.face_bone = face_bone
		s.res = res
	elif int(s.far0) > 0 and _far_left(s) <= int(0.15 * float(s.far0)) and (s.slot as String) in ["hand", "foot", "head"]:
		s.off = s.blows
		s.how = "chunk_fell"
		s.done = true
	elif p.alive_count < int(0.45 * float(s.n0)) and kind in ["blunt", "frozen"]:
		pass


func _finish(s: Dictionary) -> void:
	var p: VoxelPart = s.p
	var f: Fighter = s.f
	if not bool(s.done):
		if p.hanging:
			s.how = "hanging"
		elif int(s.held) > 0:
			s.how = "held(nosever)"
		elif _far_left(s) < int(0.5 * float(s.far0)):
			s.how = "far_half_gone"
	s.inner_piece = bool(p.fine.get("inner_on", false))
	var host: VoxelPart = s.parent
	if host != null and is_instance_valid(host):
		s.inner_host = bool(host.fine.get("inner_on", false))
		s.stump = host.stump
	s.died = String(_deaths.get(f.get_instance_id(), ""))
	s.plane_err = _ang(_thin_normal(s.slot_pts), s.np)
	s.plane_vs_x = _ang(_thin_normal(s.slot_pts), Vector3(1, 0, 0))
	s.plane_vs_axis = _ang(_thin_normal(s.slot_pts), s.fr.A)
	s.ext_np = _extent(s.slot_pts, s.np)
	s.ext_e = _extent(s.slot_pts, s.e)


func _line(tag: String, s: Dictionary) -> String:
	return "AUDIT %s part=%s%s u=%.2f blows=%d off=%d how=%s broke=%d hung=%d plane_err=%.0f plane_vs_x=%.0f plane_vs_axis=%.0f ext_np=%.3f ext_e=%.3f slot_n=%d stump_n=%d stump_bone=%d face_bone=%d inner_piece=%s inner_host=%s stump_bleeds=%s artery=%s died=%s held=%d" % [
		tag, s.slot, s.side, float(s.u), int(s.blows), int(s.off), s.how, int(s.broke), int(s.hung), float(s.plane_err), float(s.plane_vs_x), float(s.plane_vs_axis), float(s.ext_np), float(s.ext_e),
		(s.slot_pts as Array).size(), int(s.stump_n), int(s.stump_bone), int(s.face_bone), str(s.inner_piece), str(s.inner_host), str(s.stump), str(s.artery), s.died, int(s.held)]


func _run_slots(kind: String, cases: Array, J: float) -> void:
	for r in MAXB:
		var any := false
		for s: Dictionary in cases:
			if bool(s.done) or not is_instance_valid(s.p):
				continue
			if (s.p as VoxelPart).severed:   # (taken off with another: not this case's blow)
				s.done = true
				s.how = "went_with_parent"
				continue
			any = true
			await _strike(kind, s, J)
		if not any:
			break
		await _steps(GAP)


func _combo(kind: String, ang: String, J: float) -> void:
	var tag := "%s/%s/J%d" % [kind, ang, int(J)]
	var t0 := Time.get_ticks_msec()
	for pass_i in 2:
		var c := await _open(17 + pass_i)
		var cases := []
		var wa: Wizard = c.wizards[0]
		var wb: Wizard = c.wizards[1]
		var y0 := {wa: wa.f.torso.global_position.y, wb: wb.f.torso.global_position.y}
		if pass_i == 0:
			for sl: Array in PASS1_A:
				cases.append(_setup(wa.f, sl[0], sl[1], ang))
			for sl: Array in PASS1_B:
				cases.append(_setup(wb.f, sl[0], sl[1], ang))
		else:
			for sl: Array in PASS2_A:
				cases.append(_setup(wa.f, sl[0], sl[1], ang))
		await _run_slots(kind, cases, J)
		await _steps(150)
		for s: Dictionary in cases:
			_finish(s)
			print(_line(tag, s))
		for w: Wizard in ([wa, wb] if pass_i == 0 else [wa]):
			var legs := 0
			for n in ["thighL", "thighR", "shinL", "shinR"]:
				if (w.f.by_name[n] as VoxelPart).severed:
					legs += 1
			print("AUDIT %s wizard=%d legs_off=%d state=%s torso_dy=%.2f died=%s" % [tag, c.wizards.find(w), legs, w.f.state, w.f.torso.global_position.y - float(y0[w]), String(_deaths.get(w.f.get_instance_id(), ""))])
		await _close(c)
	print("AUDIT %s took %d ms" % [tag, Time.get_ticks_msec() - t0])


## DESIGN: one spell severs at most one part. Both forearms are cut twice (edge, 32 N s), then ONE spell's blow lands on
## each of them through the HitQueue (a Burst's merge would be the same event on two parts).
func _one_spell_two_parts() -> void:
	for kind in ["ice", "blunt"]:
		var c := await _open(23)
		# (kind ice: the spell path cannot sever at all today - see the matrix - so its line shows only the guard is untested.)
		var w: Wizard = c.wizards[1]
		var f := w.f
		var cs := [_setup(f, "fore", "L", "across"), _setup(f, "fore", "R", "across")]
		# (Stage one on both: one heavy blow each breaks the bone - blunt J60 breaks at blow 1, edge J60 is hanging by blow 5.)
		for k in (1 if kind == "blunt" else 5):
			for s: Dictionary in cs:
				if not (s.p as VoxelPart).severed:
					await _strike("blunt" if kind == "blunt" else "edge", s, 60.0)
			await _steps(GAP)
		var pre := cs.map(func(s): return (s.p as VoxelPart).severed)
		var ev_pair := _hit_dict_for(kind, cs[0].p, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 60.0)
		var ev: HitEvent = ev_pair[0]
		for s: Dictionary in cs:
			var p: VoxelPart = s.p
			_keep_alive(f, p)
			var b := p.global_transform.basis.orthonormalized()
			ev.point = p.global_transform * (s.lp as Vector3)
			ev.velocity = (b * (s.v as Vector3)) * SPEED
			c.hits.push(ev, f, p)
		await _steps(20)
		var post := cs.map(func(s): return (s.p as VoxelPart).severed)
		print("AUDIT one_spell kind=%s forearms_off_before=%s fracture=%s after_one_spell=%s count_off_by_it=%d" % [kind, str(pre), str(cs.map(func(s): return (s.p as VoxelPart).fracture)), str(post), post.count(true) - pre.count(true)])
		await _close(c)


## A trap (can_sever false) on a head at the neck and on a forearm: never off.
func _trap() -> void:
	var c := await _open(29)
	var f: Fighter = (c.wizards[1] as Wizard).f
	var cs := [_setup(f, "head", "", "across"), _setup(f, "fore", "L", "across")]
	for r in MAXB:
		for s: Dictionary in cs:
			if not bool(s.done):
				await _strike("edge", s, 60.0, true, false)
		await _steps(GAP)
	await _steps(60)
	for s: Dictionary in cs:
		_finish(s)
		print(_line("trap/edge/across/J60", s))
	await _close(c)


## A head cut at the neck without the hp reset: what ends him first (ko, wounds, decap).
func _real_head() -> void:
	for kind in ["ice", "edge"]:
		var c := await _open(31)
		var f: Fighter = (c.wizards[1] as Wizard).f
		var s := _setup(f, "head", "", "across")
		for r in MAXB:
			if bool(s.done) or f.state == "dead":
				break
			await _strike(kind, s, 32.0, false)
			await _steps(GAP)
		await _steps(30)
		_finish(s)
		print(_line("realhead/%s/across/J32" % kind, s) + " state=%s head_hp=%.0f head_integrity=%.2f" % [f.state, f.head.hp, f.head.integrity])
		await _close(c)


## Legs off without any blow's knock (Fighter.sever straight): does losing a shin, or both, drop him? (In the matrix every
## wizard is knocked down by the blows themselves, so it cannot tell.)
func _legs() -> void:
	for which in [["shinL"], ["shinL", "shinR"], ["thighL"], ["thighL", "thighR"]]:
		var c := await _open(37)
		var f: Fighter = (c.wizards[1] as Wizard).f
		var y0 := f.torso.global_position.y
		for n: String in which:
			var p: VoxelPart = f.by_name[n]
			f.sever(p, {"removed": [], "severed": []}, _alive_of(p))
		var at := []
		for k in 4:
			await _steps(60)
			at.append("%s/%.2f" % [f.state, f.torso.global_position.y - y0])
		print("AUDIT legs off=%s state/torso_dy at 0.5,1,1.5,2 s: %s died=%s" % [str(which), str(at), String(_deaths.get(f.get_instance_id(), ""))])
		await _close(c)


func _alive_of(p: VoxelPart) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in p.fx.size():
		if p.alive[i]:
			out.append(i)
	return out


## The neck proper is the TRUNK's (the wizard body's neck capsule is torso voxels; the head part starts at the jaw): a cut
## across the trunk just under the head's joint. Off = the head comes off (Fighter._drop_unheld: the trunk no longer holds
## it -> sever(head) -> die("decap")). `keep`: the hp reset of the matrix; without it, what ends him first.
func _neck() -> void:
	for kind in ["edge", "ice", "blunt"]:
		for keep in [true, false]:
			for J in [60.0, 100.0]:
				var c := await _open(41)
				var f: Fighter = (c.wizards[1] as Wizard).f
				var p := f.torso
				var vfs := p.vf * p.part_scale
				var binv := p.global_transform.basis.orthonormalized().inverse()
				var up: Vector3 = (binv * Vector3.UP).normalized()
				var F: Vector3 = binv * (p.global_transform.basis.orthonormalized() * Vector3(0, 0, 1))
				F = (F - up * F.dot(up)).normalized()
				var S := up.cross(F).normalized()
				var top: Vector3 = p.anchor_point(f.head)
				var cc := _centroid_at(p, up, top.dot(up) - 2.0 * vfs)
				var s := {"f": f, "p": p, "slot": "neck", "side": "", "fr": {"A": up, "F": F, "S": S, "dn": -up}, "station": cc.dot(up), "u": 1.0,
					"c": cc, "v": S, "e": F, "np": F.cross(S).normalized(), "lp": _entry(p, cc, S, F), "far0": 0, "n0": p.alive_count, "blows": 0,
					"off": -1, "how": "none", "broke": -1, "hung": -1, "slot_pts": [], "done": false, "res": {}, "held": 0, "stump_bone": -1,
					"stump_n": -1, "face_bone": -1, "inner_piece": false, "inner_host": false, "stump": false, "artery": false, "died": "", "parent": null}
				var n := 0
				while n < MAXB and not f.head.severed and f.state != "dead":
					await _strike(kind, s, J, keep)
					n += 1
					await _steps(GAP)
				await _steps(30)
				print("AUDIT neck kind=%s J=%d keep_hp=%s blows=%d head_off=%s died=%s torso_alive=%d/%d head_hp=%.0f" % [kind, int(J), str(keep), n, str(f.head.severed),
					String(_deaths.get(f.get_instance_id(), "")), p.alive_count, int(s.n0), f.head.hp])
				await _close(c)
