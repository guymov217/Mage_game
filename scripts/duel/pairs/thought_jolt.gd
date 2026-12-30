extends "res://scripts/duel/pairs/force_order.gd"
## The wand recoils once. Releases ease back to the true line without moving the camera or the pen.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const WHITE := Color("fffbff")
var reply := {}
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const TAG := &"ord_tic"
const ROSE := Color("ff83af")
var waiting := {}
var kicks := {}


func _allowed(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or not super(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return not friend(f)


func _contact(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit,k)


func answer(h: HitEvent,p: VoxelPart) -> void:
	if reply.is_empty() and coat>0.0:
		reply = coat_hit(h,p.global_position)
		coat = 0.0


func _return_hit() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by):
		var other: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		if other is Fighter:
			reply = coat_grab(other,source.torso.global_position)
			coat = 0.0
	if reply.is_empty():
		return
	var hit := reply
	reply = {}
	for f: Fighter in others():
		if not _allowed(f) or not coat_from(f,hit):
			continue
		var p := brushes(f,hit.at,float(cfg.coat_m))
		if _live(p) and sees(hit.at,p.global_position):
			_touch(f,p,p.global_position,p.global_position-hit.at,0.85)
		break


func release_look() -> Dictionary:
	return {"chunks":[WHITE,ROSE],"light":ROSE,"sparks":[ROSE,Art.LILAC],"n":14}


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if not _allowed(f) or _touched.has(f.get_instance_id()):
		return false
	var id := f.get_instance_id()
	var from := at-d
	if spec.form in ["bolt","burst","beam","imbue","nova"]:
		from = source.torso.global_position if spec.form in ["nova","imbue"] else ev.tip
	var seen := Sight.sees(self,f,from,spec.form=="rune") and sees(Sight.point(f),at)
	waiting[id] = {"at":at,"look":seen,"d":d,"k":k,"end":age+0.23}
	if not super(f,p,at,d,k):
		waiting.erase(id)
		return false
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	return true


func _free(f: Fighter) -> bool:
	if not _allowed(f) or f.has_meta(&"ord_clear_mind") or Knockback.guarded(f) or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by):
		return false
	return not f is Creature or (not f.boss and not f.reactor().guarded() and home.room.yields(f)>0.0)


func deliver(f: Fighter,p: VoxelPart) -> void:
	var id := f.get_instance_id()
	var hit: Dictionary = waiting.get(id,{})
	waiting.erase(id)
	if hit.is_empty() or not _free(f) or f.has_meta(TAG) or Tuning.i("combo.zone_control_hits")<1:
		return
	if not hit.look:
		note("averted",id)
		return
	var limb := p
	var wand := ""
	var front := -flat_aim()
	if not f is Creature:
		var h: Caster = home.room.hand(f.slot)
		if not is_instance_valid(h) or not is_instance_valid(h.wizard) or h.wizard.f!=f:
			return
		wand = h.wizard.wand_side()
		limb = f.by_name.get("forearm"+wand)
		front = Vector3(sin(h.wizard.face_yaw),0.0,cos(h.wizard.face_yaw))
	if not _live(limb) or limb.freeze:
		return
	var span := float(cfg.recover_s)*clampf(home.room.dazes(f),0.0,1.0)
	if span<0.12 or not RuneTrap.claim_control(f,span):
		return
	var tangent := UP.cross(front)
	var shove: Vector3 = hit.d
	var bias := tangent.dot(shove.normalized())
	if absf(bias)<0.07:
		bias = tangent.dot(hit.at-f.torso.global_position)
	var sign_dir := -1.0 if bias<0.0 else 1.0
	var angle := deg_to_rad(Tuning.f("combo.arcane_psychic.aim_kick_deg"))*sign_dir*clampf(sqrt(spec.power*float(hit.k)),0.48,1.0)
	f.set_meta(TAG,self)
	kicks[id] = {"f":f,"p":limb,"id":id,"arm":wand,"side":tangent*sign_dir,"end":age+span,"span":span,"angle":angle,"hold":-1.0}
	limb.apply_central_impulse(tangent*sign_dir*limb.mass*float(cfg.snap_mps)*clampf(home.room.yields(f),0.0,1.0))
	if f is Creature and is_instance_valid(f.director) and is_instance_valid(f.director.projectiles):
		for s: Dictionary in f.director.projectiles._shots:
			if s.enemy and s.beast_id==id:
				s["before_jolt"] = cast_id
	cue("hand_open",limb.global_position)
	note("jolt",id)


func sustain(f: Fighter,_dt: float) -> void:
	if kicks.has(f.get_instance_id()) and Sight.sees(self,f,ev.tip):
		kicks[f.get_instance_id()].hold = age+0.04


