extends "res://scripts/duel/pairs/pale_guard.gd"
## The hands strike as ordinary bone. The sound comes from a paid
## impact or from hitting the raised ribs. A distant shooter stays safe.
const Bells := preload("res://scripts/duel/pairs/chime_wall.gd")
var line := Bells.new()
var rings := []
var voices := {}
var glass := {}
var muted := false


func start() -> void:
	line.bind(self)
	super()
	tint = Bells.SEA
	rig_role = Anatomy.Role.BELLOWS


func release_look() -> Dictionary:
	return {"chunks":[Fingers.IVORY,Fingers.BONE,Bells.SEA],"sparks":[SOUL,Bells.SEA],"light":Bells.SEA,"n":14}


func _picture(t: float,speed: float,lens: Dictionary) -> Array:
	var out := super(t,speed,lens)
	Jaw.draw(out,Vector3.FORWARD*0.24,Vector3.FORWARD,0.65,0.56,0.53 if quiet else 0.52+0.38*sin(23.0*t),Bells.SEA)
	return out


func setup_site(q: Dictionary) -> void:
	if spec.form=="wall":
		line.hang(q)


func closed(q: Dictionary) -> void:
	line.remove(q)


func wall_reply(a: Vector3,f: Fighter) -> void:
	_boom(a,f,false)


func _on_guard(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or p.ward_hit or not hit.get("first",false) or hit.get("collider") not in guards:
		return
	var g: Guard = hit.collider
	if p.school not in ["life","air"] and is_instance_valid(p.caster) and eligible(p.caster) and p.mass_kg*float(hit.get("speed",0.0))>0.05:
		# Even the blow that breaks the ribs can ring the last chime.
		g.breath = 1.0
		_boom(hit.at+hit.normal*0.134,p.caster,false)
	super(p,hit)


func _beat_guard(body: Guard,dt: float) -> void:
	body.breath = move_toward(body.breath,0.14,dt*2.9)
	if body.used_hand:
		return
	var f := choose(body)
	if f==null:
		return
	var at := collar(body,f)
	if at.is_finite() and body.pursue(at,dt,float(cfg.step_mps),float(cfg.claw_m)):
		body.used_hand = true
		rake(body,f,at)


func _answer_bone(f: Fighter,_p: VoxelPart,at: Vector3) -> void:
	if spec.form=="nova":
		_hush(f)
	elif spec.form in ["bolt","beam","burst","rune"]:
		rouse(at,f)
	if spec.form=="imbue":
		_boom(source.torso.global_position,f,true)
	elif spec.form!="nova" or not told.has("ring"):
		_boom(source.torso.global_position if spec.form=="nova" else at,f,true)


func _hush(f: Fighter) -> void:
	if muted or not mobile(f) or f is Creature or RuneTrap.has_status(f,"silenced"):
		return
	var span := control(f,Tuning.f("sound.nova_silence_s")*Tuning.f("combo.payload_share"))
	if span<=0.0:
		return
	var id := f.get_instance_id()
	var until := RuneTrap.clock()+span
	if not RuneTrap._status.has(id):
		RuneTrap._status[id] = {}
	RuneTrap._status[id]["silenced"] = until
	voices[id] = {"f":f,"until":until}
	note("silenced",id)


func _release_voice(id: int) -> void:
	var flags: Dictionary = RuneTrap._status.get(id,{})
	if flags.get("silenced",-1.0)==voices[id].until:
		flags.erase("silenced")
	voices.erase(id)


func _boom(at: Vector3,f: Fighter,direct: bool) -> void:
	if muted or retired or rings.size()>=8:
		return
	rings.append({"a":at,"r":0.0,"target":f,"born":age,"paid":false,"direct":direct})
	note("ring",at)
	cue("bone_crack",at)


func _break_at(at: Vector3,r: float) -> void:
	if glass.size()>=int(cfg.shatter_n):
		return
	for prop: Breakable in Breakable.all.duplicate():
		if not is_instance_valid(prop) or not prop.is_inside_tree() or prop.is_queued_for_deletion() or prop.broken or prop.kind not in ["glass","ice","crystal"] or prop.get_world_3d()!=get_world_3d() or glass.has(prop.get_instance_id()):
			continue
		var box := Growth.box_of(prop)
		var edge := at.clamp(box.position,box.end)
		if edge.distance_to(at)>r or box.size[box.size.min_axis_index()]>0.35:
			continue
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at,box.get_center(),MASK))
		if not hit.is_empty() and SolidPieces.breakable_of(hit.collider)!=prop:
			continue
		glass[prop.get_instance_id()] = true
		var d := at.direction_to(box.get_center())
		prop.burst_now(edge,d if not d.is_zero_approx() else flat_aim(),budget*0.08)
		note("brittle",edge)
		if glass.size()>=int(cfg.shatter_n):
			return
	for spell: Node in home._alive():
		if spell==self:
			continue
		for pt: Vector3 in spell.ice_points():
			if glass.has(pt) or at.distance_to(pt)>r or not sees(at,pt-at.direction_to(pt)*0.18):
				continue
			glass[pt] = true
			spell.shatter(pt,0.47)
			note("brittle",pt)
			if glass.size()>=int(cfg.shatter_n):
				return


