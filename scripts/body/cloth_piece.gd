class_name ClothPiece
extends RigidBody3D
## A piece of cloth cut, torn or burnt off a wizard (docs/DESIGN.md "חתיכות בד שנופלות"; docs/tech/clothes.md 2.7): light
## debris, drawn of the very cells it was on him, in his colours. It falls as a leaf does: the air's drag across it is
## far more than along it, so it turns broadside, glides and flutters (a steady sway, seeded by the event: deterministic),
## lands, lies flat and sleeps, then merges into the patch beside it and fades. A frozen piece is ice: no drag, it falls
## and bounces rigid. A burning piece chars and goes to ash. It collides with the ground and the rubble only, never a
## body, a weapon or a spell, and it is local drawing: never sent. Its own caps (ClothLayer: 16 a wizard, 48 in the
## arena), not Breakable's.

var kind := "cloth"           # cloth | ice | burn
var owner_f: Node = null
var age := 0.0
var still_t := 0.0
var asleep := false
var asleep_t := 0.0
var seed_k := 0.0
var area := 0.0
var cells_n := 0
var mmi: MultiMeshInstance3D = null
var fsz := 0.01


## A piece of `cells` ([[world Transform3D, Color, cell]]) of cells `size` across, of `kind`, moving at `v0`, seeded by
## `seed_i` (the op count: the same on every run), his (`f`).
static func make(host: Node, cells: Array, size: float, kind_: String, v0: Vector3, seed_i: int, f: Node) -> ClothPiece:
	if host == null or cells.is_empty() or not host.is_inside_tree():
		return null
	var c := Vector3.ZERO
	for e in cells:
		c += (e[0] as Transform3D).origin
	c /= float(cells.size())
	var B := _axes(cells, c)
	var pc := ClothPiece.new()
	pc.name = "ClothPiece"
	pc.kind = kind_
	pc.owner_f = f
	pc.fsz = size
	pc.cells_n = cells.size()
	pc.seed_k = float(absi(hash(seed_i)) % 1000) / 1000.0 * TAU
	pc.area = float(cells.size()) * size * size
	var lo := Vector3.ONE * 1e9
	var hi := -Vector3.ONE * 1e9
	var inv := B.inverse()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = FineBody._box(size)
	mm.instance_count = cells.size()
	for k in cells.size():
		var t: Transform3D = cells[k][0]
		var d := inv * (t.origin - c)
		lo = lo.min(d)
		hi = hi.max(d)
		var col: Color = cells[k][1]
		if kind_ == "ice":
			col = col.lerp(Fire.FROST, Tuning.f("cloth.ice_piece_frost"))
		elif kind_ == "burn":
			col = col.lerp(Fire.CHAR, Tuning.f("cloth.burn_piece_char"))
		mm.set_instance_transform(k, Transform3D(inv * t.basis, d))
		mm.set_instance_color(k, Color(col.r, col.g, col.b, 1.0))
		var cu := VoxelPart.kind_data(7 if kind_ == "ice" else 8, 0, 0)
		if kind_ == "burn":
			cu.g = Tuning.f("cloth.burn_piece_glow")
		mm.set_instance_custom_data(k, cu)
	if DisplayServer.get_name() != "headless":
		pc.mmi = MultiMeshInstance3D.new()
		pc.mmi.multimesh = mm
		pc.add_child(pc.mmi)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = ((hi - lo) + Vector3.ONE * size).max(Vector3.ONE * size)
	shape.shape = box
	shape.position = (hi + lo) * 0.5
	pc.add_child(shape)
	pc.mass = maxf(Tuning.f("cloth.piece_min_kg"), Tuning.f("cloth.areal_kg_m2") * pc.area * (Tuning.f("cloth.ice_mass_k") if kind_ == "ice" else 1.0))
	pc.collision_layer = 0
	pc.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_DEBRIS
	pc.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	pc.linear_damp = 0.0
	pc.angular_damp = Tuning.f("cloth.piece_spin_damp") if kind_ != "ice" else 0.5
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = Tuning.f("cloth.ice_bounce") if kind_ == "ice" else 0.0
	pc.physics_material_override = pm
	pc.can_sleep = false
	host.add_child(pc)
	pc.global_transform = Transform3D(B, c)
	pc.linear_velocity = v0
	return pc


