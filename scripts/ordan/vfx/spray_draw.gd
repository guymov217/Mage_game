class_name SprayDraw
extends VoxelShape
## The drawing of EVERY SPELL IS PHYSICAL's scatter (docs/tech/spell_physics.md 3, 7): every contact's seeded CPU plan
## (SpellContact.spray_plan: count from the incoming momentum, directions round the mirror of the incoming way over the struck
## surface, widened by its hardness, speeds from what the spell kept) as small voxels of the class's colour, flying with the
## class's gravity (embers rise, shadow drops) and settling on the floor; the class actions (lightning's arc, sound's ripple,
## psychic's echo ring, air's two OPEN streams); and the placeholder matter of the schools with no built visuals. ONE MultiMesh
## for all of it. Drawing only: it never moves anything, never feeds gameplay (net: cosmetic, seeded so both sides see it).
## Every number: data/spell_physics.json "draw".

static var current: SprayDraw = null

var parts_: Array = []              # {pos, vel, g, life, age, col, emit, sz, kind}
var floor_y := 0.0
var cap := 2048
var drawn := 0
var added := 0                      # (tests) particles ever added


static func attach(holder: Node, low := false) -> SprayDraw:
	var d := SprayDraw.new()
	d.name = "SprayDraw"
	d.cap = int((SpellContact.data().draw.particles_max as Array)[1 if low else 0])
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	holder.add_child(d)
	return d


func _ready() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


static func D() -> Dictionary:
	return SpellContact.data().draw


static func color_of(cls: String) -> Color:
	var c: Array = (D().class_color as Dictionary).get(cls, [0.8, 0.8, 0.8])
	return Color(float(c[0]), float(c[1]), float(c[2]))


static func emit_of(cls: String) -> float:
	return float((D().class_emit as Dictionary).get(cls, 0.0))


## A placeholder Bolt body for a school with no built visuals: a voxel ball of its class's colour (its own frame).
static func body_cubes(cls: String, r: float, seed_: int) -> Array:
	var out := []
	var v := maxf(0.02, r * 0.35)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var c := color_of(cls)
	for p: Vector3 in VoxelShape.shell_cells(Vector3.ONE * r, v):
		out.append(VoxelShape.cube(p, v, c.lightened(rng.randf() * 0.25), emit_of(cls), 1.0))
	return out


func add_plan(plan: Array, at: Vector3, cls: String, _school := "") -> void:
	var pm: Array = D().particle_m
	var base := color_of(cls)
	for e: Dictionary in plan:
		if parts_.size() >= cap:
			parts_.pop_front()
		var sz := lerpf(float(pm[0]), float(pm[1]), clampf(float(e.size) - 0.6, 0.0, 1.0))
		parts_.append({"pos": at, "vel": e.vel, "g": float(e.g), "life": float(e.life), "age": 0.0, "col": base.lightened(0.15 * float(e.size) - 0.1),
			"emit": emit_of(cls), "sz": sz, "kind": "spray", "hang": SpellContact.cf("temporal", "hang_s", 0.4) if cls == "temporal" else 0.0})
		added += 1


## A blast front's ring (Nova, a rune's boom): voxels of the class's colour round `at` on the floor, going out at `speed` to
## radius `R` (they live R / speed, then rest and shrink). Air's is OPEN (every third one left out: a broken, dashed ring, never
## a closed one: CLAUDE.md "air and telekinesis never look alike"); telekinesis's a closed ring.
func add_ring(at: Vector3, R: float, speed: float, cls: String) -> void:
	var n := int(D().get("ring_n", 48))
	var pm: Array = D().particle_m
	var c := color_of(cls)
	var life := R / maxf(speed, 0.5)
	for i in n:
		if cls == "gust" and i % 3 == 2:
			continue
		var a := TAU * float(i) / float(n)
		var d := Vector3(cos(a), 0.0, sin(a))
		for h in 2:
			if parts_.size() >= cap:
				parts_.pop_front()
			parts_.append({"pos": at + d * 0.25 + Vector3.UP * 0.12 * float(h), "vel": d * speed, "g": 0.0, "life": life, "age": 0.0,
				"col": c.lightened(0.2 * float(h)), "emit": emit_of(cls), "sz": float(pm[1]) * 1.6, "kind": "ring", "hang": 0.0})
			added += 1


