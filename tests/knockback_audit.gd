extends Node3D
## Knockback audit (docs/tech/knockback.md "today"): how far and how fast a wizard moves when a spell hits him, and whether
## he staggers or falls, on the hit path as it is (HitQueue -> SpellHits.apply -> Fighter.apply_hit). Not in the gate.
##   $G --headless --path . -- --probe knockback_audit        (CASES=a,b,... runs only those, by name prefix)
## One courtyard, one wizard at a time (memory): each case spawns a fresh wizard at spawn B, lets him settle, lands one
## HitEvent built by hand (as the P3-1 suites do: the spells that make them are task P3-2) and follows him 3 s at 120 Hz.
## The momenta are the grammar's (Grammar.compose "body physics": matter x v0 x power, a standing cast x1.15).
## Prints one line per case and a JSON summary (KB_JSON) the doc quotes. Deterministic: seeded, fixed order.

const FOLLOW_S := 3.0
const SETTLE_STEPS := 120

var court: Courtyard
var cases: Array = []
var only := OS.get_environment("CASES")
var out: Array = []
var dmg := 0.0
var landed := 0


func _ready() -> void:
	seed(11)
	court = Courtyard.new()
	add_child(court)
	court.build(true)
	court.hits.landed.connect(func(_ev, _f, _part, res): dmg += float(res.get("dmg", 0.0)); landed += 1)
	# name, kind ("bolt" | "blast"), school, momentum N s, radius (blast) m, distance from the centre (blast) m, target part, airborne
	cases = [
		["bolt_small_fire", "bolt", "fire", 0.5 * 1.0 * 22.0 * 1.15, 0.0, 0.0, "torso", false],
		["bolt_medium_fire", "bolt", "fire", 0.5 * 1.8 * 30.0 * 1.15, 0.0, 0.0, "torso", false],
		["bolt_great_fire", "bolt", "fire", 0.5 * 3.2 * 30.0 * 2.875, 0.0, 0.0, "torso", false],
		["bolt_great_earth", "bolt", "earth", 1.4 * 3.2 * 30.0 * 2.875, 0.0, 0.0, "torso", false],
		["bolt_medium_air", "bolt", "air", 0.4 * 1.8 * 30.0 * 1.15, 0.0, 0.0, "torso", false],
		["bolt_medium_shoulder", "bolt", "fire", 0.5 * 1.8 * 30.0 * 1.15, 0.0, 0.0, "upper_r", false],
		["bolt_great_jump", "bolt", "fire", 0.5 * 3.2 * 30.0 * 2.875, 0.0, 0.0, "torso", true],
		["bolt_medium_jump", "bolt", "fire", 0.5 * 1.8 * 30.0 * 1.15, 0.0, 0.0, "torso", true],
		["burst_m_0.5", "blast", "fire", 24.0, 2.4, 0.5, "", false],
		["burst_m_1.5", "blast", "fire", 24.0, 2.4, 1.5, "", false],
		["burst_m_3.0", "blast", "fire", 24.0, 2.4, 3.0, "", false],
		["burst_lc_0.5", "blast", "fire", 24.0 * (3.2 / 1.8) * 2.5, 4.43, 0.5, "", false],
		["burst_lc_1.5", "blast", "fire", 24.0 * (3.2 / 1.8) * 2.5, 4.43, 1.5, "", false],
		["burst_lc_3.0", "blast", "fire", 24.0 * (3.2 / 1.8) * 2.5, 4.43, 3.0, "", false],
		["burst_m_0.5_jump", "blast", "fire", 24.0, 2.4, 0.5, "", true],
		# A sketch of the proposed model (docs/tech/knockback.md), to see the tiers on this body: dv m/s of his centre of mass
		# along +x, as real impulses on the parts (rock/stagger: trunk and legs, standing; knockdown/fly: forced fall, every
		# part by its mass, with lift). Not the implementation: a check of the targets.
		["proto_rock_0.6", "proto", "", 0.6, 0.0, 0.0, "", false],
		["proto_stagger_1.5", "proto", "", 1.5, 0.0, 0.0, "", false],
		["proto_stagger_2.3", "proto", "", 2.3, 0.0, 0.0, "", false],
		["proto_stagger_1.0", "proto", "", 1.0, 0.0, 0.0, "", false],
		["proto_down_2.5", "proto", "", 2.5, 0.0, 0.0, "", false],
		["proto_down_3.5", "proto", "", 3.5, 0.0, 0.0, "", false],
		["proto_fly_5.5", "proto", "", 5.5, 0.0, 0.0, "", false],
		["proto_fly_8.0", "proto", "", 8.0, 0.0, 0.0, "", false],
		["proto_fly_5.5_jump", "proto", "", 5.5, 0.0, 0.0, "", true],
	]
	_run()


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _part(f: Fighter, which: String) -> VoxelPart:
	if which == "torso" or which == "":
		return f.torso
	if which == "upper_r":
		return f.arm.R.upper
	return f.by_name.get(which, f.torso)


