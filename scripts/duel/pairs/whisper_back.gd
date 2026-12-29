extends "res://scripts/duel/pairs/loom_wisp.gd"
## Fear of the unseen caster, never fear of the projectile. A wall does
## not count as a turned back. The paid blow remains even on a safe face.
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
var ears := []


func busy() -> bool:
	return super() or not ears.is_empty() or Mind.busy(self)


func plume(q: Dictionary) -> void:
	if q.kind in ["touch", "floor", "nova", "burst"]:
		q.end = age + 0.42


func averted(f: Fighter) -> bool:
	var eye := Brow.point(f)
	var caster := Brow.point(source)
	if not eye.is_finite() or not caster.is_finite() or (eye - caster).slide(UP).length_squared() < 0.024:
		return false
	return sees(eye, caster) and not Brow.sees(self, f, caster)


func sprung(settle := false) -> Fighter:
	if trap.is_empty() or age < float(trap.arm):
		return null
	for f: Fighter in others():
		if not targetable(f) or f.in_air() or flat_gap(f, trap.at) > float(trap.r) or not averted(f):
			continue
		if settle and trap.get("landing", 0) != f.get_instance_id():
			trap["landing"] = f.get_instance_id()
			return null
		note("sprung", f)
		return f
	trap.erase("landing")
	return null


func _rider(f: Fighter, _p: VoxelPart, _h: HitEvent, at: Vector3, k: float) -> void:
	if not averted(f):
		splash(at, UP, 9, 1.84, 0.05, [Night.INK[2],Night.color("psychic")], 0.12)
		note("watched", f.get_instance_id())
		return
	if not Mind.invert(self, f, Mind.span(self) * sqrt(k)):
		return
	ears.append(f)
	note("whisper", f.get_instance_id())
	cue("mud_out", Brow.point(f))


func _clear(f: Fighter) -> void:
	if is_instance_valid(f) and Mind.owns(self, f):
		Mind.clear_cast(self, f)
		note("silenced", f.get_instance_id())
	ears.erase(f)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if school == "light":
		for f: Variant in ears.duplicate():
			if is_instance_valid(f) and brushes(f, at, r) != null and sees(at, Brow.point(f)):
				_clear(f)


func lit_segment(a: Vector3, b: Vector3, width: float, skin: Fighter) -> void:
	super(a, b, width, skin)
	for f: Variant in ears.duplicate():
		if not is_instance_valid(f):
			continue
		var head := Brow.point(f)
		if skin == f or (head.is_finite() and head.distance_to(Geometry3D.get_closest_point_to_segment(head,a,b)) < width + 0.2):
			_clear(f)


func work(dt: float) -> void:
	super(dt)
	for f: Variant in ears.duplicate():
		if not is_instance_valid(f) or not Mind.owns(self, f):
			ears.erase(f)


func retire() -> void:
	for f: Variant in ears.duplicate():
		if is_instance_valid(f):
			_clear(f)
	ears.clear()
	super()


func paint(out: Array) -> void:
	super(out)
	var rose := Night.color("psychic")
	var phase := 0.0 if _quiet else age * 3.75
	var side := flat_aim().cross(UP)
	for q: Dictionary in mounts:
		var at: Vector3 = q.at
		if q.kind == "coat":
			var yaw := ev.caster.face_yaw
			at -= Vector3(sin(yaw), 0.0, cos(yaw)) * 0.38
		if q.kind == "burst":
			at += flat_aim() * float(cfg.fan_m) * clampf((age - float(q.start)) / 0.4, 0.0, 1.0)
		var width := 0.31 if q.kind == "coat" else minf(float(q.r) * 0.49, 1.06)
		var height := 1.07 if q.kind in ["wall", "raise"] else 0.37
		var faded := smoothstep(0.0, 0.19, float(q.end)-age)
		for i in 28:
			var u := i / 27.0
			var a := 1.28 + TAU * u * 1.7
			var tip := at + side * width * cos(a) * (1.0-u)
			tip.y += height * (sin(a) * (1.0-u) + 0.11 * sin(phase + u * 7.0))
			out.append(VoxelShape.cube(tip, faded * (0.24 - u * 0.15), Night.INK[i % 3], 0.0))
			if i % 2 == 0:
				out.append(VoxelShape.cube(tip - flat_aim() * 0.105, 0.067 * faded, rose, 0.57 if age >= float(q.armed) else 0.04))
	for f: Variant in ears:
		if not is_instance_valid(f) or not Mind.owns(self, f):
			continue
		var crown := Brow.point(f)
		if not crown.is_finite():
			continue
		# Two offset call-and-response wavelets flanking the head.
		for s: float in [-1.0,1.0]:
			for i in 19:
				var u := i / 18.0
				var p := crown + side * s * (0.26 + float(cfg.seen_m) * u)
				p += UP * (0.06 + (1.0-u) * 0.17 * sin(u * 10.0 + phase * s))
				out.append(VoxelShape.cube(p, 0.074 - 0.031 * u, rose, 0.92))
