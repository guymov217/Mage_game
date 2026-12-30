extends "res://scripts/duel/pairs/amber_contact.gd"
## A pocket stores only the seconds a body actually spent inside.
## It empties once. A bruise requires two converging, colliding rigs.
const IRIS := Color("be7adb")
const SHADE := Color("443565")
var banks := {}
var exempt := {}
var flying := {}
var bruised := {}


func release_look() -> Dictionary:
	return {"chunks":[SHADE,IRIS],"light":HONEY,"sparks":[PEARL,IRIS],"n":14}


func _present(q: Dictionary,f: Fighter) -> bool:
	if not clock_target(f) or Knockback.guarded(f) or exempt.has(f.get_instance_id()) or not is_instance_valid(f.torso):
		return false
	var pt := f.torso.global_position
	var centre := closest(q,pt)
	return pt.distance_to(centre)<=float(q.r) and sees(centre,pt)


func _free(id: int) -> void:
	exempt[id] = true
	banks.erase(id)
	flying.erase(id)


func _gather(dt: float) -> void:
	var present := {}
	for f: Fighter in others():
		if not clock_target(f) or clockwork.speed(f)>=1.0:
			continue
		var id := f.get_instance_id()
		for q: Dictionary in pockets:
			if not _present(q,f) or (banks.has(id) and banks[id].q.id!=q.id):
				continue
			present[id] = true
			if not banks.has(id):
				banks[id] = {"f":f,"q":q,"speed":0.0}
				note("winding",id)
			var step := dt*float(cfg.pull_mps2)*Tuning.f("combo.payload_share")*clampf(spec.power,0.69,1.12)
			banks[id].speed = minf(float(banks[id].speed)+step,Tuning.f("combo.max_push"))
			break
	for id: int in banks.keys():
		if not present.has(id):
			banks.erase(id)
			note("left",id)


func _release(q: Dictionary,scale: float) -> void:
	for id: int in banks.keys():
		var bank: Dictionary = banks[id]
		if bank.q.id!=q.id:
			continue
		banks.erase(id)
		var f: Fighter = bank.f if is_instance_valid(bank.f) else null
		if not _present(q,f):
			continue
		var a := f.torso.global_position
		var dest := closest(q,a)
		var pull := (dest-a).slide(UP)
		var speed := minf(float(home.room.limits().dv_mps),float(bank.speed)*scale)*clampf(home.room.yields(f),0.0,1.0)
		_free(id)
		if speed<0.06 or pull.length()<0.055 or not sees(a,dest):
			continue
		var dv := pull.normalized()*speed
		for p: VoxelPart in f.parts:
			if _live(p) and not p.freeze:
				p.apply_central_impulse(dv*p.mass)
		flying[id] = {"f":f,"dv":dv,"start":age,"end":age+float(cfg.bump_s)}
		note("collapsed",dv)
		splash(a,pull.normalized(),7,1.82,0.053,[IRIS,PEARL],0.48)
	if not flying.is_empty():
		cue("impact_floor",q.a)


func _bruise(f: Fighter,p: VoxelPart,other: VoxelPart,way: Vector3) -> void:
	var id := f.get_instance_id()
	if bruised.has(id) or not clock_target(f) or Knockback.guarded(f):
		return
	var pt := p.to_global(p.to_local(other.global_position).clamp(-p.half_ext,p.half_ext))
	var h := blow(f,p,pt,way,budget*float(cfg.collision_k),"gravity")
	if h!=null:
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.collision_m))
		bruised[id] = true
		note("collision",pt)


func _meet() -> void:
	for id: int in flying.keys():
		var a: Dictionary = flying[id]
		if age>=float(a.end) or not is_instance_valid(a.f) or not clock_target(a.f):
			flying.erase(id)
			continue
		if age<=float(a.start) or bruised.has(id) or flying.size()<2:
			continue
		for p: VoxelPart in a.f.parts:
			if not _live(p) or not p.contact_monitor or p.freeze:
				continue
			for other: Node3D in p.get_colliding_bodies():
				if not other is VoxelPart or not _live(other) or not is_instance_valid(other.fighter) or other.fighter==a.f:
					continue
				var peer: int = other.fighter.get_instance_id()
				if not flying.has(peer) or not clock_target(other.fighter) or bruised.has(peer):
					continue
				var b: Dictionary = flying[peer]
				var line: Vector3 = a.f.torso.global_position.direction_to(other.fighter.torso.global_position)
				if age<=float(b.start) or age>=float(b.end) or (a.dv-b.dv).dot(line)<float(cfg.closing_mps):
					continue
				_bruise(a.f,p,other,-line)
				_bruise(other.fighter,other,p,line)
				break
			if bruised.has(id):
				break


func advance(dt: float) -> void:
	super(dt)
	_gather(dt)
	_meet()


func finish(q: Dictionary) -> void:
	_release(q,1.0)


func cancel(at: Vector3,r: float,school: String) -> void:
	if school=="chaos":
		for q: Dictionary in pockets:
			var mid := closest(q,at)
			if mid.distance_to(at)<=r+float(q.r) and sees(mid,at):
				_release(q,float(cfg.early_k))
	super(at,r,school)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if not retired and school=="levitation":
		for id: int in banks.keys():
			var f: Fighter = banks[id].f if is_instance_valid(banks[id].f) else null
			if is_instance_valid(f) and is_instance_valid(brushes(f,at,r)) and sees(at,f.torso.global_position):
				_free(id)
				note("freed",id)
	super(school,at,r,energy,from)


func active() -> bool:
	return super() or not flying.is_empty()


func clear_objects() -> void:
	banks.clear()
	flying.clear()
	super()


func picture(out: Array,t: float) -> void:
	if spec.form=="wall" and not retired:
		# A pair of stone jaws squeezes inwards as the stored pull ripens.
		var across := flat_aim().cross(UP)
		for site: Dictionary in sites:
			var hub: Vector3 = site.at+UP*1.33
			var gap := 0.38+0.058*cos(t*4.6)
			for side: float in [-1.0,1.0]:
				var arm := across*side
				var hinge := hub+arm*gap
				for lift: float in [-1.0,1.0]:
					var tooth := hinge+UP*lift*0.43
					Ink.line(out,hinge,tooth,0.154,SHADE)
					Ink.line(out,tooth,tooth-arm*0.26-UP*lift*0.21,0.141,IRIS,0.67)
				out.append(VoxelShape.cube(hinge-arm*0.14,0.146,HONEY,0.83))
	for q: Dictionary in pockets:
		var u := clampf((age-float(q.born))/float(cfg.window_s),0.0,1.0)
		var core: Vector3 = q.a.lerp(q.b,0.5)
		for i in 6:
			var d := flat_aim().rotated(UP,t*1.62+i*TAU/6.0)
			var tip := core+d*(0.41-0.23*u)
			Ink.line(out,tip,core+UP*0.36,0.088,IRIS,0.62)
			Ink.line(out,tip,core-UP*0.36,0.088,SHADE)
			var spark := tip+d*fposmod(1.0-t*1.56+i*0.33,1.0)
			out.append(VoxelShape.cube(spark,0.122,HONEY,0.88))
	for bank: Dictionary in banks.values():
		if not is_instance_valid(bank.f):
			continue
		var pt: Vector3 = bank.f.torso.global_position
		var from := closest(bank.q,pt)
		for i in 5:
			var p := pt.lerp(from,(i+1.0)/6.0)+UP*0.31*sin(i*1.76+t*7.2)
			out.append(VoxelShape.cube(p,0.053+0.018*float(bank.speed),PEARL,1.14))
