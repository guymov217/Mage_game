extends "res://scripts/duel/pairs/fire_front.gd"
## A visible ripple keeps new daze and stagger out. Existing timers,
## wound, bone, momentum, grabs and terrain all remain independent.
const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
const TAG := &"ord_steady_hum"
const GREEN := Color("a6f776")
var songs := {}
var spent := {}
var expected := {}
var beats := {}
const BRASS := Color("ffa352")


func start() -> void:
	hot_voice = false
	if is_instance_valid(court.hits):
		court.hits.landed.connect(_confirm_beat)
	super()


func release_look() -> Dictionary:
	return {"chunks":[MINT,SKY,GREEN],"sparks":[MINT,GREEN],"light":GREEN,"n":11}


func water(_at: Vector3,_r: float) -> void: pass


func _ally(f: Fighter) -> bool:
	return not retired and is_instance_valid(home) and is_instance_valid(source) and source.alive and Suture.friendly(self,f) and is_instance_valid(f.torso) and home.can_hit(f)


func eligible(f: Fighter,single := 0) -> bool:
	if not is_instance_valid(f) or f==source or (single!=0 and f.get_instance_id()!=single) or DuelDodge.passing(f):
		return false
	if _ally(f):
		return not spent.has(f.get_instance_id()) and not (spec.form=="rune" and f.has_meta(TAG))
	if not super(f,single):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return true


func warded(f: Fighter,way: Vector3,at: Vector3,school: String) -> bool:
	return not _ally(f) and super(f,way,at,school)


func steadies(f: Fighter) -> bool:
	if not _ally(f) or not f.has_meta(TAG) or f.get_meta(TAG)!=self:
		return false
	var q: Dictionary = songs.get(f.get_instance_id(),{})
	return not q.is_empty() and age<float(q.end)


func _settle(f: Fighter) -> bool:
	if not _ally(f) or muted or DuelDodge.passing(f):
		return false
	var id := f.get_instance_id()
	if spent.has(id):
		return false
	if f.has_meta(TAG):
		if spec.form=="beam" and f.get_meta(TAG)==self and songs.has(id):
			songs[id].end = age+Tuning.f("combo.steady_hum.s")
		return false
	f.set_meta(TAG,self)
	songs[id] = {"id":id,"f":f,"end":age+Tuning.f("combo.steady_hum.s")}
	if spec.form!="beam":
		struck[id] = true
	note("steadied",id)
	cue("snow_glint",f.torso.global_position)
	return true


func _thump(f: Fighter,p: VoxelPart,pt: Vector3,d: Vector3,k: float,_hot: bool,side_blow := false) -> bool:
	if _ally(f):
		if not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
			return false
		return _settle(f)
	return super(f,p,pt,d,k,false,side_blow)


func imbue() -> void:
	super()
	_settle(source)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard:
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _remove(q: Dictionary) -> void:
	if is_instance_valid(q.f) and q.f.has_meta(TAG) and q.f.get_meta(TAG)==self:
		q.f.remove_meta(TAG)
	songs.erase(q.id)
	spent[q.id] = true


