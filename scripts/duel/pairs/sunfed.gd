extends "res://scripts/duel/pairs/relay_light.gd"
## A vine uses real lamp visibility or an active spell source. Its own
## leaf glow is decorative and cannot feed it in a dark room.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
const Lamps := preload("res://scripts/duel/pairs/snuffer_lamps.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const WHITE := Color("fffbe0")
const JADE := Color("8ce565")
const BROWN := Color("797765")
const OWNER := &"ord_sunfed_owner"
const TIGHT := &"ord_sunfed"
var vines := {}
var mending := {}
var fields := []
var fixtures := []
var reply := {}
var sample_at := 0.0
var quiet := false


func start() -> void:
	lasting = true
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	fixtures = Lamps.fixtures(court)
	for sun: DirectionalLight3D in court.find_children("*","DirectionalLight3D",true,false):
		if not String(sun.name).contains("Fill") and not String(sun.name).contains("Key"):
			fixtures.append(sun)
	super()


func pay_off(f: Fighter, way: Vector3, dv: float, look: Dictionary, school: String) -> Payoff:
	# A point hit still pushes the rival. Do not knock them down before
	# the root can sample a lamp and request its one ankle claim.
	if school=="light" and not (f is Creature):
		dv = minf(dv,1.42)
	return super(f,way,dv,look,school)


func release_look() -> Dictionary:
	return {"chunks":[WHITE,JADE],"sparks":[WHITE],"light":JADE,"n":13}


func _light_target(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func _patient(f: Fighter) -> bool:
	return Suture.friendly(self,f) and home.can_hit(f) and not DuelDodge.passing(f)


func _link(f: Fighter) -> void:
	if ev.has_meta(&"ord_bloom_patient") and (not is_instance_valid(f) or ev.get_meta(&"ord_bloom_patient")!=f.get_instance_id()):
		return
	if not _patient(f):
		return
	var id := f.get_instance_id()
	if not mending.has(id):
		var span := float(cfg.leaf_s) if spec.form in ["bolt","burst"] else maxf(float(cfg.field_s),spec.duration_s)
		mending[id] = {"f":f,"end":age+span,"radiant":-1.0,"exposure":0.0,"n":0,"light":0.0}
		note("linked",id)
	if spec.form=="beam":
		mending[id].radiant = age+float(cfg.light_s)


func strand(a: Vector3,b: Vector3,skin: Fighter = null) -> bool:
	if spec.form not in ["bolt","burst","beam"] or a.is_equal_approx(b):
		return super(a,b,skin)
	# Some rooms exclude teammates from beam_contact. Stop at the
	# first friendly torso along this real, already clipped segment.
	var nearest: Fighter
	var endpoint := b
	var best := INF
	for f: Fighter in Growth.bodies():
		if f==source or not _patient(f) or not is_instance_valid(f.torso):
			continue
		var p := f.torso.global_position
		var close := Geometry3D.get_closest_point_to_segment(p,a,b)
		if p.distance_to(close)>float(cfg.friend_m) or not sees(a,p):
			continue
		var dist := close.distance_to(a)
		if dist<best:
			best = dist
			nearest = f
			endpoint = close
	if is_instance_valid(nearest):
		if super(a,endpoint,nearest):
			_link(nearest)
		return false
	return super(a,b,skin)


func focus(hit: Dictionary,_at: Vector3,dir: Vector3,k: float) -> void:
	var f: Fighter = hit.get("fighter")
	var p: VoxelPart = hit.get("part")
	if not _light_target(f) or not is_instance_valid(p) or p.fighter!=f:
		return
	var id := f.get_instance_id()
	if struck.has(id):
		if spec.form=="beam" and vines.has(id):
			vines[id].radiant = age+float(cfg.light_s)
		return
	var h := skin_hit(f,p,dir,float(cfg.hit_k)*k,JADE)
	if h==null:
		return
	h.heat = 0.2
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	if f.has_meta(OWNER) or Knockback.guarded(f) or f.state!="stand" or (f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0)):
		return
	var at := ground(f.torso.global_position)
	var leg_part := leg(f)
	if not at.is_finite() or not is_instance_valid(leg_part):
		return
	var hot := age+float(cfg.light_s) if spec.form=="beam" else -1.0
	vines[id] = {"f":f,"p":leg_part,"at":at,"end":age+float(cfg.leaf_s),"radiant":hot,"once":false,"light":0.0}


func _field(at: Vector3,r: float) -> void:
	if at.is_finite():
		fields.append({"at":at,"r":r,"end":age+float(cfg.field_s)})


func wall() -> void:
	super()
	for foot: Vector3 in posts:
		_field(foot+UP*0.86,float(cfg.wall_half_m)+0.43)


func nova() -> void:
	super()
	_field(halo,spec.radius_m+0.39)


func sprung_light(f: Fighter,foot: Vector3) -> void:
	_field(foot+UP*0.62,spec.radius_m+0.42)
	if Suture.friendly(self,f):
		_link(f)
	else:
		super(f,foot)


func raise() -> void:
	super()
	_field(lamp,float(cfg.hunt_m))


func sprung(settle := false) -> Fighter:
	if trap.is_empty() or age<float(trap.arm):
		return null
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or f==source or not f.alive or not is_instance_valid(f.torso) or f.in_air() or flat_gap(f,trap.at)>float(trap.r) or not sees(trap.at+UP*0.14,f.torso.global_position):
			continue
		if Suture.friendly(self,f):
			if not _patient(f) or not Suture.has_wound(f):
				continue
		elif not _light_target(f):
			continue
		if settle and trap.get("landing",0)!=f.get_instance_id():
			trap["landing"] = f.get_instance_id()
			return null
		note("sprung",f)
		return f
	return null


func lamp_light(f: Fighter,_dt: float) -> void:
	if age>=_optic_next and _light_target(f) and not struck.has(f.get_instance_id()):
		_optic_next = age+float(cfg.beat_s)
		relay(f,lamp,false)


func imbue() -> void:
	super()
	_link(source)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if retired or coat<=0.0 or not is_instance_valid(p):
		return
	reply = coat_hit(h,p.global_position)
	coat = 0.0
	note("shed")


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Fighter or source.grabbed_by is Wizard):
		var owner_f: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(owner_f,source.torso.global_position)
		coat = 0.0
		note("shed")
	if reply.is_empty():
		return
	for item: Array in near(reply.at,float(cfg.coat_m)):
		var f: Fighter = item[0]
		if coat_from(f,reply) and _light_target(f):
			relay(f,reply.at,false)
			break
	reply.clear()