## Its axes: x the longest way, z the way it is thinnest (its normal: the way the air pushes it).
static func _axes(cells: Array, c: Vector3) -> Basis:
	var xx := 0.0
	var yy := 0.0
	var zz := 0.0
	var xy := 0.0
	var xz := 0.0
	var yz := 0.0
	for e in cells:
		var d := (e[0] as Transform3D).origin - c
		xx += d.x * d.x
		yy += d.y * d.y
		zz += d.z * d.z
		xy += d.x * d.y
		xz += d.x * d.z
		yz += d.y * d.z
	var tr := xx + yy + zz + 1e-6
	# The smallest eigenvector: the largest of (tr I - C), by power steps from a fixed start (deterministic).
	var v := Vector3(0.31, 0.83, 0.47).normalized()
	for k in 24:
		var w := Vector3((tr - xx) * v.x - xy * v.y - xz * v.z, -xy * v.x + (tr - yy) * v.y - yz * v.z, -xz * v.x - yz * v.y + (tr - zz) * v.z)
		if w.length() < 1e-12:
			break
		v = w.normalized()
	var z := v
	var x := Vector3.UP.cross(z) if absf(z.y) < 0.95 else Vector3.RIGHT.cross(z)
	x = x.normalized()
	return Basis(x, z.cross(x), z).orthonormalized()


func _physics_process(dt: float) -> void:
	age += dt
	if asleep:
		asleep_t += dt
		if asleep_t > Tuning.f("cloth.patch_life_s"):
			queue_free()
		return
	var v := linear_velocity
	var sp := v.length()
	if kind != "ice" and sp > 1e-4:
		# The leaf: drag across it (its normal) far more than along it, a turn to fall broadside, a seeded sway.
		var nz := global_transform.basis.z.normalized()
		var vn := v.dot(nz)
		var vt := v - nz * vn
		var f := -nz * vn * absf(vn) * Tuning.f("cloth.drag_n") * area - vt * vt.length() * Tuning.f("cloth.drag_t") * area
		var sway := global_transform.basis.x.normalized() * sin(age * TAU * Tuning.f("cloth.flutter_hz") + seed_k) * Tuning.f("cloth.flutter_k") * sp * sp * area
		apply_central_force(f + sway)
		var want := v / sp * signf(vn if absf(vn) > 1e-4 else 1.0)
		apply_torque(nz.cross(want) * Tuning.f("cloth.turn_k") * sp * sp * area)
	if kind == "burn" and age > Tuning.f("cloth.ash_s"):
		queue_free()
		return
	if sp < Tuning.f("cloth.rest_speed") and angular_velocity.length() < Tuning.f("cloth.rest_spin") and age > Tuning.f("cloth.rest_min_age_s"):
		still_t += dt
		if still_t >= Tuning.f("cloth.rest_s"):
			_sleep()
	else:
		still_t = 0.0


## Lies still: frozen in place (static), then merged into an asleep piece beside it (one drawing for the patch).
func _sleep() -> void:
	asleep = true
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	var cl := ClothLayer.current
	if cl == null or mmi == null:
		return
	for other in cl.pieces:
		if other == self or not is_instance_valid(other) or not other.asleep or other.mmi == null or other.kind != kind:
			continue
		if other.global_position.distance_to(global_position) > Tuning.f("cloth.merge_m"):
			continue
		if other.cells_n + cells_n > Tuning.i("cloth.patch_cells_max"):
			continue
		other._take(self)
		cl.pieces.erase(self)
		queue_free()
		return


## The cells of `p` drawn in this one's drawing (a patch on the ground).
func _take(p: ClothPiece) -> void:
	var a := mmi.multimesh
	var b := p.mmi.multimesh
	var rel := global_transform.affine_inverse() * p.global_transform
	var n0 := a.instance_count
	var keep := []
	for k in n0:
		keep.append([a.get_instance_transform(k), a.get_instance_color(k), a.get_instance_custom_data(k)])
	for k in b.instance_count:
		keep.append([rel * b.get_instance_transform(k), b.get_instance_color(k), b.get_instance_custom_data(k)])
	a.instance_count = keep.size()
	for k in keep.size():
		a.set_instance_transform(k, keep[k][0])
		a.set_instance_color(k, keep[k][1])
		a.set_instance_custom_data(k, keep[k][2])
	cells_n += p.cells_n
	asleep_t = 0.0
