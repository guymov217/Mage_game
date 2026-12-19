class_name ClothFlap
extends Node3D
## A flap of cloth left hanging by a long cut (docs/DESIGN.md "דשים וחריצים"; docs/tech/clothes.md 2.8): the cells beside
## the slit, on the side that hangs, drawn on their own and swung about the uncut edge (the hinge) by one damped angle:
## gravity and his own moves pull it, it peels away from him and never into him, never stiff (but frozen: then it holds
## its angle). Under it the linen shows (ClothSurface: its cells are flagged in a flap). A sharp move tears it off, as
## does a 7th flap on him (the oldest) or a flap over his wand hand (at once): it falls as a ClothPiece. Local drawing,
## one angle each (a few µs a frame).

static var _seq := 0

var surf: ClothSurface
var part: VoxelPart
var owner_f: Node
var cells: PackedInt32Array = PackedInt32Array()
var looks: Array = []           # [[part-local Transform3D, Color]]
var hinge := Vector3.ZERO       # part frame
var axis := Vector3.RIGHT
var arm := Vector3.DOWN         # from the hinge to its middle at rest (part frame)
var away := 1.0                 # the sign of the angle that peels it off him
var ang := 0.0
var vel := 0.0
var seq := 0
var torn := false
var _vel_was := Vector3.ZERO
var _seen := false
var swing: Node3D = null
var mmi: MultiMeshInstance3D = null


static func make(s: ClothSurface, looks_world: Array, hinge_: Vector3, axis_: Vector3, f: Node) -> ClothFlap:
	var p := s.p
	if p == null or not p.is_inside_tree():
		return null
	var fl := ClothFlap.new()
	fl.name = "ClothFlap"
	fl.surf = s
	fl.part = p
	fl.owner_f = f
	fl.hinge = hinge_
	fl.axis = axis_.normalized()
	_seq += 1
	fl.seq = _seq
	var inv := p.global_transform.affine_inverse()
	var mid := Vector3.ZERO
	for e in looks_world:
		var t: Transform3D = inv * (e[0] as Transform3D)
		fl.looks.append([t, e[1]])
		fl.cells.append(int(e[2]))
		mid += t.origin
	mid /= float(maxi(1, looks_world.size()))
	var r := mid - hinge_
	fl.arm = r - fl.axis * r.dot(fl.axis)
	# (Which way of turning takes it off him: its middle moves out from the part's line.)
	var out := Vector3(mid.x, 0.0, mid.z)
	var turned := fl.arm.rotated(fl.axis, 0.1)
	fl.away = 1.0 if (turned - fl.arm).dot(out) >= 0.0 else -1.0
	fl.top_level = true
	p.add_child(fl)
	p.draw_with.append(fl)
	fl.global_transform = p.global_transform
	fl.swing = Node3D.new()
	fl.swing.position = hinge_
	fl.add_child(fl.swing)
	if DisplayServer.get_name() != "headless":
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = FineBody._box(s.lay.fsz)
		mm.instance_count = fl.looks.size()
		for k in fl.looks.size():
			var t: Transform3D = fl.looks[k][0]
			mm.set_instance_transform(k, Transform3D(t.basis, t.origin - hinge_))
			var c: Color = fl.looks[k][1]
			mm.set_instance_color(k, Color(c.r, c.g, c.b, 1.0))
			mm.set_instance_custom_data(k, VoxelPart.kind_data(8, 0, 0))
		fl.mmi = MultiMeshInstance3D.new()
		fl.mmi.multimesh = mm
		fl.mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		fl.swing.add_child(fl.mmi)
	return fl


func frozen() -> bool:
	for s in cells:
		if surf.has(s, ClothSurface.FROZEN):
			return true
	return false


func _physics_process(dt: float) -> void:
	if torn or part == null or not is_instance_valid(part) or part.severed:
		return
	global_transform = part.global_transform   # (drawn on its own, it goes where his part goes)
	var v := part.linear_velocity
	var acc := (v - _vel_was) / maxf(dt, 1e-5) if _seen else Vector3.ZERO
	_vel_was = v
	_seen = true
	if acc.length() > Tuning.f("cloth.flap_snap_mps2"):
		tear()
		return
	if frozen():
		return
	# The pendulum: gravity less his own acceleration, in the part's frame, on the flap's middle about the hinge.
	var g := part.global_transform.basis.orthonormalized().inverse() * (Vector3(0.0, -9.8, 0.0) - acc)
	var r := arm.rotated(axis, ang)
	var L := maxf(r.length(), surf.lay.fsz)
	var torque := r.cross(g).dot(axis) / L + away * Tuning.f("cloth.flap_peel")
	vel += (torque - Tuning.f("cloth.flap_damp") * vel) * dt
	ang += vel * dt
	# (Off him, never into him: from lying on him to cloth.flap_max_rad out.)
	var lo := minf(0.0, away * Tuning.f("cloth.flap_max_rad"))
	var hi := maxf(0.0, away * Tuning.f("cloth.flap_max_rad"))
	if ang < lo or ang > hi:
		ang = clampf(ang, lo, hi)
		vel = 0.0
	if swing != null:
		swing.transform = Transform3D(Basis(axis, ang), hinge)


## Its middle, in the world.
func centroid_world() -> Vector3:
	var mid := Vector3.ZERO
	for e in looks:
		mid += hinge + Basis(axis, ang) * ((e[0] as Transform3D).origin - hinge)
	mid /= float(maxi(1, looks.size()))
	return part.global_transform * mid


## Torn off: it falls as a piece; the linen stays shown under it.
func tear() -> void:
	if torn:
		return
	torn = true
	var world := []
	var b := Basis(axis, ang)
	for k in looks.size():
		var t: Transform3D = looks[k][0]
		var o := hinge + b * (t.origin - hinge)
		world.append([part.global_transform * Transform3D(b * t.basis, o), looks[k][1], cells[k]])
	for s in cells:
		surf.set_flag(s, ClothSurface.FLAP, false)
		surf.set_flag(s, ClothSurface.LINEN, true)
	surf.flaps.erase(self)
	var cl := ClothLayer.current
	if cl != null:
		var pc := ClothPiece.make(cl.get_parent(), world, surf.lay.fsz, "cloth", part.linear_velocity, seq, owner_f)
		if pc != null:
			cl.pieces.append(pc)
			cl._cap_pieces(owner_f as Fighter)
	part.draw_with.erase(self)
	queue_free()
