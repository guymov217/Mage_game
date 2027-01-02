extends Node3D
## The hand that holds a piece of furniture (PartyHeave), drawn: one CLOSED, still violet ring of cubes round its middle with a
## dark ring inside it, as many notches in the holder's hat colour as his seat's number, a small copy of it at his wand's tip,
## and a dead straight row of faint beads between the two. It closes at the grip, tightens when the throw is decided, flies
## with the thing and breaks into arcs that fall at the burst. Nothing streams, turns or swirls: that is air's.
## A refusal is the same ring, open: it does not close, and drops off. For the eye and ear only.
const CUBE := 0.05
const CLOSE_S := 0.13
const SNAP_S := 0.5
const ARCS := 9
const GAP := 0.24          # the share of an open ring that is missing


class Ring extends Node3D:
	var thing: Breakable
	var holder: Wizard
	var age := 0.0
	var state := "close"     # close, hold, lock, fly, snap, refuse
	var since := 0.0
	var wide := 1.0
	var middle := 0.5
	var notches := 1
	var hat := Color.WHITE
	var belt := VoxelShape.new()
	var cord := VoxelShape.new()
	var knot := VoxelShape.new()
	var _at := Transform3D.IDENTITY

	func _init() -> void:
		top_level = true
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		for s: VoxelShape in [belt, cord, knot]:
			add_child(s)

	func go(to: String) -> void:
		if state in ["snap", "refuse"]:
			return
		state = to
		since = 0.0
		if to in ["fly", "snap"]:
			cord.visible = false
			knot.visible = false
		if to == "snap":
			belt.set_cubes(_cubes(0.0))

	## `off`: how far the arcs have come apart (0 closed).
	func _cubes(off: float) -> Array:
		var pal := VfxPalette.get_default()
		var core := pal.color("telekinesis", "core")
		var body := pal.color("telekinesis", "body")
		var edge := pal.color("telekinesis", "edge")
		var out := []
		var n := ceili(TAU * wide / (CUBE * 1.02))
		var open := state == "refuse"
		var glow := 1.7 if state == "lock" else 0.9   # (more, and the violet burns out to white)
		for k in n:
			var u := float(k) / n
			if open and u > 1.0 - GAP:
				continue
			var a := TAU * u
			var arc := int(u * ARCS)
			var mid := TAU * (arc + 0.5) / ARCS
			var way := Vector3(cos(mid), 0, sin(mid)) * off * (0.8 + 0.1 * (arc % 3)) + Vector3.DOWN * off * off * (1.3 + 0.35 * (arc % 4))
			var p := Vector3(cos(a), 0, sin(a))
			var notch := false
			for i in notches:
				notch = notch or absi(k - (4 + i * 5)) <= 1
			out.append(VoxelShape.cube(p * wide + way, CUBE * (1.45 if notch else 1.0), hat if notch else (edge if open else (body if k % 5 else core)), 0.9 if notch else (0.35 if open else glow), 0.0))
			if k % 5 != 2:   # (the dark heart)
				out.append(VoxelShape.cube(p * (wide - CUBE * 1.15) + way, CUBE * 0.9, edge.darkened(0.55), 0.0, 0.0))
		return out

	## Where the thing is, as long as it is.
	func look() -> void:
		if is_instance_valid(thing) and thing.is_inside_tree() and not thing.broken:
			var x := thing.get_global_transform_interpolated()
			_at = Transform3D(x.basis.orthonormalized(), x * (Vector3.UP * middle))

	func _process(dt: float) -> void:
		age += dt
		since += dt
		look()
		belt.global_transform = _at
		match state:
			"close":
				var u := clampf(since / CLOSE_S, 0.0, 1.0)
				belt.scale = Vector3.ONE * lerpf(1.5, 1.0, u * u)
				if u >= 1.0:
					go("hold")
			"lock":
				belt.scale = Vector3.ONE * lerpf(1.0, 0.93, clampf(since / 0.08, 0.0, 1.0))
			"snap", "refuse":
				var u := since / SNAP_S
				if u >= 1.0:
					queue_free()
					return
				if state == "snap":
					belt.set_cubes(_cubes(u))
				else:
					belt.global_position += Vector3.DOWN * maxf(0.0, u - 0.3) * 1.3 * middle
					belt.scale = Vector3.ONE * (1.25 - 0.1 * minf(1.0, u / 0.2))
				belt.set_fade(1.0 - smoothstep(0.45, 1.0, u))
		if not cord.visible:
			return
		if not is_instance_valid(holder) or not is_instance_valid(holder.f) or state == "refuse":
			cord.visible = false
			knot.visible = false
			return
		var tip := holder.tip()
		var pal := VfxPalette.get_default()
		var to := _at.origin
		var way := (to - tip).normalized()
		var end := to - way * wide
		var far := maxf(0.0, (end - tip).dot(way))
		var beads := []
		for k in mini(90, int(far / 0.11)):
			beads.append(VoxelShape.cube(tip + way * (0.12 + k * 0.11), 0.018, pal.color("telekinesis", "body"), 0.8 if state == "lock" else 0.45, 0.0))
		cord.global_transform = Transform3D.IDENTITY
		cord.set_cubes(beads)
		var small := VoxelShape.ring(0.075, 14, 0.018, pal.color("telekinesis", "core"), 1.3, way)
		for i in notches:
			small.append(VoxelShape.cube((small[i * 2][0] as Vector3) * 1.25, 0.026, hat, 0.9, 0.0))
		knot.set_cubes(small)
		knot.global_transform = Transform3D(Basis.IDENTITY, tip + way * 0.09)


var _hint: VoxelShape
var _hinted: Breakable


func ring(b: Breakable, w: Wizard, open := false) -> Ring:
	var r := Ring.new()
	r.thing = b
	r.holder = w
	var half := Vector2.ZERO
	for box: Array in b.call(&"boxes"):
		half = half.max(Vector2(absf(box[1].x) + box[0].x * 0.5, absf(box[1].z) + box[0].z * 0.5))
	r.wide = half.length() + 0.09
	r.middle = float(b.call(&"tall")) * 0.5
	r.notches = w.slot + 1 if is_instance_valid(w) else 1
	r.hat = WizardLook.hat_color(w).lightened(0.15) if is_instance_valid(w) else Color.WHITE
	if open:
		r.state = "refuse"
	r.look()   # (at once: the blow that follows a refusal may break it in this very step)
	add_child(r)
	r.belt.set_cubes(r._cubes(0.0))
	return r


## Corner marks on a piece his drawn telekinetic Bolt would lift, for his own eyes: null takes them off.
func hint(b: Breakable) -> void:
	if b == _hinted and (b == null or is_instance_valid(_hint)):
		return
	_hinted = b
	if is_instance_valid(_hint):
		_hint.queue_free()
	_hint = null
	if b == null:
		return
	var box := AABB(Vector3.ZERO, Vector3.ZERO)
	for s: Array in b.call(&"boxes"):
		box = box.merge(AABB(s[1] - s[0] * 0.5, s[0]))
	box = box.grow(0.05)
	var c := VfxPalette.get_default().color("telekinesis", "core")
	var out := []
	for i in 8:
		var q := box.get_endpoint(i)
		var inward := (box.get_center() - q).sign()
		out.append(VoxelShape.cube(q, 0.035, c, 1.2, 0.0))
		for k in range(1, 4):
			for axis: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
				out.append(VoxelShape.cube(q + axis * inward * 0.038 * k, 0.026, c, 1.0, 0.0))
	_hint = VoxelShape.new()
	b.add_child(_hint)
	_hint.set_cubes(out)
