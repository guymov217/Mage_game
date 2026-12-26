extends Node
## The runes in play (docs/DESIGN.md "הרונות: כל רונה אחרת"; data/runes.json; scripts/spells/rune_trap.gd): Guy's order
## "תוודא שכל רונה עושה השפעה אחרת, וגם שיהיה הדף תלוי בסוג הרונה". For each of the 7 MVP schools a dummy wizard walks onto
## a rune carved in his path (lanes 8 m apart on open ground, all at once) and his body is measured: the push as the body
## took it (the change of his centre of mass's velocity over the push, or of his shins' for the blades, whose push is at
## the shins and carries him nowhere), its direction against the rune's dir spec, his peak rise, travel and turn, the tier
## the model gave and whether he went down, what the rune left (statuses), how long it held him, the voxels it took off his
## legs and feet, and that nothing came off. Then: the 7 signatures differ pairwise; small < medium < great for each; a Ward
## aimed down halves the push and what it leaves; the caster never trips his own rune; two runs give the same numbers.
##   (the runes are carved by hand here: the spell executor that carves them from a drawn glyph is P3-2)

var t

const MVP := ["fire", "water", "earth", "air", "ice", "telekinesis", "blades"]
const LANE_DX := 8.0
const START_Z := -2.4          # the dummy starts here and walks +z onto the glyph at z = 0
const WALK := 0.9              # (the VFX rune lab's walk: data/vfx_rune.json rune.lab.walk)
const AFTER_S := 3.0           # followed this long after the push (the hold's end for ice and telekinesis)
const STAGGER_STEP_M := 0.15   # a stagger's step: his feet move at least this (tests/test_ordan_knockback.gd's medium bolt)
const ROOT_STRAY_M := 0.1      # ice's root: a walking foe's feet stay this close to where it froze them
const DIR_DEG := 25.0          # a push within this of its dir spec
const VOX_COUNT_K := 1.4       # two runes' voxels taken differ in count by this factor,
const VOX_SIZE_K := 1.6        # or in their pieces' mean size by this factor (grit, chips, a lump),
const VOX_RGB_D := 0.15        # or in their pieces' mean colour by this much (fire's char, frost's rime)
const PUSH_TOL := 0.15         # charge: a stronger rune's push may read this much (m/s) under a weaker one's at the soft cap
const LEG_FUNC_MIN := 0.3      # no rune, at any size or charge, leaves a leg working under this (it chips, it never cripples)
const CHARGES := [1.0, 1.5, 2.5]
const AIR_TILT := 120.0           ## air's tumble at a medium fly: his trunk at least this far from upright (feet over his head)
const ICE_STRUGGLE_DEG := 15.0    ## frost's struggle: his trunk twists at least this much (peak to peak) on his locked boots   # plain, chaos's power, a full charge (DESIGN rule 7)
const BLADES_LOST_K := 1.25    # the blades at any size and charge take at most this x their medium x1 voxels (the same blow, another stance)
const TEAR_DV := 4.0           # the outside push that tears ice's root: this many m/s of his mass from the side (a knockdown)

var _stage: Node3D = null
var _caster: Wizard = null


## (RUNES_ONLY=name runs only the tests whose name holds it: a probe's switch, never set in the gate)
func _skip(n: String) -> bool:
	var o := OS.get_environment("RUNES_ONLY")
	return o != "" and not n.contains(o)


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _make_stage() -> Node3D:
	var s := Node3D.new()
	s.name = "RuneStage"
	add_child(s)
	Breakable.quiet = true
	Wizard.stage(s, true)
	Matter.attach(s)
	HitQueue.attach(s)
	Knockback.attach(s)
	var fl := StaticBody3D.new()
	fl.collision_layer = VoxelPart.LAYER_WORLD
	fl.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(200, 1, 60)   # (21 lanes 8 m apart: test_push_grows_with_size's sizes x charges)
	cs.shape = bs
	cs.position = Vector3(0, -0.5, 0)
	fl.add_child(cs)
	s.add_child(fl)
	return s


func _done() -> void:
	Knockback.rune_ward_check = Callable()
	RuneTrap.reset()
	if _stage != null:
		_stage.queue_free()
	_stage = null
	Physique.forced = ""
	await _steps(4)


## A round: one lane per spec {school, size, power?, ward?}; each dummy walks onto its rune; returns one measure per lane.
func _round(specs: Array) -> Array:
	_stage = _make_stage()
	Fighter.trace_falls = OS.get_environment("RUNES_DEBUG") != ""
	_caster = Wizard.spawn(_stage, Vector3(0, 0, -14), Vector3(0, 0, 0), Color(0.3, 0.3, 0.5), 0, "fire", "Caster", "adept")
	var lanes := []
	for i in specs.size():
		var sp: Dictionary = specs[i]
		var x := (float(i) - float(specs.size() - 1) * 0.5) * LANE_DX
		var w := Wizard.spawn(_stage, Vector3(x, 0, START_Z), Vector3(x, 0, 10), Color(0.5, 0.25, 0.2), i + 1, "ice", "Dummy%d" % i, "adept")
		lanes.append({"sp": sp, "w": w, "f": w.f, "x": x})
	var warded := {}
	for L: Dictionary in lanes:
		if bool((L.sp as Dictionary).get("ward", false)):
			warded[(L.f as Fighter).get_instance_id()] = true
	Knockback.rune_ward_check = func(f: Fighter) -> float: return 60.0 if warded.has(f.get_instance_id()) else -INF
	await _steps(120)
	for L: Dictionary in lanes:
		var sp: Dictionary = L.sp
		# (each lane's rune stands for its own caster's: carved for no one, then given the caster, so rune.max_waiting does not
		# put out the other lanes')
		# (stand: the glyph is carved under his front foot, so he takes it standing still, the table's own case; else he walks on)
		var cz := 0.0
		if bool(sp.get("stand", false)):
			cz = START_Z + RuneTrap.radius_of(String(sp.school), int(sp.size)) - 0.3
		var tr := RuneTrap.carve(_stage, String(sp.school), Vector3(float(L.x), 0, cz), int(sp.size), float(sp.get("power", 1.0)), null, Vector3(0, 0, 1))
		tr.caster = _caster.f
		tr.keep = true
		L["trap"] = tr
		L["m"] = {"burst_tick": -1, "release_tick": -1, "push_tick": -1, "com": [], "vcom": [], "shinv": [], "yaw": [], "tilt": [], "feet": [], "zone_vy": [],
			"down": false, "down_after": false, "legs0": _legs_alive(L.f), "chunks0": Chunk.made, "fire_spot": false, "wet": 0.0, "leg_func": 1.0,
			"pieces": []}
		var Lr: Dictionary = L
		tr.burst.connect(func(_t, _i): Lr.m.burst_tick = (Lr.m.com as Array).size())
		tr.released.connect(func(_t, _f, _i): Lr.m.release_tick = (Lr.m.com as Array).size())
		tr.pushed.connect(func(_t, _f, _r): Lr.m.push_tick = (Lr.m.com as Array).size())
		if bool(sp.get("dodge", false)):
			# (he dashes out of the circle inside the warning beat: every part of him 3 m aside, as RuneTrap's rule 4 asks)
			tr.tripped.connect(func(_t, f): (f as Fighter).teleport((f as Fighter).torso.global_position + Vector3(3.0, 0.0, 0.0)))
		if not bool(sp.get("stand", false)):
			(L.w as Wizard).move_world = Vector3(0, 0, WALK)
	var ticks := 0
	var limit := int((4.0 + AFTER_S + 2.0) * 120.0)
	var seen := {}
	for c in Chunk.all:
		if is_instance_valid(c):
			seen[(c as Chunk).get_instance_id()] = true
	while ticks < limit:
		await get_tree().physics_frame
		ticks += 1
		# (each piece that fell off a lane's man, when it is made: Chunk's cap (160) lets the oldest go, so a round of many lanes
		# counts them as they come, by the lane they fell in)
		for c in Chunk.all:
			if not is_instance_valid(c) or seen.has((c as Chunk).get_instance_id()) or (c as Chunk).get_child_count() == 0:
				continue
			seen[(c as Chunk).get_instance_id()] = true
			var mmi := (c as Chunk).get_child(0) as MultiMeshInstance3D
			if mmi == null or mmi.multimesh == null:
				continue
			for L: Dictionary in lanes:
				if absf((c as Chunk).global_position.x - float(L.x)) < LANE_DX * 0.5:
					(L.m.pieces as Array).append([mmi.multimesh.instance_count, (c as Chunk).get_meta("rgb", Color(0, 0, 0)), (c as Chunk).mass])
		var all_done := true
		for L: Dictionary in lanes:
			var f: Fighter = L.f
			var tr: RuneTrap = L.trap
			var m: Dictionary = L.m
			if tr.state != "wait" and not (bool((L.sp as Dictionary).get("keep_walking", false)) and int(m.release_tick) < 0):
				(L.w as Wizard).move_world = Vector3.ZERO   # (he stops when it trips; keep_walking: he walks on through the hold)
			if (L.sp as Dictionary).has("tear_at") and int(m.burst_tick) >= 0 and (m.com as Array).size() - int(m.burst_tick) == int(float(L.sp.tear_at) * 120.0):
				# (an outside knockdown lands on the rooted man: a push from the side, TEAR_DV m/s of his mass)
				var n0 := Knockback.current.record.size()
				m["tear_com0"] = _com(f)
				Knockback._push(Knockback.current, f, Knockback.body_mass(f) * TEAR_DV, Vector3(1, 0, 0), Vector3.ZERO, null, f.torso.global_position, false, null)
				if Knockback.current.record.size() > n0:
					m["tear_push"] = (Knockback.current.record.back() as Dictionary).duplicate()
			if int(m.burst_tick) >= 0:
				# (what the body keeps of the rune: a fire spot on him, Matter's wet, the cut shins' own leg function)
				if Fire.is_burning(f):
					m.fire_spot = true
				if Matter.current != null and is_instance_valid(Matter.current):
					for sh in RuneTrap.shins_of(f):
						m.wet = maxf(float(m.wet), float(Matter.current.read(sh).wet))
				m.leg_func = minf(float(m.leg_func), minf(f.leg_func("L"), f.leg_func("R")))
			(m.com as Array).append(_com(f))
			(m.vcom as Array).append(_vcom(f, f.parts))
			(m.shinv as Array).append(_vcom(f, RuneTrap.shins_of(f)))
			(m.yaw as Array).append(_yaw(f))
			(m.tilt as Array).append(rad_to_deg(acos(clampf((f.torso.global_transform.basis * Vector3.UP).normalized().dot(Vector3.UP), -1.0, 1.0))))
			(m.feet as Array).append(RuneTrap.feet_of(f))
			var zp: Array = tr.zone_parts(f)
			(m.zone_vy as Array).append([_vcom(f, zp).y, f.torso.linear_velocity.y, _vcom(f, f.parts).y])
			if OS.get_environment("RUNES_DEBUG") != "" and tr.school == "telekinesis" and int(m.burst_tick) >= 0 and (m.com as Array).size() % 12 == 0:
				print("   TK t%d torso %.3f com %.3f shins %s state %s" % [(m.com as Array).size() - int(m.burst_tick), f.torso.global_position.y, _com(f).y, RuneTrap.feet_of(f), f.state])
			if int(m.burst_tick) >= 0 and f.state == "down" and not bool(m.down):
				m.down = true
				m["down_s"] = float((m.com as Array).size() - int(m.burst_tick)) / 120.0
			var after_t := int(m.release_tick) if int(m.release_tick) >= 0 else int(m.push_tick)
			if after_t >= 0 and f.state == "down" and not (String(tr.spec.get("when", "")) == "release" and int(m.release_tick) < 0):
				m.down_after = true   # (down after the push: a hang's own drop does not count)
				if OS.get_environment("RUNES_DEBUG") != "":
					print("   DOWN %s: %s" % [tr.school, f.fall_stack])
			var end_tick := int(m.burst_tick)
			if int(m.release_tick) >= 0:
				end_tick = int(m.release_tick)
			if bool(tr.record.get("empty", false)):
				end_tick = int(m.burst_tick)
			elif end_tick < 0 or (m.com as Array).size() - end_tick < int(AFTER_S * 120.0) or (tr.state == "hold") or (String(tr.spec.get("when", "")) == "release" and int(m.release_tick) < 0):
				all_done = false
			if end_tick >= 0 and (m.com as Array).size() - end_tick < int(AFTER_S * 120.0):
				all_done = false
		if all_done:
			break
	var out := []
	for L: Dictionary in lanes:
		if OS.get_environment("RUNES_DEBUG") != "":
			print("   lane %s: state %s, torso %s, feet %s, R %.2f" % [L.sp, (L.trap as RuneTrap).state, (L.f as Fighter).torso.global_position, RuneTrap.feet_of(L.f), (L.trap as RuneTrap).R])
		out.append(_measure(L))
	return out


