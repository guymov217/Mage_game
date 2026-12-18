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
	bs.size = Vector3(120, 1, 60)
	cs.shape = bs
	cs.position = Vector3(0, -0.5, 0)
	fl.add_child(cs)
	s.add_child(fl)
	return s


func _done() -> void:
	Knockback.rune_ward_check = Callable()
	RuneTrap.waiting.clear()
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
		L["m"] = {"burst_tick": -1, "release_tick": -1, "com": [], "vcom": [], "shinv": [], "yaw": [], "down": false, "legs0": _legs_alive(L.f)}
		var Lr: Dictionary = L
		tr.burst.connect(func(_t, _i): Lr.m.burst_tick = (Lr.m.com as Array).size())
		tr.released.connect(func(_t, _f, _i): Lr.m.release_tick = (Lr.m.com as Array).size())
		if not bool(sp.get("stand", false)):
			(L.w as Wizard).move_world = Vector3(0, 0, WALK)
	var ticks := 0
	var limit := int((4.0 + AFTER_S + 2.0) * 120.0)
	while ticks < limit:
		await get_tree().physics_frame
		ticks += 1
		var all_done := true
		for L: Dictionary in lanes:
			var f: Fighter = L.f
			var tr: RuneTrap = L.trap
			if tr.state != "wait":
				(L.w as Wizard).move_world = Vector3.ZERO
			var m: Dictionary = L.m
			(m.com as Array).append(_com(f))
			(m.vcom as Array).append(_vcom(f, f.parts))
			(m.shinv as Array).append(_vcom(f, RuneTrap.shins_of(f)))
			(m.yaw as Array).append(_yaw(f))
			if OS.get_environment("RUNES_DEBUG") != "" and tr.school == "telekinesis" and int(m.burst_tick) >= 0 and (m.com as Array).size() % 12 == 0:
				print("   TK t%d torso %.3f com %.3f shins %s state %s" % [(m.com as Array).size() - int(m.burst_tick), f.torso.global_position.y, _com(f).y, RuneTrap.feet_of(f), f.state])
			if int(m.burst_tick) >= 0 and f.state == "down" and not bool(m.down):
				m.down = true
				m["down_s"] = float((m.com as Array).size() - int(m.burst_tick)) / 120.0
				if OS.get_environment("RUNES_DEBUG") != "":
					print("   DOWN %s: %s" % [tr.school, f.fall_stack])
			var end_tick := int(m.burst_tick)
			if int(m.release_tick) >= 0:
				end_tick = int(m.release_tick)
			if end_tick < 0 or (m.com as Array).size() - end_tick < int(AFTER_S * 120.0) or (tr.state == "hold") or (String(tr.spec.get("when", "")) == "release" and int(m.release_tick) < 0):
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
	var r := {"school": tr.school, "size": tr.size, "tripped": b >= 0}
	if b < 1:
		return r
	var rel := int(m.release_tick)
	var p0 := b - 1 if rel < 0 else rel - 1   # (the tick before the push)
	var vs: Array = m.shinv if tr.school == "blades" else m.vcom
	var dv := _push_dv(vs, p0, float((tr.row.knock as Dictionary).get("push_s", 0.0)) if rel < 0 else 0.0, _vertical(tr.spec))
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
	r.down_s = snappedf(float(m.get("down_s", -1.0)), 0.01)
	var body: Dictionary = (tr.record.get("bodies", [{}]) as Array)[0]
	r.statuses = body.get("statuses", [])
	r.ward = bool(body.get("ward", false))
	r.tier = int(body.get("tier", -1))
	r.hold = 0.0
	var rels: Array = tr.record.get("releases", [])
	if not rels.is_empty():
		r.hold = snappedf(float(rels[0].t), 0.01)
		var pl: Dictionary = rels[0].plan
		if pl.has("tier"):
			r.tier = int(pl.tier)
	r.lost = int(m.legs0) - _legs_alive(f)
	r.severed = f.parts.any(func(q): return is_instance_valid(q) and (q as VoxelPart).severed)
	# The expected direction: the rune's way, resolved for where he stood at the burst.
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


## The push the body took from tick `p0`: over 3 ticks for one impulse; for a push spread over `push_s` (fire's pillar, water's
## jet, both straight up) the change of velocity at the tick inside the spread (+ 6 ticks) where it is largest along `along`
## (the column's way), since a 3-tick window catches only its first sliver.
static func _push_dv(vs: Array, p0: int, push_s: float, along := Vector3.ZERO) -> Vector3:
	if push_s <= 0.0:
		return (vs[mini(vs.size() - 1, p0 + 3)] as Vector3) - (vs[p0] as Vector3)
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
	return "%-11s size %d: push %.2f m/s at %.0f deg off its dir, rise %.2f m, travel %.2f m, turn %.0f deg, tier %s%s, hold %.2f s, %s, %d leg voxels off%s" % [
		r.school, r.size, r.push_mps, r.angle, r.rise, r.travel, r.turn, KnockbackModel.TIER_NAMES[maxi(0, int(r.tier))], (" (down at %.2f s)" % r.down_s) if r.down else "",
		r.hold, r.statuses, r.lost, " SEVERED" if r.severed else ""]


