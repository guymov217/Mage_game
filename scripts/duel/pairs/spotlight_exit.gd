extends "res://scripts/duel/pairs/relay_light.gd"
## A paid ray always resolves at the real point of contact. Only an
## unobstructed, still lit destination can receive the body afterwards.
const Lights := preload("res://scripts/duel/pairs/spotlight_lights.gd")
const Prism := preload("res://scripts/duel/pairs/spotlight_prism.gd")
const Trip := preload("res://scripts/duel/pairs/portal_transit.gd")
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Glare := preload("res://scripts/duel/pairs/glare_flash.gd")
var lamps := []
var reply := {}
var waiting := []
var flights := []
var bright := []
var reserved := []


func start() -> void:
	lamps = Lights.Fixtures.fixtures(court)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Prism.GOLD,Prism.WHITE],"light":Prism.WHITE,"sparks":[Prism.JADE,Prism.GOLD],"n":15}


func _enemy(f: Fighter) -> bool:
	if not is_instance_valid(f) or f==source or not home.can_hit(f) or not is_instance_valid(f.torso) or DuelDodge.passing(f):
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=source.slot
	return not friend(f)


func _exit_for(f: Fighter, base: Vector3) -> Dictionary:
	var reach := Tuning.f("space.max_range")
	var high := Tuning.f("combo.spotlight_exit.offset_m")
	var nearest: bool = spec.form=="wall" or Tuning.value("combo.spotlight_exit.pick")=="nearest"
	for row: Dictionary in Lights.brightest(self,f.torso.global_position,reach,nearest):
		var at := ground(row.at,reach)
		if not at.is_finite() or absf(at.y-base.y)>0.22 or base.distance_to(at)>reach or not sees(row.at,at+UP*0.12):
			continue
		if spec.form=="burst" and row.body in reserved:
			continue
		if not Path.clear(self,f,base,at,high):
			continue
		reserved.append(row.body)
		return {"f":f,"at":base,"to":at,"lamp":row,"due":age+float(cfg.tell_s),"h":high}
	return {}


func focus(hit: Dictionary,_at: Vector3,d: Vector3,k: float) -> void:
	var f: Fighter = hit.get("fighter")
	var p: VoxelPart = hit.get("part")
	if not _enemy(f) or not is_instance_valid(p) or p.fighter!=f or struck.has(f.get_instance_id()):
		return
	var h := skin_hit(f,p,d,float(cfg.hit_k)*k,Prism.GOLD)
	if h==null:
		return
	h.heat = 0.2
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	if not Trip.allowed(self,f):
		return
	var base := ground(f.torso.global_position)
	if not base.is_finite():
		return
	var q := _exit_for(f,base)
	if q.is_empty():
		note("dark",base)
		return
	waiting.append(q)
	note("chosen",q.to)
	cue("charge_hum_rise",q.to)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if retired or coat<=0.0 or not is_instance_valid(p):
		return
	reply = coat_hit(h,p.global_position)
	coat = 0.0
	note("shed")


func _answer() -> void:
	if reply.is_empty():
		return
	for row: Array in near(reply.at,float(cfg.coat_m)):
		if coat_from(row[0],reply):
			relay(row[0],reply.at,false)
			break
	reply.clear()


func arcane(at: Vector3,r: float) -> void:
	for q: Dictionary in waiting.duplicate():
		for p: Vector3 in [q.at+UP*0.08,q.to+UP*q.h]:
			if at.distance_to(p)<=r+0.58 and sees(at,p):
				waiting.erase(q)
				note("sealed",p)
				break