func _com(f: Fighter) -> Vector3:
	var s := Vector3.ZERO
	var m := 0.0
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed:
			s += q.global_position * q.mass
			m += q.mass
	return s / maxf(m, 0.001)


func _vcom(f: Fighter, parts: Array) -> Vector3:
	var s := Vector3.ZERO
	var m := 0.0
	for q in parts:
		if is_instance_valid(q) and not (q as VoxelPart).severed:
			s += (q as VoxelPart).linear_velocity * (q as VoxelPart).mass
			m += (q as VoxelPart).mass
	return s / maxf(m, 0.001)


func _yaw(f: Fighter) -> float:
	var z := f.torso.global_transform.basis.z
	return atan2(z.x, z.z)


func _legs_alive(f: Fighter) -> int:
	var n := 0
	for nm in ["shinL", "shinR", "thighL", "thighR"]:
		var p: VoxelPart = f.by_name.get(nm)
		if p != null:
			n += p.alive_count
	return n


## The rune's expected push direction for this body (its dir spec, as RuneTrap resolves it at the push).
func _expected(tr: RuneTrap, f: Fighter, way: Vector3) -> Vector3:
	var l := float(tr.spec.get("lift", 0.0))
	return (way * sqrt(1.0 - l * l) + Vector3.UP * l).normalized()


func _measure(L: Dictionary) -> Dictionary:
	var tr: RuneTrap = L.trap
	var f: Fighter = L.f
	var m: Dictionary = L.m
	var com: Array = m.com
	var b := int(m.burst_tick)
	var r := {"school": tr.school, "size": tr.size, "power": tr.power, "tripped": b >= 0, "empty": bool(tr.record.get("empty", false))}
	var bodies: Array = tr.record.get("bodies", [])
	r.bodies = bodies.size()
	if b < 1 or bodies.is_empty():
		return r
	var rel := int(m.release_tick)
	var pt := int(m.push_tick) if int(m.push_tick) >= 1 else b
	var p0 := pt - 1 if rel < 0 else rel - 1   # (the tick before the push: its blows have landed by then)
	var vs: Array = m.vcom
	var dv := _push_dv(vs, p0, float((tr.row.knock as Dictionary).get("push_s", 0.0)) if rel < 0 else 0.0, _vertical(tr.spec))
	if OS.get_environment("RUNES_DEBUG") != "":
		print("   %s/%d vcom around the push (p0 %d, burst %d): %s" % [tr.school, tr.size, p0, b, vs.slice(maxi(0, p0 - 1), p0 + 6)])
	r.push = dv
	r.push_mps = snappedf(dv.length(), 0.01)
	var c0: Vector3 = com[b - 1]   # (rise, travel and turn from where he stood at the burst: a hold's lift counts)
	var peak := 0.0
	var turn := 0.0
	var y0: float = (m.yaw as Array)[b - 1]
	for i in range(b - 1, com.size()):
		peak = maxf(peak, (com[i] as Vector3).y - c0.y)
		turn = maxf(turn, absf(rad_to_deg(wrapf(float((m.yaw as Array)[i]) - y0, -PI, PI))))
	var c1: Vector3 = com[com.size() - 1]
	r.rise = snappedf(peak, 0.01)
	r.travel = snappedf(Vector2(c1.x - c0.x, c1.z - c0.z).length(), 0.01)
	r.turn = snappedf(turn, 1.0)
	r.down = bool(m.down)
	r.down_after = bool(m.down_after)
	r.down_s = snappedf(float(m.get("down_s", -1.0)), 0.01)
	# How far his feet stepped from where they stood at the push, in the 1.2 s after it (a stagger's step).
	var fp := p0 if rel < 0 else rel - 1
	var feet: Array = m.feet
	var fstep := 0.0
	if fp >= 0 and fp < feet.size():
		var f0: Array = feet[fp]
		for i in range(fp, mini(feet.size(), fp + 144)):
			var fi: Array = feet[i]
			for k in mini(f0.size(), fi.size()):
				fstep = maxf(fstep, Vector2((fi[k] as Vector3).x - (f0[k] as Vector3).x, (fi[k] as Vector3).z - (f0[k] as Vector3).z).length())
	r.feet_step = snappedf(fstep, 0.01)
	# The hold: how far his feet and trunk strayed from where the root pinned them (push tick to release).
	if rel >= 0 and pt >= 1 and pt < feet.size():
		var h0: Array = feet[pt]
		var stray := 0.0
		for i in range(pt, mini(rel, feet.size())):
			var fi: Array = feet[i]
			for k in mini(h0.size(), fi.size()):
				stray = maxf(stray, Vector2((fi[k] as Vector3).x - (h0[k] as Vector3).x, (fi[k] as Vector3).z - (h0[k] as Vector3).z).length())
		r.hold_stray = snappedf(stray, 0.001)
		var t0: Vector3 = com[pt]
		var tmax := 0.0
		for i in range(pt, mini(rel, com.size())):
			tmax = maxf(tmax, Vector2((com[i] as Vector3).x - t0.x, (com[i] as Vector3).z - t0.z).length())
		r.hold_com_stray = snappedf(tmax, 0.001)
	# The column's zone: how far his zone's rise leads his trunk's in the first half of a spread push (fire's hem, water's soles).
	var zv: Array = m.zone_vy
	var lead := 0.0
	var push_s := float((tr.row.knock as Dictionary).get("push_s", 0.0))
	if rel < 0 and push_s > 0.0:
		var n := 0
		for i in range(pt, mini(zv.size(), pt + int(push_s * 60.0))):
			lead += float(zv[i][0]) - float(zv[i][1])
			n += 1
		lead /= maxf(1.0, float(n))
	r.zone_lead = snappedf(lead, 0.01)
	var body: Dictionary = bodies[0]
	r.statuses = body.get("statuses", [])
	r.ward = bool(body.get("ward", false))
	r.tier = int(body.get("tier", -1))
	r.hold = 0.0
	var rels: Array = tr.record.get("releases", [])
	if not rels.is_empty():
		r.hold = snappedf(float(rels[0].t), 0.01)
		r.why = String(rels[0].why)
		var pl: Dictionary = rels[0].plan
		r.release_dv = float(pl.get("dv", 0.0))
		if pl.has("tier"):
			r.tier = int(pl.tier)
	r.lost = int(m.legs0) - _legs_alive(f)
	r.fire_spot = bool(m.fire_spot)
	r.wet = snappedf(float(m.wet), 0.01)
	r.leg_func = snappedf(float(m.leg_func), 0.01)
	r.reactions = tr.record.get("reactions", [])
	if m.has("tear_push"):
		r.tear_push = m.tear_push
		r.tear_travel = snappedf(Vector2(c1.x - (m.tear_com0 as Vector3).x, c1.z - (m.tear_com0 as Vector3).z).length(), 0.01)
	r.severed = f.parts.any(func(q): return is_instance_valid(q) and (q as VoxelPart).severed)
	# The pieces that came off him: the heaviest and the most voxels in one (Chunk.spawn; never a slab, never a limb).
	# (and the rune's own way of taking them, data/runes.json "vox": how many pieces, their mean size, their mean colour: fire's
	# char, frost's rime; counted as they fell, _round)
	var heavy := 0.0
	var most := 0
	var vox := 0
	var col := Color(0, 0, 0, 0)
	for pc: Array in m.pieces:
		heavy = maxf(heavy, float(pc[2]))
		most = maxi(most, int(pc[0]))
		vox += int(pc[0])
		col += (pc[1] as Color) * float(pc[0])
	r.chunk_kg = snappedf(heavy, 0.001)
	r.chunk_vox = most
	r.pieces = (m.pieces as Array).size()
	r.piece_mean = snappedf(float(vox) / maxf(1.0, float(r.pieces)), 0.01)
	var cm := col / maxf(1.0, float(vox))
	r.piece_rgb = [snappedf(cm.r, 0.01), snappedf(cm.g, 0.01), snappedf(cm.b, 0.01)]
	r.twist = absf(float(tr.record.get("twist_deg", 0.0)))
	# The pose (rune.pose): how far his trunk tipped from upright after the push (air's tumble: feet over his head at a fly),
	# the telekinesis trail, and through a hold how far his trunk twisted on his locked boots (frost's struggle).
	var tl: Array = m.tilt
	var tmax_ := 0.0
	for i in range(maxi(pt, 0), tl.size()):
		tmax_ = maxf(tmax_, float(tl[i]))
	r.tilt_max = snappedf(tmax_, 0.1)
	r.trail_mps = float(tr.record.get("trail_mps", 0.0))
	r.tumble_dps = float(tr.record.get("tumble_dps", 0.0))
	r.landings = (tr.record.get("landings", []) as Array).size()
	var yw: Array = m.yaw
	var ylo := INF
	var yhi := -INF
	if rel >= 0 and pt >= 0:
		for i in range(pt, mini(rel, yw.size())):
			var d := rad_to_deg(wrapf(float(yw[i]) - float(yw[pt]), -PI, PI))
			ylo = minf(ylo, d)
			yhi = maxf(yhi, d)
	r.hold_twist = snappedf(yhi - ylo, 0.1) if yhi >= ylo else 0.0
	# The expected direction: the rune's way, resolved for where he stood at the push.
	var way := Vector3.ZERO
	var tp: Vector3 = com[p0]
	var ctr := tr.global_position
	match String(tr.spec.get("vec", "")):
		"from_centre":
			way = Vector3(tp.x - ctr.x, 0, tp.z - ctr.z).normalized()
		"caster_aim":
			way = tr.aim
		"ring_tangent":
			way = Vector3.UP.cross(-Vector3(tp.x - ctr.x, 0, tp.z - ctr.z).normalized()).normalized()
	r.want = _expected(tr, f, way)
	r.angle = snappedf(rad_to_deg(dv.normalized().angle_to(r.want)), 0.1) if dv.length() > 0.01 else 180.0
	return r


