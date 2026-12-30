extends "res://scripts/duel/pairs/scar_dart.gd"
## Each existing cut catches one fork on its own victim. A single
## capped charge is divided among them. No extra body strike or jump.
const Grounding := preload("res://scripts/duel/pairs/ground_arc.gd")
const BLUE := Color("a7e8ff")
const ICE := Color("f6fcff")
var circuits := {}
var discharged := false
var previous := {}


func release_look() -> Dictionary:
	return {"chunks":[INK[0],INK[2],BLUE],"sparks":[BLUE,ICE],"light":BLUE,"n":14}


func _arrow(t: float,speed: float) -> Array:
	var out := super(t,speed)
	for i in 5:
		var v := Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/5.0+(0.0 if calm else t*4.5))
		Ink.line(out,v*0.13,v*0.087+Vector3.BACK*0.23,0.037,BLUE,1.3)
	return out


func receive(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3) -> void:
	if not eligible(f) or not is_instance_valid(p) or p.fighter!=f:
		return
	var id := f.get_instance_id()
	if not struck.has(id):
		var candidates := []
		for limb: VoxelPart in Suture.wounds(f):
			if not limb.stone:
				candidates.append(limb)
		previous[id] = candidates
	if spec.form in ["bolt","burst","beam"] and Grounding.stop(court,ev.tip,at).is_finite():
		discharged = true
		note("grounded",at)
	super(f,p,at,d)


func _shut(f: Fighter,p: VoxelPart,at: Vector3) -> void:
	if not eligible(f) or not is_instance_valid(p) or p.severed or p.missing or p.stone or p.fighter!=f:
		return
	var id := f.get_instance_id()
	if checked.has(id) or discharged:
		return
	checked[id] = true
	var forks := [p]
	var count := 0
	for other: VoxelPart in previous.get(id,[]):
		if Suture._open(other) and other.fighter==f and not other.stone:
			count += 1
			if other!=p:
				forks.append(other)
	var gain := minf(Tuning.f("combo.blood_lightning.cap"),1.0+count*Tuning.f("combo.blood_lightning.per_wound"))
	var charge := minf(float(cfg.max_charge),float(cfg.current)*Tuning.f("combo.payload_share")*gain*clampf(spec.power,0.42,1.0))
	var q := {"f":f,"id":id,"p":p,"forks":forks,"born":age,"end":age+float(cfg.flash_s),"left":charge,"next":age}
	circuits[id] = q
	note("cuts",count)
	note("gain",gain)
	note("charge",charge)
	_spend(q,0.56 if spec.form=="beam" else 1.0)
	cue("fuse_spit",at)
	if Knockback.guarded(f) or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by) or Tuning.i("combo.zone_control_hits")<1:
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var span := float(cfg.limp_s)*gain*clampf(home.room.dazes(f),0.0,1.0)
	if span>0.045 and RuneTrap.claim_control(f,span):
		f.stagger = maxf(f.stagger,span)
		note("limp",span)


func _spend(q: Dictionary,share: float) -> void:
	if not is_instance_valid(Matter.current) or float(q.left)<0.001:
		return
	var total := float(q.left)*share
	var amount := total/float(q.forks.size())
	q.next = age+float(cfg.beat_s)
	q.left -= total
	for p: VoxelPart in q.forks:
		if not is_instance_valid(p) or p.missing or p.severed or p.fighter!=q.f or (p!=q.p and not Suture._open(p)):
			continue
		Matter.current.add_part(p,"charge",amount)
		note("energised",p.part_name)


