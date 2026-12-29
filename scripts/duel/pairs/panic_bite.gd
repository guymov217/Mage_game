extends "res://scripts/duel/pairs/land_cast.gd"
## One bite. The runner's own fright commits it to a straight retreat,
## never a second hit. Only visible jaws can affect a voluntary strafe.
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Lens := preload("res://scripts/duel/pairs/psychic_lens.gd")
const Pack := preload("res://scripts/duel/pairs/turned_pack.gd")
var wave := []
var wave_end := 0.0
var frightened := false


func release_look() -> Dictionary:
	return {"chunks":[Pack.HONEY,Pack.INK],"sparks":[Pack.MAGENTA],"light":Pack.MAGENTA,"n":12}


func created(body: Runner) -> void:
	body.mode = "stalk"
	body.route = {"props":{},"steps":0.0}
	note("runners",int(told.get("runners",0))+1)


func nova() -> void:
	for i: int in [0,-1,1]:
		var d := flat_aim().rotated(UP,i*TAU/3.0)
		wave.append({"a":start_at+d*0.91,"d":d})
	wave_end = age+float(cfg.wave_s)
	before_step(0.0)


func wall() -> void:
	var a := spot_ahead()
	if not a.is_finite():
		return
	for i: int in [-1,1]:
		var body := send(a+across*i*0.81-flat_aim()*0.76,flat_aim(),float(cfg.pet_s))
		if body!=null:
			body.ready_at = age+float(cfg.arm_s)


func before_step(_dt: float) -> void:
	if age>=wave_end:
		wave.clear()
	while not wave.is_empty() and Runner.Slots.enough(self):
		var q: Dictionary = wave.pop_front()
		send(q.a,q.d,float(cfg.run_s),true)


func _eyes(body: Runner,f: Fighter) -> bool:
	return Sight.sees(self,f,body.global_position+UP*0.595)


func _bite(body: Runner,q: Dictionary,seen: bool) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if p.missing or p.severed or p.fighter!=f or not can_bite(f,body.prey):
		return
	if warded(f,body.face,q.at,"beasts"):
		body.retire("repelled")
		return
	var momentum := float(cfg.mass_kg)*float(cfg.run_mps)*(0.68 if body.small else 1.0)
	var h := blow(f,p,q.at,body.face,minf(momentum*0.31,budget*float(cfg.bite_k)),"beasts","cut")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"mind_cast",cast_id)
	eats(h,float(cfg.pit_m)*sqrt(clampf(spec.power,0.49,1.43))*(0.82 if body.small else 1.0))
	var kick := minf(float(cfg.kick_mps),momentum*0.043)
	var look := Pack.Etch.pay(false)
	look.colors = [Pack.MAGENTA,Pack.INK,Pack.CREAM]
	pay_off(f,body.face,kick/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"beasts")
	var id := f.get_instance_id()
	note("pressure",id)
	note("bite",p)
	if spec.form=="imbue":
		note("returned",id)
	var safe := not is_instance_valid(f.grabbed_by) and not Knockback.guarded(f)
	if f is Creature:
		safe = safe and not f.boss and not f.reactor().guarded()
	if not seen:
		note("averted",id)
	elif safe and not frightened and Tuning.i("combo.summon_control_hits")>0 and Mind.invert(self,f,Mind.span(self)):
		var turn := Mind.current(f)
		if turn!=null:
			turn.sideways = true
			frightened = true
			note("confused",id)
	spent[id] = true
	body.mode = "flee"
	body.face = -body.face
	body.direction = body.face
	body.strikes += 1
	body.snap = age
	body.until = minf(body.until,age+float(cfg.flee_s))
	body.trace(0.08)
	note("flight",body.face)
	splash(q.at,UP,12,2.57,0.078,[Pack.HONEY,Pack.MAGENTA,Pack.CREAM],0.71)
	cue("impact_air_body",q.at)


func _crash(body: Runner,hit: KinematicCollision3D) -> void:
	var victim := hit.get_collider()
	var d := body.direction
	if victim is RigidBody3D and not victim is VoxelPart:
		var loose := victim as RigidBody3D
		if not loose.freeze and loose.mass<=float(cfg.light_kg):
			var id := loose.get_instance_id()
			if not body.route.props.has(id):
				body.route.props[id] = true
				loose.apply_central_impulse((d+UP*0.67)*minf(float(cfg.prop_j),loose.mass*6.37))
				note("sent_flying",id)
				cue("rock_knock",hit.get_position())
			return
	var prop := SolidPieces.breakable_of(victim)
	if is_instance_valid(prop) and not prop.broken and prop.kind in ["wood","pottery","glass","clay"] and prop.local_box.get_volume()<=float(cfg.prop_m3):
		prop.struck(hit.get_position(),float(cfg.prop_j),d)
		note("cracked",prop.pid)
		if prop.broken:
			return
	body.retire("stopped")