## The push the body took from tick `p0`: over the one tick it lands on for one impulse; for a push spread over `push_s` (fire's pillar, water's
## jet, both straight up) the change of velocity at the tick inside the spread (+ 6 ticks) where it is largest along `along`
## (the column's way), since a 3-tick window catches only its first sliver.
static func _push_dv(vs: Array, p0: int, push_s: float, along := Vector3.ZERO) -> Vector3:
	if push_s <= 0.0:
		# (one impulse: the step it lands on. A man left standing has his support spring take the lift back on the next step,
		# so a window of several steps measured a stagger's heave as flat)
		return (vs[mini(vs.size() - 1, p0 + 1)] as Vector3) - (vs[p0] as Vector3)
	var best := Vector3.ZERO
	var best_k := -INF
	for i in range(p0 + 1, mini(vs.size(), p0 + int(round(push_s * 120.0)) + 7)):
		var d: Vector3 = (vs[i] as Vector3) - (vs[p0] as Vector3)
		var k := d.dot(along) if along != Vector3.ZERO else d.length()
		if k > best_k:
			best_k = k
			best = d
	return best


## A straight up or down dir's way (ZERO for the others).
static func _vertical(spec: Dictionary) -> Vector3:
	match String(spec.get("vec", "")):
		"up":
			return Vector3.UP
		"down":
			return Vector3.DOWN
	return Vector3.ZERO


func _line(r: Dictionary) -> String:
	if not bool(r.get("tripped", false)):
		return "%s/%d: NOT TRIPPED" % [r.school, r.size]
	if int(r.get("bodies", 0)) == 0:
		return "%s/%d: tripped, burst EMPTY" % [r.school, r.size]
	return "%-11s size %d: push %.2f m/s at %.0f deg off its dir, rise %.2f m, travel %.2f m, feet stepped %.2f m, turn %.0f deg, tier %s%s, hold %.2f s, %s, %d leg voxels off (%d pieces, mean %.1f, largest %d voxels, %.3f kg, rgb %s), legs %.2f, tilt %.0f deg, hold twist %.0f deg%s" % [
		r.school, r.size, r.push_mps, r.angle, r.rise, r.travel, r.feet_step, r.turn, KnockbackModel.TIER_NAMES[maxi(0, int(r.tier))], (" (down at %.2f s)" % r.down_s) if r.down else "",
		r.hold, r.statuses, r.lost, r.pieces, r.piece_mean, r.chunk_vox, r.chunk_kg, r.piece_rgb, r.leg_func, r.get("tilt_max", 0.0), r.get("hold_twist", 0.0), " SEVERED" if r.severed else ""]


# ------------------------------------------------------------------------------------------------ the tests

