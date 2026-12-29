extends "res://scripts/duel/pairs/pair_forms.gd"
## The animal itself is the carrier. It can cross a lit lane in a sprint
## but cannot start a bite there. A new puff never renews the first blind.
const NightRunner := preload("res://scripts/duel/pairs/night_runner.gd")
const Paws := preload("res://scripts/duel/pairs/night_paws.gd")
const Plot := preload("res://scripts/duel/pairs/dark_plot.gd")
const Mist := preload("res://scripts/duel/pairs/mist_glass.gd")
const Veil := preload("res://scripts/duel/pairs/veil.gd")
const Line := preload("res://scripts/duel/pairs/wing_etch.gd")
var pets := []
var clouds := []
var veils := {}
var posts := []
var reply := {}
var wake := Vector3.INF
var born := false
var next_scan := 0.0
var quiet := false


func start() -> void:
	lasting = true
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	add_to_group(&"pair_conceals_trace")
	super()


func release_look() -> Dictionary:
	return {"chunks":Paws.NIGHT,"sparks":[Paws.IRIS],"light":Color.BLACK,"n":9}


func _run(at: Vector3,way: Vector3,prey := 0,heel := false) -> bool:
	if born:
		return false
	var foot := ground(at+UP*0.12)
	if not foot.is_finite():
		return false
	var life := Tuning.f("combo.beasts.bite_time") if spec.form=="bolt" else float(cfg.pet_s)
	if heel:
		life = coat+1.35
	var d := way.slide(UP).normalized()
	if d.is_zero_approx():
		d = flat_aim()
	var pet := NightRunner.make(self,foot,d,true,prey,heel,false,life)
	born = is_instance_valid(pet)
	return born


func _smoke(at: Vector3,r: float,span: float) -> void:
	if not at.is_finite() or clouds.size()>=14:
		return
	clouds.append({"at":at,"armed":age,"r":r,"end":age+span})
	note("smoke",at)


func bolt() -> void:
	_run(ev.tip+flat_aim()*0.28,flat_aim())


func burst() -> void:
	var at := feet_point()
	var d := flat_aim()
	var best := float(cfg.fan_m)
	var id := 0
	for f: Fighter in others():
		if not quarry(null,f):
			continue
		var delta := (skin_at(f,at)-at).slide(UP)
		if delta.length()<best and delta.normalized().dot(flat_aim())>cos(deg_to_rad(float(cfg.fan_deg))) and sees(at+UP*0.44,skin_at(f,at)):
			id = f.get_instance_id()
			best = delta.length()
			d = delta.normalized()
	if id!=0:
		_run(at+d*0.71,d,id)


func nova() -> void:
	var at := feet_point()
	if _run(at+flat_aim()*0.59,flat_aim()):
		for foot: Vector3 in ring(9,float(cfg.nova_m)*0.57):
			_smoke(foot+UP*0.62,1.04,float(cfg.zone_s))


func wall() -> void:
	posts = row(int(cfg.wall_n),2.27)


func raise() -> void:
	wake = spot_ahead()


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at,float(cfg.rune_m))


func imbue() -> void:
	if _run(feet_point()-flat_aim()*0.6,flat_aim(),0,true):
		set_coat(_shed)
		for pet: NightRunner in pets:
			pet.until = coat+1.36


func _shed(h: HitEvent,_p: VoxelPart) -> void:
	reply = coat_hit(h,source.torso.global_position)
	coat = 0.0
	note("shed")


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Wizard or source.grabbed_by is Fighter):
		var holder: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(holder,source.torso.global_position)
		coat = 0.0
		note("shed")
	if reply.is_empty():
		return
	for f: Fighter in others():
		if quarry(null,f) and coat_from(f,reply) and flat_gap(f,reply.at)<=float(cfg.reach_m):
			for pet: NightRunner in pets:
				pet.waiting = false
				pet.prey = f.get_instance_id()
				pet.ready_at = age
				_smoke(source.torso.global_position,1.38,0.74)
			break
	reply.clear()


