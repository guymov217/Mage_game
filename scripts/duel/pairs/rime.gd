extends RefCounted
## ICE ON A BODY. A shell that closes over some of his limbs and holds them stiff (VoxelPart.frozen_until: a frozen arm is a fifth of an
## arm). It is matter: it sits on the skin, bends with a beast's flesh, and comes off in plates. crack() breaks it off, thaw() lets it run away.
const Lodged := preload("res://scripts/duel/pairs/lodged.gd")
const Ice := preload("res://scripts/duel/pairs/crystal.gd")
const UP := Vector3.UP
var cast: Node3D
var f: Fighter
var parts: Array = []
var secs := 1.0
var t := 0.0
var thick := 1.0
var done := false
var _on: Array = []                  # a beast's cells: [Lodged, size]


func _init(owner: Node3D, body: Fighter, limbs: Array, seconds: float, at: Vector3, thick_ := 1.0) -> void:
	cast = owner
	f = body
	parts = limbs.filter(func(p): return is_instance_valid(p) and not p.severed and not p.missing)
	secs = seconds
	thick = thick_
	# (Frost takes four fifths of a leg's strength, and a man with both like that goes down at once. Ice round both legs is a mould: it bears him.
	# What keeps him from walking is the slow its owner lays on him.)
	var legs := ["L", "R"].map(func(side): return [f.by_name.get("thigh" + side), f.by_name.get("shin" + side)])
	var bears: bool = not f is Creature and legs.all(func(leg): return leg.any(func(q): return q in parts))
	for p: VoxelPart in parts:
		if not (bears and legs.any(func(leg): return p in leg)):
			p.frozen_until = maxf(p.frozen_until, VoxelPart.clock() + seconds)
			Fire.add_spot(p, "frost", seconds, p.global_position)      # (the spot freezes the limb too, at every tick)
		ClothLayer.frost(f, p, p.global_position, 1.0)
	if f is Creature:
		_grip_beast(at)


## Some fifty cells of its hide round the contact, each with a knob of ice that goes where the cell goes.
func _grip_beast(at: Vector3) -> void:
	var a := f as Creature
	var near := []
	var frames := a._frames()
	var reach := float(cast.cfg.get("rime_m", 0.7))
	for key: Vector3i in a.visual.cells:
		if (key.x * 3 + key.y * 5 + key.z * 7) % 5 == 0:
			var p := a.cell_world(key, frames)
			var d := p.distance_to(at)
			if d < reach:
				near.append([d, key, p])
	near.sort_custom(func(x, y): return x[0] < y[0] or (x[0] == y[0] and x[1] < y[1]))
	var mid := a.torso.global_position
	for q: Array in near.slice(0, 52):
		_on.append([Lodged.of_cell(a, q[1], (q[2] as Vector3) - mid), 0.1 + 0.05 * Ice.rnd(_on.size(), 3)])


func step(dt: float) -> bool:
	t += dt
	if not is_instance_valid(f) or not f.alive or (t > secs and not done):
		done = true
	return not done


func _free() -> void:
	done = true
	for p: Variant in parts:
		if is_instance_valid(p):
			p.frozen_until = 0.0
			p.spots = p.spots.filter(func(s): return s.kind != "frost")


## It breaks: plates fly off him, away from the blow.
func crack(way: Vector3) -> void:
	_free()
	if not is_instance_valid(f) or not is_instance_valid(f.torso):
		return
	cast.cue("ice_crack", f.torso.global_position)
	for c: Array in _cubes():
		if Ice.rnd(cast.bits.size(), 5) < 0.55:
			var out := ((c[0] as Vector3) - f.torso.global_position).slide(UP).normalized()
			cast.fling(c[0], (out * 1.6 + way * 2.4 + UP * 1.8) * (0.6 + 0.8 * Ice.rnd(cast.bits.size(), 7)), float(c[1]) * 1.15, c[2], 0.0, 1.5, 1.0)


func thaw() -> void:
	_free()
	for p: Variant in parts:
		if is_instance_valid(p) and is_instance_valid(Matter.current):
			Matter.current.wet_part(p, 0.4)


func _cubes() -> Array:
	var out := []
	var u := clampf(t / 0.16, 0.0, 1.0)
	if f is Creature:
		for q: Array in _on:
			if q[0].holds():
				out.append(VoxelShape.cube(q[0].at() + q[0].out() * float(q[1]) * 0.35, float(q[1]) * u * thick, Ice.ICE[out.size() % 4] if out.size() % 3 else Ice.CORE, 0.0, 1.0, 1.0))
		return out
	var n := 0
	for p: Variant in parts:
		n += 1
		if not is_instance_valid(p) or p.severed:
			continue
		var tr: Transform3D = p.global_transform.orthonormalized()
		var h: Vector3 = p.half_ext
		var rows := maxi(2, int(h.y * 2.0 / 0.12))
		for y in rows:
			for i in 8:
				var id := n * 97 + y * 8 + i
				var a := TAU * i / 8.0 + 0.39 * (y % 2)
				var bulge := 0.02 + 0.045 * Ice.rnd(id, 1) * thick
				var v := Vector3(signf(cos(a)) * minf(h.x, absf(cos(a)) * h.x * 1.41) + cos(a) * bulge, lerpf(-h.y, h.y, (y + 0.5) / rows), signf(sin(a)) * minf(h.z, absf(sin(a)) * h.z * 1.41) + sin(a) * bulge)
				out.append(VoxelShape.cube(tr * v, (0.085 + 0.05 * Ice.rnd(id, 2)) * u * thick, Ice.CORE if Ice.rnd(id, 4) < 0.3 else Ice.ICE[id % 4], 0.0, 1.0, 1.0))
	return out


func paint(out: Array) -> void:
	if not done:
		out.append_array(_cubes())