## Each of the 7: its push in its own direction (within 25 deg of the dir spec), its rise, tier, statuses, hold, voxels off
## the legs and feet, nothing severed; and the 7 signatures differ pairwise.
func test_every_rune_its_own_effect_and_push() -> void:
	if _skip("test_every_rune_its_own_effect_and_push"):
		return
	var specs := []
	for sc in MVP:
		# (ice: he keeps walking through the hold; the root must hold his feet against his own step)
		specs.append({"school": sc, "size": 1, "keep_walking": sc == "ice"})
	var rs := await _round(specs)
	await _done()
	print("   runes, medium, plain cast, standing foe walking onto it:")
	for r: Dictionary in rs:
		print("   " + _line(r) + ("  [zone lead %.2f m/s]" % r.zone_lead if r.has("zone_lead") and float(r.zone_lead) != 0.0 else ""))
	var by := {}
	for r: Dictionary in rs:
		by[r.school] = r
		t.check(bool(r.tripped) and int(r.bodies) == 1, "%s: his step trips it and the burst catches him" % r.school)
		if not bool(r.tripped) or int(r.bodies) == 0:
			continue
		var row := RuneTrap.row_of(String(r.school))
		var kn: Dictionary = row.knock
		t.check(float(r.angle) <= DIR_DEG, "%s: pushed along its dir '%s' (%.1f deg off)" % [r.school, kn.dir, r.angle])
		t.eq(KnockbackModel.TIER_NAMES[int(r.tier)], String(kn.tier_medium), "%s: the medium tier is the table's" % r.school)
		var why := _tier_body(r)
		t.check(why == "", "%s: the body does what its tier says (%s)" % [r.school, why if why != "" else "ok"])
		var want_st := _on_him(row)
		t.eq(r.statuses, want_st, "%s: it leaves %s on him" % [r.school, want_st])
		t.check(int(r.lost) > 0, "%s: voxels off his legs and feet (%d)" % [r.school, r.lost])
		t.check(not bool(r.severed), "%s: nothing severed (traps never sever)" % r.school)
	# The holds: ice roots him its 1.5 s while he keeps walking, telekinesis hangs him its 0.8 s, then they push.
	if by.has("ice"):
		print("   ice, walking on through the root: feet strayed %.3f m, trunk %.3f m" % [by.ice.get("hold_stray", -1.0), by.ice.get("hold_com_stray", -1.0)])
		t.check(absf(float(by.ice.hold) - 1.5) <= 0.02, "ice: the boots frozen 1.5 s, then the crown shatters out (%.2f s)" % by.ice.hold)
		t.check(float(by.ice.get("hold_stray", 9.0)) <= ROOT_STRAY_M, "ice: walking on through the root, his feet stay within %.2f m of where it froze them (%.3f m; trunk %.3f m)" % [ROOT_STRAY_M, by.ice.get("hold_stray", -1.0), by.ice.get("hold_com_stray", -1.0)])
		t.check(float(by.ice.travel) < 0.9, "ice: rooted, he goes no further than a stagger after (%.2f m)" % by.ice.travel)
	# What each leaves is the body's own effect, not only a name the trap keeps: fire's spot burns on him, water wets him
	# through (Matter), the blades' cut shin works less (Fighter.leg_func).
	if by.has("fire"):
		t.check(bool(by.fire.fire_spot), "fire: a fire spot burns on him (Fire.is_burning)")
	if by.has("water"):
		t.check(float(by.water.wet) >= Tuning.f("matter.douse_wet"), "water: Matter's wet on his shins (%.2f)" % by.water.wet)
	if by.has("blades"):
		t.check(float(by.blades.leg_func) < 1.0, "blades: the cut shin works less (leg function %.2f)" % by.blades.leg_func)
	# The body's own flinch (rune.react, through his own controls): fire's free hand up before his face, the blades' knee
	# at a stagger; no other rune makes either.
	for sc in by:
		var rx: Array = by[sc].get("reactions", [])
		t.check(rx.has("cover") == (sc == "fire"), "%s: %s (reactions %s)" % [sc, "the free hand thrown up before his face" if sc == "fire" else "no fire flinch", rx])
		if sc == "blades":
			t.check(rx.has("kneel") == (int(by.blades.tier) >= int(Tuning.value("rune.react").kneel_tier)), "blades: the cut leg buckles him to one knee at a stagger (tier %d, %s)" % [by.blades.tier, rx])
		else:
			t.check(not rx.has("kneel"), "%s: no knee (%s)" % [sc, rx])
	for sc in by:
		if sc != "fire":
			t.check(not bool(by[sc].fire_spot), "%s: sets nothing alight" % sc)
	if by.has("telekinesis"):
		t.check(absf(float(by.telekinesis.hold) - 0.8) <= 0.02, "telekinesis: hung 0.8 s, then thrown (%.2f s)" % by.telekinesis.hold)
		t.check(float(by.telekinesis.rise) >= 0.4, "telekinesis: lifted clearly off the floor by the ankle (%.2f m)" % by.telekinesis.rise)
		t.check((by.telekinesis.push as Vector3).z > 0.5, "telekinesis: thrown along the caster's aim (+z, %s)" % [by.telekinesis.push])
	# The pose (rune.pose, fix round 8): air tumbles him backward, his feet over his head (trunk past AIR_TILT from upright);
	# telekinesis's throw leaves his limbs trailing; frost's root is fought (his trunk twists on his locked boots).
	if by.has("air"):
		t.check(float(by.air.tumble_dps) > 0.0 and float(by.air.tilt_max) >= AIR_TILT, "air: a backward tumble, his trunk %.0f deg from upright (>= %.0f)" % [by.air.tilt_max, AIR_TILT])
	if by.has("telekinesis"):
		t.check(float(by.telekinesis.trail_mps) > 0.0, "telekinesis: his limbs trail the throw (%.2f m/s)" % by.telekinesis.trail_mps)
	if by.has("ice"):
		t.check(float(by.ice.hold_twist) >= ICE_STRUGGLE_DEG, "ice: he fights the root, his trunk twisting %.0f deg on his frozen boots (>= %.0f)" % [by.ice.hold_twist, ICE_STRUGGLE_DEG])
	for sc in by:
		if int(by[sc].tier) >= Knockback.DOWN and String(RuneTrap.dir_of(String(sc)).get("when", "")) != "release":
			t.check(int(by[sc].landings) >= 1, "%s: thrown down, his limbs settle when he lands (%d)" % [sc, by[sc].landings])
	if by.has("blades"):
		t.check(float(by.blades.turn) >= 30.0 and float(by.blades.travel) < 0.5, "blades: turns him on the spot (%.0f deg, %.2f m)" % [by.blades.turn, by.blades.travel])
		t.check(float(by.blades.push_mps) <= 1.5, "blades: a stumble, his centre of mass under 1.5 m/s (%.2f)" % by.blades.push_mps)
		t.check(int(by.blades.chunk_vox) <= Tuning.i("blades.rune_piece_max"), "blades: no piece bigger than %d voxels leaves his legs (%d, %.3f kg): never a slab of the leg" % [Tuning.i("blades.rune_piece_max"), by.blades.chunk_vox, by.blades.chunk_kg])
	if by.has("air"):
		for sc in by:
			if sc != "air":
				t.check(float(by.air.rise) > float(by[sc].rise), "air launches higher than %s (%.2f > %.2f)" % [sc, by.air.rise, by[sc].rise])
	if by.has("fire") and by.has("water"):
		t.check(float(by.water.rise) - float(by.fire.rise) >= 0.15, "water's geyser lifts him higher than fire's pillar (%.2f vs %.2f)" % [by.water.rise, by.fire.rise])
		# DESIGN rule 3: two pushes alike land in different body zones: water lifts by the soles (his feet lead his trunk),
		# fire by the hem and the legs in the robe.
		t.check(float(by.water.zone_lead) > float(by.fire.zone_lead) + 0.1, "water lifts from the soles, fire from the hem: the zone leads his trunk by %.2f vs %.2f m/s" % [by.water.zone_lead, by.fire.zone_lead])
	# Pairwise: no two the same in what the body does.
	for i in rs.size():
		for j in range(i + 1, rs.size()):
			var a: Dictionary = rs[i]
			var b: Dictionary = rs[j]
			if not bool(a.tripped) or not bool(b.tripped) or int(a.bodies) == 0 or int(b.bodies) == 0:
				continue
			var why := _differ(a, b)
			t.check(why != "", "%s and %s differ in what they do to him (%s)" % [a.school, b.school, why if why != "" else "nothing measured"])
			var vw := _vox_differ(a, b)
			t.check(vw != "", "%s and %s take his voxels each its own way (%s)" % [a.school, b.school, vw if vw != "" else "the same"])


## What a rune leaves on HIM (statuses "on": "floor" are the floor's: earth's standing spikes).
func _on_him(row: Dictionary) -> Array:
	var st: Dictionary = RuneTrap.data().statuses
	return (row.statuses as Array).filter(func(s): return String((st.get(String(s.id), {}) as Dictionary).get("on", "")) != "floor").map(func(s): return String(s.id))


## The body against the tier the model gave (empty: it agrees): a rock never takes him down; a stagger steps him (his feet
## move STAGGER_STEP_M) and leaves him standing; a knockdown or a throw takes him off his feet.
func _tier_body(r: Dictionary) -> String:
	var tier := int(r.tier)
	if tier == KnockbackModel.ROCK and bool(r.down_after):
		return "a rock took him down"
	if tier == KnockbackModel.STAGGER:
		if bool(r.down_after):
			return "a stagger took him down"
		if float(r.feet_step) < STAGGER_STEP_M:
			return "a stagger without a step (feet %.2f m)" % r.feet_step
	if tier >= KnockbackModel.DOWN and not bool(r.down):
		return "a %s left him on his feet" % KnockbackModel.TIER_NAMES[tier]
	return ""


## What tells two measured runes apart (empty: nothing).
func _differ(a: Dictionary, b: Dictionary) -> String:
	var out := []
	var ang := rad_to_deg((a.push as Vector3).normalized().angle_to((b.push as Vector3).normalized()))
	if ang >= 25.0:
		out.append("direction %.0f deg" % ang)
	if absf(float(a.rise) - float(b.rise)) >= 0.15:
		out.append("rise %.2f/%.2f" % [a.rise, b.rise])
	if absf(float(a.travel) - float(b.travel)) >= 0.15:
		out.append("travel %.2f/%.2f" % [a.travel, b.travel])
	if absf(float(a.hold) - float(b.hold)) >= 0.3:
		out.append("hold %.2f/%.2f" % [a.hold, b.hold])
	if absf(float(a.turn) - float(b.turn)) >= 30.0:
		out.append("turn %.0f/%.0f" % [a.turn, b.turn])
	# (never the statuses' names: every rune's are its own by construction, so they told nothing about what his body did)
	return ", ".join(out)


## What tells two runes' ways of taking voxels apart (empty: nothing): how many (VOX_COUNT_K apart), the pieces' mean size
## (VOX_SIZE_K apart: grit, chips, a lump), or their colour (VOX_RGB_D apart: fire's char, frost's rime).
func _vox_differ(a: Dictionary, b: Dictionary) -> String:
	var out := []
	var la := maxf(1.0, float(a.lost))
	var lb := maxf(1.0, float(b.lost))
	if maxf(la, lb) / minf(la, lb) >= VOX_COUNT_K:
		out.append("voxels %d/%d" % [a.lost, b.lost])
	var ma := maxf(0.5, float(a.piece_mean))
	var mb := maxf(0.5, float(b.piece_mean))
	if maxf(ma, mb) / minf(ma, mb) >= VOX_SIZE_K:
		out.append("piece size %.1f/%.1f" % [a.piece_mean, b.piece_mean])
	var ca: Array = a.piece_rgb
	var cb: Array = b.piece_rgb
	var dc := Vector3(float(ca[0]) - float(cb[0]), float(ca[1]) - float(cb[1]), float(ca[2]) - float(cb[2])).length()
	if dc >= VOX_RGB_D:
		out.append("colour %s/%s" % [ca, cb])
	return ", ".join(out)


