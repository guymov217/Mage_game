extends "res://scripts/duel/pairs/falling_bench.gd"
## A retreating target can always leave the chosen line. A captured
## prop may adopt a new line once, at ownership transfer.
var gait := 0.0
var impulse_k := 1.0
var prints := 0
var next_print := 0.0
var still_foot := false
var initial := 0.0


func assemble(c: Node3D,item: Dictionary,spot: Vector3,way: Vector3,only: int) -> void:
	super(c,item,spot,way,only)
	initial = kg
	still_foot = c.spec.form in ["burst","nova","rune","imbue"]
	if still_foot:
		reach = float(c.cfg.stomp_m)


func seize(who: Fighter) -> void:
	var original := pilot
	super(who)
	if not dead and pilot!=original and is_instance_valid(original) and is_instance_valid(original.torso):
		var way := (original.torso.global_position-global_position).slide(UP).normalized()
		if not way.is_zero_approx():
			axis = way
			side = axis.cross(UP)
		still_foot = false
		reach = minf(reach,float(pair.cfg.tool_m))


func _press(at: Vector3,base: Variant) -> void:
	prints += 1
	impulse_k = minf(Tuning.f("combo.heavy_walk.max_mass_mult"),1.0+prints*Tuning.f("combo.heavy_walk.mass_per_step"))
	kg = initial*impulse_k
	pair.stomp(self,at,base)


func step(dt: float) -> void:
	if dead:
		return
	if not is_instance_valid(pair) or pair.retired or not is_instance_valid(pilot) or not pilot.alive or pair.age>=finish_at or pair.age>=unbind_at:
		retire()
		return
	if pair.age<ready_at or pair.age<next_at:
		return
	var pace := Tuning.f("combo.heavy_walk.speed")
	var dest := global_position if still_foot else global_position+axis*pace*dt
	var probe := PhysicsRayQueryParameters3D.create(dest+UP*0.38,dest-UP*1.15,MASK,[get_rid()])
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(probe)
	if floor_hit.is_empty() or floor_hit.normal.y<0.62 or absf(floor_hit.position.y+0.42-global_position.y)>0.59:
		retire()
		return
	if prints==0 or (pair.age>=next_print if still_foot else gait>=float(pair.cfg.step_m)):
		gait = 0.0
		next_print = pair.age+float(pair.cfg.anchor_s)
		_press(floor_hit.position,floor_hit.collider)
		if dead:
			return
	if _engage() or still_foot:
		return
	dest.y = move_toward(global_position.y,float(floor_hit.position.y)+0.42+0.037*absf(sin(stride)),dt*4.2)
	var before := global_position
	move_and_collide(dest-before)
	var metres := global_position.distance_to(before)
	stride += metres*6.28
	gait += metres
	jammed = jammed+dt if metres<0.003 else 0.0
	if not _engage() and jammed>0.32:
		retire()


func paint(out: Array,t: float) -> void:
	super(out,t)
	if dead:
		return
	for i: int in mini(prints,6):
		var row := global_position-axis*0.17+UP*(0.21+i*0.069)
		Ink.line(out,row-side*0.19,row+side*0.19,0.086,Color("635485") if i%2 else STEEL,0.48)
		out.append(VoxelShape.cube(row+axis*0.14,0.072,Color("dfb4ff"),0.96))
