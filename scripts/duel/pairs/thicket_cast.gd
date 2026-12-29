extends "res://scripts/duel/pairs/land_cast.gd"
## The moving hunter and the root each spend the same original ticket.
## A root can bite at ankle height only over connected ground.
const Brush := preload("res://scripts/duel/pairs/brush_runner.gd")
const LEAF := Color("73b944")
const LIME := Color("d1ed7b")
const ROOT := Color("74402c")
const SHADE := Color("303520")
const RUST := Color("ca6740")
const BONE := Color("ffe6b6")
const TIPS := [ROOT,RUST,BONE,LEAF]
var stamps := {}


func release_look() -> Dictionary:
	return {"chunks":[ROOT,LEAF],"sparks":[LIME,BONE],"light":LIME,"n":9}


func make_pet(a: Vector3,d: Vector3,life: float,single := 0,tiny := false) -> Fold:
	var body := Brush.new()
	var hp := float(cfg.hp)
	if spec.payload=="beasts":
		hp *= Tuning.f("combo.payload_share")
	if not body.unfold(self,a,d,life,single,tiny,hp):
		body.free()
		return null
	body.mode = "hunt"
	body.direction = body.face
	body.route = {"born":age,"retaliated":{},"poke":0.0}
	created(body)
	cue("root_burst",body.global_position)
	note("hatch",body.get_instance_id())
	return body


func _watch() -> void:
	if not pets.is_empty() and not trap.is_empty() and age>=float(trap.arm):
		var center: Vector3 = trap.at
		if not ground(center+UP*0.06,0.24).is_finite():
			note("uprooted",center)
			retire()
			return
	super()


func follow(body: Runner,p: Vector3,speed: float,dt: float) -> void:
	var at := body.global_position
	var delta := (p-at).slide(UP)
	if delta.length()<0.029:
		return
	body.face = delta.normalized()
	var foot := body.floor_at(at+delta.limit_length(speed*dt))
	if not foot.is_finite() or absf(foot.y-at.y)>float(cfg.step_m) or not body.clear_line(at+UP*0.22,foot+UP*0.22):
		body.retire("stranded")
		return
	body.move_and_collide(foot-at)
	var moved := at.distance_to(body.global_position)
	body.path += moved
	body.angle += moved/0.298
	body.trace(0.23)


func injure(f: Fighter,p: VoxelPart,at: Vector3,dir: Vector3,share_k: float,kick: float,cut: bool,native := false) -> bool:
	if not can_bite(f) or not is_instance_valid(p) or p.severed or p.missing or p.fighter!=f:
		return false
	var d := dir.normalized() if not dir.is_zero_approx() else flat_aim()
	var school := "nature" if native else "beasts"
	if warded(f,d,at,school):
		return false
	var mass := float(cfg.mass_kg)
	var cap := minf(budget*share_k,mass*float(cfg.run_mps)) if not native else budget*share_k
	var h := blow(f,p,at,d,cap*(0.61 if p==f.head else 1.0),school,"cut" if cut else "blunt")
	if h==null:
		return false
	var impulse := h.momentum()
	h.mass_kg = mass
	h.velocity = d*(impulse/mass)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	if cut:
		SpellHits.set_edge(h,d.cross(UP).normalized()*0.097)
	eats(h,float(cfg.pit_m)*sqrt(clampf(spec.power*share_k,0.19,1.12)))
	if not stamps.has(f.get_instance_id()):
		var look := {"kind":"plaster","colors":TIPS,"emit":0.25,"fill":0.117,"climb_s":0.091,"burn_s":0.156,"linger_s":0.32}
		pay_off(f,d,kick/maxf(0.1,Tuning.f("knockback.gain_hit")),look,school)
	stamps[f.get_instance_id()] = p
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	splash(at,UP,10,2.15,0.072,TIPS,0.19)
	cue("impact_air_body",at)
	return true


func near_body(body: Runner,from: Vector3,to: Vector3,r: float) -> bool:
	if body.dead:
		return false
	var a := body.global_position+UP*0.32
	return a.distance_to(Geometry3D.get_closest_point_to_segment(a,from,to) if not from.is_equal_approx(to) else from)<r+0.24


func roots_on_ground(out: Array,at: Vector3,r: float,d: Vector3,k: float) -> void:
	for i in 5:
		var v := d.rotated(UP,i*TAU/5.0)
		var knee := at+(v*0.44+UP*0.152)*r*k
		Ink.line(out,at,knee,0.069,ROOT)
		Ink.line(out,knee,at+v.rotated(UP,0.385)*r*k,0.049,RUST)
		Ink.line(out,knee,knee+(v*0.095+UP*0.14)*k,0.068,LEAF)


func paint(out: Array) -> void:
	if held>=0.0 and not jet.is_empty():
		var tang: Vector3 = jet.dir.cross(UP).normalized()
		for band: int in 10:
			var a0: Vector3 = jet.from.lerp(jet.to,band/10.0)
			var a1: Vector3 = jet.from.lerp(jet.to,(band+1)/10.0)
			Ink.line(out,a0,a1,0.091,LIME,1.12)
			var spine := tang*0.132*(1.0 if band%2 else -1.0)
			Ink.line(out,a0,a0.lerp(a1,0.43)+spine+UP*0.08,0.058,BONE,0.91)
	if not trap.is_empty():
		roots_on_ground(out,trap.at+UP*0.049,0.73,flat_aim(),1.0)
		for i in 3:
			var d := flat_aim().rotated(UP,i*TAU/3.0)
			Ink.line(out,trap.at+d*0.11+UP*0.061,trap.at+UP*0.237,0.127,LEAF)
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		var a := source.torso.global_position+source.torso.global_basis.z*0.239 if spec.subject=="nature" else feet_point()+UP*0.19
		for i in 7:
			var d := flat_aim().rotated(UP,i*TAU/7.0)
			Ink.line(out,a+d*0.091,a+d*0.291+UP*(0.16+i*0.014),0.093,ROOT)
			Ink.line(out,a+d*0.25+UP*0.17,a+d*0.435+UP*0.31,0.053,BONE)