## Small < medium < great for each (the push the body took, and the tier never goes down), standing on it (the table's
## case: the walk's own bob is as big as fire's small rise).
func test_push_grows_with_size() -> void:
	if _skip("test_push_grows_with_size"):
		return
	var res := {}
	# (each size in one round, at three charges side by side: plain x1, x1.5 (chaos's power), x2.5 (a full charge))
	for size in [0, 2, 1]:
		var specs := []
		for pw in CHARGES:
			for sc in MVP:
				specs.append({"school": sc, "size": size, "stand": true, "power": pw})
		for r: Dictionary in await _round(specs):
			res["%s%d%s" % [r.school, r.size, _pw(float(r.power))]] = r
			if is_equal_approx(float(r.power), 1.0):
				res["%s%d" % [r.school, r.size]] = r
		await _done()
	_charge_checks(res)
	for sc in MVP:
		var s: Dictionary = res["%s0" % sc]
		var m: Dictionary = res["%s1" % sc]
		var g: Dictionary = res["%s2" % sc]
		print("   " + _line(s))
		print("   " + _line(m))
		print("   " + _line(g))
		if not (bool(s.tripped) and bool(m.tripped) and bool(g.tripped)):
			t.check(false, "%s: every size tripped" % sc)
			continue
		# (the blades' push is the ring carrying the shins round: the turn it gives grows with it; the shins' own speed is
		# held at knockback.part_dv_max and fought by the knee, so it is not a measure)
		var key := "turn" if sc == "blades" else "push_mps"
		t.check(float(s[key]) < float(m[key]) and float(m[key]) < float(g[key]), "%s: small < medium < great (%s %.2f < %.2f < %.2f)" % [sc, key, s[key], m[key], g[key]])
		t.check(int(s.tier) <= int(m.tier) and int(m.tier) <= int(g.tier) and int(g.tier) >= KnockbackModel.DOWN, "%s: tiers %s / %s / %s, great knocks down" % [sc, s.tier, m.tier, g.tier])
		var kn: Dictionary = RuneTrap.row_of(sc).knock
		t.eq([KnockbackModel.TIER_NAMES[int(s.tier)], KnockbackModel.TIER_NAMES[int(g.tier)]], [kn.tier_small, kn.tier_great], "%s: small and great tiers are the table's" % sc)
		# The knockback depends on the rune at every size, not at medium only: its own direction, and the body does what the
		# tier says (Guy: "שיהיה הדף תלוי בסוג הרונה").
		for r: Dictionary in [s, m, g]:
			t.check(float(r.angle) <= DIR_DEG, "%s size %d: pushed along its dir (%.1f deg off)" % [sc, r.size, r.angle])
			var why := _tier_body(r)
			t.check(why == "", "%s size %d: the body does what its tier says (%s)" % [sc, r.size, why if why != "" else "ok"])
		# Voxels taken grow with the damage: a bigger rune never takes fewer.
		t.check(int(s.lost) <= int(g.lost), "%s: voxels off at small <= at great (%d / %d / %d)" % [sc, s.lost, m.lost, g.lost])
	# Ice's blow is a light stab, surface frost (DESIGN): fewer voxels than earth's heavy blunt heave at every size.
	for size in 3:
		var ic: Dictionary = res["ice%d" % size]
		var ea: Dictionary = res["earth%d" % size]
		if bool(ic.tripped) and bool(ea.tripped):
			t.check(int(ic.lost) > 0 and int(ic.lost) < int(ea.lost), "size %d: ice's frost chips fewer voxels than earth's heave (%d < %d)" % [size, ic.lost, ea.lost])
	# The geyser lifts him at most its params.lift_m (a great one about that much; DESIGN's water row).
	var lift_m := float(RuneTrap.row_of("water").params.lift_m)
	var wg: Dictionary = res["water2"]
	if bool(wg.tripped):
		t.check(float(wg.rise) <= lift_m + 0.05 and float(wg.rise) >= 0.6 * lift_m, "a great geyser lifts him about lift_m (%.2f m, lift_m %.2f)" % [wg.rise, lift_m])
		t.check(float(res["water0"].rise) < float(res["water1"].rise) and float(res["water1"].rise) < float(wg.rise), "the geyser lifts higher with size (%.2f / %.2f / %.2f m)" % [res["water0"].rise, res["water1"].rise, wg.rise])


## The charge (DESIGN rule 7: charge and a perfect cast push more, never less), across sizes x charges for every MVP rune: the
## tier never goes down and the push the body took never drops (PUSH_TOL under it at the soft cap at most) as the charge rises;
## the legs' harm is held (rune.leg_J_max): no leg left under LEG_FUNC_MIN, nothing severed; the blades never past their depth
## rule (no more voxels than at medium x1, BLADES_LOST_K over it at most, no piece over blades.rune_piece_max). The verifier's
## two cases by name: a medium air rune at x2.5 launches him higher than at x1, a great earth rune at x1.5 still throws him.
func _charge_checks(res: Dictionary) -> void:
	print("   charge (power 1 / 1.5 / 2.5), standing on it:")
	for sc in MVP:
		for size in 3:
			var rs := []
			for pw in CHARGES:
				rs.append(res.get("%s%d%s" % [sc, size, _pw(pw)], {}))
			if rs.any(func(r): return not bool((r as Dictionary).get("tripped", false)) or int((r as Dictionary).get("bodies", 0)) == 0):
				t.check(false, "%s size %d: every charge tripped and caught him" % [sc, size])
				continue
			# (the blades' push is the twist its tier gives on the spot: the turn measured at a knockdown is his fall's)
			var key := "twist" if sc == "blades" else "push_mps"
			var tol := 0.0 if sc == "blades" else PUSH_TOL
			print("   %-11s size %d: tier %s / %s / %s, %s %.2f / %.2f / %.2f, rise %.2f / %.2f / %.2f, voxels %d / %d / %d, legs %.2f / %.2f / %.2f" % [sc, size,
				KnockbackModel.TIER_NAMES[int(rs[0].tier)], KnockbackModel.TIER_NAMES[int(rs[1].tier)], KnockbackModel.TIER_NAMES[int(rs[2].tier)], key,
				rs[0][key], rs[1][key], rs[2][key], rs[0].rise, rs[1].rise, rs[2].rise, rs[0].lost, rs[1].lost, rs[2].lost, rs[0].leg_func, rs[1].leg_func, rs[2].leg_func])
			for i in range(1, rs.size()):
				t.check(int(rs[i].tier) >= int(rs[i - 1].tier), "%s size %d: x%s keeps its tier or more (%s after %s at x%s)" % [sc, size, CHARGES[i],
					KnockbackModel.TIER_NAMES[int(rs[i].tier)], KnockbackModel.TIER_NAMES[int(rs[i - 1].tier)], CHARGES[i - 1]])
				t.check(float(rs[i][key]) >= float(rs[i - 1][key]) - tol, "%s size %d: x%s pushes no less (%s %.2f after %.2f)" % [sc, size, CHARGES[i], key, rs[i][key], rs[i - 1][key]])
			var cracks := size >= int((RuneTrap.row_of(sc).get("vox", {}) as Dictionary).get("crack_size", 99))   # (a great earth rune may crack a shin)
			for r: Dictionary in rs:
				t.check((cracks or float(r.leg_func) >= LEG_FUNC_MIN) and not bool(r.severed), "%s size %d x%s: the legs chipped, never %s (leg function %.2f)" % [sc, size, r.power, "cut off" if cracks else "crippled or cut off", r.leg_func])
	var m1: Dictionary = res.get("blades1", {})
	for size in 3:
		for pw in CHARGES:
			var b: Dictionary = res.get("blades%d%s" % [size, _pw(pw)], {})
			if b.is_empty() or m1.is_empty() or not bool(b.get("tripped", false)) or int(b.get("bodies", 0)) == 0:
				continue
			t.check(int(b.lost) <= int(ceil(float(m1.lost) * BLADES_LOST_K)) and int(b.chunk_vox) <= Tuning.i("blades.rune_piece_max"), "blades size %d x%s: depth up to medium (%d voxels against %d at medium x1, largest piece %d <= %d)" % [size, pw, b.lost, m1.lost, b.chunk_vox, Tuning.i("blades.rune_piece_max")])
	var a1: Dictionary = res.get("air11", {})
	var a3: Dictionary = res.get("air12.5", {})
	if not a1.is_empty() and not a3.is_empty() and a1.has("rise") and a3.has("rise"):
		t.check(float(a3.rise) > float(a1.rise) and int(a3.tier) >= int(a1.tier), "a medium air rune at x2.5 launches him higher than at x1 (%.2f > %.2f m, %s)" % [a3.rise, a1.rise, KnockbackModel.TIER_NAMES[int(a3.tier)]])
	var e15: Dictionary = res.get("earth21.5", {})
	if e15.has("tier"):
		t.eq(KnockbackModel.TIER_NAMES[int(e15.tier)], "fly", "a great earth rune at x1.5 (chaos's power) still throws him")


static func _pw(p: float) -> String:
	return str(snappedf(p, 0.1))


## A Ward raised and aimed down (DESIGN rule 8): half the push (defense.ward_push) and what it leaves half as long
## (rune.ward_status_k); with no Ward the full rune. Earth (a push) and ice (a hold) side by side with plain ones.
func test_ward_aimed_down_halves_it() -> void:
	if _skip("test_ward_aimed_down_halves_it"):
		return
	var rs := await _round([{"school": "earth", "size": 1}, {"school": "earth", "size": 1, "ward": true}, {"school": "ice", "size": 1}, {"school": "ice", "size": 1, "ward": true}])
	await _done()
	for r: Dictionary in rs:
		print("   %s%s" % [_line(r), " (Ward down)" if r.ward else ""])
	var ep := RuneTrap.push_of("earth", 1, 1.0)
	t.check(bool(rs[1].ward) and not bool(rs[0].ward), "the Ward aimed down is seen (rune_ward_k)")
	t.check(float(rs[1].push_mps) < 0.75 * float(rs[0].push_mps), "earth through the Ward: %.2f m/s against %.2f" % [rs[1].push_mps, rs[0].push_mps])
	t.check(is_equal_approx(Knockback.rune_ward_k(null, 50.0), Tuning.f("defense.ward_push")) and Knockback.rune_ward_k(null, 30.0) == 1.0, "only pitched at least rune.ward_pitch_deg down")
	t.check(int(rs[1].tier) < int(rs[0].tier), "a tier lower (%s vs %s; %.0f N s halved)" % [rs[1].tier, rs[0].tier, ep])
	t.check(absf(float(rs[3].hold) - 0.5 * float(rs[2].hold)) <= 0.02, "ice's root half as long under the Ward (%.2f vs %.2f s)" % [rs[3].hold, rs[2].hold])
	for r: Dictionary in rs:
		t.check(float(r.angle) <= DIR_DEG, "%s%s: pushed along its dir (%.1f deg off)" % [r.school, " under the Ward" if r.ward else "", r.angle])


