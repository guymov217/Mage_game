extends "res://scripts/duel/pairs/marrow_cast.gd"
## A dart spends the body's share. The claw can use only the remaining
## impulse on that target. The carrier alone can be a blood spell.
const CRIMSON := Color("a53746")
const PALE := Color("ffdcb1")
var waiting_until := 0.0


func start() -> void:
	super()
	tint = CRIMSON
	rig_role = 2


func _impact(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,frac: float,_frozen: bool) -> bool:
	if not _live_foe(f) or struck.has(f.get_instance_id()):
		return false
	if spec.form=="imbue" and not f is Creature:
		var arm: VoxelPart = f.arm[CastBody.side_of(ev.hand)].fore
		if is_instance_valid(arm) and not arm.missing and not arm.severed and arm.global_position.distance_to(at)<1.18 and sees(at,arm.global_position):
			p = arm
			at = p.global_position
	var h := _cut(f,p,at,way,float(cfg.impact)*frac,true)
	if h==null:
		return false
	return true


func _cut(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,k: float,front: bool) -> HitEvent:
	if not _live_foe(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return null
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	var school := spec.subject if front else "necromancy"
	if warded(f,d,at,school):
		return null
	var first := not struck.has(f.get_instance_id())
	var h := blow(f,p,at,d,budget*k,school,"cut")
	if h==null:
		return null
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"edge_stamp",get_instance_id())
	var strength := Tuning.f("blood.power") if school=="blood" else 1.0
	h.set_meta(&"depth_k",clampf(0.26*strength*sqrt(spec.power),0.16,0.46))
	SpellHits.set_edge(h,d.cross(UP).normalized()*0.138)
	if spec.subject=="blood":
		h.wet = float(Grammar.element("blood").wet)
	var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id<=0 else 0
	_watch_section(h,f,p,cells,{"at":h.point,"flat":d.slide(UP).normalized(),"front":front,"first":first})
	waiting_until = age+0.29
	return h


func _finish_measures() -> void:
	for q: Dictionary in _measure_hits.take(self):
		var p := _accepted_section(q)
		if p==null or q.f.untouchable or not _live_foe(q.f):
			continue
		var f: Fighter = q.f
		var along: Vector3 = q.flat
		if q.first:
			pay_off_at(f,flat_aim() if along.is_zero_approx() else along,float(cfg.push_mps)/maxf(0.1,Tuning.f("knockback.gain_hit")),Anatomy.print_of(),q.h.school,p,q.at)
			note("pressure",f.get_instance_id())
		note("cut",f.get_instance_id())
		_cut_received(f,p,q.h,q.at)
		if not q.front:
			continue
		if spec.form=="imbue":
			note("returned",f.get_instance_id())
			note("sender",f)
		flare(q.at,1.0)
		rouse(q.at,f)


func _cut_received(_f: Fighter,_p: VoxelPart,_h: HitEvent,_at: Vector3) -> void: pass


func rake(body: Guard,f: Fighter,at: Vector3) -> bool:
	if not body.clear_to(at) or _cut(f,body.grip_part,at,body.face,0.31,false)==null:
		return false
	body.fist = 1.0
	body.used_hand = true
	body.release_at = age+0.42
	note("raked",body.grip_part)
	return true


func _beat_guard(body: Guard,dt: float) -> void:
	if body.used_hand:
		if age>=body.release_at:
			body.retire()
		return
	var f := choose(body)
	if f==null:
		return
	var pt := collar(body,f)
	if pt.is_finite() and body.pursue(pt,dt,run_speed(),float(cfg.claw_m)):
		if not rake(body,f,pt):
			body.retire()


func run_speed() -> float:
	return float(cfg.step_mps)


func extra() -> bool:
	return age<waiting_until or super()


func _decorate(out: Array,body: Guard,hands: PackedVector3Array) -> void:
	for hand: Vector3 in hands:
		for digit in 4:
			var a := hand+body.face.cross(UP)*(digit-1.5)*0.054
			var b := a+body.face*0.213+UP*0.127
			Anatomy.bone(out,a,b,0.046)
			Anatomy.bone(out,b,b+body.face*0.091-UP*0.122,0.043,CRIMSON)


func _wall_art(out: Array,at: Vector3,across: Vector3,_t: float,primed: bool) -> void:
	var h := 0.26 if primed else 1.37
	for i in 4:
		var a := at+across*(i-1.5)*0.217
		var b := a+UP*(h+0.13*sin(i))
		Anatomy.bone(out,a,b,0.088)
		for j in 4:
			var tip := a.lerp(b,0.15+j*0.235)
			Anatomy.bone(out,tip,tip+flat_aim()*0.17+UP*0.16,0.054,CRIMSON)
