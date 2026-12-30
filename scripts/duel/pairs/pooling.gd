extends "res://scripts/duel/pairs/gravity_cast.gd"
## The initial column is a real delayed hit. A foot on its disc earns
## a single slow. Wound rates change only while the owner is present.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const CLAIM := &"ord_pooling"
const BERRY := Color("900f35")
const GLOW := Color("ff5269")
const VIOLET := Color("351535")
var pools := {}


func release_look() -> Dictionary:
	return {"chunks":[VIOLET,GLOW,BERRY],"sparks":[GLOW,BERRY],"light":BERRY,"n":12}


func eligible(f: Fighter,single := 0) -> bool:
	if not is_instance_valid(f) or not is_instance_valid(source) or not source.alive or not super(f,single):
		return false
	if f is Creature:
		var summoner_id := int(f.memory.get("summoner",-1))
		return summoner_id<0 or (summoner_id!=source.slot and not SpellHits.teammate(summoner_id,source))
	return not friend(f)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _grounded(f: Fighter) -> bool:
	return eligible(f) and is_instance_valid(f.torso) and not f.torso.freeze and mobile(f) and not f.in_air() and not RuneTrap.has_status(f,"rooted") and not f.has_meta(&"ord_head_rush") and not f.has_meta(&"floor_door_cast")


func _feed(q: Dictionary) -> void:
	for f: Fighter in others():
		if not _grounded(f) or not eligible(f,q.single) or flat_gap(f,q.at)>float(q.r):
			continue
		var foot := leg(f)
		if not is_instance_valid(foot) or absf(foot.global_position.y-foot.half_ext.y-q.at.y)>(1.08 if f is Creature else 0.48) or not sees(q.at+UP*0.21,foot.global_position):
			continue
		var id := f.get_instance_id()
		if not struck.has(id) and spec.form in ["wall","raise"]:
			_impact(f,foot,foot.global_position,Vector3.DOWN,float(q.k),false)
		if not struck.has(id):
			continue
		var tail := Tuning.f("combo.pooling.linger_s")
		if not pools.has(id):
			if f.has_meta(CLAIM):
				continue
			var span := control(f,float(q.end)-age+tail)
			if span<=0.0:
				continue
			pools[id] = {"id":id,"f":f,"start":age,"end":age+span,"leave":age+tail,"at":q.at}
			f.set_meta(CLAIM,self)
			note("pooled",id)
		pools[id].leave = age+tail


func opened(q: Dictionary) -> void:
	_feed(q)


func refresh(q: Dictionary,_dt: float,read: bool) -> void:
	if read:
		_feed(q)


func _release_pool(rec: Dictionary) -> void:
	var f: Fighter = rec.f
	if is_instance_valid(f) and f.has_meta(CLAIM) and f.get_meta(CLAIM)==self:
		f.remove_meta(CLAIM)
	pools.erase(rec.id)


func _valid_pool(rec: Dictionary) -> bool:
	var f: Fighter = rec.f
	return not retired and is_instance_valid(f) and _grounded(f) and age<minf(float(rec.end),float(rec.leave)) and f.has_meta(CLAIM) and f.get_meta(CLAIM)==self and sees(rec.at+UP*0.28,f.torso.global_position)


func pool_delta(p: VoxelPart,flow: float) -> float:
	if flow<=0.0 or not is_instance_valid(p) or not is_instance_valid(p.fighter) or p.stone or p.freeze or p.missing or p.severed:
		return 0.0
	var f := p.fighter as Fighter
	if not pools.has(f.get_instance_id()) or not _valid_pool(pools[f.get_instance_id()]):
		return 0.0
	for slot: StringName in [&"clot_cuff",&"blood_finger",&"chilblain_hold",&"ord_blood_bubble",&"ord_red_hedge",&"ord_wound_briar",&"ord_blood_thread",&"scented_cut",&"ord_blood_paint"]:
		if p.has_meta(slot):
			return 0.0
	var waist := f.torso.global_position.y-f.torso.half_ext.y*0.74
	if p.global_position.y>=waist:
		return flow*(Tuning.f("combo.pooling.upper_mult")-1.0)
	return maxf(0.0,minf(Tuning.f("blades.wound_bleed_cap"),flow*Tuning.f("blades.serrated_bleed_mult"))-flow)


func after(_dt: float) -> void:
	for rec: Dictionary in pools.values():
		if not _valid_pool(rec):
			_release_pool(rec)
			continue
		var f: Fighter = rec.f
		if f.slow_timer<=0.045:
			f.slow(0.085,Tuning.f("combo.pooling.slow"))


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	super(school,at,r,energy,origin)
	if retired:
		return
	if school=="levitation":
		for rec: Dictionary in pools.values():
			if is_instance_valid(rec.f) and brushes(rec.f,at,r)!=null and sees(at,rec.f.torso.global_position):
				_release_pool(rec)
				note("unweighted",rec.id)
	elif school=="life" and is_instance_valid(casting_arm()):
		close_price(at,r,"sealed")
		if told.has("sealed"):
			retire()


func busy() -> bool:
	return super() or not pools.is_empty()


func retire() -> void:
	for rec: Dictionary in pools.values():
		_release_pool(rec)
	super()


func details(out: Array) -> void:
	if held>=0.0 and not jet.is_empty():
		var ray_head: Vector3 = jet.from
		var ray_tail: Vector3 = jet.to
		var steps := clampi(ceili(ray_head.distance_to(ray_tail)/0.061),1,264)
		var phase := 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age*6.10
		for bead: int in steps:
			var along := (bead+0.5)/steps
			var lit := fposmod(along*-5.0-phase,1.0)<0.21
			var point := ray_head.lerp(ray_tail,along)
			out.append(VoxelShape.cube(point,0.075+(0.019 if lit else 0.0),Color("ffbf96") if lit else GLOW,1.27 if lit else 0.89))
	var quiet := is_instance_valid(court.hud) and court.hud.reduce_motion
	for q: Dictionary in marks+fields:
		for i in 12:
			var d := Vector3.RIGHT.rotated(UP,TAU*i/12.0)
			var b: Vector3 = q.at+UP*0.045+d*float(q.r)*0.88
			var v := 0.44 if quiet else 0.51+0.38*sin(age*7.7+float(i))
			Ink.line(out,b,b+UP*v*0.26-d*0.15,0.071,BERRY,0.81)
			out.append(VoxelShape.cube(b+UP*v*0.28-d*0.15,0.069,GLOW,1.02))
	for rec: Dictionary in pools.values():
		if not is_instance_valid(rec.f):
			continue
		var f: Fighter = rec.f
		var waist := f.torso.global_position.y-f.torso.half_ext.y*0.7
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or p.missing or p.severed or p.global_position.y>waist:
				continue
			for j in 3:
				var k := float(j)*0.31 if quiet else fmod(age*1.96+j*0.31,1.0)
				var tip := p.to_global(Vector3(p.half_ext.x,lerpf(p.half_ext.y,-p.half_ext.y,k),0.0))
				Ink.line(out,tip,tip+UP*0.083,0.064,BERRY,0.96)
				out.append(VoxelShape.cube(tip-UP*0.041,0.061,GLOW,1.09))