## The caster walks over his own rune: it waits (DESIGN rule 2); a foe after him trips it.
func test_never_trips_for_its_caster() -> void:
	if _skip("test_never_trips_for_its_caster"):
		return
	_stage = _make_stage()
	var me := Wizard.spawn(_stage, Vector3(0, 0, START_Z), Vector3(0, 0, 10), Color(0.3, 0.3, 0.5), 0, "fire", "Caster", "adept")
	var foe := Wizard.spawn(_stage, Vector3(0, 0, -7.0), Vector3(0, 0, 10), Color(0.5, 0.25, 0.2), 1, "ice", "Foe", "adept")
	await _steps(120)
	var tr := RuneTrap.carve(_stage, "earth", Vector3(0, 0, 0), 1, 1.0, me.f, Vector3(0, 0, 1))
	tr.keep = true
	me.move_world = Vector3(0, 0, WALK)
	var crossed := false
	for i in 600:
		await get_tree().physics_frame
		for p: Vector3 in RuneTrap.feet_of(me.f):
			if Vector2(p.x, p.z).length() < 0.3:
				crossed = true
	me.move_world = Vector3.ZERO
	t.check(crossed, "the caster walked over the middle of his own glyph")
	t.eq(tr.state, "wait", "it still waits under its caster")
	foe.move_world = Vector3(0, 0, WALK * 1.5)
	var by := {}
	tr.tripped.connect(func(_t, f): by["f"] = f)   # (a lambda captures by value: write into a dictionary)
	for i in 900:
		await get_tree().physics_frame
		if by.has("f"):
			break
	foe.move_world = Vector3.ZERO
	if OS.get_environment("RUNES_DEBUG") != "":
		print("   caster at %s, foe at %s (%s), rune %s age %.1f" % [me.f.torso.global_position, foe.f.torso.global_position, foe.f.state, tr.state, tr.age])
	t.check(by.get("f") == foe.f, "the foe after him trips it")
	await _done()


## The same runes twice, each in a fresh world: the same tiers, holds and statuses, and the same pushes and rises to within
## 0.1 m/s and 3 cm (two scenes built one after another in one process do not stand their bodies bit-equal: the harm and
## push differ by hundredths, as tests/test_ordan_spell_hits.gd notes; within one scene the order is fixed).
func test_deterministic() -> void:
	if _skip("test_deterministic"):
		return
	var runs := []
	for k in 2:
		# As in runner.gd, keep the previous scenario alive during the swap.
		var previous_world := get_tree().root.world_3d
		get_tree().root.world_3d = World3D.new()
		previous_world = null
		seed(77)
		var specs := []
		for sc in MVP:
			specs.append({"school": sc, "size": 1})
		runs.append(await _round(specs))
		await _done()
	for i in MVP.size():
		var a: Dictionary = runs[0][i]
		var b: Dictionary = runs[1][i]
		print("   %s: push %.2f / %.2f m/s, rise %.2f / %.2f m, tier %s / %s, hold %.2f / %.2f s" % [MVP[i], a.get("push_mps", -1.0), b.get("push_mps", -1.0),
			a.get("rise", -1.0), b.get("rise", -1.0), a.get("tier", -1), b.get("tier", -1), a.get("hold", -1.0), b.get("hold", -1.0)])
		t.check(bool(a.tripped) and bool(b.tripped), "%s: tripped both times" % MVP[i])
		if not (bool(a.tripped) and bool(b.tripped)):
			continue
		t.check(int(a.tier) == int(b.tier) and a.statuses == b.statuses and absf(float(a.hold) - float(b.hold)) <= 0.01, "%s: the same tier, statuses and hold" % MVP[i])
		t.check(absf(float(a.push_mps) - float(b.push_mps)) <= 0.1 and absf(float(a.rise) - float(b.rise)) <= 0.03, "%s: the same push and rise (%.2f/%.2f m/s, %.2f/%.2f m)" % [MVP[i], a.push_mps, b.push_mps, a.rise, b.rise])


## DESIGN rule 4: a dash or a leap started inside the warning beat lets the burst through him, and the rune ends empty. Here
## the stepper is moved 3 m out of the circle on the trip (a dash), beside a plain lane.
func test_a_dodge_in_the_warning_beat_lets_it_through() -> void:
	if _skip("test_a_dodge_in_the_warning_beat_lets_it_through"):
		return
	var rs := await _round([{"school": "earth", "size": 1, "dodge": true}, {"school": "air", "size": 1, "dodge": true}, {"school": "earth", "size": 1}])
	await _done()
	for r: Dictionary in rs:
		print("   " + _line(r))
	for i in 2:
		t.check(bool(rs[i].tripped) and bool(rs[i].empty) and int(rs[i].bodies) == 0, "%s: he dashed out in the warning beat, the burst caught nobody" % rs[i].school)
	t.check(int(rs[2].bodies) == 1 and int(rs[2].lost) > 0, "the plain lane beside it is caught (%d bodies, %d voxels)" % [rs[2].bodies, rs[2].get("lost", 0)])


## Ice (DESIGN "פגיעה ביריב שנעוץ בקרח"): an outside knockdown or more tears the root (params.tear_free_tier) and lands one tier
## lower (params.tear_tier_drop: the ice ate part of it); the crown shatters with no push of its own (the stored push is lost).
## The same push on a free man lands its full tier. A plain lane beside it is held its 1.5 s and then pushed by the crown.
func test_a_torn_root_lands_a_tier_lower() -> void:
	if _skip("test_a_torn_root_lands_a_tier_lower"):
		return
	var rs := await _round([{"school": "ice", "size": 1, "tear_at": 0.5}, {"school": "ice", "size": 1}])
	await _done()
	for r: Dictionary in rs:
		print("   %s  [released: %s after %.2f s, its push %.2f m/s; outside push %s]" % [_line(r), r.get("why", "-"), r.get("hold", -1.0), r.get("release_dv", -1.0), r.get("tear_push", {}).get("tier", "-")])
	var free_tier := KnockbackModel.tier_for(TEAR_DV, Tuning.f("knockback.tier_ref_k"), false, true)
	var drop := int(RuneTrap.row_of("ice").params.tear_tier_drop)
	t.check(free_tier >= int(RuneTrap.row_of("ice").params.tear_free_tier), "the outside push is a knockdown or more on a free man (%s)" % KnockbackModel.TIER_NAMES[free_tier])
	t.eq(String(rs[0].get("why", "")), "torn", "an outside knockdown tears the root")
	t.check(float(rs[0].hold) < 1.0, "torn early (%.2f s)" % rs[0].hold)
	var tp: Dictionary = rs[0].get("tear_push", {})
	t.eq(int(tp.get("tier", -1)), free_tier - drop, "torn free a tier lower than the same push on a free man (%s, free: %s)" % [KnockbackModel.TIER_NAMES[maxi(0, int(tp.get("tier", 0)))], KnockbackModel.TIER_NAMES[free_tier]])
	t.check(float(tp.get("dv", 99.0)) < float(Tuning.arr("knockback.tier_dv")[free_tier - drop]), "its speed held under that tier's top (%.2f m/s)" % float(tp.get("dv", -1.0)))
	t.check(float(rs[0].get("release_dv", -1.0)) == 0.0, "the crown's stored push is lost when torn (%.2f m/s)" % float(rs[0].get("release_dv", -1.0)))
	t.check(free_tier - drop >= KnockbackModel.DOWN or not bool(rs[0].down_after), "a stagger after the tear leaves him on his feet")
	t.check(float(rs[1].get("release_dv", 0.0)) > 0.0 and String(rs[1].get("why", "")) == "time", "held its time, the crown shatters out with its push (%.2f m/s)" % float(rs[1].get("release_dv", 0.0)))


## DESIGN rule 13, the ledge rule: a glyph aimed 2 m from a 2 m drop is carved back along the line to its caster until no edge
## is within rune.ledge_clear_m; a great air rune (the furthest throw) then launches its stepper at the edge, and the lip
## (rune.ledge_lip_m) stops his trunk on the floor side.
func test_no_rune_throws_anyone_off_the_map() -> void:
	if _skip("test_no_rune_throws_anyone_off_the_map"):
		return
	_stage = Node3D.new()
	_stage.name = "LedgeStage"
	add_child(_stage)
	Breakable.quiet = true
	Wizard.stage(_stage, true)
	Matter.attach(_stage)
	HitQueue.attach(_stage)
	Knockback.attach(_stage)
	var edge := 3.0
	for spec in [[Vector3(-30.0 + edge * 0.5, -0.5, 0.0), Vector3(60.0 + edge, 1.0, 30.0)], [Vector3(edge + 15.0, -2.5, 0.0), Vector3(30.0, 1.0, 30.0)]]:
		var fl := StaticBody3D.new()
		fl.collision_layer = VoxelPart.LAYER_WORLD
		fl.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = spec[1]
		cs.shape = bs
		fl.add_child(cs)
		_stage.add_child(fl)
		fl.position = spec[0]
	var caster := Wizard.spawn(_stage, Vector3(-12, 0, 0), Vector3(10, 0, 0), Color(0.3, 0.3, 0.5), 0, "fire", "Caster", "adept")
	await _steps(30)
	var tr := RuneTrap.carve(_stage, "air", Vector3(edge - 2.0, 0, 0), 2, 1.0, caster.f, Vector3(1, 0, 0))
	tr.keep = true
	var gx := tr.global_position.x
	t.check(gx <= edge - Tuning.f("rune.ledge_clear_m") + 0.01 and absf(tr.global_position.z) < 0.01, "carved back along the line to the caster: %.2f m from the edge (aimed 2 m from it)" % (edge - gx))
	# (he comes onto it from the edge's side, walking back toward the caster: the gust throws him out from its centre, at the edge)
	var w := Wizard.spawn(_stage, Vector3(gx + 2.4, 0, 0), Vector3(gx - 10.0, 0, 0), Color(0.5, 0.25, 0.2), 1, "ice", "Dummy", "adept")
	await _steps(90)
	w.move_world = Vector3(-WALK, 0, 0)
	var max_x := -INF
	var min_y := INF
	for i in 900:
		await get_tree().physics_frame
		if tr.state != "wait":
			w.move_world = Vector3.ZERO
		max_x = maxf(max_x, w.f.torso.global_position.x)
		min_y = minf(min_y, w.f.torso.global_position.y)
	var bodies: Array = tr.record.get("bodies", [])
	print("   great air rune carved %.2f m back, stepper's trunk reached x %.2f (edge %.1f), lowest %.2f m, lip stops %d" % [float(tr.record.get("ledge_back_m", 0.0)), max_x, edge, min_y, int(tr.record.get("lip_stops", 0))])
	t.check(bodies.size() == 1 and int((bodies[0] as Dictionary).tier) == KnockbackModel.FLY, "the great air rune launched him")
	t.check(max_x < edge and min_y > -0.5, "his trunk never crossed the ledge (x %.2f < %.1f, lowest %.2f m)" % [max_x, edge, min_y])
	t.check(int(tr.record.get("lip_stops", 0)) > 0, "the lip stopped him (without it the throw carries past the edge)")
	await _done()


