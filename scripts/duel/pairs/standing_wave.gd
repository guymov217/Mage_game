extends "res://scripts/duel/pairs/fire_front.gd"
## The travelling front owns the one injury. Reflection affects the
## subsequent lift. A second arc can never reset a control deadline.
const Chips := preload("res://scripts/duel/pairs/wave_debris.gd")
const Lift := preload("res://scripts/duel/pairs/sky_lift.gd")
const LILAC := Color("e6d8ff")
const OWNER := &"ord_standing_wave"
var nodes := {}


func start() -> void:
	hot_voice = false
	super()


func release_look() -> Dictionary:
	return {"chunks":[MINT,SKY],"light":LILAC,"sparks":[LILAC,MINT],"n":14}


func water(_at: Vector3,_r: float) -> void: pass
func arcane(_at: Vector3,_r: float) -> void: pass
func _control(_f: Fighter,_k: float) -> void: pass


func eligible(f: Fighter,single := 0) -> bool:
	if not super(f,single) or friend(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		if summoner_slot>=0 and (summoner_slot==source.slot or SpellHits.teammate(summoner_slot,source)):
			return false
	return true


func _reflect(a: Vector3,d: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(a,a+d*Tuning.f("combo.standing_wave.range_m"),VoxelPart.LAYER_WORLD)
	ray.hit_from_inside = true
	var wall := get_world_3d().direct_space_state.intersect_ray(ray)
	if wall.is_empty() or not wall.collider is StaticBody3D or wall.normal.dot(-d)<0.58 or absf(wall.normal.y)>0.52:
		return {}
	var at: Vector3 = wall.position
	if a.distance_to(at)<float(cfg.near_m):
		return {}
	return {"rid":wall.rid,"at":at-d*0.08}


func _present(q: Dictionary) -> bool:
	var at: Vector3 = q.wall.at
	var ray := PhysicsRayQueryParameters3D.create(q.at,at+q.d*0.21,VoxelPart.LAYER_WORLD)
	ray.hit_from_inside = true
	var h := get_world_3d().direct_space_state.intersect_ray(ray)
	return not h.is_empty() and h.rid==q.wall.rid and at.distance_to(h.position)<0.24


func _take(q: Dictionary) -> void:
	var spacing := Tuning.f("combo.standing_wave.node_m")
	var a: Vector3 = q.at
	var d: Vector3 = q.d
	var slots := []
	for i in range(1,int(cfg.debris_n)+1):
		var delta := float((i+1)>>1)*spacing
		var target := a+d*delta*(1.0 if i%2 else -1.0)
		if spec.form in ["nova","burst","raise"]:
			target = a+d.rotated(UP,TAU*i/int(cfg.debris_n))*spacing*1.29
		if not sees(a,target) or not sees(target,target+UP*float(cfg.hold_m)):
			continue
		if q.f!=source and target.distance_to(source.torso.global_position)<0.69:
			continue
		slots.append(target)
	if slots.is_empty():
		return
	for p: Breakable.Piece in Chips.candidates(self,a,float(cfg.chip_m)+spacing):
		if slots.is_empty():
			return
		var choice := -1
		var closest := float(cfg.chip_m)
		for i: int in slots.size():
			var at: Vector3 = slots[i]
			var gap := at.distance_to(p.global_position)
			if gap<closest and Chips.visible(self,p,at):
				closest = gap
				choice = i
		if choice<0:
			continue
		Chips.wake(p)
		p.set_meta(Chips.KEY,get_instance_id())
		q.chips.append({"p":p,"at":slots[choice]})
		slots.remove_at(choice)
		note("debris",p.get_instance_id())


func _free_piece(item: Dictionary) -> void:
	if is_instance_valid(item.p) and item.p.get_meta(Chips.KEY,0)==get_instance_id():
		item.p.remove_meta(Chips.KEY)


func _pieces(q: Dictionary,height: float,dt: float) -> void:
	for item: Dictionary in q.chips.duplicate():
		if not is_instance_valid(item.p) or item.p.get_meta(Chips.KEY,0)!=get_instance_id() or not Chips.available(self,item.p) or item.p.freeze:
			_free_piece(item)
			q.chips.erase(item)
			continue
		var p: Breakable.Piece = item.p
		var aim: Vector3 = item.at+UP*height
		if not Chips.visible(self,p,aim) or p.global_position.distance_to(aim)>float(cfg.chip_m)+1.3:
			_free_piece(item)
			q.chips.erase(item)
			continue
		var correction := ((aim-p.global_position)*6.1).limit_length(3.89)-p.linear_velocity
		var g := float(ProjectSettings.get_setting("physics/3d/default_gravity"))*p.gravity_scale
		var dv := correction*minf(1.0,dt*14.6)+UP*dt*g
		p.apply_central_impulse(dv*p.mass)


func _free(f: Fighter) -> bool:
	if not f.alive or not is_instance_valid(f.torso) or f.torso.freeze or Knockback.guarded(f) or f.holding!=null or is_instance_valid(f.grabbed_by) or DuelDodge.passing(f):
		return false
	if f.has_meta(&"floor_door_cast") or f.has_meta(&"ord_mooring") or f.has_meta(&"ord_treetop"):
		return false
	if f is Creature:
		return not f.boss and not f.reactor().guarded() and home.room.yields(f)>0.0
	return f.state=="stand"


func _suspend(f: Fighter,d: Vector3) -> void:
	var id := f.get_instance_id()
	if controlled.has(id) or f.has_meta(OWNER) or not _free(f):
		return
	var a := f.torso.global_position
	var reflector := _reflect(a,d)
	var span := Tuning.f("levitation.hang_s")*Tuning.f("combo.payload_share")
	if self.get_meta(&"rolled_receipt","")=="chaos+levitation":
		span *= preload("res://scripts/duel/pairs/wing_weight.gd").factor(self,f)
		if span<=0.0:
			return
	if f==source:
		if reflector.is_empty():
			return
	else:
		span *= clampf(float(home.room.dazes(f)),0.0,1.0)
		if span<0.09 or Tuning.i("combo.zone_control_hits")<1 or not RuneTrap.claim_control(f,span):
			return
	controlled[id] = true
	f.set_meta(OWNER,get_instance_id())
	var q := {"f":f,"at":a,"d":d,"wall":reflector,"chips":[],"caster":source.torso.global_position,"born":age,"until":age+span,"draw":0.0}
	nodes[id] = q
	if not reflector.is_empty():
		_take(q)
		note("node",id)
		cue("splinter_hum",a)
	else:
		note("drift",id)


func _thump(f: Fighter,p: VoxelPart,pt: Vector3,d: Vector3,k: float,_hot: bool,side_blow := false) -> bool:
	if not super(f,p,pt,d,k,false,side_blow):
		return false
	var axis := d.slide(UP).normalized()
	if axis.is_zero_approx() or spec.form in ["raise","rune","wall"]:
		axis = flat_aim()
	_suspend(f,axis)
	return true


func _touch_arc(q: Dictionary,old: float,now: float) -> void:
	if spec.form!="beam":
		super(q,old,now)
		return
	var prior := struck.duplicate()
	super(q,old,now)
	for id: int in struck:
		if not prior.has(id):
			if not q.has("passed"):
				q["passed"] = {}
			q.passed[id] = true
	if q.blocked or muted or prior.is_empty():
		return
	var passed: Dictionary = q.get("passed",{})
	var a: Vector3 = q.from
	var d: Vector3 = q.dir
	for f: Fighter in others():
		var id := f.get_instance_id()
		if not prior.has(id) or not eligible(f) or passed.has(id) or left_for(f)<0.17:
			continue
		var p := f.torso
		var pt := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
		var gap := (pt-a).dot(d)
		if gap<old or gap>=now or (pt-a).slide(d).length()>float(cfg.front_m):
			continue
		passed[id] = true
		q["passed"] = passed
		var scale_ := _path(a,pt)
		if scale_<=0.0 or warded(f,d,pt,"sound"):
			continue
		var h := blow(f,p,pt,d,budget*0.15*scale_,"sound")
		if h!=null:
			h.set_meta(&"bone_safe",true)
			h.set_meta(&"school_trial",true)
			eats(h,float(cfg.pit_m)*0.41*scale_)
			pay_off(f,d,0.47*scale_/maxf(0.1,Tuning.f("knockback.gain_hit")),{"kind":"plaster","colors":[MINT,LILAC,SKY],"fill":0.14,"emit":0.45},"sound")
			note("buffeted",id)


func imbue() -> void:
	super()
	_suspend(source,-flat_aim())


func _stop(id: int,why: String) -> void:
	var q: Dictionary = nodes[id]
	nodes.erase(id)
	for item: Dictionary in q.chips:
		_free_piece(item)
	if is_instance_valid(q.f) and q.f.get_meta(OWNER,0)==get_instance_id():
		q.f.remove_meta(OWNER)
	note(why,id)


func _drawing_back(f: Fighter) -> bool:
	if f==source or f is Creature or not is_instance_valid(duel) or f.slot<0 or f.slot>=duel.inputs.size():
		return false
	var ci: CasterInput = duel.inputs[f.slot]
	if not is_instance_valid(ci) or not ci.drawing or not is_instance_valid(ci.cam) or not is_instance_valid(ci.wizard) or ci.wizard.f!=f:
		return false
	var toward := f.torso.global_position.direction_to(source.torso.global_position)
	return ci.cam.look_dir().dot(toward)>0.87 and sees(f.torso.global_position,source.torso.global_position)


func _lift_node(id: int,q: Dictionary,dt: float) -> void:
	if age>=float(q.until) or not is_instance_valid(q.f) or not _free(q.f) or q.f.get_meta(OWNER,0)!=get_instance_id() or (q.f!=source and not eligible(q.f)):
		_stop(id,"released")
		return
	var f: Fighter = q.f
	var mid := f.torso.global_position
	var bob := 0.0 if quiet else sin((age-float(q.born))*9.2)*float(cfg.bob_m)
	var height := float(cfg.hold_m)+bob
	var y := mid.y-float(q.at.y)
	if mid.distance_to(q.at)>Tuning.f("levitation.max_drift_m"):
		_stop(id,"escaped")
		return
	var top := f.head if is_instance_valid(f.head) and not f.head.missing and not f.head.severed else f.torso
	var speed := float(cfg.drift_mps)
	if not q.wall.is_empty():
		if not _present(q):
			_stop(id,"lost_wall")
			return
		q.draw = float(q.draw)+dt if _drawing_back(f) else 0.0
		if float(q.draw)>=float(cfg.draw_s):
			_stop(id,"unwound")
			return
		var moved: Vector3 = (source.torso.global_position-q.caster).slide(UP)
		var anchor: Vector3 = q.at+(moved*0.5).limit_length(0.58) if f!=source else q.at
		var pull := ((anchor-mid).slide(UP)*6.8-f.torso.linear_velocity.slide(UP)).limit_length(dt*float(cfg.pull_mps2))
		for part: VoxelPart in f.parts:
			if is_instance_valid(part) and not part.severed and not part.missing and not part.freeze:
				part.apply_central_impulse(pull*part.mass)
		speed = clampf((height-y)*5.21,-1.4,float(cfg.lift_mps))
		_pieces(q,height,dt)
	if not sees(top.global_position,top.global_position+UP*(top.half_ext.y+0.19)):
		speed = minf(0.0,speed)
	if f is Creature:
		var body := (f as Creature).reactor()
		body.reel_t = maxf(body.reel_t,dt*2.0)
	Lift._drive(f,speed,dt,true)


func advance(dt: float,read: bool) -> void:
	super(dt,read)
	for id: int in nodes.keys():
		_lift_node(id,nodes[id],dt)


func _end_near(at: Vector3,r: float,why: String) -> void:
	for id: int in nodes.keys():
		var q: Dictionary = nodes[id]
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			_stop(id,"released")
			continue
		var mid: Vector3 = q.f.torso.global_position
		var p := mid if q.wall.is_empty() else Geometry3D.get_closest_point_to_segment(at,mid,q.wall.at)
		if p.distance_to(at)<=r+0.43 and sees(p,at):
			_stop(id,why)


func gust(at: Vector3,r: float) -> void:
	super(at,r)
	_end_near(at,r,"dispersed")


func felt(school: String,at: Vector3,r: float,_energy: float,_origin: Vector3) -> void:
	if school=="gravity":
		_end_near(at,r,"grounded")


func active() -> bool:
	return super() or not nodes.is_empty()


func retire() -> void:
	for id: int in nodes.keys():
		_stop(id,"released")
	super()


func _flame(out: Array,at: Vector3,k: float,t: float,seed: int) -> void:
	for i in 3:
		var d := flat_aim().rotated(UP,seed+i*TAU/3.0)
		Ink.line(out,at+d*0.13,at+d*0.13+UP*k*(0.81+0.092*sin(t*6.2+i)),0.068,LILAC if i==0 else MINT,0.79)


func _details(out: Array,t: float) -> void:
	if spec.form=="wall":
		# Two counter-moving lobes meet at each fixed acoustic node.
		var wave_axis := flat_aim().cross(UP)
		for site: Dictionary in sites:
			var wave_mid: Vector3 = site.at+UP*1.37
			for strand: int in [-1,1]:
				var prev := wave_mid-UP*1.22
				for tick: int in range(1,21):
					var u := tick/20.0
					var amp := 0.42+0.12*cos(t*5.87)
					var next := wave_mid+UP*(2.44*u-1.22)+wave_axis*amp*strand*sin(TAU*u)
					Ink.line(out,prev,next,0.113,LILAC if strand<0 else MINT,0.99)
					prev = next
			out.append(VoxelShape.cube(wave_mid,0.224,HOT,1.18))
	super(out,t)
	for q: Dictionary in nodes.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var a: Vector3 = q.f.torso.global_position
		var side: Vector3 = q.d.cross(UP)
		for j in 7:
			var d := side.rotated(q.d,j*TAU/7.0)
			var p := a+d*0.54
			Ink.line(out,p,p+q.d*0.27,0.058,LILAC,1.02)
		if q.wall.is_empty():
			continue
		var wall: Vector3 = q.wall.at
		var gap := a.distance_to(wall)
		var n := clampi(ceili(gap/0.083),8,62)
		for j: int in [-1,1]:
			var prev := a
			for i in range(1,n+1):
				var u := float(i)/n
				var height := sin(u*gap*PI/Tuning.f("combo.standing_wave.node_m"))*cos(t*4.73)*0.27
				var p := a.lerp(wall,u)+UP*j*height
				Ink.line(out,prev,p,0.051,SKY if j<0 else MINT,0.87)
				prev = p
		for item: Dictionary in q.chips:
			if is_instance_valid(item.p):
				var mid: Vector3 = item.p.global_position
				Ink.line(out,mid-UP*0.16,mid+UP*0.16,0.043,LILAC,0.93)
