extends "res://scripts/duel/pairs/pale_guard.gd"
## A fixed range, a visible wind-up and two real optical rays. Breaking
## sight beats both. Turning away prevents the glare but leaves the burn.
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Route := preload("res://scripts/duel/pairs/light_path.gd")
const Optics := preload("res://scripts/duel/pairs/burning_ray.gd")
const Lit := preload("res://scripts/duel/pairs/pair_contacts.gd")
const Dazzle := preload("res://scripts/duel/pairs/veil.gd")
const GOLD := Color("ffca53")
const SUN := Color("fffbe0")
var beams := []
var dark := []
var flashes := []
var reads := {}
var hush := 0.0
var ash_at := 0.0


func release_look() -> Dictionary:
	return {"chunks":[Fingers.IVORY,Fingers.BONE],"sparks":[GOLD,SUN],"light":GOLD,"n":11}


func _picture(t: float,_v: float,_lens: Dictionary) -> Array:
	var out := []
	Anatomy.bone(out,Vector3.FORWARD*0.5,Vector3.BACK*0.42,0.123)
	Jaw.draw(out,Vector3.FORWARD*0.18,Vector3.FORWARD,0.83,1.33,0.13,GOLD)
	for s: float in [-1.0,1.0]:
		var socket := Vector3.RIGHT*s*0.095
		_strand(out,socket+Vector3.FORWARD*0.34,socket+Vector3.BACK*(0.47 if quiet else 0.43+0.076*sin(9.0*t)),0.049)
	return out


func _position(body: Guard) -> Vector3:
	return body.global_position+UP*(1.449+0.061*body.breath)+body.face*0.18


func rouse(at: Vector3,foe_: Fighter = null) -> Guard:
	if spent>=1:
		return null
	var body := super(at,foe_)
	if body!=null:
		body.lead = {"aim":0,"next":age+float(cfg.rise_s),"start":INF,"call":0.0}
	return body


func _blind(f: Fighter,from: Vector3,low: bool) -> void:
	if not _live_foe(f) or not mobile(f) or home.blinded(f) or f.has_meta(&"ord_iris_shield") or used.has(f.get_instance_id()):
		return
	if not Sight.sees(self,f,from,low):
		note("averted",f.get_instance_id())
		return
	var span := control(f,float(cfg.blind_s))
	if span<=0.0:
		return
	home.blind(f,span)
	note("dazzled",f.get_instance_id())
	if not f is Creature and home.room.mine(f) and DisplayServer.get_name()!="headless":
		var v := Dazzle.over(home,home.room,f,Tuning.value("light.glare"),span,quiet)
		v.layers = MagisterCam.caster_layer(f.slot)
		(v.material_override as ShaderMaterial).set_shader_parameter("rime",GOLD)


func _lit(a: Vector3,b: Vector3,skin: Fighter=null) -> bool:
	if a.distance_to(b)<0.01:
		return false
	var block := Optics._shadow(self,a,b)
	var end: Vector3 = block.at if block.at.is_finite() else b
	Lit.light(self,a,end,null if block.at.is_finite() else skin)
	beams.append({"a":a,"b":end,"born":age})
	if block.at.is_finite():
		Lit.intercept(self,block.piece,a,end)
		note("smothered",end)
		return false
	return true


func _answer_bone(f: Fighter,_p: VoxelPart,at: Vector3) -> void:
	if not _live_foe(f) or hush>age:
		return
	var low := spec.form=="rune"
	var flash := ev.tip
	if low or spec.form=="wall":
		flash = ground(at)
		if not flash.is_finite():
			return
		flash += UP*(0.19 if low else 0.95)
	elif spec.form in ["imbue","nova"]:
		flash = source.torso.global_position+UP*0.42+flat_aim().cross(UP)*0.33
	elif spec.form=="beam" and not jet.is_empty():
		flash = jet.from
	var eye := Sight.point(f)
	if not eye.is_finite() or not sees(flash,eye):
		return
	if DuelWard.covers(f,flash.direction_to(eye)):
		return
	var across := flash.direction_to(eye).cross(UP).normalized()
	if across.is_zero_approx():
		across = flat_aim().cross(UP)
	var passed := false
	for side: float in [-1.0,1.0]:
		var a := flash+across*0.074*side
		if sees(a,eye) and _lit(a,eye,f):
			passed = true
	if passed:
		flashes.append({"at":flash,"face":flash.direction_to(eye),"born":age})
		_blind(f,flash,low)
		note("flash",f.get_instance_id())
	if spec.form in ["bolt","beam","burst"] and spent==0:
		rouse(at,f)


