extends "res://scripts/duel/pairs/relay_light.gd"
## One physical needle authorises the private view and the claim to
## this body's already severed parts. Later pulses renew only the view.
const Film := preload("res://scripts/duel/pairs/xray_view.gd")
const Crawler := preload("res://scripts/duel/pairs/xray_crawl.gd")
const Skull := preload("res://scripts/duel/pairs/risen_skull.gd")
const Plate := preload("res://scripts/duel/pairs/forge_contact.gd")
const VIEWS := &"ord_xray_marks"
const GREEN := Color("73ff9f")
var scans := {}
var waiting := []
var walkers := []
var reply := {}
var raised := 0
var key := 0
var quiet := false
var look := Vector3.FORWARD


func start() -> void:
	lasting = true
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	key = source.get_instance_id()
	court.hits.landed.connect(_paid)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Color("fffbe0"),GREEN],"sparks":[GREEN],"light":GREEN,"n":9}


func _eligible(f: Fighter) -> bool:
	return _light_target(f) and f.alive and is_instance_valid(f.torso) and not (f is Creature and int(f.memory.get("summoner",-1))==source.slot)


func eligible(f: Fighter) -> bool:
	return _eligible(f) and not f.untouchable


func weak_hint(f: Fighter) -> Vector3:
	if retired or not is_instance_valid(source) or not source.alive or not is_instance_valid(f) or not f.alive or not scans.has(f.get_instance_id()):
		return Vector3.INF
	var q: Dictionary = scans[f.get_instance_id()]
	if age>=float(q.end) or not is_instance_valid(q.view) or q.view.is_queued_for_deletion() or not q.view.visible:
		return Vector3.INF
	var view: Film = q.view
	if view.target!=f or view.owner_f!=source:
		return Vector3.INF
	var grade := 0
	var point := Vector3.INF
	# A mend or an amputation may precede the next mesh refresh. A
	# snapshot must never expose a target the scan no longer owns.
	for item: Variant in view.stage:
		if not is_instance_valid(item):
			continue
		var p: VoxelPart = item
		if p.missing or p.severed or p.fighter!=f:
			continue
		var injury := Film.severity(p)
		if injury>grade:
			grade = injury
			point = p.global_position
	return point


func _show(f: Fighter,span: float,hidden := false) -> void:
	var id := f.get_instance_id()
	if scans.has(id):
		scans[id].end = age+span
		scans[id].survey = hidden
		return
	var marks: Dictionary = f.get_meta(VIEWS,{})
	if marks.has(key) and is_instance_valid(marks[key]) and marks[key]!=self:
		marks[key]._close(id)
	marks = f.get_meta(VIEWS,{})
	marks[key] = self
	f.set_meta(VIEWS,marks)
	var view := Film.new()
	view.place(self,f)
	scans[id] = {"f":f,"view":view,"end":age+span,"survey":hidden}
	note("outline",id)


func _close(id: int) -> void:
	if not scans.has(id):
		return
	var scan: Dictionary = scans[id]
	scans.erase(id)
	if is_instance_valid(scan.f):
		var marks: Dictionary = scan.f.get_meta(VIEWS,{})
		if marks.get(key)==self:
			marks.erase(key)
			if marks.is_empty():
				scan.f.remove_meta(VIEWS)
	if is_instance_valid(scan.view):
		scan.view.close()
	note("closed",id)


func _claim(f: Fighter,parts: Array,at: Vector3) -> void:
	var reach := Tuning.f("combo.xray.raise_m")
	for p: VoxelPart in parts:
		if raised>=2 or not Crawler.enough(self):
			break
		if not Crawler.cold(p) or not p.severed or p.fighter!=f or not court.is_ancestor_of(p):
			continue
		if at.distance_to(p.global_position)>reach or Crawler.Hands.buried(self,p.global_position) or not sees(at,p.global_position):
			continue
		if p.spots.any(func(s):return s.kind=="fire" and s.t>0.0):
			continue
		var claw := Crawler.new()
		claw.victim = f
		if claw.wake(self,p):
			walkers.append(claw)
			raised += 1
		else:
			claw.free()


