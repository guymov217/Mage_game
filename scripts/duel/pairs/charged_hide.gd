extends RefCounted
## The charge lives on a moving animal. No shock is paid by the trail.
const Runner := preload("res://scripts/duel/pairs/field_runner.gd")
const Line := preload("res://scripts/duel/pairs/wing_etch.gd")
const UP := Vector3.UP
const GOLD := Color("ffc02f")
const LEMON := Color("fff58b")
const CREAM := Color("ffefd2")
const SPARK := Color("b3f8ff")
const INK := Color("382c4c")
const SIENNA := Color("bf6039")


static func bite(c: Node3D,body: Runner,q: Dictionary,store: float,first: bool,arc: bool) -> bool:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f or not c.can_bite(f,body.prey):
		return false
	var d := body.face
	if c.warded(f,d,q.at,"lightning"):
		body.retire("repelled")
		return false
	var ratio := clampf(store,0.0,1.0)
	var power := float(c.cfg.bite_k)*(1.0 if arc else Tuning.f("combo.payload_share"))*(0.67 if body.small else 1.0)
	var speed := float(c.cfg.flash_mps if arc and body.count>0 else c.cfg.crawl_mps)
	var momentum := float(c.cfg.beast_kg)*speed
	var h: HitEvent = c.blow(f,p,q.at,d,minf(float(c.budget)*power,momentum*0.27),"lightning","burn")
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.charge_e = (0.18+ratio*0.82)*(Tuning.f("combo.payload_share") if arc else 1.0)
	c.eats(h,float(c.cfg.burn_m)*sqrt(clampf(c.spec.power,0.4,1.42)))
	var kick := minf(float(c.cfg.kick_mps),momentum*0.018)*(0.54+ratio*0.46)
	var look := {"kind":"plaster","colors":[GOLD,LEMON,INK],"emit":0.71,"fill":0.15,"climb_s":0.086,"burn_s":0.21,"linger_s":0.39}
	c.pay_off(f,d,kick/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"lightning")
	body.strikes += 1
	body.snap = c.age
	c.note("bite",p)
	c.note("pressure",f.get_instance_id())
	c.note("released",ratio)
	if c.spec.form=="imbue":
		c.note("returned",f.get_instance_id())
	var ok := first and Tuning.i("combo.summon_control_hits")>0 and not Knockback.guarded(f) and not is_instance_valid(f.grabbed_by)
	if f is Creature:
		ok = ok and not f.boss and not f.reactor().guarded() and float(c.home.room.yields(f))>0.0
	else:
		ok = ok and f.state=="stand"
	var span := float(c.cfg.limp_s)*ratio*clampf(float(c.home.room.dazes(f)),0.0,1.0)
	if ok and span>=0.095 and RuneTrap.claim_control(f,span):
		if f is Creature:
			f.stagger = maxf(f.stagger,span)
		else:
			f.fall(span)
		c.note("limp",f.get_instance_id())
	c.splash(q.at,UP,12,3.27,0.072,[GOLD,LEMON,SPARK],0.85)
	c.cue("prism_split" if ratio>0.55 else "fuse_spit",q.at)
	return true


static func arc_line(out: Array,a: Vector3,b: Vector3,t: float,w: float) -> void:
	var side := a.direction_to(b).cross(UP).normalized()
	var prev := a
	for i in range(1,9):
		var point := a.lerp(b,i*0.125)
		if i<8:
			point += side*(0.122*sin(2.81*i+t*19.0))+UP*(0.061*cos(8.2*i+t*17.0))
		Line.line(out,prev,point,w,GOLD,0.82)
		Line.line(out,prev+UP*w*0.36,point+UP*w*0.36,w*0.41,SPARK,1.26)
		prev = point


static func animal(out: Array,body: Runner,t: float,ratio: float,arc: bool) -> void:
	var d := body.face
	var side := d.cross(UP)
	var beat := sin(body.path*6.5) if t>0.0 else 0.0
	var k := 0.79 if body.small else 1.0
	var a := body.global_position+UP*(0.288+0.041*absf(beat))*k
	var hide := INK if arc else SIENNA
	var core := SPARK if arc else CREAM
	for i in 6:
		var back := a+d*(0.21-0.091*i)*k
		out.append(VoxelShape.cube(back,(0.271 if i in [1,2,3] else 0.223)*k,hide,0.24))
		for j in range(-1,2):
			var root := back+(side*0.097*j+UP*0.081)*k
			var tip := root+(-d*(0.061+ratio*0.079)+(side*j*0.075+UP*0.15)*(0.46+ratio))*k
			Line.line(out,root,tip,0.063*k,GOLD if j==0 else core,0.32+ratio*0.71)
			if ratio>0.43 and (i+j)%3==0:
				out.append(VoxelShape.cube(tip+UP*(0.04+0.048*absf(sin(t*13.0+i))),0.042*k,LEMON,1.6))
	var head := a+(d*0.297+UP*0.057)*k
	out.append(VoxelShape.cube(head,0.237*k,core,0.32))
	out.append(VoxelShape.cube(head+d*0.147*k,0.113*k,INK,0.0))
	for sign_: float in [-1.0,1.0]:
		var eye := head+(d*0.099+side*sign_*0.097+UP*0.047)*k
		out.append(VoxelShape.cube(eye,0.064*k,INK,0.0))
		Line.line(out,eye-d*k*0.1,eye+(UP*0.18+side*sign_*0.077-d*0.155)*k,0.071*k,hide)
		for j: int in [-1,1]:
			var joint := a+(side*sign_*0.114+d*float(j)*0.166)*k
			Line.line(out,joint,joint+(d*beat*sign_*float(j)*0.11-UP*0.237)*k,0.082*k,core)
	var tail := a-d*0.24*k
	for i in 4:
		var next := tail+(UP*0.112-d*(0.115 if i%2==0 else -0.019)+side*sin(t*6.7+i)*0.044)*k
		Line.line(out,tail,next,(0.128 if not arc else 0.069)*k,GOLD if i%2 else hide,0.31+ratio*0.57)
		tail = next