func setup_site(q: Dictionary) -> void:
	if spec.form=="wall" and not told.has("ward") and spent==0:
		rouse(q.at)


func _ray(body: Guard,origin: Vector3,to: Vector3) -> void:
	var remaining := Tuning.f("combo.stare.range_m")
	var dir := origin.direction_to(to)
	if dir.is_zero_approx():
		return
	var route := Route.trace(self,origin,origin+dir*remaining)
	if route.turn.is_finite():
		if not _lit(origin,route.turn):
			return
		origin = route.turn
		note("mirage",origin)
	var h: Dictionary = route.hit
	var f: Fighter = h.get("fighter")
	var target := _live_foe(f)
	var pane: bool = h.get("ward",false) or (target and DuelWard.covers(f,route.dir))
	if not _lit(origin,route.to,f if target and not pane else null):
		return
	if not target:
		if not h.is_empty() and (h.get("n",Vector3.ZERO) as Vector3).y>0.76 and age>=ash_at:
			home.scar.mark(route.to,0.077,"char")
			ash_at = age+float(cfg.beat_eye_s)
		return
	if pane:
		warded(f,route.dir,route.to,"light")
		return
	var p: VoxelPart = h.get("part")
	if not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return
	var id := f.get_instance_id()
	var n := int(reads.get(id,0))
	if n>=int(cfg.scorch_n):
		return
	var beam := blow(f,p,route.to,route.dir,budget*float(cfg.scorch_k),"light","burn",0.2)
	if beam==null:
		return
	beam.set_meta(&"school_trial",true)
	beam.set_meta(&"bone_safe",true)
	eats(beam,float(cfg.pit_m)*clampf(0.83*sqrt(spec.power),0.48,1.0))
	reads[id] = n+1
	if n==0 and not told.has("pressure"):
		pay_off(f,body.face,float(cfg.eye_push_mps)/maxf(0.1,Tuning.f("knockback.gain_hit")),Anatomy.print_of(),"light")
		note("pressure",id)
	var eye := Sight.point(f)
	if eye.is_finite() and p==Sight.brow(f) and eye.distance_to(route.to)<=p.half_ext.length()+0.11:
		_blind(f,origin,false)
	note("scorched",id)


func _beat_guard(body: Guard,dt: float) -> void:
	if age<hush:
		body.lead.aim = 0
		body.breath = 0.0
		return
	var point := Vector3.INF
	var enemy: Fighter
	var reach := Tuning.f("combo.stare.range_m")
	for f: Fighter in others():
		if not _live_foe(f) or int(reads.get(f.get_instance_id(),0))>=int(cfg.scorch_n):
			continue
		var eye := Sight.point(f)
		if not eye.is_finite():
			eye = f.torso.global_position
		var gap := _position(body).distance_to(eye)
		if gap<reach and body.clear_to(eye):
			point = eye
			enemy = f
			reach = gap
	if enemy==null:
		body.breath = 0.0
		body.lead.aim = 0
		return
	var d := (point-body.global_position).slide(UP).normalized()
	if d.is_zero_approx():
		return
	var turn := body.face.signed_angle_to(d,UP)
	var max_turn := float(cfg.turn_rad_s)*dt
	body.face = body.face.rotated(UP,clampf(turn,-max_turn,max_turn))
	if absf(turn)>0.21:
		body.lead.aim = 0
		return
	if body.lead.aim!=enemy.get_instance_id():
		body.lead.aim = enemy.get_instance_id()
		body.lead.start = age
		body.lead.next = age+float(cfg.wind_s)
		cue("charge_hum_rise",_position(body))
		note("watching",body.lead.aim)
	body.breath = clampf((age-float(body.lead.start))/float(cfg.wind_s),0.0,1.0)
	if age<float(body.lead.next):
		return
	body.lead.next = age+float(cfg.beat_eye_s)
	var side := body.face.cross(UP)
	var index := int(reads.get(enemy.get_instance_id(),0))
	if index>=2:
		point = point.lerp(enemy.torso.global_position,minf(1.0,(index-1)*0.27))
	if age>=float(body.lead.call):
		body.lead.call = age+float(cfg.sound_s)
		cue("prism_ray",_position(body))
	for sign_: float in [-1.0,1.0]:
		var a := _position(body)+side*0.088*sign_+body.face*0.23
		if body.clear_to(a):
			_ray(body,a,point+side*sign_*0.041)
	note("twin",enemy.get_instance_id())