func _strength(q: Dictionary) -> float:
	if age>=float(q.end):
		return 0.0
	if age<=float(q.hold):
		return 1.0
	return smoothstep(0.0,float(q.span),float(q.end)-age)


func _ready_arm(q: Dictionary) -> bool:
	if not is_instance_valid(q.f) or not _free(q.f) or not _live(q.p) or q.p.freeze or _strength(q)<=0.0:
		return false
	if q.arm!="":
		var h: Caster = home.room.hand(q.f.slot)
		if not is_instance_valid(h) or not is_instance_valid(h.wizard) or h.wizard.f!=q.f or h.wizard.wand_side()!=q.arm:
			return false
	return q.f.has_meta(TAG) and q.f.get_meta(TAG)==self


func twitch(event: CastEvent) -> bool:
	if retired or not is_instance_valid(event.caster) or not is_instance_valid(event.caster.f) or event.has_meta(TAG):
		return false
	var q: Dictionary = kicks.get(event.caster.f.get_instance_id(),{})
	if q.is_empty() or not _ready_arm(q) or event.aim_dir.is_zero_approx():
		return false
	var angle := float(q.angle)*_strength(q)
	var reach := event.tip.distance_to(event.lock_point)
	event.aim_dir = event.aim_dir.rotated(UP,angle).normalized()
	event.lock_point = event.tip+event.aim_dir*reach
	event.lock_normal = -event.aim_dir
	event.set_meta(TAG,true)
	note("shift",angle)
	return true


func _clear(q: Dictionary) -> void:
	if is_instance_valid(q.f) and q.f.has_meta(TAG) and q.f.get_meta(TAG)==self:
		q.f.remove_meta(TAG)
	kicks.erase(q.id)


func advance(_dt: float) -> void:
	_return_hit()
	for id: int in waiting.keys():
		if age>=float(waiting[id].end):
			waiting.erase(id)
	for q: Dictionary in kicks.values():
		if not _ready_arm(q):
			_clear(q)
		elif q.f is Creature and is_instance_valid(q.f.director) and is_instance_valid(q.f.director.projectiles):
			for s: Dictionary in q.f.director.projectiles._shots:
				if s.enemy and s.beast_id==q.id and s.get("before_jolt",-1)!=cast_id:
					s.v = s.v.rotated(UP,float(q.angle)*_strength(q))
					s["before_jolt"] = cast_id
					note("shift",float(q.angle)*_strength(q))


func lit_segment(a: Vector3,b: Vector3,r: float,_skin: Fighter) -> void:
	for q: Dictionary in kicks.values():
		if not is_instance_valid(q.p):
			continue
		var arm: Vector3 = q.p.global_position
		var from := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(arm,a,b)
		if from.distance_to(arm)<r+0.23 and sees(from,arm):
			_clear(q)
			note("steady",q.id)


func cancel_at(at: Vector3,r: float,_school: String) -> void:
	lit_segment(at,at,r,null)
	for id: int in waiting.keys():
		if at.distance_to(waiting[id].at)<r+0.21 and sees(at,waiting[id].at):
			waiting.erase(id)
	if coat>0.0 and is_instance_valid(brushes(source,at,r)):
		coat = 0.0


func felt(school: String,at: Vector3,r: float,power: float,origin: Vector3) -> void:
	super(school,at,r,power,origin)
	if school=="light":
		lit_segment(at,at,r,null)


func active() -> bool:
	return not kicks.is_empty() or not waiting.is_empty() or not reply.is_empty()


func clear_objects() -> void:
	for q: Dictionary in kicks.values():
		_clear(q)
	waiting.clear()
	reply.clear()


func picture(out: Array,t: float) -> void:
	for q: Dictionary in kicks.values():
		if not is_instance_valid(q.p):
			continue
		var a: Vector3 = q.p.global_position
		var end: Vector3 = a+q.side*(0.15+0.46*_strength(q))
		Ink.line(out,a,end,0.059,ROSE,1.26)
		for i: int in [-1,1]:
			var arch: Vector3 = (a+end)*0.5+UP*i*0.115
			Ink.line(out,a,arch,0.028,WHITE,1.06)
			Ink.line(out,arch,end,0.028,WHITE,1.06)
			Ink.line(out,end,end-q.side*0.13+UP*i*0.15,0.046,Art.LILAC,1.12)
	for site: Dictionary in sites:
		var center: Vector3 = site.at+UP*(1.58+0.062*sin(t*3.6))
		var axis := flat_aim().cross(UP)*0.23
		for i: int in [-1,1]:
			Ink.line(out,center-axis,center+UP*i*0.14,0.041,WHITE,1.0)
			Ink.line(out,center+axis,center+UP*i*0.14,0.041,ROSE,1.0)
		Ink.line(out,center-UP*0.08,center+UP*0.08,0.076,Art.VIOLET,1.3)
