extends "res://scripts/duel/pairs/scar_dart.gd"
## A single checked float. Open wounds above the waist run faster
## and the legs run slower while airborne. A closed wound stays closed.
const Lift := preload("res://scripts/duel/pairs/sky_lift.gd")
const Rim := preload("res://scripts/duel/pairs/rush_rim.gd")
const LILAC := Color("ceb7ff")
const FLOAT := &"ord_head_rush"
var rising := {}


func release_look() -> Dictionary:
	return {"chunks":[INK[1],INK[3],LILAC],"sparks":[INK[3],LILAC],"light":LILAC,"n":11}


func _arrow(t: float,speed: float) -> Array:
	var out := super(t,speed)
	for side: int in [-1,1]:
		var a := Vector3.RIGHT*0.12*side
		for j in 3:
			var toe := a+Vector3.BACK*0.092*j
			Ink.line(out,toe,toe+Vector3.BACK*0.104+a*0.58,0.037,LILAC,1.14)
	return out


func imbue() -> void:
	super()
	_lift_body(source)


func _shut(f: Fighter,p: VoxelPart,_at: Vector3) -> void:
	if spec.form=="imbue" or not eligible(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing or p.stone:
		return
	_lift_body(f)


func _available(f: Fighter) -> bool:
	if retired or not is_instance_valid(source) or not source.alive or not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.torso.freeze:
		return false
	if f.state!="stand" or f.holding!=null or is_instance_valid(f.grabbed_by) or DuelDodge.passing(f) or f.has_meta(&"ord_mooring") or f.has_meta(&"floor_door_cast"):
		return false
	if f==source:
		return spec.form=="imbue"
	if not eligible(f) or Knockback.guarded(f):
		return false
	return not f is Creature or (not f.boss and not f.reactor().guarded() and home.room.yields(f)>0.0)


func _lift_body(f: Fighter) -> void:
	if not _available(f) or f.has_meta(FLOAT) or checked.has(f.get_instance_id()):
		return
	var id := f.get_instance_id()
	checked[id] = true
	var span := Tuning.f("levitation.hang_s")*Tuning.f("combo.payload_share")
	if f!=source:
		span *= clampf(home.room.dazes(f),0.0,1.0)
		if span<0.12 or Tuning.i("combo.zone_control_hits")<1 or not RuneTrap.claim_control(f,span):
			return
	f.set_meta(FLOAT,self)
	rising[id] = {"id":id,"f":f,"from":f.torso.global_position,"start":age,"end":age+span,"rim":Rim.attach(self,f),"sound":age}
	note("float",id)


func rush_delta(p: VoxelPart,flow: float) -> float:
	if not is_instance_valid(p) or p.severed or p.missing or p.stone or p.freeze or flow<=0.0 or not is_instance_valid(p.fighter):
		return 0.0
	var f := p.fighter as Fighter
	if not _available(f) or not f.has_meta(FLOAT) or f.get_meta(FLOAT)!=self or not rising.has(f.get_instance_id()):
		return 0.0
	var q: Dictionary = rising[f.get_instance_id()]
	if age>=float(q.end) or not f.in_air() or p.has_meta(&"clot_cuff") or p.has_meta(&"blood_finger") or p.has_meta(&"chilblain_hold") or p.has_meta(&"ord_blood_bubble"):
		return 0.0
	var waist := f.torso.global_position.y-f.torso.half_ext.y*0.74
	var height_ratio := Tuning.f("combo.blood_levitation.upper_mult") if p.global_position.y>=waist else Tuning.f("combo.blood_levitation.lower_mult")
	return (height_ratio-1.0)*minf(flow,float(cfg.flow_cap))


func _ground(q: Dictionary) -> void:
	if is_instance_valid(q.f) and q.f.has_meta(FLOAT) and q.f.get_meta(FLOAT)==self:
		q.f.remove_meta(FLOAT)
	if is_instance_valid(q.rim):
		q.rim.visible = false
		q.rim.queue_free()
	rising.erase(q.id)


func work(dt: float) -> void:
	super(dt)
	for q: Dictionary in rising.values():
		if age>=float(q.end) or not is_instance_valid(q.f) or not _available(q.f) or not q.f.has_meta(FLOAT) or q.f.get_meta(FLOAT)!=self or q.f.torso.global_position.distance_to(q.from)>Tuning.f("levitation.max_drift_m"):
			_ground(q)
			continue
		var f: Fighter = q.f
		var top := f.head if is_instance_valid(f.head) and not f.head.missing and not f.head.severed else f.torso
		var target_y := float(q.from.y)+float(cfg.rise_m)
		var velocity := clampf((target_y-f.torso.global_position.y)*3.64,-0.47,float(cfg.rise_mps))
		if not sees(top.global_position,top.global_position+UP*(top.half_ext.y+0.21)):
			velocity = minf(velocity,0.0)
		if f is Creature:
			var body := (f as Creature).reactor()
			body.reel_t = maxf(body.reel_t,dt*2.0)
		Lift._drive(f,velocity,dt,true)
		if age>=float(q.sound):
			q.sound = age+0.68
			if is_instance_valid(court.sound):
				var beat := court.sound.play("body.flesh_hit",f.torso.global_position,"float%d" % q.id,-10.0) as AudioStreamPlayer3D
				if is_instance_valid(beat):
					beat.pitch_scale = 0.58
		if is_instance_valid(q.rim):
			var strength := 0.091 if calm else 0.225+0.041*sin(age*9.24)
			strength *= smoothstep(0.0,0.19,age-float(q.start))*smoothstep(0.0,0.28,float(q.end)-age)
			(q.rim.material_override as ShaderMaterial).set_shader_parameter("weight",strength)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	super(school,at,r,energy,origin)
	if retired or school!="gravity":
		return
	for q: Dictionary in rising.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso) and q.f.torso.global_position.distance_to(at)<r+0.54 and sees(at,q.f.torso.global_position):
			_ground(q)
			note("weighted",q.id)