func focus(hit: Dictionary,at: Vector3,dir: Vector3,k: float) -> void:
	var f: Fighter = hit.get("fighter")
	var p: VoxelPart = hit.get("part")
	if not _eligible(f) or not is_instance_valid(p) or p.fighter!=f:
		return
	var id := f.get_instance_id()
	if struck.has(id):
		if spec.form in ["beam","raise"] and scans.has(id):
			scans[id].end = age+Tuning.f("combo.xray.duration_s")
		return
	var parts := []
	for limb: VoxelPart in f.parts:
		if is_instance_valid(limb) and limb.severed and limb.fighter==f:
			parts.append(limb)
	var way := dir.normalized() if not dir.is_zero_approx() else flat_aim()
	if not eligible(f) or p.severed or p.missing or warded(f,way,p.global_position,"light"):
		return
	var h := blow(f,p,p.global_position,way,budget*float(cfg.hit_k)*k,"light","burn")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	h.heat = 0.2
	eats(h,float(cfg.get("pit_m",0.038)))
	# Bind the section that actually took the crater in this creature trial.
	if f is Creature and trial_id>0:
		h.set_meta(&"gauge_body",true)
	var q := Plate.ticket(self,h,f,p)
	q.merge({"parts":parts,"at":at,"way":way})
	q.until = minf(float(q.until),age+float(cfg.receipt_s))
	waiting.append(q)


func _paid(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or f is Creature:
		return
	Plate.receive(waiting,h,f,p,res if float(res.get("dmg",0.0))>0.0 else {})


func nova() -> void:
	super()
	for f: Fighter in others():
		if not _eligible(f) or halo.distance_to(f.torso.global_position)>spec.radius_m:
			continue
		var dir := halo.direction_to(f.torso.global_position)
		if not sees(halo,f.torso.global_position) and not DuelWard.covers(f,dir):
			_show(f,float(cfg.survey_s),true)
			note("survey",f.get_instance_id())


func lamp_light(f: Fighter,_dt: float) -> void:
	if not _eligible(f) or age<_optic_next:
		return
	_optic_next = age+float(cfg.beat_s)
	look = lamp.direction_to(f.torso.global_position).slide(UP).normalized()
	if look.is_zero_approx():
		look = flat_aim()
	relay(f,lamp,false)


func imbue() -> void:
	super()
	_show(source,spec.duration_s)


func _shed(h: HitEvent,_p: VoxelPart) -> void:
	reply = coat_hit(h,source.torso.global_position)
	coat = 0.0
	note("shed")


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not is_instance_valid(source.torso):
		retire()
		return
	super(dt)
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Fighter or source.grabbed_by is Wizard):
		var holder: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(holder,source.torso.global_position)
		coat = 0.0
		note("shed")
	if coat<=0.0:
		_close(key)
	if not reply.is_empty():
		for item: Array in near(reply.at,float(cfg.coat_m)):
			if coat_from(item[0],reply):
				relay(item[0],reply.at,false)
				break
		reply.clear()
	for q: Dictionary in waiting.duplicate():
		var decision := Plate.outcome(self,q)
		if decision==0:
			continue
		waiting.erase(q)
		if decision<0:
			continue
		var limb: VoxelPart = q.h.get_meta(&"forge_arrival",{}).get("receiver") if q.story else q.p
		if not is_instance_valid(limb) or limb.fighter!=q.f or limb.severed or limb.missing or limb.stone or limb.freeze:
			continue
		var shove: Vector3 = q.way.slide(UP)
		var ink := {"kind":"plaster","colors":[Color("fffbe0"),GREEN],"fill":0.084,"emit":1.26,"climb_s":0.11,"burn_s":0.2,"linger_s":0.34}
		pay_off_at(q.f,shove.normalized() if shove.length()>0.05 else flat_aim(),
			maxf(Tuning.f("combo.min_body_impact"),float(cfg.recoil_mps)),ink,"light",limb,q.at)
		note("pit",limb)
		note("pressure",q.f.get_instance_id())
		if spec.form=="imbue":
			note("returned",q.f.get_instance_id())
		var span := Tuning.f("combo.xray.duration_s")
		_show(q.f,span*float(cfg.burst_k) if spec.form=="burst" else span)
		_claim(q.f,q.parts,q.at)
	for id: int in scans.keys():
		var q: Dictionary = scans[id]
		if not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.f.torso) or not is_instance_valid(q.view) or age>=float(q.end):
			_close(id)
			continue
		if id!=key and not q.survey and not sees(source.torso.global_position,q.f.torso.global_position):
			_close(id)
	for claw: Crawler in walkers.duplicate():
		if not is_instance_valid(claw):
			walkers.erase(claw)
			continue
		claw.step(dt)
		if claw.done:
			walkers.erase(claw)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school not in ["life","fire"]:
		return
	var closed := []
	if school=="life":
		for q: Dictionary in waiting.duplicate():
			if q.at.distance_to(at)<=r:
				waiting.erase(q)
		for id: int in scans.keys():
			var f: Fighter = scans[id].f if is_instance_valid(scans[id].f) else null
			if f==null or is_instance_valid(brushes(f,at,r)):
				closed.append(id)
				_close(id)
	for claw: Crawler in walkers.duplicate():
		if not is_instance_valid(claw):
			walkers.erase(claw)
			continue
		if not is_instance_valid(claw.part) or not is_instance_valid(claw.victim) or claw.victim.get_instance_id() in closed or claw.part.global_position.distance_to(at)<=r:
			claw.retire()
			walkers.erase(claw)
			note("still")