## A puff (a reaction's product cloud, a broken spell): n voxels outward round `at`, drifting with `v`.
func add_puff(at: Vector3, v: Vector3, cls: String, n: int, _name := "") -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = VfxSeed.fnv("%.2f|%.2f|%.2f" % [at.x, at.y, at.z])
	var pm: Array = D().particle_m
	for i in n:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 1), rng.randf_range(-1, 1)).normalized()
		parts_.append({"pos": at, "vel": v * 0.3 + d * rng.randf_range(1.0, 3.0), "g": -0.1, "life": rng.randf_range(0.7, 1.3), "age": 0.0,
			"col": color_of(cls).lightened(0.4), "emit": 0.5, "sz": float(pm[1]) * 1.5, "kind": "puff", "hang": 0.0})
		added += 1


## The class actions drawn: arc (a jagged line to the conductor), ripple (a ring out over the struck point's plane), echo (a
## ring at the other head), streams (two OPEN dashed streaks round him to both sides: air never draws a closed ring).
func add_action(kind: String, at: Vector3, to: Vector3, n: Vector3, w: Vector3, cls: String) -> void:
	var c := color_of(cls)
	var pm: Array = D().particle_m
	match kind:
		"arc":
			var seg := 14
			var rng := RandomNumberGenerator.new()
			rng.seed = VfxSeed.fnv("arc%.2f%.2f" % [at.x, to.z])
			for i in seg + 1:
				var p := at.lerp(to, float(i) / float(seg)) + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.06 * sin(PI * float(i) / float(seg))
				parts_.append({"pos": p, "vel": Vector3.ZERO, "g": 0.0, "life": float(D().arc_life_s), "age": 0.0, "col": c.lightened(0.5), "emit": 5.0, "sz": float(pm[1]), "kind": "arc", "hang": 0.0})
		"ripple", "echo":
			var nn := int(D().ripple_n)
			var axis := n if kind == "ripple" else Vector3.UP
			var side := axis.cross(Vector3.UP if absf(axis.y) < 0.95 else Vector3.RIGHT).normalized()
			var up := side.cross(axis).normalized()
			var centre := at if kind == "ripple" else to
			for i in nn:
				var a := TAU * float(i) / float(nn)
				var d := side * cos(a) + up * sin(a)
				parts_.append({"pos": centre + d * 0.1, "vel": d * float(D().ripple_speed_mps) * (1.0 if kind == "ripple" else 0.3), "g": 0.0, "life": 0.3, "age": 0.0,
					"col": c.lightened(0.3), "emit": emit_of(cls) + 0.5, "sz": float(pm[0]), "kind": kind, "hang": 0.0})
		"streams":
			var wd := w.normalized()
			var sd := wd.cross(Vector3.UP)
			sd = sd.normalized() if sd.length() > 0.1 else Vector3.RIGHT
			var spd := w.length() * float(D().stream_speed_k)
			for s: float in [-1.0, 1.0]:
				for i in int(D().stream_n):
					if i % 3 == 2:
						continue   # (dashed: an open, broken streak)
					var k := float(i) / float(D().stream_n)
					var dir := (sd * s * (1.0 - k * 0.5) + wd * (0.3 + k)).normalized()
					parts_.append({"pos": at + sd * s * 0.12, "vel": dir * spd * (0.7 + 0.5 * k), "g": 0.2, "life": 0.35 + 0.2 * k, "age": 0.0,
						"col": c, "emit": 0.0, "sz": float(pm[0]), "kind": "stream", "hang": 0.0})
	added += 1


func _process(dt: float) -> void:
	step(dt)


func step(dt: float) -> void:
	var out := []
	var keep := []
	var fk := float(D().floor_keep)
	for p: Dictionary in parts_:
		p.age = float(p.age) + dt
		if float(p.age) > float(p.life) + float(D().rest_s):
			continue
		keep.append(p)
		if float(p.age) > float(p.hang):
			var v: Vector3 = p.vel
			v.y -= 9.8 * float(p.g) * dt
			var pos: Vector3 = p.pos + v * dt
			if pos.y < floor_y + float(p.sz) * 0.5 and v.y < 0.0:
				pos.y = floor_y + float(p.sz) * 0.5
				v = Vector3(v.x, 0.0, v.z) * fk
			p.vel = v
			p.pos = pos
		var u := clampf((float(p.age) - float(p.life)) / maxf(float(D().rest_s), 0.01), 0.0, 1.0)
		var sz := float(p.sz) * (1.0 - u)
		if sz > 0.002:
			out.append(VoxelShape.cube(p.pos, sz, p.col, float(p.emit) * (1.0 - u), 1.0))
	parts_ = keep
	drawn = out.size()
	set_cubes(out)
	set_fade(1.0, 1.0)


func clear() -> void:
	parts_.clear()
	set_cubes([])
