extends "res://scripts/duel/pairs/door_cast.gd"
## The arcane ball disappears at first real contact. It buys no initial
## wound. Its delayed force comes down through a fixed visible opening.
const ForceArt := preload("res://scripts/duel/pairs/fold_force_art.gd")
var owned := {}
var next_pulse := 0.0


func release_look() -> Dictionary:
	return {"chunks":[ForceArt.IRIS,ForceArt.WHITE],"sparks":[Lip.JADE,ForceArt.WHITE],"light":ForceArt.IRIS,"n":14}


func bolt() -> void:
	var p := throw_body("arcane",budget,_arrive,ForceArt.flight,ev.tip,ev.aim_dir,float(cfg.speed_mps))
	if p!=null:
		p.hits = p.bounces+1
		p.g = 0.0
		p.g_after = 0.0
		p.can_sever = false
		p.kind = "blunt"
	cue("rock_knock",ev.tip)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or p.caster!=source or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false):
		note("ward")
		return
	var at: Vector3 = hit.at+hit.normal*0.072
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f):
		if not eligible(f) or warded(f,hit.dir,hit.at,"arcane"):
			return
		at = f.torso.global_position
	var spot := ground(at)
	if spot.is_finite() and sees(at,spot+UP*0.14):
		_point(spot,float(cfg.bolt_m),1.0)
		note("swallowed",hit.at)


func burst() -> void:
	var start_at := feet_point()
	var to := ground(ev.lock_point)
	if not start_at.is_finite() or not to.is_finite():
		return
	var radius := clampf((to-start_at).slide(UP).length(),1.83,float(cfg.blast_m))
	for i: int in [0,1,-1]:
		var at := ground(start_at+flat_aim().rotated(UP,0.63*i)*radius)
		if at.is_finite() and sees(ev.tip,at+UP*0.53):
			_point(at,float(cfg.burst_m),0.68)


func exit_vector(_at: Vector3) -> Vector3:
	return UP*Tuning.f("space.drop_height_m")


func _point(at: Vector3,r: float,k: float,wait := 0.0,single := 0) -> void:
	if retired or not at.is_finite() or _count>=int(cfg.damage_n):
		return
	var g := Mouth.gate(self,at,at+exit_vector(at),0.33)
	if g.is_empty():
		note("roof",at)
		return
	var n := marks.size()
	super(at,r,k,maxf(wait,float(g.due)-age),single)
	if marks.size()>n:
		var q: Dictionary = marks.back()
		q.gate = g
		g.due = q.due


func _lane(dt: float) -> void:
	if held<0.0:
		return
	jet = stream(dt)
	if jet.is_empty() or age<next_pulse:
		return
	next_pulse = age+float(cfg.beat_s)
	var f: Fighter = jet.hit.get("fighter")
	if is_instance_valid(f) and (not eligible(f) or warded(f,jet.dir,jet.to,"arcane")):
		return
	var at := ground(jet.to-jet.dir*0.08 if not jet.hit.is_empty() else ev.lock_point)
	if at.is_finite() and sees(jet.from,at+UP*0.42):
		_point(at,float(cfg.bolt_m),0.81)


func unfold(q: Dictionary) -> void:
	q.end = age+(float(cfg.post_s) if spec.form in ["wall","raise"] else float(cfg.puff_s))
	q["falls"] = age+float(cfg.fall_s)
	note("opened",q.exit)


func _overhead(f: Fighter,at: Vector3) -> bool:
	var pitch := DuelWard.rune_pitch(f)
	if not is_finite(pitch) or pitch > -float(cfg.above_deg):
		return false
	blocked[f.get_instance_id()] = true
	DuelWard.take(f,float(Tuning.arr("defense.ward_bolt_damage")[0])*clampf(spec.power,0.0,1.5),at,"arcane")
	note("ward")
	note("overhead",at)
	return true


func _press(q: Dictionary,f: Fighter) -> void:
	if not eligible(f,q.single) or struck.has(f.get_instance_id()) or flat_gap(f,q.at)>float(q.r):
		return
	var exit: Vector3 = q.exit
	var p := brushes(f,exit,float(cfg.range_m)) if f is Creature else f.head
	if not is_instance_valid(p) or p.severed or p.missing or p.freeze or p.fighter!=f:
		return
	var at := skin_at(f,exit) if f is Creature else p.global_position+UP*p.half_ext.y
	if exit.y<at.y-0.11 or not sees(exit,at) or not sees(q.at+UP*0.27,at) or _overhead(f,at):
		return
	var k := minf(float(cfg.hit_k),Tuning.f("combo.payload_share"))*float(q.k)
	var h := blow(f,p,at,Vector3.DOWN,budget*k,"arcane")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"exit_point",exit)
	eats(h,float(cfg.pit_m)*clampf(sqrt(spec.power*float(q.k)),0.61,1.08))
	# Do not let a second horizontal hit-push compete with the vertical
	# rune impulse. The creature solver owns its own impact and recovery.
	if not f is Creature:
		Knockback.own_push[h.get_instance_id()] = true
		owned[h.get_instance_id()] = age+0.24
		var scale := clampf(spec.power*sqrt(float(q.k)),0.36,1.0)
		var speed := minf(float(home.room.limits().dv_mps),float(cfg.push_mps)*scale)
		if control(f,float(cfg.down_s))<=0.0:
			speed = minf(speed,0.67)
		var wish := Knockback._cap(f,Vector3.DOWN*speed)
		var impact := Knockback.rune_push(f,Knockback.body_mass(f)*absf(wish.y),Vector3.DOWN,-1.0,[],0.0,0.0,"arcane")
		note("down",impact.get("v",Vector3.ZERO))
	var payoff := Payoff.new()
	payoff.setup(f,ForceArt.mark())
	home.add_child(payoff)
	note("paid_off",f)
	body_affected.emit(f)
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	splash(at,UP,13,1.87,0.065,[Lip.JADE,ForceArt.IRIS,ForceArt.WHITE])
	cue("impact_floor",q.at)


func refresh(q: Dictionary,_dt: float,read: bool) -> void:
	if not read or age<float(q.falls):
		return
	if not Mouth.clear(self,q.at,q.exit,0.33):
		note("roof",q.at)
		finish(q)
		return
	for f: Fighter in others():
		_press(q,f)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="space":
		arcane(at,r)


func after(_dt: float) -> void:
	for id: int in owned.keys():
		if age>=float(owned[id]):
			Knockback.own_push.erase(id)
			owned.erase(id)


func busy() -> bool:
	return super() or not owned.is_empty()


func _exit_tree() -> void:
	for id: int in owned:
		Knockback.own_push.erase(id)
	owned.clear()
	super()


func details(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.074,Color("eee0ff"),1.02)
	var t := 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age
	for q: Dictionary in marks:
		ForceArt.blades(out,q.exit,Vector3.DOWN,t,0.67)
		ForceArt.orb(out,q.at+UP*0.6,0.148,t)
	for q: Dictionary in fields:
		var u := clampf((age-float(q.t))/float(cfg.fall_s),0.0,1.0)
		Lip.lip(out,q.exit,Vector3.DOWN,0.53,t,1.0)
		ForceArt.blades(out,q.exit,Vector3.DOWN,t,0.61)
		if u<1.0:
			ForceArt.orb(out,q.exit.lerp(q.at+UP*0.44,u*u),0.27,t)
		else:
			Lip.lip(out,q.at+UP*0.084,UP,0.63,t,0.93)
