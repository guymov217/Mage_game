extends RefCounted
## Two streamers wind opposite ways round a pink thread. The ribbons
## turn over on the robe and show which side has been exchanged.
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const WHITE := Color("f6fff9")
const FROST := Color("9de4fa")
const ROSE := Color("ff66c5")
const SILK := Color("895cc1")
const UP := Vector3.UP


static func pressure() -> Dictionary:
	return {"kind": "plaster", "colors": [WHITE, FROST, ROSE], "size": 0.041, "fill": 0.064,
		"climb_s": 0.11, "burn_s": 0.17, "linger_s": 0.23, "top": 0.77}


## Tilt the existing drawing for one render only. No change to the
## head, its collider, the physical hat, the player's camera or aim.
static func tip(q: Dictionary, t: float, amount: float) -> void:
	if not is_instance_valid(q.hat):
		return
	var hat: WizardHat = q.hat
	if hat.flown or not is_instance_valid(hat.mi) or not is_instance_valid(hat.head):
		return
	undo(q)
	var initial := hat.mi.global_transform
	var axis := initial.basis.z.normalized()
	var pivot := initial * (UP * hat.head.half_ext.y)
	var u := t - float(q.start)
	var angle := amount * float(q.spin) * smoothstep(0.0, 0.114, u) * (0.84 + 0.16 * sin(u * 15.53))
	var tilt := Basis(axis, angle)
	q.initial = initial
	hat.mi.global_transform = Transform3D(tilt, pivot - tilt * pivot) * initial


static func undo(q: Dictionary) -> void:
	if not q.has("initial"):
		return
	if is_instance_valid(q.hat) and not q.hat.flown and is_instance_valid(q.hat.mi):
		q.hat.mi.global_transform = q.initial
	q.erase("initial")


static func _front(c: Node, out: Array, g: Dictionary, t: float) -> void:
	var lead := float(c.wind.head(g))
	var tail := float(c.wind.tail(g))
	var axis: Vector3 = g.dir
	var frame := SolidPieces.basis_fwd(axis)
	var pink: bool = g.pink
	var ribbons := 13 if g.ring else 7
	for i in ribbons:
		var a := i * TAU / ribbons
		var d := Vector3(cos(a), 0.0, sin(a)) if g.ring else axis
		var across := d.cross(UP) if g.ring else frame.x
		var lift := UP if g.ring else frame.y
		for j in 22:
			var u := j / 21.0
			var distance := lerpf(tail, lead, u)
			var angle := a - u * 5.31 + t * 8.53
			var width := 0.229 + (0.176 if g.ring else distance * tan(float(g.half)) * 0.72)
			var arch := across * cos(angle) + lift * sin(angle) * 0.68
			var p: Vector3 = g.from + d * distance + arch * width * (1.0 if i > 0 else 0.216)
			var size := (0.077 + 0.078 * u) * (1.2 if g.ring else 1.0)
			out.append(VoxelShape.cube(p, size, ROSE if pink and i == 0 else (WHITE if j % 4 else FROST), 0.61 + u * 0.63))
			if pink and i % 3 == 1 and j % 2 == 1:
				out.append(VoxelShape.cube(p - arch * 0.093, size * 0.68, ROSE, 1.22))


static func _whirl(out: Array, a: Vector3, h: float, width: float, t: float, n: int) -> void:
	for k: float in [1.0, -1.0]:
		for i in n:
			var u := i / float(n)
			var angle := u * TAU * 2.35 + t * 5.4
			var d := Vector3(cos(angle), 0.0, sin(angle)) * k
			var r := width * (0.28 + 0.72 * u)
			var p := a + d * r + UP * h * u
			out.append(VoxelShape.cube(p, 0.071 + 0.057 * u, WHITE if k > 0.0 else FROST, 0.97))
			if i % 2 == 0:
				out.append(VoxelShape.cube(p - d * r * 0.63, 0.076, ROSE if i % 4 else SILK, 1.37))
	for i in 15:
		var u := fposmod(i / 15.0 + t * 1.21, 1.0)
		var way := Vector3.RIGHT.rotated(UP, i * 2.399 + t * 5.2)
		var a2 := a + way * width * (1.0 - u * 0.72) + UP * u * u * h * 0.63
		out.append(VoxelShape.cube(a2, 0.11 - u * 0.053, SILK if i % 3 else WHITE, 0.43))