func shade(at: Vector3,r: float) -> void:
	if retired:
		return
	dark.append({"at":at,"r":r,"ends":age+float(cfg.shadow_s)})
	for q: Dictionary in beams.duplicate():
		var cut := Geometry3D.get_closest_point_to_segment(at,q.a,q.b)
		if cut.distance_to(at)<=r:
			q.b = cut
			note("smothered",cut)
	for body: Guard in guards:
		if body.gap(at)<=r:
			hush = age+float(cfg.shadow_s)
			body.lead.aim = 0
			note("hood",body.get_instance_id())


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if not retired and school=="life":
		_cancel_receipts(at,r)
	super(school,at,r,energy,from_)


func _maintain(_dt: float) -> void:
	dark = dark.filter(func(q):return age<float(q.ends))
	beams = beams.filter(func(q):return age-float(q.born)<float(cfg.beat_eye_s))
	flashes = flashes.filter(func(q):return age-float(q.born)<float(cfg.flash_s))


func extra() -> bool:
	return not beams.is_empty() or not flashes.is_empty() or super()


func _leave() -> void:
	dark.clear()
	beams.clear()
	flashes.clear()
	super()


func _site_art(out: Array,at: Vector3,_r: float,t: float,primed: bool) -> void:
	var front := flat_aim()
	var x := front.cross(UP)
	var high := 0.22 if primed or spec.form!="wall" else 1.28
	var brow := at+UP*high
	for s: float in [-1.0,1.0]:
		var tip := at+x*s*0.41+UP*0.061
		Anatomy.bone(out,tip,brow-x*s*0.094,0.096)
		for i in 4:
			var a := tip.lerp(brow,0.16*i)
			Anatomy.bone(out,a,a+x*s*0.16+UP*(0.19+0.061*i),0.065,GOLD)
	Jaw.draw(out,brow,UP if spec.form=="rune" else front,1.11,0.96,0.26+0.12*sin(3.8*t),GOLD)


func _decorate(out: Array,body: Guard,_hands: PackedVector3Array) -> void:
	if body.growth<0.92 or age<hush:
		return
	var center := _position(body)
	var side := body.face.cross(UP)
	for i in 7:
		var a := i*PI/6.0
		var d := side*cos(a)+UP*sin(a)
		Anatomy.bone(out,center+d*0.22,center+d*(0.28+0.18*body.breath),0.051,GOLD)
	for s: float in [-1.0,1.0]:
		out.append(VoxelShape.cube(center+side*s*0.088+body.face*0.086,0.105,GOLD,0.68+body.breath))


func _extras(out: Array) -> void:
	for q: Dictionary in beams:
		var step := clampi(ceili(q.a.distance_to(q.b)/0.064),2,224)
		for i: int in step:
			var point: Vector3 = q.a.lerp(q.b,float(i)/step)
			out.append(VoxelShape.cube(point,0.063,SUN if i%4 else GOLD,0.83 if quiet else 1.35))
	for q: Dictionary in flashes:
		Jaw.draw(out,q.at,q.face,0.86,1.1,0.43,GOLD)
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		var at := source.torso.global_position+UP*0.42+flat_aim().cross(UP)*0.33
		Jaw.draw(out,at,flat_aim(),0.86,0.94,0.07,GOLD)


func glows() -> Array:
	var out := []
	if not quiet and age>=hush:
		for body: Guard in guards:
			out.append({"at":_position(body),"e":0.41+body.breath,"c":GOLD,"r":1.49})
	return out
