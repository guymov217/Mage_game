extends "res://scripts/duel/pairs/hanging_lens.gd"
## The orrery shares the weightless drift and hand parking of the
## aperture. A moon is opaque to eyes and optical needles only.
const Veil := preload("res://scripts/duel/pairs/veil.gd")
const LILAC := Color("e6d8ff")
const EDGE := Color("8958c2")
const NIGHT := Color("0c0919")
const SHADE := Color("241d3c")
var masks := {}


func start() -> void:
	super()
	if is_instance_valid(watch):
		watch.blade_walls.erase(self)
	watch = null
	add_to_group(&"pair_conceals_trace")


func release_look() -> Dictionary:
	return {"chunks":[NIGHT,SHADE,LILAC],"sparks":[LILAC,EDGE],"light":EDGE,"n":10}


func cross_piece(_p: SolidPieces.Piece,_motion: Vector3) -> Dictionary:
	return {}


func intercept(_p: SolidPieces.Piece,_cut: Dictionary) -> bool:
	return false


func burst() -> void:
	for i: int in [-1,0,1]:
		var d := ev.aim_dir.rotated(UP,float(i)*0.32)
		_gate(ev.tip,ev.tip+d*float(cfg.train_m),d,float(cfg.orb_m),"train",0.74)


func _open(q: Dictionary) -> void:
	if spec.form=="rune":
		var at: Vector3 = q.at+UP*1.37
		if sees(q.at+UP*0.13,at):
			_gate(at,at,flat_aim(),float(q.r),"park",q.k)
			note("landed",q.at)
		return
	super(q)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	var a: Vector3 = jet.from
	var d: Vector3 = jet.dir
	var to: Vector3 = jet.to
	var goal := a.move_toward(to,maxf(0.0,a.distance_to(to)-0.46))
	var gate: Dictionary = gates[0] if not gates.is_empty() else {}
	if gate.is_empty() and serial==0:
		gate = _gate(a,goal,d,float(cfg.orb_m),"tow")
	if gate.is_empty() or gate.mode!="tow":
		return
	gate.n = d
	gate.at = goal
	if is_instance_valid(jet.hit.get("fighter")):
		_impact(jet.hit.fighter,jet.hit.part,to,d,0.83,false)
		if blocked.has(jet.hit.fighter.get_instance_id()):
			gates.erase(gate)
			held = -1.0


func _impact(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,k: float,_frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return false
	var d := way.normalized() if not way.is_zero_approx() else flat_aim()
	if warded(f,d,at,"levitation"):
		return false
	var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id<=0 else 0
	var h := blow(f,p,at,d,maxf(Tuning.f("combo.min_body_impact"),budget*float(cfg.impact)*k),"levitation")
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*clampf(sqrt(k*spec.power),0.61,1.0))
	var ticket := {"at":h.point,"d":d,"k":k}
	if spec.form=="beam" and not gates.is_empty():
		ticket["gate"] = gates[0]
	_watch_section(h,f,p,cells,ticket)
	return true


