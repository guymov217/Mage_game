extends Node
var t


func test_release_between_scene_removal_and_free() -> void:
	var sim:=SolidPieces.new()
	var limb:=VoxelPart.new()
	var p:=SolidPieces.Piece.new()
	p.state=SolidPieces.LODGED
	p.basis=Basis(Vector3.UP,0.63)
	p.pos=Vector3(11.25,1.42,-7.61)
	p.prev=Vector3(11.22,1.42,-7.6)
	p.last_pv=Vector3(1.4,0.0,0.55)
	p.local.origin=Vector3(0,0.05,0)
	p.hits=1
	p.part=limb
	var last:=Transform3D(p.basis,p.pos)
	t.eq(sim.world_xform(p),last,"detached part uses last world pose")
	t.eq(sim.world_xform(p,true),last,"no interpolation toward world origin")
	sim._ride(p,1.0/120.0)
	t.check(p.state==SolidPieces.LOOSE and p.part==null,"orphan drops")
	t.check(p.pos.distance_to(last.origin)<0.2 and p.prev==p.pos,"drop near the last contact")
	t.check(p.vel==p.last_pv and p.hits==1 and sim.stats.fell_out==1,"no second blow")
	limb.free()
	sim.free()