func _clear(a: Vector3,b: Vector3) -> bool:
	if a.is_equal_approx(b):
		return true
	return sees(a,b) and not home.obscures(a,b) and not (Optic._shadow(self,a,b,false).at as Vector3).is_finite()


func _light(q: Dictionary) -> float:
	var a: Vector3 = q.f.torso.global_position
	for area: Dictionary in dark:
		if a.distance_to(area.at)<float(area.r)+0.41 and sees(a,area.at):
			return 0.0
	if home.obscures(a-UP*0.22,a+UP*0.36):
		return 0.0
	if age<float(q.radiant):
		return 1.0
	for site: Dictionary in fields:
		if a.distance_to(site.at)<=float(site.r) and _clear(site.at,a):
			return 1.0
	if spec.form in ["wall","rune","nova","raise"] and q.has("exposure"):
		return 0.0
	var bright := 0.0
	for light: Light3D in fixtures:
		if not is_instance_valid(light) or not light.is_visible_in_tree() or light.light_energy<=0.0 or light.light_negative:
			continue
		if light is DirectionalLight3D:
			if _clear(a,a+light.global_basis.z.normalized()*float(cfg.drop_m)):
				bright = maxf(bright,minf(1.0,light.light_energy*1.86))
			continue
		var at := light.global_position
		var r := 0.0
		if light is SpotLight3D:
			if (-light.global_basis.z).angle_to(at.direction_to(a))>deg_to_rad(light.spot_angle):
				continue
			r = light.spot_range
		elif light is OmniLight3D:
			r = light.omni_range
		var gap := a.distance_to(at)
		if r>gap and _clear(a,at):
			bright = maxf(bright,minf(1.0,light.light_energy*(1.0-gap/r)))
	return bright