func _lens_reply(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	var push := d.slide(UP).normalized()
	if push.is_zero_approx():
		push = flat_aim()
	var look := {"kind":"plaster","colors":[SHADE,LILAC,EDGE],"fill":0.12,"size":0.057,
		"emit":0.48,"climb_s":0.12,"burn_s":0.11,"linger_s":0.35}
	pay_off_at(f,push,float(cfg.push_mps)*sqrt(k)/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"levitation",p,at)
	var id := f.get_instance_id()
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	var span := control(f,float(cfg.veil_s)*Tuning.f("combo.payload_share"))
	if span>0.0:
		home.blind(f,span)
		masks[id] = {"f":f,"end":age+span}
		if f is Creature:
			(f as Creature).stagger = maxf((f as Creature).stagger,minf(span,0.13))
		elif home.room.mine(f) and DisplayServer.get_name()!="headless":
			var mask := Veil.over(home,home.room,f,Tuning.value("light.glare"),span,quiet)
			mask.layers = MagisterCam.caster_layer(f.slot)
			(mask.material_override as ShaderMaterial).set_shader_parameter("rime",SHADE)
		note("blindfold",id)
	_flash(at,d,k)


func _radius(q: Dictionary) -> float:
	var r := Tuning.f("combo.dark_ball.radius_m")
	return minf(r,float(q.r)) if q.mode!="park" else minf(r,float(q.r)+0.08)


## Entry along the finite optical segment. This is deliberately not
## projection onto an unlimited line. Two moons resolve front to back.
func moon_entry(a: Vector3,b: Vector3) -> Dictionary:
	if retired:
		return {}
	var length := a.distance_to(b)
	var d := a.direction_to(b)
	var best := {}
	var nearest := length+0.001
	for q: Dictionary in gates:
		if q.mode=="fall" or age>=float(q.end):
			continue
		var v: Vector3 = q.at-a
		var r := _radius(q)
		var m := v.dot(d)
		var span2 := r*r-v.length_squared()+m*m
		if span2<0.0 or m+sqrt(span2)<0.0:
			continue
		var entry := maxf(0.0,m-sqrt(span2))
		if entry>length or entry>=nearest:
			continue
		var point := a+d*entry
		if not sees(point,q.at):
			continue
		nearest = entry
		best = {"at":point,"gate":q,"cast":self}
	return best


func obscures(a: Vector3,b: Vector3) -> bool:
	return not moon_entry(a,b).is_empty()


func hides_trace(viewer: Wizard,owner: Wizard) -> bool:
	if not is_instance_valid(viewer) or not is_instance_valid(owner) or viewer==owner:
		return false
	if not is_instance_valid(viewer.f) or not is_instance_valid(viewer.f.torso):
		return false
	return obscures(viewer.f.torso.global_position+UP*0.38,owner.tip())


func absorb_moon(q: Dictionary,power: float) -> void:
	if retired or q not in gates:
		return
	note("swallowed",q.id)
	if power>spec.power*float(q.k):
		_clear_moon(q)


func _clear_moon(q: Dictionary) -> void:
	if q.mode=="wand":
		coat = 0.0
	if q.mode=="tow":
		held = -1.0
		jet.clear()
	gates.erase(q)
	splash(q.at,UP,9,1.56,0.064,[LILAC,EDGE],0.79)
	note("daybreak",q.id)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if retired:
		return
	if school=="gravity":
		super(school,at,r,energy,from)
	elif school=="light":
		for q: Dictionary in gates.duplicate():
			if q.at.distance_to(at)<=r+_radius(q) and sees(at,q.at):
				_clear_moon(q)


func upkeep(dt: float) -> void:
	super(dt)
	for id: int in masks.keys():
		var q: Dictionary = masks[id]
		if not is_instance_valid(q.f) or not q.f.alive or age>=float(q.end):
			masks.erase(id)


func extra() -> bool:
	return super() or not masks.is_empty()


func stop_all() -> void:
	super()
	masks.clear()


func _crescent(out: Array,a: Vector3,d: Vector3,r: float) -> void:
	var up := UP if absf(d.dot(UP))<0.94 else flat_aim()
	var x := d.cross(up).normalized()
	var y := x.cross(d).normalized()
	for i in 25:
		var a0 := lerpf(-2.18,2.18,i/24.0)
		var tip := x*cos(a0)+y*sin(a0)
		out.append(VoxelShape.cube(a+tip*r,r*(0.14+0.073*cos(a0)),LILAC if i%4 else EDGE,0.92))


func paint(out: Array) -> void:
	if not retired and held>=0.0 and not jet.is_empty():
		var origin: Vector3 = jet.from
		var stop: Vector3 = jet.to
		var side_ray := origin.direction_to(stop).cross(UP).normalized()
		var count_ray := clampi(ceili(origin.distance_to(stop)/0.076),1,192)
		var pulse_ray := 0.0 if quiet else age*5.2
		for i_ray in count_ray:
			var u_ray := (i_ray+0.5)/count_ray
			var point_ray := origin.lerp(stop,u_ray)
			var lit_ray := fposmod(u_ray*4.0-pulse_ray*0.43,1.0)<0.22
			out.append(VoxelShape.cube(point_ray,0.094 if lit_ray else 0.080,LILAC if lit_ray else EDGE,1.32 if lit_ray else 0.86))
			if i_ray%2==0:
				var curl := side_ray*cos(pulse_ray+u_ray*17.0)+UP*sin(pulse_ray+u_ray*17.0)
				out.append(VoxelShape.cube(point_ray+curl*0.106,0.069,SHADE,0.18))
	for q: Dictionary in gates:
		var a: Vector3 = q.at
		var r := _radius(q)
		var w := r*0.54
		for x in range(-2,3):
			for y in range(-2,3):
				for z in range(-2,3):
					if x*x+y*y+z*z>5:
						continue
					var pt := a+Vector3(x,y,z)*w*0.74
					out.append(VoxelShape.cube(pt,w*0.89,SHADE if x+y+z==3 else NIGHT,0.0))
		_crescent(out,a,q.n,r*1.022)
		var angle := 0.0 if quiet else age*0.91
		for j in 4:
			var at := a+Vector3.RIGHT.rotated(UP,angle+j*PI*0.5)*r*1.12
			out.append(VoxelShape.cube(at,0.107,EDGE,0.9))
	for q: Dictionary in masks.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.head):
			_crescent(out,q.f.head.global_position,UP,0.27)
	for q: Dictionary in marks+([] if trap.is_empty() else [trap]):
		_crescent(out,q.at+UP*0.051,UP,0.54)
		_crescent(out,q.at+UP*0.061,-UP,0.29)


func glows() -> Array:
	var out := []
	if not quiet:
		for q: Dictionary in gates:
			out.append({"at":q.at,"c":EDGE,"r":1.45,"e":0.46})
			if out.size()>=2:
				break
	return out
