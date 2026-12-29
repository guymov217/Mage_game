extends "res://scripts/duel/pairs/flank_draught.gd"
## A chime, one light blow from the mouth, one intake window. The
## original heat, clock and damage owner stay with the transported cloud.
const MistGlass := preload("res://scripts/duel/pairs/mist_glass.gd")
var clouds := []
var veils := {}
var veiled := {}
var next_read := 0.0
const Ferry := preload("res://scripts/duel/pairs/shadow_ferry.gd")
const Night := preload("res://scripts/duel/pairs/night_filament.gd")


func start() -> void:
	add_to_group(&"pair_conceals_trace")
	super()


func release_look() -> Dictionary:
	return {"chunks":Night.INK,"sparks":[MistGlass.PEARL,Pennant.TEAL],"light":Pennant.TEAL,"n":13}


func burst() -> void:
	var at := ground(feet_point()+flat_aim()*float(cfg.ring_m))
	_place(at,float(cfg.burst_m),"burst",flat_aim())


func _unfold(g: Dictionary) -> void:
	var at: Vector3=g.at+UP*1.06
	var q := {"at":at,"armed":age,"end":age+float(cfg.shade_s)*clampf(spec.power,0.51,1.0),"r":float(cfg.puff_m)}
	match g.kind:
		"burst":
			q.at=at-UP*0.52
			q.r=float(cfg.burst_m)
		"raise","rune":
			q.at=at-UP*0.56
			q["b"]=at+UP*(1.49 if g.kind=="raise" else 0.56)
		"wall","nova":
			q.r=1.31
	clouds.append(q)
	note("smoke",at)


func pressure(f: Fighter, from: Vector3, d: Vector3, k: float, _radial := Vector3.ZERO) -> bool:
	if not ready_for(f) or struck.has(f.get_instance_id()) or (_coat_target!=0 and f.get_instance_id()!=_coat_target):
		return false
	var at := skin_at(f,from)
	var p: VoxelPart
	if f is Creature:
		p=brushes(f,at,0.92)
	else:
		if is_instance_valid(f.head) and not f.head.missing and not f.head.severed and sees(from,f.head.global_position):
			at=f.head.global_position
		var trace := SpellPhysics.beam_contact(from,at,source)
		if trace.get("fighter")!=f:
			return false
		at=trace.at
		p=trace.part
	if not is_instance_valid(p) or p.missing or p.severed or not sees(from,at):
		return false
	var axis := from.direction_to(at)
	if axis.is_zero_approx():
		axis=d
	if warded(f,axis,at,"shadow"):
		return false
	var scale_ := k*(0.53 if p==f.head else 1.0)
	var h := blow(f,p,at,axis,budget*float(cfg.hit_k)*scale_,"shadow")
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*clampf(sqrt(scale_*spec.power),0.53,1.0))
	var dv := float(cfg.push_mps)*Tuning.f("combo.payload_share")*clampf(sqrt(k*spec.power),0.47,1.0)
	if Knockback.guarded(f) or Brace.low(f):
		dv*=0.31
	pay_off(f,d,dv/maxf(0.1,Tuning.f("knockback.gain_hit")),Night.powder("space"),"shadow")
	impacts.append({"at":at,"dir":d,"born":age})
	note("pressure",f.get_instance_id())
	note("contact",p)
	note("direction",d)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	return true


func advance(_dt: float) -> void:
	var active_gates := []
	for g: Dictionary in gates.duplicate():
		if g.kind=="beam" and held>=0.0:
			g.until=maxf(float(g.until),age+float(cfg.beat_s))
		if age>=float(g.until) or (g.kind=="beam" and held<0.0):
			gates.erase(g)
			continue
		if age>=float(g.next):
			g.next=age+float(cfg.read_s)
			if not g.open:
				if not Door.pass_once(self,g):
					gates.erase(g)
					note("closed",g.exit)
					continue
				if get_meta(&"rolled_receipt","")=="chaos+shadow" and get_parent().caught(g,true):
					gates.erase(g)
					continue
				g.open=true
				cue("hand_out",g.exit)
				_unfold(g)
			elif not Door.clear(self,g.at,g.exit,g.r):
				gates.erase(g)
				note("closed",g.exit)
				continue
			_sweep(g)
		if g.open and age<=float(g.due)+1.0 and not g.get("dispersed",false):
			active_gates.append(g)
	if not active_gates.is_empty() and age>=_smoke_next:
		_smoke_next=age+float(cfg.smoke_s)
		Ferry.draw_in(self,active_gates)
	MistGlass.tick(self)


func hides_trace(viewer: Wizard, author: Wizard) -> bool:
	return MistGlass.hides(self,viewer,author)


func obscures(a: Vector3, b: Vector3) -> bool:
	return MistGlass.blocks(self,a,b)


func lit_segment(a: Vector3, b: Vector3, width: float, _skin: Fighter) -> void:
	MistGlass.blocks(self,a,b,width,true)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school=="light":
		MistGlass.blocks(self,at,at,r,true)


func gust(at: Vector3, r: float) -> void:
	MistGlass.blocks(self,at,at,r,true)
	for g: Dictionary in gates.duplicate():
		if at.distance_to(g.at+UP)<=r+float(g.span) or at.distance_to(g.exit)<=r+float(g.r):
			gates.erase(g)
			note("aired",g.exit)


func busy() -> bool:
	return super() or not clouds.is_empty()


func retire() -> void:
	clouds.clear()
	MistGlass.release(self,true)
	super()


func _exit_tree() -> void:
	MistGlass.release(self,true)
	super()


func paint(out: Array) -> void:
	super(out)
	var quiet := is_instance_valid(court.hud) and court.hud.reduce_motion
	var t := 0.0 if quiet else age
	for g: Dictionary in gates:
		var d: Vector3=g.dir
		var side := d.cross(UP)
		var open := 0.51 if not g.open else 0.78
		for i in 18:
			var a := TAU*i/18.0+t*1.84
			var n := side*cos(a)+UP*sin(a)
			var u := (i%3)*0.092
			var point: Vector3=g.exit+n*(open+u)-d*(u+0.15)
			out.append(VoxelShape.cube(point,0.176,Night.INK[i%3],0.086))
			out.append(VoxelShape.cube(point+n*0.11,0.067,MistGlass.PEARL if i%3==1 else MistGlass.CYAN,1.05))
		if g.open:
			for i in 12:
				var u := fposmod(i/12.0+t*1.35,1.0)
				var point: Vector3=g.exit.lerp(g.at+UP,u)
				out.append(VoxelShape.cube(point+UP*sin(PI*u)*0.43,0.124+u*0.16,Night.INK[i%3],0.13))
	MistGlass.draw(out,self,t,3)