func _loose(q: Dictionary) -> void:
	if is_instance_valid(q.f) and q.f.get_meta(OWNER,0)==get_instance_id():
		q.f.remove_meta(OWNER)
		q.f.remove_meta(TIGHT)
		note("slack",q.f.get_instance_id())


func _tighten(q: Dictionary,dt: float,read: bool) -> void:
	var f: Fighter = q.f
	if q.p.fighter!=f or q.p.freeze or not sees(q.at+UP*0.11,q.p.global_position):
		_loose(q)
		q.end = age
		return
	if read:
		q.light = _light(q)
	if float(q.light)<Tuning.f("combo.sunfed.min_light"):
		_loose(q)
		if read:
			var loose_at := ground(f.torso.global_position)
			if loose_at.is_finite():
				q.at = loose_at
			else:
				q.end = age
		return
	if not q.once:
		var span := float(cfg.wrap_s)*clampf(float(home.room.dazes(f)),0.0,1.0)
		if f.has_meta(OWNER) or Knockback.guarded(f) or span<0.08 or Tuning.i("combo.zone_control_hits")<1 or not RuneTrap.claim_control(f,span):
			q.end = age
			return
		q.once = true
		q.end = age+span
		note("taut",f.get_instance_id())
	if f.get_meta(OWNER,get_instance_id())!=get_instance_id():
		q.end = age
		return
	var k := clampf(Tuning.f("combo.sunfed.grip")*float(q.light),0.0,1.0)
	f.set_meta(OWNER,get_instance_id())
	f.set_meta(TIGHT,1.0-k)
	var p: VoxelPart = q.p
	var d: Vector3 = (q.at-p.global_position).slide(UP)
	if d.length()>float(cfg.slack_m) and not p.freeze:
		p.apply_central_impulse(d.normalized()*p.mass*k*dt*float(cfg.tug_mps2)*home.room.yields(f))


func _heal(q: Dictionary,dt: float,read: bool) -> void:
	if read:
		q.light = _light(q)
	if float(q.light)<Tuning.f("combo.sunfed.min_light"):
		q.exposure = 0.0
		return
	q.exposure += dt
	if float(q.exposure)<Tuning.f("combo.sunfed.tick_s") or int(q.n)>=Tuning.i("combo.sunfed.max_cuts"):
		return
	q.exposure = 0.0
	var cuts := Suture.wounds(q.f)
	if not cuts.is_empty() and Suture.close(cuts[0]):
		q.n += 1
		note("sealed",cuts[0])
		cue("snow_glint",cuts[0].global_position)


func shade(at: Vector3,r: float) -> void:
	super(at,r)
	for q: Dictionary in vines.values()+mending.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var a: Vector3 = q.f.torso.global_position
		if a.distance_to(at)<r+0.41 and sees(at,a):
			q.light = 0.0
			if q.has("exposure"):
				q.exposure = 0.0
			else:
				_loose(q)
	sample_at = age