func _run() -> void:
	for c: Array in cases:
		if only != "" and not Array(only.split(",")).any(func(p): return String(c[0]).begins_with(p)):
			continue
		await _case(c)
	print("KB_JSON ", JSON.stringify(out))
	get_tree().quit(0)


func _case(c: Array) -> void:
	seed(11)
	# (Clear ground ahead of the push: 13 m of open courtyard along +z at x = 6, no column, wall or fountain in the way.)
	var spawn := Vector3(6.0, 0.0, -5.5)
	var foe := Vector3(6.0, 0.0, -20.0)
	var w := Wizard.spawn(court, spawn, foe, Color(0.4, 0.2, 0.2), 1, "fire", "Victim", "adept")
	var f := w.f
	await _steps(SETTLE_STEPS)
	var mass := 0.0
	for p: VoxelPart in f.parts:
		mass += p.mass
	var airborne: bool = c[7]
	if airborne:
		w._stance["jump"] = true
		await _steps(2)
		w._stance.erase("jump")
		await _steps(28)   # (a quarter second into the jump: rising, about 0.5 m up)
	var tor := f.torso
	var p0 := tor.global_position
	var feet0 := _feet(f)
	var fwd0 := tor.global_transform.basis.z
	var air_y := p0.y
	# The hit: from the foe's side (-z toward +z), at chest height.
	var ev := HitEvent.new()
	ev.school = c[2]
	var el: Dictionary = Grammar.element(ev.school)
	ev.heat = 0.0   # (the element's side is not measured here: no fire spot to slow the run)
	ev.kind = "blunt"
	var J: float = c[3]
	var dir := Vector3(0, 0, 1)
	if c[1] == "proto":
		_proto(f, float(c[3]), mass)
	elif c[1] == "bolt":
		var part := _part(f, c[6])
		var speed := 22.0
		ev.velocity = dir * speed
		ev.mass_kg = J / speed
		ev.point = part.global_position - dir * (maxf(part.half_ext.x, part.half_ext.z) + 0.01)
		dmg = 0.0
		landed = 0
		court.hits.push(ev, f, part)
	else:
		var centre := Vector3(tor.global_position.x, tor.global_position.y, tor.global_position.z - float(c[5]))
		ev.point = centre
		ev.radius_m = c[4]
		ev.velocity = dir * 12.0
		ev.mass_kg = J / 12.0
		dmg = 0.0
		landed = 0
		court.hits.push_area(ev, f)
	var peak_h := 0.0
	var peak_v := 0.0
	var top := p0.y
	var stagger_max := 0.0
	var states := []
	var last_state := f.state
	var yaw_max := 0.0
	var d_025 := 0.0
	var d_1 := 0.0
	var d_peak := 0.0
	var air_s := 0.0
	var n := int(FOLLOW_S * 120.0)
	for i in n:
		await get_tree().physics_frame
		if not is_instance_valid(tor):
			break
		var v := tor.linear_velocity
		peak_h = maxf(peak_h, Vector2(v.x, v.z).length())
		peak_v = maxf(peak_v, v.y)
		top = maxf(top, tor.global_position.y)
		stagger_max = maxf(stagger_max, f.stagger)
		var fz := tor.global_transform.basis.z
		yaw_max = maxf(yaw_max, absf(rad_to_deg(Vector2(fwd0.x, fwd0.z).angle_to(Vector2(fz.x, fz.z)))))
		if f.state != last_state:
			states.append("%s@%.2f" % [f.state, float(i + 1) / 120.0])
			last_state = f.state
		var dh := Vector2(tor.global_position.x - p0.x, tor.global_position.z - p0.z).length()
		d_peak = maxf(d_peak, dh)
		var low := INF
		for q: VoxelPart in f.parts:
			if is_instance_valid(q) and not q.severed:
				low = minf(low, q.global_position.y - q.half_ext.length())
		if low > 0.05:
			air_s += 1.0 / 120.0
		if i + 1 == 30:
			d_025 = dh
		if i + 1 == 120:
			d_1 = dh
	var p1 := tor.global_position
	var feet1 := _feet(f)
	var r := {"case": c[0], "J": snappedf(J, 0.1), "mass_kg": snappedf(mass, 0.1), "dv_mom": snappedf(J / maxf(mass, 1.0), 0.01),
		"peak_h_mps": snappedf(peak_h, 0.01), "peak_up_mps": snappedf(peak_v, 0.01), "rise_m": snappedf(top - (air_y if airborne else p0.y), 0.01),
		"d_0.25": snappedf(d_025, 0.01), "d_1": snappedf(d_1, 0.01), "d_3": snappedf(Vector2(p1.x - p0.x, p1.z - p0.z).length(), 0.01),
		"feet_d_3": snappedf(Vector2(feet1.x - feet0.x, feet1.z - feet0.z).length(), 0.01), "yaw_deg": snappedf(yaw_max, 0.1),
		"stagger_max": snappedf(stagger_max, 0.01), "d_peak": snappedf(d_peak, 0.01), "air_s": snappedf(air_s, 0.01),
		"tier": (Knockback.TIER_NAMES[int(court.knock.record[-1].tier)] if not court.knock.record.is_empty() and court.knock.record[-1].f == f else "-"), "states": states, "dmg": snappedf(dmg, 0.1), "landed": landed, "alive": f.alive}
	out.append(r)
	print("KB %-22s %-9s dv=%s peak=%.2f air=%.2f" % [c[0], r.tier, str(court.knock.record[-1].dv) if not court.knock.record.is_empty() else "-", d_peak, air_s])
	print("KB %-22s J=%6.1f  dv(mom)=%.2f  peak_h=%.2f up=%.2f rise=%.2f  d(.25/1/3)=%.2f/%.2f/%.2f feet=%.2f yaw=%.0f stagger=%.2f states=%s dmg=%.1f" % [
		c[0], J, float(r.dv_mom), peak_h, peak_v, float(r.rise_m), d_025, d_1, float(r["d_3"]), float(r.feet_d_3), yaw_max, stagger_max, states, dmg])
	if Combat.current != null:
		Combat.current.fighters.erase(f)
	w.queue_free()
	await _steps(4)