func busy() -> bool:
	return super() or not waiting.is_empty() or not scans.is_empty() or not walkers.is_empty() or not reply.is_empty()


func retire() -> void:
	if retired:
		return
	for id: int in scans.keys():
		_close(id)
	for claw: Crawler in walkers:
		if is_instance_valid(claw):
			claw.retire()
	walkers.clear()
	waiting.clear()
	reply.clear()
	posts.clear()
	lamp = Vector3.INF
	halo = Vector3.INF
	streaks.clear()
	held = -1.0
	coat = 0.0
	super()


func _exit_tree() -> void:
	retire()
	super()


func _ribs(out: Array,at: Vector3,normal: Vector3,face: Vector3,u: float) -> void:
	var side := face.cross(normal)
	for i in 8:
		var mid := at+normal*(0.086+i*0.094)
		out.append(VoxelShape.cube(mid,0.093,GREEN,0.47))
		for s: float in [-1.0,1.0]:
			var width := (0.29+0.25*sin(PI*(i+1)/9.0))*(1.0+0.064*u)
			for j in 7:
				var a := 0.28*(j+1)
				var tip := mid+side*s*width*sin(a)-normal*width*(1.0-cos(a))*0.26+face*0.065*cos(a)
				out.append(VoxelShape.cube(tip,0.074,Color("fffbe0") if j==6 else GREEN,0.84 if j==6 else 0.24))


func paint(out: Array) -> void:
	paint_light(out,GREEN)
	var u := 0.0 if quiet else sin(5.3*age)
	if lamp.is_finite():
		var at := lamp+UP*u*0.053
		Skull.draw(out,at,look,1.37,1.08,0.18+u*0.083,GREEN)
		_ribs(out,at-UP*0.93,UP,look,u)
	for foot: Vector3 in posts:
		for i in 23:
			var moving := absf(i-12.0-9.0*u)<1.7
			out.append(VoxelShape.cube(foot+UP*(0.073+0.095*i),0.102 if moving else 0.062,GREEN,0.91 if moving else 0.16))
	if not posts.is_empty():
		_ribs(out,posts[posts.size()>>1]+UP,UP,flat_aim(),u)
	if not trap.is_empty():
		_ribs(out,trap.at-flat_aim()*0.45+UP*0.081,flat_aim(),UP,u)
	if halo.is_finite():
		var reach := spec.radius_m*clampf(age/float(cfg.ring_s),0.0,1.0)
		for i in 18:
			var d := Vector3.RIGHT.rotated(UP,TAU*i/18.0)
			Skull.draw(out,halo+d*reach,d,0.42,0.83,0.16,GREEN)
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		Skull.draw(out,source.torso.global_position+UP*0.47+flat_aim().cross(UP)*0.32,flat_aim(),0.61,0.73,0.13,GREEN)
	for claw: Crawler in walkers:
		if is_instance_valid(claw):
			claw.paint(out)