func quarry(_pet: Node,f: Fighter) -> bool:
	if f==source or not home.can_hit(f) or DuelDodge.passing(f) or blocked.has(f.get_instance_id()) or left_for(f)<0.1:
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=source.slot
	return not friend(f)


func concealed(at: Vector3) -> bool:
	if Mist.contains(self,at):
		return true
	var other := at+UP*0.14
	if is_instance_valid(court.matter) and court.matter.obscures(at,other):
		return true
	return home.obscures(at,other)


func _blind(f: Fighter) -> void:
	if Knockback.guarded(f) or (f is Creature and f.boss) or home.blinded(f) or Tuning.i("combo.zone_control_hits")<1:
		return
	var span := float(cfg.blind_s)*Tuning.f("combo.payload_share")*clampf(home.room.dazes(f),0.0,1.0)
	if span<0.08 or not RuneTrap.claim_control(f,span):
		return
	home.blind(f,span)
	f.set_meta(&"mist_owner",get_instance_id())
	var v: MeshInstance3D
	if not f is Creature and home.room.mine(f) and DisplayServer.get_name()!="headless":
		v = Veil.over(home,home.room,f,Tuning.value("light.glare"),span,quiet)
		v.layers = MagisterCam.caster_layer(f.slot)
		(v.material_override as ShaderMaterial).set_shader_parameter("rime",Paws.NIGHT[0])
	veils[f.get_instance_id()] = {"f":f,"stamp":f.get_meta(&"pair_blind"),"end":age+span,"veil":v}
	note("dim",f.get_instance_id())


func bite(body: Node,f: Fighter,p: VoxelPart,at: Vector3) -> void:
	if retired or not body.dark or not quarry(body,f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return
	var d: Vector3 = body.face
	if warded(f,d,at,"beasts"):
		body.retire("repelled")
		return
	var amount := minf(budget*float(cfg.bite_k),float(cfg.beast_kg)*float(cfg.step_mps)*0.22)
	var h := blow(f,p,at,d,amount*(0.52 if p==f.head else 1.0),"beasts","cut")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*0.88)
	var id := f.get_instance_id()
	var first: bool = body.bites==0
	var look := {"kind":"plaster","colors":Paws.NIGHT,"fill":0.086,"emit":0.091,"climb_s":0.12,"burn_s":0.18,"linger_s":0.33}
	var dv := float(cfg.shove_mps)*(1.0 if first else 0.52)
	pay_off(f,d,dv/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"beasts")
	note("pressure",id)
	note("ambush",id)
	if spec.form=="imbue":
		note("returned",id)
	_smoke(at+UP*0.38,float(cfg.bank_m),float(cfg.smoke_s))
	if first:
		_blind(f)
	body.bites += 1
	body.snap = age
	body.last_bite = body.global_position
	body.ready_at = age+float(cfg.bite_s)
	body.dart_dir = d.cross(UP) if body.bites%2 else -d.cross(UP)
	body.dart = 0.19
	note("bites",body.bites)
	if spec.form not in ["raise","nova","wall"] or body.bites>=3:
		body.retire("vanished")


