extends "res://scripts/duel/pairs/loom_wisp.gd"
## Rising dark smoke. Only the slice between two moving planes is ink.
## The flash of weightlessness uses an impulse, no hold or camera input.
const Press := preload("res://scripts/duel/pairs/press_lift.gd")


func start() -> void:
	add_to_group(&"pair_conceals_trace")
	super()


func plume(q: Dictionary) -> void:
	q.end = age + maxf(float(q.armed) - age + 0.3, (float(q.end) - age) * Tuning.f("combo.payload_share"))
	if q.kind == "coat":
		q.end = age + coat
	q["seed"] = q.at
	q["dropped"] = -1.0
	q["width"] = 0.18
	q["plane"] = q.seed
	note("float", q.at)


func _upkeep(q: Dictionary) -> void:
	var t := age - float(q.start)
	var crown: Vector3 = q.foot + UP * Tuning.f("combo.smoke_lid.height_m")
	if q.kind == "coat" and is_instance_valid(source) and Brow.point(source).is_finite():
		crown = Brow.point(source) + UP * 0.06
	var a := smoothstep(0.0, float(cfg.rise_s), t)
	q.plane = (q.seed as Vector3).lerp(crown, a)
	q.width = lerpf(0.18, float(q.r), a)
	if q.dropped >= 0.0:
		q.plane = (q.fall as Vector3).lerp(q.foot + UP * 0.09, smoothstep(0.0, 0.24, age - float(q.dropped)))


func _rider(f: Fighter, _p: VoxelPart, _h: HitEvent, _at: Vector3, k: float) -> void:
	if Knockback.guarded(f) or f.in_air() or f.torso.freeze or f.torso.linear_velocity.y > 0.68:
		return
	var space := float(Press.room_above(self, f, 0.57).space)
	var share_k := Tuning.f("combo.payload_share")
	var span := Tuning.f("levitation.hang_s") * share_k * share_k
	var speed := minf(sqrt(maxf(0.0, 15.5 * space)), float(cfg.hop_mps) * clampf(sqrt(k * spec.power), 0.35, 1.0))
	speed *= clampf(float(home.room.yields(f)), 0.0, 1.0)
	if self.get_meta(&"rolled_receipt","")=="chaos+levitation":
		speed *= preload("res://scripts/duel/pairs/wing_weight.gd").factor(self,f)
		if speed<=0.0:
			return
	if speed <= 0.16:
		return
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.freeze and not p.missing and not p.severed:
			p.apply_central_impulse(UP * p.mass * speed)
	if not f is Creature:
		f.jump_t = maxf(f.jump_t, minf(span, 2.0 * speed / 9.81))
	note("hop", speed)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if school != "gravity" or retired:
		return
	for q: Dictionary in mounts:
		if q.dropped >= 0.0 or not sees(q.plane, at):
			continue
		if not near_flat(q.plane, at, float(q.width) + r) or absf(float(q.plane.y) - at.y) > r + Tuning.f("combo.smoke_lid.height_m"):
			continue
		q.dropped = age
		q["fall"] = q.plane
		q.end = minf(float(q.end), age + 0.42)
		q.armed = INF
		if q.kind == "coat":
			coat = minf(coat, 0.42)
		note("fell", q.plane)


func _cuts(q: Dictionary, a: Vector3, b: Vector3) -> bool:
	if not q.alive or q.dropped >= 0.0 or age < float(q.armed) or age >= float(q.end):
		return false
	var m: Vector3 = q.plane
	var h := float(cfg.plane_m)
	var t0 := 0.0
	var t1 := 1.0
	var dy := b.y - a.y
	if absf(dy) < 0.0001:
		if absf(a.y - m.y) > h:
			return false
	else:
		var u := (m.y - h - a.y) / dy
		var v := (m.y + h - a.y) / dy
		t0 = maxf(t0, minf(u, v))
		t1 = minf(t1, maxf(u, v))
		if t1 < t0:
			return false
	var left := a.lerp(b, t0).slide(UP)
	var right := a.lerp(b, t1).slide(UP)
	var flat := m.slide(UP)
	var point := left if left.is_equal_approx(right) else Geometry3D.get_closest_point_to_segment(flat, left, right)
	return point.distance_to(flat) < float(q.width) and sees(m, point + UP * m.y)


func obscures(a: Vector3, b: Vector3) -> bool:
	for q: Dictionary in mounts:
		if _cuts(q, a, b):
			return true
	return false


func hides_trace(viewer: Wizard, author: Wizard) -> bool:
	if not is_instance_valid(viewer) or not is_instance_valid(author) or viewer == author or not is_instance_valid(viewer.f) or not is_instance_valid(author.f):
		return false
	var ink := author.tip()
	if is_instance_valid(duel) and author.slot >= 0 and author.slot < duel.inputs.size() and is_instance_valid(duel.inputs[author.slot]):
		var pen: WandTrace = duel.inputs[author.slot].trace
		if is_instance_valid(pen) and not pen.pts.is_empty():
			ink = pen.world_of(pen.pts[-1])
	return ink.is_finite() and not blocked.has(author.f.get_instance_id()) and obscures(ink, ink + UP * 0.003)


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in mounts:
		var mid: Vector3 = q.plane
		var fade := smoothstep(0.0, 0.21, float(q.end) - age)
		var r := float(q.width)
		var phase := 0.0 if _quiet else (age - float(q.start)) * 2.12
		var count := 38 if mounts.size() > 3 else 87
		var body := minf(0.6, (0.26 if count > 40 else 0.37) * r + 0.082) * fade
		for i: int in count:
			# A pressed, scalloped underside with lilac frayed edges.
			var u := sqrt((i + 0.5) / count)
			var a := 2.4 * i + 0.049 * phase
			var dir := Vector3(sin(a), 0, cos(a))
			var h := (0.078 + 0.066 * (1.0 - u)) * sin(phase + i * 2.3)
			var p := mid + dir * (u * r) + UP * h
			out.append(VoxelShape.cube(p, body * (1.09 - 0.34 * u), Night.INK[(i % 3)], 0.0))
			if i % 4 == 0:
				var drip := p - UP * (body * 0.43 + 0.062 * sin(phase + i))
				out.append(VoxelShape.cube(drip, body * 0.41, Night.INK[3], 0.0))
				out.append(VoxelShape.cube(drip - UP * 0.117, 0.071 * fade, Night.color("levitation"), 0.32))
		if age < float(q.armed) and q.dropped < 0.0:
			Night.LINE.line(out, q.foot + UP * 0.08, mid, 0.054, Night.color("levitation"), 0.33)