# ------------------------------------------------------------------------------------------------ the tests

## Each of the 7: its push in its own direction (within 25 deg of the dir spec), its rise, tier, statuses, hold, voxels off
## the legs and feet, nothing severed; and the 7 signatures differ pairwise.
func test_every_rune_its_own_effect_and_push() -> void:
	if _skip("test_every_rune_its_own_effect_and_push"):
		return
	var specs := []
	for sc in MVP:
		specs.append({"school": sc, "size": 1})
	var rs := await _round(specs)
	await _done()
	print("   runes, medium, plain cast, standing foe walking onto it:")
	for r: Dictionary in rs:
		print("   " + _line(r))
	var by := {}
	for r: Dictionary in rs:
		by[r.school] = r
		t.check(bool(r.tripped), "%s: his step trips it" % r.school)
		if not bool(r.tripped):
			continue
		var row := RuneTrap.row_of(String(r.school))
		var kn: Dictionary = row.knock
		t.check(float(r.angle) <= 25.0, "%s: pushed along its dir '%s' (%.1f deg off)" % [r.school, kn.dir, r.angle])
		t.eq(KnockbackModel.TIER_NAMES[int(r.tier)], String(kn.tier_medium), "%s: the medium tier is the table's" % r.school)
		if int(r.tier) >= KnockbackModel.DOWN:
			t.check(bool(r.down), "%s: a %s takes him off his feet" % [r.school, KnockbackModel.TIER_NAMES[int(r.tier)]])
		var want_st := (row.statuses as Array).map(func(s): return String(s.id))
		t.eq(r.statuses, want_st, "%s: it leaves %s" % [r.school, want_st])
		t.check(int(r.lost) > 0, "%s: voxels off his legs and feet (%d)" % [r.school, r.lost])
		t.check(not bool(r.severed), "%s: nothing severed (traps never sever)" % r.school)
	# The holds: ice roots him its 1.5 s, telekinesis hangs him its 0.8 s, then they push.
	if by.has("ice"):
		t.check(absf(float(by.ice.hold) - 1.5) <= 0.02, "ice: the boots frozen 1.5 s, then the crown shatters out (%.2f s)" % by.ice.hold)
		t.check(float(by.ice.travel) < 0.9, "ice: rooted, he goes no further than a stagger after (%.2f m)" % by.ice.travel)
	if by.has("telekinesis"):
		t.check(absf(float(by.telekinesis.hold) - 0.8) <= 0.02, "telekinesis: hung 0.8 s, then thrown (%.2f s)" % by.telekinesis.hold)
		t.check(float(by.telekinesis.rise) >= 0.2, "telekinesis: lifted by the ankle (%.2f m)" % by.telekinesis.rise)
		t.check((by.telekinesis.push as Vector3).z > 0.5, "telekinesis: thrown along the caster's aim (+z, %s)" % [by.telekinesis.push])
	if by.has("blades"):
		t.check(float(by.blades.turn) >= 30.0 and float(by.blades.travel) < 0.5, "blades: turns him on the spot (%.0f deg, %.2f m)" % [by.blades.turn, by.blades.travel])
	if by.has("air"):
		for sc in by:
			if sc != "air":
				t.check(float(by.air.rise) > float(by[sc].rise), "air launches higher than %s (%.2f > %.2f)" % [sc, by.air.rise, by[sc].rise])
	if by.has("fire") and by.has("water"):
		t.check(float(by.water.rise) - float(by.fire.rise) >= 0.15, "water's geyser lifts him higher than fire's pillar (%.2f vs %.2f)" % [by.water.rise, by.fire.rise])
	# Pairwise: no two the same in what the body does.
	for i in rs.size():
		for j in range(i + 1, rs.size()):
			var a: Dictionary = rs[i]
			var b: Dictionary = rs[j]
			if not bool(a.tripped) or not bool(b.tripped):
				continue
			var why := _differ(a, b)
			t.check(why != "", "%s and %s differ in what they do to him (%s)" % [a.school, b.school, why if why != "" else "nothing measured"])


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
	if a.statuses != b.statuses:
		out.append("leaves %s/%s" % [a.statuses, b.statuses])
	return ", ".join(out)


## Small < medium < great for each (the push the body took, and the tier never goes down), standing on it (the table's
## case: the walk's own bob is as big as fire's small rise).
func test_push_grows_with_size() -> void:
	if _skip("test_push_grows_with_size"):
		return
	var res := {}
	for size in [0, 2]:
		var specs := []
		for sc in MVP:
			specs.append({"school": sc, "size": size, "stand": true})
		for r: Dictionary in await _round(specs):
			res["%s%d" % [r.school, size]] = r
		await _done()
	var specs1 := []
	for sc in MVP:
		specs1.append({"school": sc, "size": 1, "stand": true})
	for r: Dictionary in await _round(specs1):
		res["%s1" % r.school] = r
	await _done()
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
		get_tree().root.world_3d = World3D.new()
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