## What stays on the floor: water's puddle (slick: his grip x puddle_friction while a foot is in it; it keeps soaking him, wet
## on his shins; gone after puddle_s) and earth's crown of standing spikes (Breakables, cover; none inside a body, none across
## the heave's way; standing for spikes_stand's time, then crumbling). Spikes_stand is the floor's, never on him.
func test_the_puddle_and_the_spikes_stay_on_the_floor() -> void:
	if _skip("test_the_puddle_and_the_spikes_stay_on_the_floor"):
		return
	var rs := await _round([{"school": "water", "size": 1, "stand": true}, {"school": "earth", "size": 1}])
	t.check(int(rs[0].bodies) == 1 and int(rs[1].bodies) == 1, "both caught")
	var water: RuneTrap = null
	var earth: RuneTrap = null
	for tr in _stage.get_children().filter(func(n): return n is RuneTrap):
		if (tr as RuneTrap).school == "water":
			water = tr
		elif (tr as RuneTrap).school == "earth":
			earth = tr
	var spikes := Breakable.all.filter(func(b): return is_instance_valid(b) and String((b as Breakable).name).begins_with("RuneSpike") and not (b as Breakable).broken)
	print("   earth: %d spikes standing (params.spikes %d), water puddle %s" % [spikes.size(), int(RuneTrap.row_of("earth").params.spikes), water._puddle])
	t.check(spikes.size() >= 2 and spikes.size() <= int(RuneTrap.row_of("earth").params.spikes), "earth leaves a few standing spikes (%d, at most %d)" % [spikes.size(), int(RuneTrap.row_of("earth").params.spikes)])
	# (fix round 8, the critic: towers 2-3 m out: every spike stands at the glyph, never past its rim plus spike_out_m)
	var far := 0.0
	for b in spikes:
		far = maxf(far, Vector2((b as Breakable).global_position.x - earth.global_position.x, (b as Breakable).global_position.z - earth.global_position.z).length())
	t.check(far <= earth.R + float(RuneTrap.row_of("earth").params.spike_out_m) + 0.01, "the spikes stand at the glyph (furthest %.2f m from its centre, its rim %.2f m)" % [far, earth.R])
	t.check(not RuneTrap.has_status((water.record.bodies[0] as Dictionary).f, "spikes_stand") and not RuneTrap.has_status((earth.record.bodies[0] as Dictionary).f, "spikes_stand"), "the spikes are the floor's, never a status on him")
	# The water lane's man lies in the puddle (a knockdown, a short drop): his feet slip and he keeps soaking.
	var wf: Fighter = (water.record.bodies[0] as Dictionary).f
	var slick := water.in_puddle(wf)
	var accel := float(wf.mods.get("accel", 1.0))
	var wet := 0.0
	for sh in RuneTrap.shins_of(wf):
		wet = maxf(wet, float(Matter.current.read(sh).wet))
	print("   water: in the puddle %s, grip x%.2f, shins wet %.2f, soaked %.1f s left" % [slick, accel, wet, float(RuneTrap.statuses(wf).get("soaked", 0.0))])
	t.check(slick and absf(accel - float(RuneTrap.row_of("water").params.puddle_friction)) < 0.001, "his feet slip in the puddle (grip x%.2f)" % accel)
	t.check(wet >= Tuning.f("matter.douse_wet"), "soaked: Matter's wet on his shins (%.2f)" % wet)
	# After puddle_s and spikes_stand's time the floor is clear and his grip is his own again.
	var wait_s := maxf(float(RuneTrap.row_of("water").params.puddle_s), 5.0) + 0.5
	await _steps(int(wait_s * 120.0))
	var left := Breakable.all.filter(func(b): return is_instance_valid(b) and String((b as Breakable).name).begins_with("RuneSpike") and not (b as Breakable).broken)
	t.check(not water.in_puddle(wf) and absf(float(wf.mods.get("accel", 1.0)) - 1.0) < 0.001, "the puddle dries: his grip is his own (x%.2f)" % float(wf.mods.get("accel", 1.0)))
	t.check(left.is_empty(), "the spikes crumble after their time (%d left)" % left.size())
	await _done()


## DESIGN rule 3 and rule 10: the burst catches the caster's side too, at rune.ally_k of its harm, and every hit takes voxels:
## an ally standing with a foot in the circle loses voxels, fewer than the foe who stepped on it (a medium earth rune).
func test_an_ally_in_the_circle_takes_voxels_too() -> void:
	if _skip("test_an_ally_in_the_circle_takes_voxels_too"):
		return
	_stage = _make_stage()
	var me := Wizard.spawn(_stage, Vector3(0, 0, -10), Vector3(0, 0, 10), Color(0.3, 0.3, 0.5), 0, "earth", "Caster", "adept")
	var ally := Wizard.spawn(_stage, Vector3(1.6, 0, 0.0), Vector3(1.6, 0, 10), Color(0.3, 0.3, 0.5), 1, "fire", "Ally", "adept")
	var foe := Wizard.spawn(_stage, Vector3(-0.4, 0, START_Z), Vector3(-0.4, 0, 10), Color(0.5, 0.25, 0.2), 2, "ice", "Foe", "adept")
	me.f.team = 1
	ally.f.team = 1
	foe.f.team = 2
	await _steps(120)
	var R := RuneTrap.radius_of("earth", 1)
	# (the glyph under the ally's left foot only, its centre R - 0.15 m to his left; he stands still on it)
	var feet := RuneTrap.feet_of(ally.f)
	var inner: Vector3 = feet[0] if (feet[0] as Vector3).x < (feet[1] as Vector3).x else feet[1]
	var c := Vector3(inner.x - R + 0.15, 0.0, inner.z)
	var tr := RuneTrap.carve(_stage, "earth", c, 1, 1.0, me.f, Vector3(0, 0, 1))
	tr.keep = true
	var lost0 := {"ally": _legs_alive(ally.f), "foe": _legs_alive(foe.f)}
	await _steps(30)
	t.eq(tr.state, "wait", "the ally's foot in the circle does not trip it (rule 2)")
	foe.move_world = Vector3(0, 0, WALK)
	for i in 900:
		await get_tree().physics_frame
		if tr.state != "wait":
			foe.move_world = Vector3.ZERO
		if tr.state == "after" and tr._pending.is_empty() and i > 400:
			break
	var bodies: Array = tr.record.get("bodies", [])
	var rec_ally := {}
	for b: Dictionary in bodies:
		if b.f == ally.f:
			rec_ally = b
	var la := int(lost0.ally) - _legs_alive(ally.f)
	var lf := int(lost0.foe) - _legs_alive(foe.f)
	print("   earth/1: %d bodies; ally caught %s (blows %d): %d leg voxels off; foe %d" % [bodies.size(), not rec_ally.is_empty(), int(rec_ally.get("blows", 0)), la, lf])
	t.check(bodies.size() == 2 and bool(rec_ally.get("ally", false)), "the burst catches the foe and the ally standing in it")
	t.check(la > 0, "the ally loses voxels too (%d): every hit takes voxels" % la)
	t.check(la < lf, "fewer than the foe (%d < %d): rune.ally_k of the harm" % [la, lf])
	t.check(not ally.f.parts.any(func(q): return is_instance_valid(q) and (q as VoxelPart).severed), "nothing severed off the ally")
	await _done()


## Blades: the ring turns him toward the cut leg (DESIGN's blades row: "אל הרגל החתוכה"): a foe with only his left foot in the
## ring turns toward his left, one with only his right foot toward his right.
func test_the_blades_turn_him_toward_the_cut_leg() -> void:
	if _skip("test_the_blades_turn_him_toward_the_cut_leg"):
		return
	_stage = _make_stage()
	var caster := Wizard.spawn(_stage, Vector3(0, 0, -12), Vector3(0, 0, 10), Color(0.3, 0.3, 0.5), 0, "fire", "Caster", "adept")
	var ws := []
	for i in 2:
		ws.append(Wizard.spawn(_stage, Vector3(-4.0 + 8.0 * float(i), 0, 0), Vector3(-4.0 + 8.0 * float(i), 0, 10), Color(0.5, 0.25, 0.2), i + 1, "ice", "Dummy%d" % i, "adept"))
	await _steps(120)
	var R := RuneTrap.radius_of("blades", 1)
	var traps := []
	var yaw0 := []
	for i in 2:
		var f: Fighter = (ws[i] as Wizard).f
		var side := "L" if i == 0 else "R"
		var sh: VoxelPart = f.by_name.get("shin" + side)
		var foot: Vector3 = sh.global_transform * Vector3(0.0, -sh.half_ext.y, 0.0)
		var out := Vector3(foot.x - f.torso.global_position.x, 0.0, foot.z - f.torso.global_position.z).normalized()
		# (the ring's centre out past this foot, R - 0.12 m from it: only this foot is in the ring)
		var tr := RuneTrap.carve(_stage, "blades", Vector3(foot.x, 0.0, foot.z) + out * (R - 0.12), 1, 1.0, caster.f, Vector3(0, 0, 1))
		tr.keep = true
		traps.append(tr)
		yaw0.append(_yaw(f))
	var peak := [0.0, 0.0]
	for k in 240:
		await get_tree().physics_frame
		for i in 2:
			var d := wrapf(_yaw((ws[i] as Wizard).f) - float(yaw0[i]), -PI, PI)
			if absf(d) > absf(float(peak[i])):
				peak[i] = d
	for i in 2:
		var f: Fighter = (ws[i] as Wizard).f
		var tr: RuneTrap = traps[i]
		var side := "L" if i == 0 else "R"
		var sh: VoxelPart = f.by_name.get("shin" + side)
		var to_leg := Vector3(sh.global_position.x - f.torso.global_position.x, 0.0, sh.global_position.z - f.torso.global_position.z)
		# (turning by +a swings the heading toward (cos yaw, 0, -sin yaw): the leg's side tells which way is toward it)
		var toward := signf(to_leg.dot(Vector3(cos(float(yaw0[i])), 0.0, -sin(float(yaw0[i])))))
		print("   blades, only the %s foot in the ring: cut leg %s, turned %.0f deg (toward the leg is %s), twist %.0f deg" % [side, tr.record.get("twist_leg", "-"),
			rad_to_deg(float(peak[i])), "+" if toward > 0.0 else "-", float(tr.record.get("twist_deg", 0.0))])
		t.eq(String(tr.record.get("twist_leg", "")), "shin" + side, "the %s shin is the cut leg" % side)
		t.check(signf(float(peak[i])) == toward and absf(rad_to_deg(float(peak[i]))) >= 15.0, "%s foot caught: he turns toward that leg (%.0f deg)" % [side, rad_to_deg(float(peak[i]))])
	await _done()