func _pass(q: Dictionary) -> void:
	if not is_instance_valid(q.f):
		note("escaped")
		return
	var f: Fighter = q.f
	if not _enemy(f) or not Trip.allowed(self,f) or flat_gap(f,q.at)>float(cfg.mouth_m):
		note("escaped")
		return
	var row := Lights.current(self,q.lamp,f.torso.global_position,Tuning.f("space.max_range"))
	if row.is_empty() or row.at.distance_to(q.lamp.at)>float(cfg.drift_m) or not sees(row.at,q.to+UP*0.12):
		note("snuffed")
		return
	var facing := Glare.looking(self,f,row.at)
	var a := Trip.begin(self,f,q.at,float(cfg.mouth_m),{},q.to,float(q.h))
	if a.is_empty():
		return
	a["lamp"] = row
	flights.append(a)
	Reveal.mark(self,f)
	bright.append({"f":f,"end":age+Tuning.f("combo.spotlight_exit.dazzle_s")})
	if facing:
		splash(a.exit+UP*0.27,UP,12,1.31,0.042,[Prism.WHITE,Prism.GOLD])
		note("dazzled",f.get_instance_id())
	note("lit",f.get_instance_id())


func _land(a: Dictionary) -> void:
	if not _enemy(a.f):
		return
	var p := leg(a.f) if not a.f is Creature else brushes(a.f,a.foot+UP*0.25,1.78)
	if not is_instance_valid(p) or p.severed or p.missing:
		return
	var h := blow(a.f,p,p.global_position,Vector3.DOWN,Trip.fall_J(self,a,float(cfg.fall_k)),"space")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,0.035)
	note("landing",a.f.get_instance_id())
	splash(a.foot+UP*0.13,UP,14,2.07,0.049,[Prism.JADE,Prism.WHITE])
	if a.lamp.kind=="fire" and not home.soaked(a.foot):
		var flame := Lights.current(self,a.lamp,a.foot+UP*0.28,float(cfg.flame_m))
		if not flame.is_empty() and not a.f is Creature:
			Fire.add_spot(p,"fire",float(cfg.singe_s),p.global_position)
			note("singed",a.f.get_instance_id())


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not home.live():
		retire()
		return
	super(dt)
	_answer()
	for q: Dictionary in waiting.duplicate():
		if age>=float(q.due):
			waiting.erase(q)
			_pass(q)
	for a: Dictionary in flights.duplicate():
		var state := Trip.step(self,a,dt)
		if not state.is_empty():
			flights.erase(a)
			if state=="landed":
				_land(a)
	for q: Dictionary in bright.duplicate():
		if age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive:
			if is_instance_valid(q.f):
				Reveal.clear(self,q.f)
			bright.erase(q)


func busy() -> bool:
	return super() or not waiting.is_empty() or not flights.is_empty() or not bright.is_empty() or not reply.is_empty()


func _clean() -> void:
	for a: Dictionary in flights:
		Trip.end(self,a)
	for q: Dictionary in bright:
		if is_instance_valid(q.f):
			Reveal.clear(self,q.f)
	waiting.clear()
	flights.clear()
	bright.clear()
	reply.clear()


func retire() -> void:
	_clean()
	super()
	held = -1.0
	lamp = Vector3.INF
	halo = Vector3.INF
	coat = 0.0
	posts.clear()
	trap.clear()


func _exit_tree() -> void:
	_clean()
	super()


func paint(out: Array) -> void:
	paint_light(out,Prism.GOLD)
	for p: Vector3 in posts:
		Prism.beacon(out,p,1.81,age,0.21)
	if lamp.is_finite():
		Prism.iris(out,lamp,-UP,0.34,age)
	if not trap.is_empty():
		Prism.beacon(out,trap.at,0.44,age,0.46)
	if halo.is_finite():
		Prism.iris(out,halo,UP,0.51,age)
	if coat>0.0 and is_instance_valid(source):
		Prism.iris(out,source.torso.global_position+flat_aim().cross(UP)*0.46,flat_aim(),0.26,age)
	for q: Dictionary in waiting:
		Prism.iris(out,q.at+UP*0.068,UP,0.51,age)
		Prism.beacon(out,q.to,q.h,age,0.54)
	for a: Dictionary in flights:
		Prism.beacon(out,a.at,a.exit.y-a.at.y,age,0.49)
	for q: Dictionary in bright:
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso):
			Prism.iris(out,q.f.torso.global_position+UP*0.91,UP,0.18,age)