static func _bow(out: Array, a: Vector3, side: Vector3, t: float, spin: float) -> void:
	var axis := side.rotated(UP, spin * sin(t * 4.2) * 0.34)
	for k: float in [-1.0, 1.0]:
		for i in 12:
			var u := i / 11.0
			var p := a + axis * k * (u - 0.5) * 0.85 + UP * k * (0.084 + sin(PI * u) * 0.072)
			out.append(VoxelShape.cube(p, 0.076, ROSE if i < 9 else WHITE, 1.3))
			if i == 11:
				for j: float in [-1.0, 1.0]:
					out.append(VoxelShape.cube(p - axis * k * 0.074 + UP * 0.076 * j, 0.082, ROSE, 1.39))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var d: Vector3 = c.flat_aim()
	var side := d.cross(UP)
	for g: Dictionary in c.wind.gusts:
		_front(c, out, g, t)
	for i in c.vanes.size():
		var foot: Vector3 = c.vanes[i]
		if c.spec.form == "raise":
			_whirl(out, foot, float(c.cfg.height_m) * 1.25, 1.16, t, 61)
			continue
		_whirl(out, foot, float(c.cfg.height_m), 0.366, t + i * 0.28, 26)
		if i % 2 == 0:
			_bow(out, foot + UP * 1.34, side, t + i, 1.0)
	if not c.trap.is_empty():
		var a: Vector3 = c.trap.at + UP * 0.065
		for k: float in [-1.0, 1.0]:
			for i in 24:
				var u := i / 23.0
				var p := a + side * k * 0.86 * sin(u * TAU) + d * k * (u - 0.5) * 1.33
				out.append(VoxelShape.cube(p, 0.129, WHITE if i % 3 else SILK, 0.81))
		_whirl(out, a, 0.59, 0.41, t, 24)
	if c.coat > 0.0 and is_instance_valid(c.source):
		_whirl(out, c.source.torso.global_position - UP * 0.56, 1.28, 0.534, t, 31)
	for b: Dictionary in c.breezes:
		if not is_instance_valid(b.f):
			continue
		var u := minf(1.0, (t - float(b.start)) / float(c.cfg.pass_s))
		for i in 28:
			var dir := side.rotated(UP, i * 2.399 + u * 6.41)
			var p: Vector3 = b.f.torso.global_position + dir * (0.31 + u * 0.286) + b.d * u * 0.56 + UP * sin(i * 1.2 + u * PI) * 0.46
			out.append(VoxelShape.cube(p, 0.096 - u * 0.057, FROST if i % 4 else WHITE, 0.71))
	for q: Dictionary in c.turns:
		var a := Sight.point(q.f)
		if a.is_finite():
			_bow(out, a + UP * 0.484, side, t, q.spin)
			for i in 21:
				var u := i / 20.0
				var v := side.rotated(UP, (t * 4.43 - u * 5.42) * float(q.spin))
				var p := a + v * 0.363 + UP * (0.041 + sin(u * TAU + t * 6.35) * 0.14)
				out.append(VoxelShape.cube(p, 0.084 - u * 0.059, ROSE if i % 3 else WHITE, 1.16))


static func glows(c: Node) -> Array:
	var lamps := []
	for q: Dictionary in c.turns:
		if is_instance_valid(q.f):
			lamps.append({"at": q.f.torso.global_position + UP * 0.46, "e": 1.17, "r": 1.86, "c": ROSE})
			if lamps.size() == 3:
				break
	if lamps.is_empty() and not c.vanes.is_empty():
		lamps.append({"at": c.vanes.front() + UP, "e": 1.19, "r": 2.13, "c": FROST})
	return lamps
