extends "res://scripts/duel/pairs/gravity_cast.gd"
## The floor is locked as soon as the star is cast. Illumination
## precedes the body. Read the victim's own gaze only when it hits.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Lens := preload("res://scripts/duel/pairs/lens_sink.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Veil := preload("res://scripts/duel/pairs/veil.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const SUN := Color("fff8cb")
const DUSK := Color("bd6c43")
const DAWN := Color("ffb34a")
var quiet := false
var next_shine := 0.0
var touched := []


const FacetTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _facet_contacts := []


func _facet_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	FacetTrace.inlay_contact(h,f,p,res,self,_facet_contacts)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_facet_strike)
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func release_look() -> Dictionary:
	return {"chunks":[DAWN,DUSK],"sparks":[SUN,DAWN],"light":SUN,"n":12}


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _radius(q: Dictionary) -> float:
	var u := clampf((age-float(q.born))/Tuning.f("combo.gravity_drop_delay_s"),0.0,1.0)
	return float(q.r)*lerpf(1.0,0.34,u)


func after(_dt: float) -> void:
	if age<next_shine:
		return
	next_shine = age+float(cfg.read_s)
	for q: Dictionary in marks:
		if q.lifted or q.get("dim",false):
			continue
		var a: Vector3 = q.at+UP*0.079
		var b := a+UP*1.94
		if not sees(a,a+UP*(float(cfg.drop_m)-0.079)):
			continue
		if is_instance_valid(home.lab()) and home.lab().perception!=null:
			home.lab().perception.reveal_at(a)
		for other: Node in home._alive():
			if other!=self and not other.retired and other.has_method(&"lit_segment"):
				other.lit_segment(a,b,_radius(q),null)
		note("shine",a)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
		return false
	var h := blow(f,p,at,d,budget*float(cfg.hit_k)*k,"gravity","burn",0.2)
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*clampf(sqrt(k*spec.power),0.55,1.0))
	var look := {"kind":"plaster","colors":[SUN,DAWN,DUSK],"emit":0.71,"size":0.062,"fill":0.12,"climb_s":0.088,"burn_s":0.16,"linger_s":0.31}
	var speed := float(cfg.push_mps)*clampf(sqrt(k*spec.power),0.68,1.0)
	pay_off(f,flat_aim(),speed/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"gravity")
	if not frozen:
		touched.append(f)
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	return true


func opened(q: Dictionary) -> void:
	var victims := touched
	touched = []
	if q.get("dim",false):
		return
	var foot: Vector3 = q.at+UP*0.123
	cue("snow_glint",foot)
	splash(foot,UP,12,3.18,0.054,[DAWN,SUN,DUSK],0.63)
	for f: Fighter in victims:
		if not eligible(f,q.single):
			continue
		var eye := Sight.point(f)
		var look := Garden.direction(self,f)
		if not eye.is_finite() or not sees(foot,eye) or look.y>=-0.4 or look.dot(eye.direction_to(foot))<cos(deg_to_rad(float(cfg.spot_deg))):
			note("averted",f)
			continue
		var lens := Lens.nearest(self,foot,eye,true)
		if not lens.is_empty():
			lens.cast.consume_path(self,lens)
			continue
		var glare: Dictionary = Tuning.value("light.glare")
		var span := control(f,minf(float(glare.limit_s),float(cfg.blind_s)))
		if span<=0.0:
			continue
		home.blind(f,span)
		if f is Creature:
			f.stagger = maxf(f.stagger,minf(span,0.16))
		elif home.room.mine(f) and DisplayServer.get_name()!="headless":
			var mask := Veil.over(home,home.room,f,glare,span,quiet)
			mask.layers = MagisterCam.caster_layer(f.slot)
			(mask.material_override as ShaderMaterial).set_shader_parameter("rime",SUN)
		note("flash",f)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school!="shadow":
		return
	for q: Dictionary in marks:
		if q.lifted or q.get("dim",false) or (q.at-at).slide(UP).length()>r+_radius(q) or absf(q.at.y-at.y)>float(cfg.drop_m) or not sees(at,q.at+UP*0.12):
			continue
		q["dim"] = true
		note("dim",q.at)


func paint(out: Array) -> void:
	FacetTrace.facets(self,out,_facet_contacts,5,Color("f79d2c"),Color("fffcd2"))
	if retired:
		return
	for q: Dictionary in marks:
		var base: Vector3 = q.at+UP*0.064
		var r := _radius(q)
		var fall := clampf((age-float(q.born))/Tuning.f("combo.gravity_drop_delay_s"),0.0,1.0)
		var sun := Chart.GEM if q.lifted else DUSK if q.get("dim",false) else SUN
		var high := base+UP*(1.24 if q.lifted else maxf(0.096,float(cfg.drop_m)*(1.0-fall*fall)))
		for i in 8:
			var d := flat_aim().rotated(UP,TAU*i/8.0)
			var point := base+d*r*(1.0 if i%2==0 else 0.65)
			var foot := base+d*float(q.r)
			Ink.line(out,base,point,0.069,sun,0.73)
			Ink.line(out,point,base+d.rotated(UP,PI/8.0)*r*0.28,0.048,DAWN,0.67)
			Ink.line(out,foot,foot+UP*0.17-d*0.069,0.059,DAWN,0.62)
			Ink.line(out,high+d*0.36,high+UP*0.07,0.087,sun,0.82)
			Ink.line(out,high+d*0.36,high-UP*0.11,0.049,DAWN,0.57)
			var tail := high+UP*(0.26+fall*0.74)+d*0.068
			if not quiet and not q.lifted:
				Ink.line(out,high,tail,0.051,sun,0.59)
			for j in 6:
				var axis := d.rotated(UP,(0.13*j-0.34))
				out.append(VoxelShape.cube(base+axis*r*(0.18+j*0.046),0.074,sun,0.57))
		out.append(VoxelShape.cube(high,0.166,sun,0.82))
	for q: Dictionary in fields:
		var a: Vector3 = q.at+UP*0.09
		var u := clampf((age-float(q.t))/float(cfg.span_s),0.0,1.0)
		for i in 9:
			var d := flat_aim().rotated(UP,TAU*i/9.0)
			var tip := a+d*(0.14+u*0.81)+UP*(0.11+u*(1.54+0.23*(i%3)))
			Ink.line(out,a.lerp(tip,u*0.89),tip,0.076,DUSK if q.get("dim",false) else SUN,0.74)
	var rest := marks
	marks = []
	Chart.paint(self,out)
	marks = rest
