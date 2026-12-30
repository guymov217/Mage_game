extends VoxelShape
## Living stalk through the brass clasp. These are occupied cells in
## pot_heart.vox. The bough, clasp and both lobes can move independently.
## Decorative only. Neither the suspended stalk nor its leaves stop a spell.
const WOOD := Vector3i(68,65,37)
const HOOK := Vector3i(71,64,37)
const NECK := Vector3i(71,55,37)
const LEFT := Vector3i(68,45,38)
const RIGHT := Vector3i(74,45,36)
const BARK := Color("794029")
const SAP := Color("b0d34a")
const VINE := Color("517c26")
const BRASS := Color("eda233")
var sockets := PackedVector3Array()


func _strand(out: Array, a: Vector3, b: Vector3, width: float, tint: Color) -> void:
	var n := maxi(1,ceili(a.distance_to(b)/(width*0.72)))
	for i in n+1:
		var p := a.lerp(b,float(i)/n)
		out.append([p,width,tint.lightened(0.12) if i%3==1 else tint,0.06,0.8])


func update_pose(v) -> void:
	# posed_point includes both skinning and the pendulum rotation. Take
	# the coordinates back to this visual's space, including its recoil.
	var inv: Transform3D = v.transform.affine_inverse()
	sockets.clear()
	for cell: Vector3i in [WOOD,HOOK,NECK,LEFT,RIGHT]:
		sockets.append(inv*v.posed_point(cell))
	set_cubes(shape())


func shape() -> Array:
	var twig := sockets[0]
	var hook := sockets[1]
	var clasp := sockets[2]
	var lobe := sockets[3]
	var other := sockets[4]
	var across := (other-lobe).normalized()
	var up := (hook-clasp).normalized()
	var out := []
	_strand(out,twig,hook,0.21,BARK)
	_strand(out,hook,clasp,0.12,VINE)
	# The loop closes over the brass stopper. Glass shatters around it.
	for k in [-1.0,1.0]:
		var knot: Vector3 = hook.lerp(clasp,0.49)+across*0.115*k
		_strand(out,hook,knot,0.095,BRASS)
		_strand(out,knot,clasp,0.095,BRASS)
	var fork := clasp.lerp(lobe.lerp(other,0.5),0.45)
	_strand(out,clasp,fork,0.16,VINE)
	for tip: Vector3 in [lobe,other]:
		_strand(out,fork,tip,0.135,VINE)
		var leaf := fork.lerp(tip,0.5)
		var way := (tip-fork).slide(up).normalized()
		_strand(out,leaf,leaf+way*0.17+up*0.09,0.13,SAP)
		_strand(out,leaf+way*0.17+up*0.09,leaf+way*0.31+up*0.22,0.085,VINE)
	out.append([hook,0.245,BRASS,0.14,0.8])
	out.append([clasp,0.25,BRASS,0.14,0.8])
	return out