## DESIGN rules 9 and 14: telekinesis's hang takes his step, dodge, turn and drawing: hung, the wizard cannot begin a stroke
## (CasterInput.can_begin, begin) and his facing is held however the camera turns; once the hang is over he draws again.
func test_hung_he_cannot_draw_or_turn() -> void:
	if _skip("test_hung_he_cannot_draw_or_turn"):
		return
	_stage = _make_stage()
	var caster := Wizard.spawn(_stage, Vector3(0, 0, -12), Vector3(0, 0, 10), Color(0.3, 0.3, 0.5), 0, "fire", "Caster", "adept")
	var w := Wizard.spawn(_stage, Vector3(0, 0, 0), Vector3(0, 0, 10), Color(0.5, 0.25, 0.2), 1, "ice", "Foe", "adept")
	var cam := MagisterCam.attach(w, true)
	var ci := CasterInput.attach(w, cam)
	ci.capture_mouse = false
	ci.frame_clock = true
	await _steps(120)
	var h := ci.wand_hand()
	t.check(ci.can_begin(h), "free, he may begin a stroke")
	var feet := RuneTrap.feet_of(w.f)
	var tr := RuneTrap.carve(_stage, "telekinesis", Vector3((feet[0] as Vector3).x, 0.0, (feet[0] as Vector3).z), 1, 1.0, caster.f, Vector3(0, 0, 1))
	tr.keep = true
	var seen_hung := false
	var began := false
	var yaw_h := NAN
	var yaw_drift := 0.0
	for i in 300:
		await get_tree().physics_frame
		if RuneTrap.takes(w.f).has("draw"):
			seen_hung = true
			if ci.can_begin(h):
				began = true
			ci.begin(h)
			if ci.drawing:
				began = true
				ci.cancel()
			cam.yaw += 0.05   # (the player swings the camera round: he would turn to face it)
			if is_nan(yaw_h):
				yaw_h = w.face_yaw
			yaw_drift = maxf(yaw_drift, absf(wrapf(w.face_yaw - yaw_h, -PI, PI)))
		elif seen_hung:
			break
	print("   hung: seen %s, a stroke began %s, his facing moved %.1f deg while the camera turned" % [seen_hung, began, rad_to_deg(yaw_drift)])
	t.check(seen_hung, "the telekinesis rune hung him (takes %s)" % [RuneTrap.data().statuses.hung.takes])
	t.check(not began, "hung, no stroke begins (can_begin false, begin refused)")
	t.check(yaw_drift < 0.01, "hung, his facing is held (%.2f deg)" % rad_to_deg(yaw_drift))
	await _steps(30)
	t.check(ci.can_begin(h), "the hang over, he may draw again")
	ci.queue_free()
	await _done()


## DESIGN rule 2 (everything breaks): a heavy blow that craters the floor under a waiting glyph breaks it: the rune goes out
## without bursting and a later step does not trip it. A light blow on the same floor leaves it waiting.
func test_a_crater_through_the_glyph_puts_it_out() -> void:
	if _skip("test_a_crater_through_the_glyph_puts_it_out"):
		return
	_stage = _make_stage()
	var caster := Wizard.spawn(_stage, Vector3(0, 0, -12), Vector3(0, 0, 10), Color(0.3, 0.3, 0.5), 0, "fire", "Caster", "adept")
	var w := Wizard.spawn(_stage, Vector3(0, 0, START_Z), Vector3(0, 0, 10), Color(0.5, 0.25, 0.2), 1, "ice", "Foe", "adept")
	await _steps(60)
	var tr := RuneTrap.carve(_stage, "earth", Vector3(0, 0, 0), 1, 1.0, caster.f, Vector3(0, 0, 1))
	tr.keep = true
	# (a floor slab under the glyph, a Breakable as the academy's floor tiles are: struck by a blow, it calls RuneTrap.floor_struck)
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.0, 0.1, 1.0)
	var slab := Breakable.make(_stage, "floor_tile", "stone", Vector3(0.6, -0.05, 0.3), 0.0, bs, Vector3.ZERO, [], {}, false)
	var light := Tuning.f("rune.glyph_break_J") * 0.5
	slab.struck(Vector3(0.5, 0.0, 0.2), light, Vector3.DOWN)
	await _steps(2)
	t.eq(tr.state, "wait", "a light blow (%.0f N s) leaves the glyph waiting" % light)
	slab.struck(Vector3(0.5, 0.0, 0.2), Tuning.f("rune.glyph_break_J") + 1.0, Vector3.DOWN)
	await _steps(2)
	print("   a %.0f N s blow on the floor in the circle: rune %s (%s)" % [Tuning.f("rune.glyph_break_J") + 1.0, tr.state, tr.record.get("put_out", "-")])
	t.eq(tr.state, "expired", "a heavy blow on the floor in its circle breaks the glyph")
	t.eq(String(tr.record.get("put_out", "")), "crater", "put out by the crater")
	t.check(not RuneTrap.waiting.has(tr), "no longer waiting")
	var tripped := {}
	tr.tripped.connect(func(_t, f): tripped["f"] = f)
	w.move_world = Vector3(0, 0, WALK)
	var crossed := false
	for i in 600:
		await get_tree().physics_frame
		for p: Vector3 in RuneTrap.feet_of(w.f):
			if Vector2(p.x, p.z).length() < 0.4:
				crossed = true
	w.move_world = Vector3.ZERO
	t.check(crossed and not tripped.has("f") and tr.record.get("bodies", []).is_empty(), "a later step over it trips nothing (crossed %s)" % crossed)
	await _done()


## With no Knockback in the scene the runes keep their own clock: it moves once a physics frame however many runes are alive,
## and a new stage clears what they left (RuneTrap.reset).
func test_the_status_clock_runs_once_a_frame() -> void:
	if _skip("test_the_status_clock_runs_once_a_frame"):
		return
	var s := Node3D.new()
	add_child(s)
	RuneTrap.reset()
	var traps := []
	for i in 3:
		var tr := RuneTrap.carve(s, "fire", Vector3(float(i) * 6.0, 0, 0), 1, 1.0, null, Vector3(0, 0, 1))
		tr.foes_fn = func() -> Array: return []
		traps.append(tr)
	var c0 := RuneTrap.clock()
	await _steps(120)
	var ran := RuneTrap.clock() - c0
	print("   3 runes alive, no Knockback: the clock ran %.3f s in 120 steps" % ran)
	t.check(absf(ran - 1.0) < 0.02, "the clock runs at one second a second with 3 runes alive (%.3f)" % ran)
	RuneTrap._status[12345] = {"rooted": 99.0}
	RuneTrap._cc_until[12345] = 99.0
	RuneTrap.reset()
	t.check(RuneTrap._status.is_empty() and RuneTrap._cc_until.is_empty(), "a new stage clears the statuses and the control immunity")
	s.queue_free()
	await _steps(2)


## In duels without UniquePairs, the Ice + Blades mixture can turn a great
## hit on a frozen shin into a severing cut. A rune must keep only the cut.
func test_a_mixed_rune_cannot_sever_a_frozen_shin() -> void:
	if _skip("test_a_mixed_rune_cannot_sever_a_frozen_shin"):
		return
	_stage = _make_stage()
	var foe := Wizard.spawn(_stage, Vector3.ZERO, Vector3.BACK, Color.BLUE, 1, "ice", "Foe", "adept")
	await _steps(4)
	var tr := RuneTrap.carve(_stage, "ice", Vector3.ZERO, 2)
	tr.foes_fn = func() -> Array: return []
	var mix := preload("res://scripts/spells/spell_mix.gd").new()
	mix.spec = SpellSpec.new()
	mix.spec.subject = "ice"
	mix.spec.payload = "blades"
	mix.spec.form = "rune"
	mix.spec.size_class = tr.size
	mix.kind = "glass_cut"
	tr.set_meta("mixed_cast", mix)
	for shin: VoxelPart in RuneTrap.shins_of(foe.f):
		shin.frozen_until = VoxelPart.clock() + 5.0
	var landed := []
	HitQueue.current.landed.connect(func(ev: HitEvent, f: Fighter, _part: VoxelPart, res: Dictionary):
		if f == foe.f and ev.spell_name == "rune":
			landed.append(ev)
			t.check((res.get("severed", []) as Array).is_empty(), "the shin stayed on"))
	var blows := tr._blows(foe.f, 1.0)
	await _steps(4)
	t.check(blows > 0, "the rune struck at least one frozen shin")
	t.eq(landed.size(), blows, "each mixed blow reached the hit queue and landed")
	for ev: HitEvent in landed:
		t.eq(ev.kind, "cut", "the blade payload still cuts")
		t.check(not ev.can_sever, "the glass cut cannot override a rune's sever guard")
	mix.free()
	await _done()
