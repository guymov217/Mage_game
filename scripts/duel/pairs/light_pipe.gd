extends "res://scripts/duel/pairs/door_cast.gd"
## A real lamp supplies the steady pipe. Without it, one brief flare.
## Facing governs the glare only. The warning and exit never chase a body.
const Lights := preload("res://scripts/duel/pairs/spotlight_lights.gd")
const Prism := preload("res://scripts/duel/pairs/spotlight_prism.gd")
const Glare := preload("res://scripts/duel/pairs/glare_flash.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Veil := preload("res://scripts/duel/pairs/veil.gd")
const ContactRay := preload("res://scripts/duel/pairs/pair_contacts.gd")
var lamps := []
var dark := []
var fuel := {}
var watched := {}
var spread := 0.0
var _lit_read := -1.0


func start() -> void:
	lamps = Lights.Fixtures.fixtures(court)
	var options := Lights.brightest(self,ev.tip,float(cfg.feed_m))
	if not options.is_empty():
		fuel = options.front()
		note("intake",fuel.at)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Prism.JADE,Prism.GOLD],"sparks":[Prism.WHITE,Prism.JADE],"light":Prism.JADE,"n":14}


func exit_vector(_at: Vector3) -> Vector3:
	var h := 0.28 if spec.form=="rune" else float(cfg.height_m)
	return -flat_aim().rotated(UP,float(cfg.angle_rad)+spread)*float(cfg.offset_m)+UP*h


func burst() -> void:
	var to := ground(ev.lock_point)
	var start_at := feet_point()
	if not to.is_finite() or not start_at.is_finite():
		return
	var foot := ground(start_at+(to-start_at).slide(UP).limit_length(float(cfg.blast_m))+UP*0.41)
	if not foot.is_finite() or not sees(ev.tip,foot+UP*0.63):
		return
	for side: float in [0.0,1.0,-1.0]:
		spread = side*1.94
		_point(foot,float(cfg.burst_m),0.69)
	spread = 0.0


func shade(at: Vector3,r: float) -> void:
	if retired:
		return
	dark.append({"at":at,"r":r,"end":age+float(cfg.dim_s)})
	for q: Dictionary in marks+fields:
		if near_door(q,at,r):
			q["dim"] = true
			note("dimmed",q.exit)


func _supply() -> void:
	if fuel.is_empty() or _lit_read==age:
		return
	_lit_read = age
	fuel = Lights.current(self,fuel,source.torso.global_position,float(cfg.feed_m))
	if fuel.is_empty():
		note("snuffed")


func unfold(q: Dictionary) -> void:
	_supply()
	q["lit"] = []
	q["rays"] = []
	q["fed"] = not fuel.is_empty() and not q.get("dim",false)
	var scale := clampf(float(fuel.get("lux",0.0)),0.34,float(cfg.lux_cap))
	var secs := Tuning.f("combo.light_pipe.duration_s")*scale*float(q.k)
	q.end = age+(secs if q.fed else float(cfg.puff_s))
	note("opened",q.exit)
	if q.fed:
		note("fed",secs)


func _press(q: Dictionary, f: Fighter, p: VoxelPart, at: Vector3, d: Vector3) -> bool:
	var id := f.get_instance_id()
	if struck.has(id):
		return true
	var h := blow(f,p,at,d,budget*float(cfg.hit_k)*float(q.k),"space","burn",0.2)
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"exit_point",q.exit)
	eats(h,float(cfg.pit_m)*clampf(sqrt(spec.power*float(q.k)),0.72,1.06))
	var speed := float(cfg.push_mps)*clampf(sqrt(spec.power*float(q.k)),0.64,1.15)
	pay_off(f,d.slide(UP).normalized(),speed,Prism.Ink.pay(false),"space")
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	return true