func _answer_wave(q: Dictionary) -> void:
	var f: Fighter = q.target if is_instance_valid(q.target) else null
	if q.paid or not _live_foe(f):
		return
	var p := brushes(f,q.a,q.r)
	if not is_instance_valid(p):
		return
	var pt := p.to_global(p.to_local(q.a).clamp(-p.half_ext,p.half_ext))
	if not sees(q.a,pt):
		return
	q.paid = true
	var d: Vector3 = (f.torso.global_position-q.a).slide(UP).normalized()
	if d.is_zero_approx():
		d = flat_aim()
	if not q.direct and warded(f,d,pt,"sound"):
		return
	var id := f.get_instance_id()
	# A direct blow already paid for its own push. The returning shock
	# from a struck post is a separate, smaller share of the same bolt.
	if not q.direct:
		var h := blow(f,p,pt,d,budget*float(cfg.boom_k)*Tuning.f("combo.payload_share"),"sound")
		if h==null:
			return
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.pit_m)*0.61)
		pay_off(f,d,1.21/maxf(0.1,Tuning.f("knockback.gain_hit")),Anatomy.print_of(),"sound")
		note("answered",id)
	if spec.form!="nova" and mobile(f) and not used.has(id):
		var span := control(f,float(cfg.reel_s))
		if span>0.0:
			f.stagger = maxf(f.stagger,span)
			note("reeled",id)


func _maintain(dt: float) -> void:
	for id: int in voices.keys():
		var q: Dictionary = voices[id]
		if not is_instance_valid(q.f) or not q.f.alive or RuneTrap.clock()>=float(q.until):
			_release_voice(id)
	for q: Dictionary in rings.duplicate():
		q.r = minf(Tuning.f("combo.rattle.radius_m"),float(q.r)+float(cfg.boom_mps)*dt)
		if age>=float(q.get("scan",0.0)):
			q["scan"] = age+float(cfg.read_s)
			_break_at(q.a,q.r)
		_answer_wave(q)
		if age-float(q.born)>=float(cfg.rattle_s) or float(q.r)>=Tuning.f("combo.rattle.radius_m"):
			rings.erase(q)


func gust(at: Vector3,r: float) -> void:
	if retired:
		return
	for q: Dictionary in rings.duplicate():
		if q.a.distance_to(at)<=r+float(q.r):
			rings.erase(q)
			note("quieted",at)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos)<=r+p.radius:
			muted = true
			note("quieted",at)
	for g: Guard in guards:
		if g.gap(at)<=r:
			muted = true
			note("quieted",at)
	for id: int in voices.keys():
		if not is_instance_valid(voices[id].f) or brushes(voices[id].f,at,r)!=null:
			_release_voice(id)
			note("quieted",at)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if retired or school!="life":
		return
	_cancel_receipts(at,r)
	for q: Dictionary in fields.duplicate():
		if q.at.distance_to(at)<=r+0.89:
			finish(q)
	for q: Dictionary in rings.duplicate():
		if q.a.distance_to(at)<=r:
			rings.erase(q)


func extra() -> bool:
	return not rings.is_empty() or not voices.is_empty() or super()


func _leave() -> void:
	for id: int in voices.keys():
		_release_voice(id)
	line.clear()
	rings.clear()
	super()


func _site_art(out: Array,at: Vector3,_r: float,t: float,primed: bool) -> void:
	if spec.form=="wall" and not primed:
		return
	var n := 8 if spec.form=="nova" else 4
	for i: int in n:
		var d := flat_aim().rotated(UP,TAU*i/n)
		var root := at+d*(0.49 if primed else 0.82)
		var wrist := root+UP*(0.072 if primed else 0.27+0.085*sin(t*12+i))
		Anatomy.bone(out,root,wrist,0.063)
		Fingers.hand(out,wrist,UP,-d,0.62 if primed else 0.93,0.54+0.34*sin(t*11+i))
	Jaw.draw(out,at+UP*(0.193 if primed else 0.63),flat_aim(),0.81,0.71,0.43+0.36*cos(t*16),Bells.SEA)


func _decorate(out: Array,body: Guard,hands: PackedVector3Array) -> void:
	var k := body.growth
	var t := 0.0 if quiet else age
	var d := body.face
	for i in 5:
		var side := d.cross(UP)*(i-2)*0.113
		var hook := body.global_position+(UP*1.22+side+d*0.312)*k
		var tip := hook+(d*0.092*sin(i+19*t)-UP*(0.319+0.06*cos(i)))*k
		Anatomy.bone(out,hook,tip,0.053*k)
		out.append(VoxelShape.cube(tip,k*0.084,Bells.SEA,0.96))
	for pt: Vector3 in hands:
		out.append(VoxelShape.cube(pt,0.094*k,Bells.SEA,1.13))


func _extras(out: Array) -> void:
	var t := 0.0 if quiet else age
	for q: Dictionary in line.rails.values():
		line.draw(out,q,flat_aim(),t)
	for q: Dictionary in rings:
		for i in 27:
			var d := Vector3.RIGHT.rotated(UP,i*TAU/27)
			var mid: Vector3 = q.a+d*q.r+UP*sin(i*1.62+t*8.7)*0.19
			out.append(VoxelShape.cube(mid,0.104,Bells.SEA,0.99))
			if i%3==0:
				Anatomy.bone(out,mid-UP*0.14,mid+UP*0.16,0.059)