func _run(body: Runner,d: Vector3,dt: float,panic: bool) -> void:
	var a := body.global_position
	var speed := float(cfg.flee_mps if panic else cfg.run_mps)
	var next := body.floor_at(a+d*dt*speed)
	if not next.is_finite() or absf(next.y-a.y)>0.137:
		if panic:
			body.retire("stopped")
		return
	body.face = d
	var hit := body.move_and_collide(next-a)
	var metres := a.distance_to(body.global_position)
	body.path += metres
	if panic:
		body.trace(0.23)
		body.route.steps += metres
		if hit!=null:
			_crash(body,hit)


func advance(pet: Fold,dt: float) -> void:
	if not trap.is_empty():
		return
	var body := pet as Runner
	if body.mode=="flee":
		_run(body,body.direction,dt,true)
		return
	var q := body.target(float(cfg.seek_m),false)
	if q.is_empty() or (spec.form=="nova" and start_at.distance_to(q.at)>float(cfg.ring_m)):
		return
	var seen := _eyes(body,q.f)
	if not seen and spec.form in ["raise","imbue"]:
		return
	var d := ((q.at as Vector3)-body.global_position).slide(UP).normalized()
	if not d.is_zero_approx():
		body.face = d
	if q.gap<=float(cfg.bite_m):
		_bite(body,q,seen)
	elif not d.is_zero_approx():
		_run(body,d,dt,false)


func _clear_eye(at: Vector3,r: float) -> void:
	for f: Fighter in others():
		if Mind.owns(self,f) and at.distance_to(Sight.point(f))<=r+0.27:
			Mind.clear_cast(self,f)
			note("cleared",f.get_instance_id())


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school=="light" and not retired:
		_clear_eye(at,r)


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	if retired:
		return
	if is_instance_valid(skin) and Mind.owns(self,skin):
		_clear_eye(Sight.point(skin),0.13)
	for f: Fighter in others():
		if Mind.owns(self,f):
			_clear_eye(Geometry3D.get_closest_point_to_segment(Sight.point(f),a,b),width)


func busy() -> bool:
	return super() or not wave.is_empty() or Mind.busy(self)


func retire() -> void:
	wave.clear()
	for f: Fighter in Growth.bodies():
		if Mind.owns(self,f):
			Mind.clear_cast(self,f)
	super()


func paint(out: Array) -> void:
	var t := 0.0 if quiet else age
	if held>=0.0 and not jet.is_empty():
		# Opposing teeth close in waves along the live hunting line.
		var span: Vector3 = jet.to-jet.from
		for j: int in 8:
			var gum: Vector3 = jet.from+span*(j/8.0)
			Pack.Etch.line(out,gum,gum+span/8.0,0.098,Pack.HONEY,1.14)
			var jaw := UP*(0.156+0.043*sin(t*8.0-j))
			var fang: Vector3 = gum+span*(0.36/8.0)
			Pack.Etch.line(out,gum+jaw,fang,0.052,Pack.CREAM,1.07)
			Pack.Etch.line(out,gum-jaw,fang,0.052,Pack.MAGENTA,1.13)
	for body: Runner in pets:
		if not body.exposed:
			continue
		var a := body.global_position+UP*(0.262+absf(sin(body.path*6.7))*0.052)
		var fleeing := body.mode=="flee"
		Pack.draw(out,a,body.face,t,0.0 if quiet else body.path,false,true,0.096 if fleeing else 1.0)
		if fleeing:
			for i in range(1,body.wake.size()):
				Pack.Etch.line(out,body.wake[i-1]+UP*0.154,body.wake[i]+UP*0.154,0.047+0.004*i,Pack.MAGENTA,0.52)
		else:
			Lens.lens(out,a+UP*0.274,body.face.cross(UP),UP,0.212,t,Pack.CREAM)
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		var p := source.torso.global_position+UP*0.318+source.torso.global_basis.x*0.316
		Lens.lens(out,p,flat_aim().cross(UP),UP,0.214,t,Pack.HONEY)
	if not trap.is_empty():
		Lens.lens(out,trap.at+UP*0.132,flat_aim().cross(UP),flat_aim(),0.563,t,Pack.HONEY)
