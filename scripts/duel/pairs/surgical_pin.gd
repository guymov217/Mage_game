extends Node3D
## A pin belongs to the limb, never the short-lived spell that set it.
## One additive mass receipt is returned exactly once on extraction.
const TAG := &"ord_bone_pin"
const STEEL := Color("bad3e2")
const MINT := Color("a3ffa9")
var limb: VoxelPart
var patient: Fighter
var load_kg := 0.0


func fit(f: Fighter,p: VoxelPart,origin: Vector3) -> void:
	limb = p
	patient = f
	load_kg = Tuning.f("metal.lodge_mass")
	p.mass += load_kg
	p.set_meta(TAG,self)
	p.add_child(self)
	var local := p.to_local(origin)
	var normal := Vector3.BACK if local.z>=0.0 else Vector3.FORWARD
	position = normal*p.half_ext.z
	if DisplayServer.get_name()=="headless":
		return
	var shape := VoxelShape.new()
	shape.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(shape)
	var cubes := []
	var half := minf(0.114,p.half_ext.y*0.71)
	for i in 7:
		var pt := Vector3.UP*lerpf(-half,half,i/6.0)
		cubes.append(VoxelShape.cube(pt,0.044,STEEL,0.07))
		if i in [0,6]:
			cubes.append(VoxelShape.cube(pt+normal*0.026,0.059,MINT,0.55))
	shape.set_cubes(cubes)


func _refund() -> bool:
	if not is_instance_valid(limb) or not limb.has_meta(TAG) or limb.get_meta(TAG)!=self:
		return false
	limb.remove_meta(TAG)
	limb.mass = maxf(0.001,limb.mass-load_kg)
	load_kg = 0.0
	return true


func extract() -> bool:
	var spent := _refund()
	queue_free()
	return spent


func _physics_process(_dt: float) -> void:
	if not is_instance_valid(patient) or not patient.alive or not is_instance_valid(limb) or limb.fighter!=patient or limb.missing or limb.severed or limb.hp<=0.0:
		extract()


func _exit_tree() -> void:
	_refund()
