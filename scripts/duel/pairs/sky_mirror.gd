extends "res://scripts/duel/pairs/hanging_lens.gd"
## A staring orb lays a short horizon across outgoing physical shots.
## Level attacks and the player’s actual view remain untouched.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const LILAC := Color("e6d8ff")
const CORE := Color("ff8ec7")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const TAG := &"ord_sky_mirror"
var mirrors := {}
var bends := []
var face := Vector3.INF


func start() -> void:
	super()
	if is_instance_valid(watch):
		watch.blade_walls.erase(self)


func eligible(f: Fighter,single := 0) -> bool:
	if not super(f,single):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		if summoner_slot>=0 and (summoner_slot==source.slot or SpellHits.teammate(summoner_slot,source)):
			return false
	return true


func release_look() -> Dictionary:
	return {"chunks":[LILAC,CORE],"light":CORE,"sparks":[CORE,LILAC],"n":13}


func cross_piece(_p: SolidPieces.Piece,_motion: Vector3) -> Dictionary:
	return {}


func intercept(_p: SolidPieces.Piece,_cut: Dictionary) -> bool:
	return false


func measure(_f: Fighter,_p: VoxelPart) -> float:
	return 1.0


func burst() -> void:
	for i: int in [-1,0,1]:
		var d := (ev.aim_dir.rotated(UP,float(i)*float(cfg.fan_rad))+UP*float(i)*0.093).normalized()
		_gate(ev.tip,ev.tip+d*float(cfg.train_m),d,float(cfg.orb_m),"train",0.82)


func _touch_gate(q: Dictionary) -> void:
	face = q.at
	super(q)
	face = Vector3.INF


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	if not super(f,p,at,d,k,frozen):
		return false
	var eye := face if face.is_finite() else Sight.point(source)
	if not Sight.sees(self,f,eye) or f.has_meta(TAG):
		note("averted",f.get_instance_id())
		return true
	var span := control(f,minf(Tuning.f("psychic.motion_cap_s"),Tuning.f("psychic.confusion_s")*Tuning.f("combo.payload_share")*k))
	if span<=0.0:
		return true
	var id := f.get_instance_id()
	var q := {"f":f,"id":id,"old":{},"end":age+span}
	for shot: SolidPieces.Piece in court.solid.live():
		if shot.caster==f:
			q.old[shot.id] = true
	if f is Creature and is_instance_valid(f.director) and is_instance_valid(f.director.projectiles):
		for s: Dictionary in f.director.projectiles._shots:
			if s.enemy and s.beast_id==id:
				s["old_horizon"] = cast_id
	mirrors[id] = q
	f.set_meta(TAG,self)
	note("horizon",id)
	cue("snow_glint",at)
	return true


func _level(at: Vector3,v: Vector3) -> Vector3:
	var speed := v.length()
	var flat := v.slide(UP)
	if flat.length()<0.07 or speed<0.09 or absf(v.y/speed)<float(cfg.level_sine):
		return v
	var n := flat.normalized()
	var pitch := atan2(v.y,flat.length())
	var angle := minf(absf(pitch)*float(cfg.turn_share),deg_to_rad(float(cfg.turn_deg)))
	var out := n.rotated(n.cross(UP),pitch-signf(pitch)*angle)*speed
	bends.append({"a":at,"b":at+v.normalized()*0.65,"c":at+out.normalized()*0.65,"born":age})
	note("before",v)
	note("after",out)
	return out


func _steer(q: Dictionary) -> void:
	for p: SolidPieces.Piece in court.solid.live():
		if p.caster!=q.f or p.state!=SolidPieces.FLY or q.old.has(p.id) or p.has_meta(&"catcher_hold"):
			continue
		q.old[p.id] = true
		p.vel = _level(p.pos,p.vel)
	if not q.f is Creature or not is_instance_valid(q.f.director) or not is_instance_valid(q.f.director.projectiles):
		return
	for s: Dictionary in q.f.director.projectiles._shots:
		if s.enemy and s.beast_id==q.id and s.get("old_horizon",-1)!=cast_id:
			s["old_horizon"] = cast_id
			s.v = _level(s.pos,s.v)


func _restore(q: Dictionary) -> void:
	if is_instance_valid(q.f) and q.f.has_meta(TAG) and q.f.get_meta(TAG)==self:
		q.f.remove_meta(TAG)
	mirrors.erase(q.id)


func upkeep(dt: float) -> void:
	super(dt)
	bends = bends.filter(func(q):return age-float(q.born)<0.33)
	for q: Dictionary in mirrors.values():
		if age>=float(q.end) or not is_instance_valid(q.f) or not eligible(q.f) or not q.f.has_meta(TAG) or q.f.get_meta(TAG)!=self:
			_restore(q)
		else:
			_steer(q)


func lit_segment(a: Vector3,b: Vector3,r: float,_skin: Fighter) -> void:
	for q: Dictionary in mirrors.values():
		if not is_instance_valid(q.f):
			continue
		var eye := Sight.point(q.f)
		if not eye.is_finite():
			continue
		var near_ := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(eye,a,b)
		if near_.distance_to(eye)<r+0.24 and sees(near_,eye):
			_restore(q)
			note("cleared",q.id)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if school=="gravity":
		super(school,at,r,energy,from_)
	if school in ["light","gravity"]:
		lit_segment(at,at,r,null)


func stop_all() -> void:
	for q: Dictionary in mirrors.values():
		_restore(q)
	bends.clear()
	super()


func extra() -> bool:
	return super() or not mirrors.is_empty() or not bends.is_empty()


func paint(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment: int in range(10):
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.069,Color("ecc8ff"),0.97)
	super(out)
	for q: Dictionary in gates:
		if q.mode=="fall":
			continue
		var n := flat_aim().cross(UP)
		for sign_: int in [-1,1]:
			var mid: Vector3 = q.at+UP*0.238*sign_
			for i: int in [-1,1]:
				Ink.line(out,q.at+n*i*0.38,mid,0.059,CORE,1.08)
		Ink.line(out,q.at-UP*0.16,q.at+UP*0.16,0.083,LILAC,1.26)
	for q: Dictionary in mirrors.values():
		if is_instance_valid(q.f):
			var eye := Sight.point(q.f)
			if eye.is_finite():
				var side := flat_aim().cross(UP)
				Ink.line(out,eye-side*0.49,eye+side*0.49,0.041,CORE,0.97)
				for i: int in [-1,1]:
					for j: int in [-1,1]:
						var a := eye+side*0.38*i
						Ink.line(out,a+UP*j*0.26,a+UP*j*0.07,0.061,LILAC,1.15)
	for s: Dictionary in bends:
		Ink.line(out,s.a,s.b,0.034,CORE,0.69)
		Ink.line(out,s.a,s.c,0.064,LILAC,1.17)
