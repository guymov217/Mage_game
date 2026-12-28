extends "res://scripts/duel/pairs/door_cast.gd"
const Frost := preload("res://scripts/duel/pairs/gravity_ice_art.gd")
const Glass := preload("res://scripts/duel/pairs/crystal.gd")
var poses := {}


func release_look() -> Dictionary:
	return {"chunks":Frost.COLD, "sparks":Lip.MIST, "light":Frost.SEA, "n":12}


func chill(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, k: float, guard: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter != f or p.severed or p.missing or p.freeze:
		return false
	dir = flat_aim() if dir.is_zero_approx() else dir.normalized()
	if guard and warded(f, dir, at, "ice"):
		return false
	if SpellHits.turned_by_ice(p, "stab", "ice"):
		note("turned", p)
		return false
	var crown := p == f.head and not f is Creature
	var share_ := k * (0.41 if crown else 1.0)
	var h := blow(f, p, at, dir, budget * float(cfg.hit_k) * share_, "ice", "stab")
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"wsz", 0.48 if crown else 0.61)
	var depth := clampf(sqrt(share_ * spec.power), 0.47, 1.0)
	h.set_meta(&"depth_k", depth)
	eats(h, float(cfg.pit_m) * depth)
	var across := dir.slide(UP).normalized()
	if across.is_zero_approx():
		across = flat_aim()
	var recoil := float(cfg.push_mps) * clampf(sqrt(k * spec.power), 0.69, 1.0)
	pay_off(f, across, recoil / maxf(0.1, Tuning.f("knockback.gain_hit")), Frost.coating(false), "ice")
	ClothLayer.frost(f, p, h.point, 0.43)
	splash(h.point, -dir, 12, 2.07, 0.055, Frost.COLD, 0.87, 0.77)
	cue("ice_crack", h.point)
	note("pressure", f.get_instance_id())
	note("punctured", p)
	if spec.form == "imbue":
		note("returned", f.get_instance_id())
	return true


func kneel(f: Fighter, span: float) -> void:
	var id := f.get_instance_id()
	if f is Creature:
		f.stagger = maxf(f.stagger, span)
		return
	if not RuneTrap._reacts.has(id):
		RuneTrap._reacts[id] = {}
	var row: Dictionary = RuneTrap._reacts[id]
	var now := RuneTrap.clock()
	if row.has("kneel") and float(row.kneel[1]) > now:
		return
	poses[id] = [now, now + span, Vector3.ZERO]
	row.kneel = poses[id]


func rise(id: int) -> void:
	if not poses.has(id):
		return
	var row: Dictionary = RuneTrap._reacts.get(id, {})
	if is_same(row.get("kneel"), poses[id]):
		row.erase("kneel")
	poses.erase(id)


func retire() -> void:
	for id: int in poses.keys():
		rise(id)
	super()


static func needle(out: Array, at: Vector3, d: Vector3, scale_: float) -> void:
	var side := d.cross(UP).normalized() if absf(d.y) < 0.94 else Vector3.RIGHT
	for j in 10:
		var a := at - d * (0.063 * j * scale_)
		for i in 3:
			var edge := side.rotated(d, TAU * i / 3.0)
			out.append(VoxelShape.cube(a + edge * (j * 0.012 * scale_), 0.078 * scale_, Frost.COLD[(i + j / 3) % 4], 1.07))
	Lip.lip(out, at - d * 0.49 * scale_, d, 0.18 * scale_, 0.0, 1.0)


static func flight(t: float, _v: float) -> Array:
	var out := []
	needle(out, Vector3.FORWARD * 0.31, Vector3.FORWARD, 1.0)
	for j in 10:
		var u := fposmod(4.2 * t + j / 10.0, 1.0)
		var side := Vector3.UP.rotated(Vector3.FORWARD, 7.21 * u + t * 4.8)
		var at := Vector3.BACK * (0.29 + u * 0.76) + side * u * 0.22
		out.append(VoxelShape.cube(at, 0.063 * (1.0 - 0.61 * u), Frost.COLD[j % 4], 0.94))
	return out


func paint(out: Array) -> void:
	super(out)
	var d := flat_aim()
	if not trap.is_empty():
		# Hoarfrost grows into a three-pronged step without exposing a whole target.
		var u := clampf(age / float(cfg.arm_s), 0.0, 1.0)
		for j in 3:
			var a := d.rotated(UP, TAU * j / 3.0)
			for i in 6:
				var p: Vector3 = trap.at + UP * (0.092 + 0.016 * sin(age * 4.0 + i)) + a * (i * 0.074) + a.cross(UP) * (0.03 * i)
				out.append(VoxelShape.cube(p, 0.063, Frost.COLD[(i + j) % 4], u * 0.64))
				if i % 2:
					out.append(VoxelShape.cube(p + a.cross(UP) * 0.083, 0.057, Frost.SEA, u * 0.71))
	if coat > 0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		for sign_: int in [-1, 1]:
			var side := d.rotated(UP, sign_ * 1.48 + sin(age * 3.4) * 0.24)
			Glass.cluster(out, source.torso.global_position + side * 0.36, side, 0.17, 0.73, 0.81, 5)


func collar(out: Array, at: Vector3, d: Vector3, r: float, t: float) -> void:
	Lip.lip(out, at, d, r, t, 1.0)
	var side := d.cross(UP).normalized() if absf(d.y) < 0.94 else Vector3.RIGHT
	for j in 11:
		var edge := side.rotated(d, TAU * j / 11.0)
		var beam := (edge + d * (1.2 + sin(j * 2.39))).normalized()
		var p := at + edge * r
		for k in 4:
			out.append(VoxelShape.cube(p + beam * (k * r * 0.19), r * (0.28 - 0.039 * k), Frost.COLD[k], 0.81))
