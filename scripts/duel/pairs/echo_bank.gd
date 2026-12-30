extends RefCounted
## Only the wall can play the last note. Sample the approaching body
## before the solver arrests it. A single contact consumes the flight.
const Stone := preload("res://scripts/duel/party_throw.gd")


static func start(c: Node,f: Fighter) -> Dictionary:
	return {"f":f,"end":c.age+0.76,"incoming":Vector3.ZERO}


static func step(c: Node,q: Dictionary) -> bool:
	if c.retired or q.is_empty() or c.age>=q.end or not is_instance_valid(q.f):
		return false
	var f: Fighter = q.f
	if not f.alive or f.state!="down" or not c.eligible(f) or is_instance_valid(f.grabbed_by):
		return false
	# A raised arm can brace against the wall before the torso slows.
	if q.has("brace") and (not is_instance_valid(q.brace) or c.age>q.until):
		return false
	var hit := Stone.contact(f,q.incoming,q.get("brace"),1.94)
	if q.has("brace") and hit.is_empty():
		return false
	if hit.is_empty():
		q.incoming = Knockback.com_velocity(f)
		return true
	var away: Vector3 = hit.normal.slide(Vector3.UP).normalized()
	# A shove spent while the body is still flying into a braced
	# arm just slows the fall. Let the solver absorb that movement.
	# Require uninterrupted contact on the same wall. Never store
	# an impulse or add a second one after the body has separated.
	if str(hit.part.part_name) in ["upperArmL","upperArmR","forearmL","forearmR"] and Knockback.com_velocity(f).dot(away)<-1.6:
		if not q.has("brace"):
			q["brace"] = hit.wall
			q["until"] = c.age+0.13
		return true
	# Return only a portion of incoming speed. Account for velocity
	# already restored by physics. No second hit or new fall timer.
	var speed := minf(2.34,float(hit.speed)*0.74)
	var limit := minf(Tuning.f("combo.max_push"),float(c.home.room.limits().dv_mps))
	var dv := clampf(speed-Knockback.com_velocity(f).dot(away),0.0,limit)
	if dv>0.0:
		var impulse := Knockback._cap(f,away*dv)
		for part: VoxelPart in f.parts:
			if is_instance_valid(part) and not part.severed and not part.missing:
				part.apply_central_impulse(impulse*part.mass)
	c.note("bank_wall",{"at":hit.at,"normal":hit.normal,"part":str(hit.part.part_name),"speed":hit.speed})
	if DisplayServer.get_name()!="headless":
		Sfx.play("bell",hit.at,0.43)
		if not c.quiet and is_instance_valid(Fx.current) and not Fx.current.headless:
			var music := Chord.new()
			Fx.current.add_child(music)
			music.global_position = hit.at+away*0.07
			music.launch(away)
	return false


## Three readable little quavers fan out from the actual impact,
## with no collision layer or influence on the aim ray.
class Chord extends Node3D:
	var t := 0.0
	var kicks: Array[Vector3] = []

	func launch(away: Vector3) -> void:
		var side := Vector3.UP.cross(away)
		for sign_ in [-1,0,1]:
			var mark := VoxelShape.new()
			add_child(mark)
			var ink := Color("ffbf46") if sign_ else Color("64eaff")
			var cubes := []
			for i in 5:
				cubes.append(VoxelShape.cube(Vector3(0.07,i*0.066,0.0),0.075,ink,1.18))
			cubes.append(VoxelShape.cube(Vector3(0.14,0.25,0.0),0.084,ink,1.25))
			cubes.append(VoxelShape.cube(Vector3(0.19,0.20,0.0),0.07,ink,1.16))
			cubes.append(VoxelShape.cube(Vector3(-0.014,0.0,0.0),0.151,ink,1.22))
			cubes.append(VoxelShape.cube(Vector3(-0.087,-0.022,0.0),0.118,ink,1.16))
			mark.set_cubes(cubes)
			kicks.append(away*1.38+side*float(sign_)*1.86+Vector3.UP*(3.45 if sign_ else 4.54))

	func _process(dt: float) -> void:
		t += dt
		if t>=0.74:
			queue_free()
			return
		var cam := get_viewport().get_camera_3d()
		if cam==null:
			return
		for i in kicks.size():
			var note := get_child(i) as Node3D
			note.position = kicks[i]*t+Vector3.DOWN*5.67*t*t
			var angle := 0.53*sin(t*11.0+i*1.5)
			var size := maxf(0.01,1.0-smoothstep(0.4,0.74,t))
			note.global_basis = cam.global_basis.orthonormalized().rotated(cam.global_basis.z.normalized(),angle).scaled(Vector3.ONE*size)