# A pending wave is not an impact. A coat or a friendly contact
# never enters this branch. Only the exact body hit arms one beat.
func blow(f: Fighter,part: VoxelPart,at: Vector3,way: Vector3,J: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var h := super(f,part,at,way,J,school,kind,heat)
	if h!=null and not _ally(f):
		expected[f.get_instance_id()] = {"h":h,"f":f,"p":part,"until":age+float(cfg.warn_s)}
	return h


func _confirm_beat(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	if retired or not is_instance_valid(f):
		return
	var id := f.get_instance_id()
	var q: Dictionary = expected.get(id,{})
	if q.is_empty() or q.h!=h or q.f!=f or q.p!=p:
		return
	expected.erase(id)
	if result.is_empty() or result.get("blocked",false) or result.get("deflected",false) or result.get("clot",false) or result.get("cocoon",false):
		return
	_mark_beat(f)


func _contest(f: Fighter) -> bool:
	if retired or muted or not is_instance_valid(source) or not source.alive or not is_instance_valid(source.torso):
		return false
	if not is_instance_valid(f) or not eligible(f) or _ally(f) or not is_instance_valid(f.torso) or f.torso.freeze or f.state!="stand":
		return false
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return false
	return not Knockback.guarded(f) and not is_instance_valid(f.grabbed_by) and sees(source.torso.global_position,f.torso.global_position)


func _mark_beat(f: Fighter) -> void:
	if not _contest(f):
		return
	var id := f.get_instance_id()
	# A wizard's first hit can force a backward step. Sample its
	# remaining time once. Later blows cannot extend this beat.
	var warning := float(cfg.warn_s)
	if not (f is Creature):
		warning = maxf(warning,minf(f.reel_t,Tuning.f("knockback.reel_max_s")))
	var due := age+warning
	beats[id] = {"f":f,"due":due,"end":due+float(cfg.return_s),"start":Vector3.INF}
	note("warning",id)
	cue("snow_glint",f.torso.global_position)


func _read_beat(id: int,q: Dictionary) -> void:
	var f: Fighter = q.f
	if age>=float(q.end) or not _contest(f):
		beats.erase(id)
		note("passed_beat",id)
		return
	if age<float(q.due) or (not (f is Creature) and f.reel_t>0.0):
		return
	var torso := f.torso
	var pos := torso.global_position
	if not (q.start as Vector3).is_finite():
		q.start = pos
		note("listening",id)
		return
	var axis := (source.torso.global_position-pos).slide(UP).normalized()
	var speed := torso.linear_velocity.dot(axis)
	if speed<float(cfg.rush_mps) or (pos-q.start).dot(axis)<float(cfg.rush_m) or f.in_air():
		return
	if DuelWard.covers(f,-axis):
		beats.erase(id)
		note("guarded_beat",id)
		return
	# Shave the advance only. No lateral, vertical or reverse kick.
	var cap := minf(float(cfg.brake_mps),float(home.room.limits().dv_mps))
	var loss := minf(cap,speed*float(cfg.brake_k))*clampf(float(home.room.yields(f)),0.0,1.0)
	if loss<=0.0:
		return
	beats.erase(id)
	var impulse := -axis*loss
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and part.fighter==f and not part.severed and not part.missing and not part.freeze:
			part.apply_central_impulse(impulse*part.mass)
	note("checked_rush",{"id":id,"inward":speed,"dv":impulse,"axis":axis})
	splash(pos,impulse.normalized(),7,1.67,0.045,[MINT,BRASS,GREEN],0.28)
	cue("root_snap",pos)


func gust(at: Vector3,r: float) -> void:
	if retired:
		return
	for id: int in beats.keys():
		var f: Fighter = beats[id].f
		if is_instance_valid(f) and is_instance_valid(f.torso) and at.distance_to(f.torso.global_position)<=r+0.37 and sees(at,f.torso.global_position):
			beats.erase(id)
			note("dispersed_beat",id)
	super(at,r)


func advance(dt: float,read: bool) -> void:
	super(dt,read)
	for id: int in expected.keys():
		var q: Dictionary = expected[id]
		if age>float(q.until) or not is_instance_valid(q.f):
			expected.erase(id)
		elif trial_id>0 and q.f is Creature and q.f.last_spell_id==trial_id:
			# Story rebuilds its HitEvent. The director assigns the
			# enrolled id to this creature only on accepted contact.
			expected.erase(id)
			_mark_beat(q.f)
	for id: int in beats.keys():
		_read_beat(id,beats[id])
	for q: Dictionary in songs.values():
		if not is_instance_valid(q.f) or not steadies(q.f):
			_remove(q)


func flame(at: Vector3,r: float) -> void:
	if retired:
		return
	for q: Dictionary in songs.values():
		if not is_instance_valid(q.f):
			continue
		var p := brushes(q.f,at,r+0.23)
		if is_instance_valid(p) and sees(at,p.global_position):
			_remove(q)
			note("burnt",q.id)


func active() -> bool:
	return super() or not songs.is_empty() or not expected.is_empty() or not beats.is_empty()


func retire() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_confirm_beat):
		court.hits.landed.disconnect(_confirm_beat)
	expected.clear()
	beats.clear()
	for q: Dictionary in songs.values():
		_remove(q)
	super()


func _flame(out: Array,at: Vector3,k: float,t: float,seed: int) -> void:
	var x := flat_aim().cross(UP)*(0.83 if seed%2 else -0.83)
	var tip := at+UP*0.86*k+x*k*0.067*sin(t*2.3+seed)
	Ink.line(out,at,tip,0.087*k,GREEN,0.69)
	for i in 3:
		var leaf := at.lerp(tip,0.22+i*0.28)
		var side := x*(1.0 if i%2 else -1.0)
		Ink.line(out,leaf,leaf+side*0.19*k+UP*0.17*k,0.076*k,MINT,0.91)


func _details(out: Array,t: float) -> void:
	if held>=0.0 and not retired and not jet.is_empty():
		for segment in 8:
			var stem_a: Vector3 = jet.from.lerp(jet.to,segment/8.0)
			var stem_b: Vector3 = jet.from.lerp(jet.to,(segment+1)/8.0)
			Ink.line(out,stem_a,stem_b,0.084,GREEN if segment%4==1 else MINT,1.09)
	super(out,t)
	for q: Dictionary in beats.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso) or not is_instance_valid(source) or not is_instance_valid(source.torso):
			continue
		var chest: Vector3 = q.f.torso.global_position
		var axis := (source.torso.global_position-chest).slide(UP).normalized()
		var across := axis.cross(UP)
		var opened := age>=float(q.due)
		for j in 2:
			var point := chest+axis*(0.32+0.09*j)+UP*(0.046*sin(t*11.0)+0.12*j)
			for sign_i: int in [-1,1]:
				var edge := point+across*0.24*sign_i+axis*(0.09 if opened else 0.16)
				Ink.line(out,point,edge,0.064,BRASS if opened else MINT,1.01)
				Ink.line(out,edge,edge-UP*0.14,0.043,GREEN,0.91)
	for row: Dictionary in songs.values():
		if not is_instance_valid(row.f) or not is_instance_valid(row.f.torso):
			continue
		var mid: Vector3 = row.f.torso.global_position
		var fade := clampf((float(row.end)-age)*3.0,0.0,1.0)
		for i in 14:
			var theta := TAU*i/14.0
			var dir := Vector3.RIGHT.rotated(UP,theta)
			var n := dir.cross(UP)
			var root := mid+dir*(0.32+0.036*sin(t*4.65))+UP*0.066*sin(theta*3.0+t*2.21)
			Ink.line(out,root-n*0.06,root+n*0.06,0.039*fade,MINT,0.88)
			if i%2==0:
				Ink.line(out,root,root+n*0.073+UP*0.123*fade,0.053*fade,GREEN,1.16)