func busy() -> bool:
	return super() or not rising.is_empty()


func retire() -> void:
	for q: Dictionary in rising.values():
		_ground(q)
	super()


func paint(out: Array) -> void:
	if spec.form=="wall" and not retired:
		var surge_t := 0.0 if calm else age
		var surge_axis := flat_aim().cross(UP)
		for vein_site: Dictionary in line:
			var surge_height := 1.83*clampf(age/float(cfg.arm_s),0.1,1.0)
			var surge_at: Vector3 = vein_site.at+UP*surge_height
			for spur_sign: int in [-1,1]:
				var spur_pt := surge_at+(surge_axis*spur_sign*0.19-UP*0.178)
				Ink.line(out,spur_pt,surge_at,0.083,LILAC,0.92)
			var mote_up := 0.07+0.056*sin(surge_t*3.2+surge_at.dot(surge_axis))
			out.append(VoxelShape.cube(surge_at+UP*mote_up,0.13,INK[3],1.05))
	if spec.form=="beam" and held>=0.0 and not retired and not jet.is_empty():
		var rush_time := 0.0 if calm else age
		var drop_steps := clampi(ceili(jet.from.distance_to(jet.to)/0.22),1,76)
		for drop_i: int in drop_steps:
			var drop_at: Vector3 = jet.from.lerp(jet.to,(drop_i+0.5)/drop_steps)
			var pulse_h := 0.093+0.036*sin(drop_i*1.7-rush_time*4.2)
			out.append(VoxelShape.cube(drop_at+UP*pulse_h,0.084,LILAC,1.05))
	super(out)
	for q: Dictionary in rising.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var a: Vector3 = q.f.torso.global_position
		for i in 7:
			var d := Vector3.RIGHT.rotated(UP,TAU*i/7.0)
			var u := 0.51 if calm else fmod(0.16*i+age*1.24,1.0)
			var tail := a+d*0.52+UP*(u*0.86-0.54)
			Ink.line(out,tail,tail+UP*0.17-d*0.056,0.055,LILAC,1.11)
			out.append(VoxelShape.cube(tail+UP*0.21,0.081,INK[3],1.01))
		for p: VoxelPart in Suture.wounds(q.f):
			if rush_delta(p,p.bleed+p.artery)>0.0:
				var tip := p.global_position+p.global_basis.x*p.half_ext.x
				Ink.line(out,tip,tip+UP*0.124,0.088,INK[2],0.94)
