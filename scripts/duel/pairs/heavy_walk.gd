extends "res://scripts/duel/pairs/prop_drop.gd"
## The nearest item keeps the caster's original line. Each audible
## footstep adds to the real impact mass, never to the paid cast budget.
const March := preload("res://scripts/duel/pairs/treading_bench.gd")
var treads := []
var landings := {}
var spent := {}


func _new_tool() -> Tool:
	return March.new()


func _choice(_at: Vector3,_r: float) -> Dictionary:
	var torso := source.torso.global_position
	var options := Supply.row(self,torso,torso,float(Tuning.value("combo.animation").prop_reach))
	for item: Dictionary in options:
		if _free_piece(item):
			return item
	return {}


func bolt() -> void:
	var point := ground(feet_point()+flat_aim()*0.68)
	if point.is_finite() and sees(ev.tip,point+UP*0.47):
		_point(point,float(cfg.bolt_m),1.0)


func burst() -> void:
	var point := ground(feet_point()+flat_aim()*0.83)
	if point.is_finite() and sees(ev.tip,point+UP*0.42):
		_point(point,float(cfg.burst_m),0.86)


func nova() -> void:
	_point(feet_point(),float(cfg.nova_m),0.76)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if _sampled or jet.is_empty():
		return
	_sampled = true
	var point := ground(feet_point()+flat_aim()*0.77)
	if point.is_finite() and sees(jet.from,point+UP*0.47):
		_point(point,float(cfg.bolt_m),0.86)


func _point(at: Vector3,r: float,k: float,wait := 0.0,single := 0) -> void:
	if not at.is_finite() or not sees(ev.tip,at+UP*0.48):
		return
	super(at,r,k,wait,single)


func _land(q: Dictionary) -> bool:
	# Only the moving collider is offensive. Spawning over a warning
	# cannot also deliver a sky impact.
	q.t = age
	q["end"] = age+0.25
	fields.append(q)
	note("landed",q.at)
	return true


func _open(q: Dictionary) -> void:
	super(q)
	if not is_instance_valid(walker):
		return
	walker.ready_at = age+0.044
	if spec.form=="nova":
		walker.reach = float(cfg.nova_m)
	elif spec.form=="burst":
		walker.reach = float(cfg.burst_m)
	elif spec.form in ["imbue","rune"]:
		walker.reach = float(q.r)+0.28
	if spec.form not in ["bolt","beam","wall","raise"]:
		walker.finish_at = age+1.02


func _walk_k(body: Tool) -> float:
	return clampf(body.weight*float(cfg.fight_k)*(body as March).impulse_k,0.22,0.89)


func smash(body: Tool,f: Fighter,p: VoxelPart) -> bool:
	if spec.form=="burst" and body.pilot==source and body.axis.dot((f.torso.global_position-body.global_position).slide(UP).normalized())<0.42:
		return false
	if landings.has(f.get_instance_id()):
		return false
	return super(body,f,p)


func _safe(b: Breakable,at: Vector3) -> bool:
	if not is_instance_valid(b) or b.broken or b.kind!="wood" or not b.get_meta(&"through",false) or b.is_queued_for_deletion() or not court.is_ancestor_of(b):
		return false
	var ignore: Array[RID] = [b.get_rid()]
	if is_instance_valid(walker):
		ignore.append(walker.get_rid())
	var line := PhysicsRayQueryParameters3D.create(at+UP*0.058,at-UP*float(cfg.safe_m),VoxelPart.LAYER_WORLD,ignore)
	var below := get_world_3d().direct_space_state.intersect_ray(line)
	return not below.is_empty() and below.normal.y>0.77 and below.position.y<at.y-0.26


func _fracture(body: March,at: Vector3,b: Breakable) -> void:
	var radius := Tuning.f("combo.heavy_walk.collapse_m")
	var world := get_world_3d().direct_space_state
	for i in 8:
		var point := at+Vector3.RIGHT.rotated(UP,TAU*i/8.0)*radius*0.77
		var below := world.intersect_ray(PhysicsRayQueryParameters3D.create(point+UP*0.18,point-UP*0.16,MASK,[body.get_rid()]))
		if below.is_empty() or below.collider==b or not below.collider is Breakable or below.normal.y<0.81:
			continue
		var piece := below.collider as Breakable
		if not _safe(piece,below.position) or spent.has(piece.get_instance_id()):
			continue
		var footprint := Growth.box_of(piece)
		if footprint.get_center().slide(UP).distance_to(at.slide(UP))>radius or footprint.size.x>2.0*radius or footprint.size.z>2.0*radius:
			continue
		spent[piece.get_instance_id()] = true
		piece.collapse(below.position,-UP,minf(budget,float(cfg.break_cap)))
		if spent.size()>=4:
			break
	if body.pilot==source:
		for f: Fighter in others():
			if not eligible(f,body.restrict_id) or struck.has(f.get_instance_id()) or flat_gap(f,at)>radius+0.18 or not mobile(f):
				continue
			if not sees(at+UP*0.12,f.torso.global_position):
				continue
			landings[f.get_instance_id()] = {"f":f,"y":f.torso.global_position.y,"air":false,"end":age+1.73}
	note("through",at)
	body.retire()


func stomp(body: March,at: Vector3,support: Variant) -> void:
	treads.append({"at":at,"born":age,"n":body.prints,"axis":body.axis,"k":body.impulse_k})
	if treads.size()>11:
		treads.pop_front()
	note("weight",body.kg)
	if body.prints%2==1:
		cue("rock_knock",at)
	if not support is Breakable or not _safe(support,at):
		return
	var b := support as Breakable
	var power := clampf(body.weight*body.impulse_k,0.52,2.32)
	var amount := minf(float(cfg.break_cap),budget*power*float(cfg.crush_share))
	if amount<Breakable.J_MIN:
		return
	b.struck(at,amount,-UP)
	note("board",amount)
	if b.broken:
		_fracture(body,at,b)


func _impact_floor(id: int) -> void:
	var q: Dictionary = landings[id]
	var f: Fighter = q.f
	if age>=float(q.end) or not eligible(f) or struck.has(id):
		landings.erase(id)
		return
	if f.in_air():
		q.air = true
		return
	var dy := float(q.y)-f.torso.global_position.y
	if not q.air or dy<0.23:
		return
	landings.erase(id)
	var p := leg(f)
	if not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return
	var h := blow(f,p,p.global_position,-UP,budget*float(cfg.fall_k)*clampf(dy,0.28,1.0),"gravity")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*0.71)
	pay_off(f,flat_aim(),float(cfg.push_mps)*0.38/maxf(0.1,Tuning.f("knockback.gain_hit")),Chart.coating(false,false),"gravity")
	note("pressure",id)
	note("fall",id)


func after(dt: float) -> void:
	super(dt)
	for id: int in landings.keys():
		_impact_floor(id)
	while not treads.is_empty() and age-float(treads.front().born)>0.57:
		treads.pop_front()


func busy() -> bool:
	return super() or not landings.is_empty() or not treads.is_empty()


func retire() -> void:
	landings.clear()
	treads.clear()
	super()


func details(out: Array) -> void:
	super(out)
	for t: Dictionary in treads:
		var side: Vector3 = t.axis.cross(UP)
		var base: Vector3 = t.at+side*(0.17 if int(t.n)%2 else -0.17)+UP*0.041
		var d: Vector3 = t.axis*(0.079+float(t.k)*0.046)
		Ink.line(out,base-d,base+d,0.115,Color("604477"),0.48)
		for j: int in [-1,1]:
			Ink.line(out,base+d,base+d*1.37+side*j*0.089,0.059,VIOLET,0.88)