func _beam(q: Dictionary,f: Fighter) -> void:
	if not eligible(f,q.single) or not is_instance_valid(f.torso) or flat_gap(f,q.at)>float(q.r):
		return
	var exit: Vector3 = q.exit
	var p := brushes(f,exit,float(cfg.range_m)) if f is Creature else f.head
	if not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing or p.freeze:
		return
	var at := skin_at(f,exit) if f is Creature else p.global_position
	var way := exit.direction_to(at)
	if way.dot(q.dir)<0.18 or exit.distance_to(at)>float(cfg.range_m) or not sees(exit,at) or Mouth.guarded(self,f,q.gate,at,"space"):
		return
	if not _press(q,f,p,at,way):
		return
	q.rays.append(at)
	if q.get("dim",false) or Lights.Shade._smoke(self,exit,at):
		return
	ContactRay.light(self,exit,at,f)
	q.lit.append(f)
	if not watched.has(f.get_instance_id()):
		Reveal.mark(self,f)
		watched[f.get_instance_id()] = {"f":f,"mask":null,"until":-1.0,"front":false}
		note("lit",f.get_instance_id())


func refresh(q: Dictionary,_dt: float,read: bool) -> void:
	if not read:
		return
	q.lit.clear()
	q.rays.clear()
	if q.fed:
		_supply()
		if fuel.is_empty() or q.get("dim",false):
			finish(q)
			return
	for f: Fighter in others():
		_beam(q,f)


func _eyes(w: Dictionary,facing: bool) -> void:
	var f: Fighter = w.f
	if facing and not w.front and not used.has(f.get_instance_id()):
		var rule: Dictionary = Tuning.value("light.glare")
		var span := control(f,float(rule.limit_s))
		if span>0.0:
			w.until = age+span
			note("flash",f.get_instance_id())
			if not f is Creature and home.room.mine(f) and DisplayServer.get_name()!="headless":
				var mask := Veil.over(home,home.room,f,rule,span,is_instance_valid(court.hud) and court.hud.reduce_motion)
				mask.layers = MagisterCam.caster_layer(f.slot)
				(mask.material_override as ShaderMaterial).set_shader_parameter("rime",Prism.WHITE)
				w.mask = mask
	w.front = facing
	var lit := facing and age<float(w.until)
	if is_instance_valid(w.mask):
		w.mask.visible = lit
	if lit:
		var secs := minf(float(cfg.read_s)*1.21,float(w.until)-age)
		if home.room.clock()+secs>float(f.get_meta(&"pair_blind",-1.0)):
			home.blind(f,secs)


func _release(id: int) -> void:
	var w: Dictionary = watched[id]
	if is_instance_valid(w.mask):
		w.mask.visible = false
		w.mask.queue_free()
	if is_instance_valid(w.f):
		Reveal.clear(self,w.f)
	watched.erase(id)


func after(_dt: float) -> void:
	dark = dark.filter(func(d):return age<float(d.end))
	for id: int in watched.keys():
		var w: Dictionary = watched[id]
		var seen := false
		var facing := false
		if is_instance_valid(w.f) and eligible(w.f):
			for q: Dictionary in fields:
				if not q.get("dim",false) and w.f in q.lit:
					seen = true
					if Glare.looking(self,w.f,q.exit):
						facing = true
						break
		if seen:
			_eyes(w,facing)
		else:
			_release(id)


func retire() -> void:
	for id: int in watched.keys():
		_release(id)
	super()


func details(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var head: Vector3 = jet.from
		var tip: Vector3 = jet.to
		for n in 10:
			FineInk.line(out,head.lerp(tip,n/10.0),head.lerp(tip,(n+1)/10.0),0.074,Color("d9fcff"),1.02)
	if not fuel.is_empty():
		Prism.iris(out,fuel.at,flat_aim(),0.24,age)
	for q: Dictionary in fields:
		Prism.iris(out,q.exit,q.dir,0.37,age)
		if q.rays.is_empty():
			Prism.beam(out,q.exit,q.at+UP*0.22,age,0.039)
		else:
			for at: Vector3 in q.rays:
				Prism.beam(out,q.exit,at,age,0.086 if q.fed else 0.048)
