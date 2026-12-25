extends RefCounted
## A place ON a body that matter clings to, and where it is now. A wizard's part is stiff, so it is a point of that part. A
## creature's body bends between its joints: there it is one CELL of its flesh, found at the contact (Creature._nearest) and
## asked for its place each time (Creature.cell_world). When that cell is chipped off, the matter there comes off with it.
var f: Fighter
var part: VoxelPart
var gone := false
var _at := Vector3.ZERO              # in the part's frame
var _n := Vector3.UP
var _cell := Vector3i(-1, -1, -1)


func _init(body: Fighter, limb: VoxelPart, at: Vector3, out: Vector3) -> void:
	f = body
	part = limb
	if f is Creature and not at.is_finite():
		return        # (of_cell names it)
	if f is Creature:
		_cell = (f as Creature)._nearest(at)
		part = (f as Creature).body_for((f as Creature)._section(_cell)) if _cell.x >= 0 else limb
		_n = part.global_basis.inverse() * out
	else:
		_at = part.to_local(at)
		_n = part.global_basis.inverse() * out


## A place on one known cell of a beast's flesh.
static func of_cell(a: Creature, key: Vector3i, way: Vector3) -> RefCounted:
	var l = new(a, a.torso, Vector3.INF, way)
	l._cell = key
	l.part = a.body_for(a._section(key))
	l._n = l.part.global_basis.inverse() * way.normalized()
	return l


func holds() -> bool:
	if gone or not is_instance_valid(f) or not is_instance_valid(part) or part.severed or part.missing:
		return false
	return not f is Creature or (f as Creature).visual.cells.has(_cell)


func at() -> Vector3:
	return (f as Creature).cell_world(_cell) + out() * float((f as Creature).visual.voxel_m) * 0.5 if f is Creature else part.to_global(_at)


func out() -> Vector3:
	return (part.global_basis * _n).normalized()


## A frame that turns with the limb: Y along what sticks out of it.
func frame() -> Transform3D:
	var y := out()
	var x := part.global_basis.z.cross(y)
	x = x.normalized() if x.length() > 0.05 else y.cross(Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), at())
