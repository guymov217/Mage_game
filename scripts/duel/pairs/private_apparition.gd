extends "res://scripts/duel/pairs/silent_twin.gd"
## Pose and material are borrowed. Neither the caster's own mesh nor
## an observer camera has its visibility bits changed here.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
var mask := 0
var sign_mesh: VoxelShape


func _copy(mesh: GeometryInstance3D,centre: Vector3) -> void:
	super(mesh,centre)
	var row: Dictionary = _pieces.get(mesh.get_instance_id(),{})
	if not row.is_empty():
		row.image.layers = mask
		row.image.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func draw_sign(f: Fighter,caster: Wizard,clock: float,quiet: bool) -> void:
	if not is_instance_valid(caster) or not is_instance_valid(f.torso):
		return
	if not is_instance_valid(sign_mesh):
		sign_mesh = VoxelShape.new()
		sign_mesh.layers = mask
		# The bright tip is a separate draw on VoxelShape's Energy
		# child. Geometry masks are local to each renderer.
		sign_mesh.light.layers = mask
		sign_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sign_mesh)
	var root := caster.tip()-f.torso.global_position
	var dir := Vector3(sin(caster.face_yaw),0.0,cos(caster.face_yaw))
	var side := dir.cross(Vector3.UP)
	var trail := []
	var u := 0.68 if quiet else fposmod(clock*0.93,1.0)
	var last := root
	for j in 16:
		var v := j/15.0
		var point := root+dir*(0.08+0.28*v)+side*(sin(v*TAU)*0.23)+Vector3.UP*sin(v*TAU*2.0)*0.14
		if v<=u:
			Ink.line(trail,last,point,0.034,Color("e8aaff"),0.96)
		last = point
	if u>0.79:
		var a := last+dir*(u-0.79)*7.21
		Ink.line(trail,a,a+dir*0.22,0.066,Color("fff0ff"),1.22)
	if not trail.is_empty():
		trail.append(VoxelShape.cube(trail.back()[0],0.052,Color("fff0ff"),1.25,0.0))
	sign_mesh.set_cubes(trail)