func work(dt: float) -> void:
	super(dt)
	for q: Dictionary in circuits.values():
		if discharged or not is_instance_valid(q.f) or not eligible(q.f) or not is_instance_valid(q.p) or q.p.severed or q.p.missing:
			circuits.erase(q.id)
			continue
		if spec.form=="beam" and not jet.is_empty() and jet.hit.get("fighter")==q.f and age>=float(q.next) and float(q.left)>0.002:
			_spend(q,0.53)
			q.end = age+float(cfg.flash_s)
		if age>=float(q.end):
			circuits.erase(q.id)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	super(school,at,r,energy,origin)
	if retired or school!="earth":
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.caster==source and p.pos.distance_to(at)<r+p.radius and sees(at,p.pos):
			discharged = true
	for q: Dictionary in circuits.values():
		if is_instance_valid(q.p) and q.p.global_position.distance_to(at)<r+0.23 and sees(at,q.p.global_position):
			circuits.erase(q.id)
			note("grounded",at)
	if not trap.is_empty() and trap.at.distance_to(at)<=r+0.23:
		discharged = true
	for q: Dictionary in line:
		if q.at.distance_to(at)<r+0.23 and sees(at,q.at+UP*0.12):
			discharged = true
	if discharged:
		note("grounded",at)


func busy() -> bool:
	return super() or not circuits.is_empty()


func retire() -> void:
	circuits.clear()
	previous.clear()
	super()


func paint(out: Array) -> void:
	if spec.form=="beam" and held>=0.0 and not retired and not jet.is_empty():
		for filament: int in 8:
			var thread_a: Vector3 = jet.from.lerp(jet.to,filament/8.0)
			var thread_b: Vector3 = jet.from.lerp(jet.to,(filament+1)/8.0)
			Ink.line(out,thread_a,thread_b,0.092,BLUE if filament%3==1 else ICE,1.09)
		_paint_wound_spark_contacts(out)
		return
	if spec.form=="wall" and not retired and not line.is_empty():
		var gate_axis := flat_aim().cross(UP)
		var elevation := clampf(age/maxf(0.01,float(cfg.arm_s)),0.13,1.0)
		for site: Dictionary in line:
			var root_point: Vector3 = site.at+UP*0.07
			var wing := gate_axis*clampf(float(site.r),0.69,1.0)
			var sway := 0.0 if calm else sin(age*4.6+root_point.dot(gate_axis)*2.0)
			var fork_base := root_point+wing*0.18+UP*elevation*0.71
			var corner := root_point-wing*0.31+UP*elevation*0.47
			var fork_tip := root_point+wing*0.37+UP*elevation*(0.41+0.08*sway)
			var summit := root_point+wing*0.08+UP*elevation*1.56
			Ink.line(out,root_point,corner,0.091,INK[2],0.67)
			Ink.line(out,corner,fork_base,0.094,BLUE,0.92)
			Ink.line(out,fork_base,summit-wing*0.28,0.093,ICE,1.06)
			Ink.line(out,fork_base,fork_tip,0.082,INK[2],0.89)
			Ink.line(out,fork_tip,fork_tip+UP*0.19*elevation,0.062,ICE,1.23)
			out.append(VoxelShape.cube(summit-wing*0.28,0.12,BLUE,1.08))
		_paint_wound_spark_contacts(out)
		return
	super(out)
	_paint_wound_spark_contacts(out)


func _paint_wound_spark_contacts(out: Array) -> void:
	for q: Dictionary in circuits.values():
		if not is_instance_valid(q.p) or q.p.missing or q.p.severed:
			continue
		var a: Vector3 = q.p.global_position
		var max_forks := 7
		for p: VoxelPart in q.forks:
			if not is_instance_valid(p) or p.severed or p.missing or (p!=q.p and not Suture._open(p)):
				continue
			var end := p.global_position
			var wave := 0.0 if calm else sin(age*29.0+max_forks)
			var side := flat_aim().cross(UP)
			if p==q.p:
				end += UP*0.24+side*0.21
			var bend := a.lerp(end,0.46)+side*(0.15+wave*0.081)
			Ink.line(out,a,bend,0.054,BLUE,1.24)
			Ink.line(out,bend,end,0.043,ICE,1.31)
			Ink.line(out,end-UP*0.11,end+UP*0.11,0.067,INK[2],1.04)
			max_forks -= 1
			if max_forks==0:
				break