func _open() -> void:
	if born or age<float(cfg.arm_s):
		return
	if wake.is_finite():
		var start := wake
		var low := INF
		for i in 9:
			var d := flat_aim().rotated(UP,TAU*i/9.0)
			var foot := ground(wake+d*1.09)
			if not foot.is_finite() or not sees(wake+UP*0.3,foot+UP*0.3):
				continue
			var lux := Plot.lux(self,foot)
			if lux<low:
				start = foot
				low = lux
		_run(start,flat_aim())
		wake = Vector3.INF
	elif not posts.is_empty():
		for foot: Vector3 in posts:
			for f: Fighter in others():
				if not quarry(null,f) or flat_gap(f,foot)>float(cfg.wall_hit_m):
					continue
				if _run(foot-flat_aim()*0.74,flat_aim(),f.get_instance_id()):
					for a: Vector3 in posts:
						_smoke(a+UP*0.74,1.08,float(cfg.zone_s))
					posts.clear()
					return
	elif not trap.is_empty():
		var f := sprung(true)
		if is_instance_valid(f) and quarry(null,f):
			var at: Vector3 = trap.at
			if _run(at-flat_aim()*0.78,flat_aim(),f.get_instance_id()):
				_smoke(at+UP*0.59,1.26,float(cfg.smoke_s))
				trap.clear()


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not home.live():
		retire()
		return
	if held>=0.0:
		var ray := stream(dt)
		if not ray.is_empty() and not born:
			if _run(ray.from+ray.dir*0.27,ray.dir):
				var reach: float = ray.to.distance_to(ray.from)
				for i: int in mini(11,ceili(reach/1.3)):
					var point: Vector3 = ray.from+ray.dir*(i*1.3+0.43)
					var foot := ground(point)
					if foot.is_finite() and sees(ray.from,foot+UP*0.41):
						_smoke(foot+UP*0.55,0.89,float(cfg.smoke_s))
	_answer()
	if age>=spec.duration_s:
		posts.clear()
		wake = Vector3.INF
	if age>=next_scan:
		next_scan = age+0.043
		_open()
	for pet: NightRunner in pets.duplicate():
		if not is_instance_valid(pet):
			pets.erase(pet)
		elif pet.waiting and coat<=0.0:
			pet.retire("unworn")
		else:
			pet.advance(dt)
	for q: Dictionary in clouds.duplicate():
		if age>=float(q.end):
			clouds.erase(q)
	Mist.release(self)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="light":
		Mist.blocks(self,at,at,r,true)
	Paws.contact(self,school,at,at,r)


func lit_segment(a: Vector3,b: Vector3,width: float,_skin: Fighter) -> void:
	Mist.blocks(self,a,b,width,true)
	Paws.contact(self,"light",a,b,width)


func gust(at: Vector3,r: float) -> void:
	Mist.blocks(self,at,at,r,true)


func obscures(a: Vector3,b: Vector3) -> bool:
	return Mist.blocks(self,a,b)


func hides_trace(viewer: Wizard,author: Wizard) -> bool:
	return Mist.hides(self,viewer,author)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(at,trap.at,trap.r):
		return trap.at
	for a: Vector3 in posts:
		if near_flat(at,a,cfg.wall_hit_m):
			return a
	return Vector3.INF


func busy() -> bool:
	return not pets.is_empty() or not posts.is_empty() or wake.is_finite() or not clouds.is_empty() or not reply.is_empty()


func retire() -> void:
	if retired:
		return
	super()
	held = -1.0
	coat = 0.0
	trap.clear()
	posts.clear()
	reply.clear()
	clouds.clear()
	wake = Vector3.INF
	Mist.release(self,true)
	for body: NightRunner in pets.duplicate():
		if is_instance_valid(body):
			body.retire()


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	Paws.draw(self,out,quiet)
	Mist.draw(out,self,0.0 if quiet else age,3)
	var d := flat_aim()
	var x := d.cross(UP)
	for a: Vector3 in posts:
		for s: float in [-1.0,1.0]:
			var toe := a+x*s*0.56+UP*0.21
			var crest := a+UP*2.31
			var fold := a+UP*1.14+x*s*0.64
			Line.line(out,toe,crest,0.158,Paws.NIGHT[1],0.06)
			Line.line(out,fold,crest,0.094,Paws.IRIS,0.84)
			Line.line(out,fold,a+UP*0.67,0.148,Paws.NIGHT[3],0.12)
		Paws.eyes(out,a+UP*1.03,-d,0.91,true)
	if not trap.is_empty():
		Paws.eyes(out,trap.at+UP*0.11,-d,1.33,true)
	if wake.is_finite():
		for i in 17:
			var pt := wake+x.rotated(UP,i*TAU/17.0)*0.64
			Line.line(out,pt,pt+UP*(0.36+0.14*cos(i)),0.128,Paws.NIGHT[i%4],0.09)