func _proto(f: Fighter, dv: float, mass: float) -> void:
	dmg = 0.0
	landed = 0
	f.push_t = 0.3
	var dir := Vector3(0, 0, 1)
	if dv < 2.5:
		# Standing (Wrecksmith's push kick, Combat: the whole of him goes back with it, his feet let off the sand to stumble):
		# every part by its mass, a little lift; a stagger also swings his feet (he steps), a rock does not.
		for p: VoxelPart in f.parts:
			if not p.severed:
				p.apply_central_impulse(Vector3(dir.x * dv, dv * 0.1, dir.z * dv) * p.mass)
		if dv >= 1.0:
			for side in f.feet:
				if f.feet[side]:
					f.feet[side].swing = true
			f.daze(0.2 + 0.2 * dv)
		f.jolt_t = f.time
		f.stagger = minf(1.0, f.stagger + 0.2 * dv)
		return
	var lift := 0.25 if dv < 5.0 else 0.6
	f.fall(1.4 if dv < 5.0 else 2.0, true)
	f.thrown_t = 1.5
	f.torso.continuous_cd = true
	var d := (dir + Vector3.UP * lift).normalized()
	for p: VoxelPart in f.parts:
		if not p.severed:
			p.apply_central_impulse(d * dv * p.mass)


func _feet(f: Fighter) -> Vector3:
	var s := Vector3.ZERO
	var k := 0
	for nm in ["shinL", "shinR"]:
		var sh: VoxelPart = f.by_name.get(nm)
		if sh != null and not sh.severed:
			s += sh.global_position
			k += 1
	return s / maxf(1.0, float(k))