func flame(at: Vector3,r: float) -> void:
	for id: int in vines.keys():
		var q: Dictionary = vines[id]
		if is_instance_valid(q.p) and q.p.global_position.distance_to(at)<r+0.37 and sees(at,q.p.global_position):
			_loose(q)
			vines.erase(id)
			note("burnt",id)


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not home.live():
		retire()
		return
	_answer()
	super(dt)
	var read := age>=sample_at
	if read:
		sample_at = age+float(cfg.read_s)
		fields = fields.filter(func(q):return age<float(q.end))
		for f: Fighter in Growth.bodies():
			if not Suture.friendly(self,f) or not is_instance_valid(f.torso):
				continue
			for site: Dictionary in fields:
				if f.torso.global_position.distance_to(site.at)<=float(site.r) and _clear(site.at,f.torso.global_position):
					_link(f)
					break
	for id: int in vines.keys():
		var q: Dictionary = vines[id]
		if age>=float(q.end) or not is_instance_valid(q.f) or not _light_target(q.f) or not is_instance_valid(q.p) or q.p.missing or q.p.severed or q.f.state!="stand" or is_instance_valid(q.f.grabbed_by):
			_loose(q)
			vines.erase(id)
		else:
			_tighten(q,dt,read)
	for id: int in mending.keys():
		var q: Dictionary = mending[id]
		if age>=float(q.end) or not _patient(q.f) or (spec.form=="imbue" and coat<=0.0) or (spec.form=="beam" and held<0.0):
			mending.erase(id)
		else:
			_heal(q,dt,read)


func busy() -> bool:
	return super() or not reply.is_empty() or not vines.is_empty() or not fields.is_empty() or not mending.is_empty()


func retire() -> void:
	for q: Dictionary in vines.values():
		_loose(q)
	vines.clear()
	fields.clear()
	mending.clear()
	reply.clear()
	super()


func _exit_tree() -> void:
	if not retired:
		retire()
	super()


func glows() -> Array:
	var out := []
	for site: Dictionary in fields:
		out.append({"at":site.at,"e":1.29,"r":site.r,"c":WHITE})
	return out


func paint(out: Array) -> void:
	if spec.form=="wall" and not retired:
		var solar_axis := flat_aim().cross(UP)
		for soil: Vector3 in posts:
			var crown := soil+UP*0.86
			Ink.line(out,soil,crown,0.091,JADE,0.68)
			for flank: float in [-1.0,1.0]:
				var wing := crown+solar_axis*flank*0.33+UP*0.45
				Ink.line(out,crown,wing,0.079,JADE,0.94)
				Ink.line(out,wing,crown+UP*0.86,0.068,WHITE,1.13)
	paint_light(out,JADE)
	var t := 0.0 if quiet else age
	var side := flat_aim().cross(UP)
	var bloom := fields.duplicate()
	if not trap.is_empty():
		bloom.append({"at":trap.at+UP*0.19,"r":trap.r})
	for q: Dictionary in bloom:
		var a: Vector3 = q.at
		for i in 7:
			var d := side.rotated(UP,TAU*i/7.0+t*0.45)
			var edge := a+d*0.46+UP*0.13*sin(4.1*t+i)
			Ink.line(out,a,edge,0.088,WHITE,0.91)
			Ink.line(out,edge,edge+d*0.12+UP*0.094,0.085,JADE,0.76)
	for q: Dictionary in vines.values()+mending.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var ally := q.has("exposure")
		var mid: Vector3 = q.f.torso.global_position
		var foot: Vector3 = mid-UP*0.51 if ally else q.at
		var k := float(q.light)
		var ink := BROWN.lerp(JADE,k)
		for j: int in [-1,1]:
			var last := foot
			for i in range(1,14):
				var u := i/13.0
				var d := side.rotated(UP,u*TAU*1.65+t*0.69)*j
				var twist := foot.lerp(mid,u*(1.0 if ally else k*0.63+0.18))+d*(0.36-k*0.13)
				Ink.line(out,last,twist,0.058,ink,0.39*k)
				if i%3==0:
					Ink.line(out,twist,twist+d*0.12+UP*0.121,0.069,WHITE.lerp(ink,0.31),k)
				last = twist
		if ally:
			for axis: Vector3 in [UP,side]:
				Ink.line(out,mid+UP*0.57-axis*0.12,mid+UP*0.57+axis*0.12,0.058,WHITE,k)
