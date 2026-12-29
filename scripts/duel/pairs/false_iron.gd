extends "res://scripts/duel/pairs/illusion_pin.gd"
## One paid front. On an illusion-led shot only the real lane is
## swept by SolidPieces. All other paths are passive paint records.
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const IRIS := Color("d3a9ff")
const STEEL := Color("9fb3c8")
const DEEP := Color("352654")


func release_look() -> Dictionary:
	return {"chunks":[DEEP,STEEL],"sparks":[IRIS,Emblem.GOLD],"light":IRIS,"n":10}


func _picture(t: float,_v: float,_lens: Dictionary) -> Array:
	var out := []
	_stud(out,Vector3.ZERO,1.0,0.0 if quiet else t)
	return out


func _stud(out: Array,a: Vector3,k: float,t: float) -> void:
	Emblem.stud(out,a,k)
	for i in 3:
		var d := UP.rotated(Vector3.BACK,TAU*i/3.0+t*3.2)
		Ink.line(out,a+d*k*0.16-Vector3.BACK*k*0.11,a+d*k*0.16+Vector3.BACK*k*0.08,k*0.039,IRIS,1.02)


func _send(dir: Vector3,part: float) -> void:
	var before := thrown.size()
	super(dir,part)
	if before<thrown.size():
		thrown.back().mass_kg = float(cfg.mass_kg)*part


func eligible(f: Fighter,single := 0) -> bool:
	if retired or not is_instance_valid(f) or f==source or not home.can_hit(f) or blocked.has(f.get_instance_id()):
		return false
	if (single!=0 and f.get_instance_id()!=single) or (spec.form in ["bolt","beam","imbue"] and DuelDodge.passing(f)):
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=source.slot
	return not friend(f)


func imbue() -> void:
	set_coat(_shed)
	cue("palm_runes_seal",ev.tip)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard:
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.has_meta(&"lightning_bent") and hit.get("first",false) and not hit.get("curtain",false):
		p.state = SolidPieces.GONE
		flare(hit.at,0.59)
		return
	super(p,hit)


func _near(a: Vector3,b: Vector3,at: Vector3,r: float) -> bool:
	var point := Geometry3D.get_closest_point_to_segment(at,a,b) if not a.is_equal_approx(b) else a
	return point.distance_to(at)<=r and sees(point,at)


func lit_segment(_a: Vector3,_b: Vector3,_r: float,_skin: Fighter) -> void: pass


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if not retired and school=="light":
		lit_segment(at,at,r,null)


func spark(at: Vector3,r: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not p.has_meta(&"lightning_bent") and _near(at,at,p.pos,r+p.radius):
			p.set_meta(&"lightning_bent",true)
			p.vel = p.vel.rotated(UP,1.23)*0.63
			note("bent",p.id)
	for row: Dictionary in awaiting:
		if is_instance_valid(row.p) and _near(at,at,row.p.global_position,r+0.27):
			row.released = true
	for q: Dictionary in changes.values():
		if _near(at,at,q.at,r+0.23):
			shrink_back(q)
			note("knocked_free",q.id)
	for q: Dictionary in fields.duplicate():
		if _near(at,at,q.at+UP*0.19,r+float(q.r)):
			finish(q)
	if not trap.is_empty() and _near(at,at,trap.at+UP*0.11,r+0.31):
		trap.clear()
	for q: Dictionary in marks.duplicate():
		if _near(at,at,q.at+UP*0.11,r+0.33):
			marks.erase(q)
	if not jet.is_empty() and _near(jet.from,jet.to,at,r+float(cfg.beam_width)):
		held = -1.0
		jet.clear()
	if coat>0.0 and is_instance_valid(source.torso) and _near(at,at,source.torso.global_position,r+0.64):
		coat = 0.0


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	super(out)
	if held<0.0 or retired or jet.is_empty():
		return
	for j in 9:
		var a: Vector3 = jet.from.lerp(jet.to,j/9.0)
		var b: Vector3 = jet.from.lerp(jet.to,(j+1)/9.0)
		Ink.line(out,a,b,0.084,IRIS if j%3==0 else Color("ddf2ff"),1.07)
