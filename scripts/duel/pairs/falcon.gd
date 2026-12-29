extends "res://scripts/duel/pairs/flight_cast.gd"
## No predator AI. A throw commits to one unchanging vector. After a
## confirmed bite, only a fresh change in the caster's held aim can peck.
const Shade := preload("res://scripts/duel/pairs/falcon_wing.gd")
const EyeLine := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Wizardry := preload("res://scripts/duel/pairs/wand_fastener.gd")
const Fold := preload("res://scripts/duel/pairs/carrion_rook.gd")
const VIOLET := Color("ac77ff")
const TALON := Color("ffd894")
const RIDER := &"ord_falcon_rider"
var pending := []
var falls := []
var stop := 0.0


const Arrival := preload("res://scripts/duel/pairs/forge_contact.gd")


# Validate a reserved Story impact again when the room resolves it.
# The impulse was budgeted at launch. Do not charge it a second time.
func eligible(f: Fighter) -> bool:
	if retired or not is_instance_valid(source) or not source.alive or not is_instance_valid(f) or not f.alive or f.untouchable:
		return false
	return Arrival.other_side(self,f) and home.can_hit(f) and not DuelDodge.passing(f) and not blocked.has(f.get_instance_id())


func _trial_section(h: HitEvent,f: Fighter) -> VoxelPart:
	var stamp: Dictionary = h.get_meta(&"forge_arrival",{})
	if trial_id<=0 or stamp.get("trial")!=trial_id or stamp.get("target")!=f.get_instance_id() or int(stamp.get("status",0))<=0:
		return null
	var limb := stamp.get("receiver") as VoxelPart
	if not is_instance_valid(limb) or limb.fighter!=f or limb.severed or limb.missing or not Arrival.other_side(self,f):
		return null
	return limb


func start() -> void:
	add_to_group(&"pair_conceals_trace")
	court.hits.landed.connect(_paid)
	court.solid.contacted.connect(_swat)
	super()


func release_look() -> Dictionary:
	return {"chunks":[VIOLET,Bird.INK],"sparks":[TALON],"light":VIOLET,"n":9}


func _launch(body: Bird,d: Vector3,single := 0) -> void:
	if d.is_zero_approx():
		body.retire("miss")
		return
	body.mode = "dart"
	body.prey = single
	body.heading = d.normalized()
	body.axis = body.heading
	body.destination = body.global_position+body.axis*float(cfg.range_m)
	body.ready_at = age+float(cfg.tell_s)
	body.until = age+float(cfg.flight_s)
	cue("hand_out",body.global_position)
	note("launched",body.axis)


func _send(a: Vector3,d: Vector3,small := false) -> void:
	if not sees(ev.tip,a):
		return
	var body := hatch(a,d,float(cfg.flight_s),0,small)
	if body!=null:
		_launch(body,d)


func bolt() -> void:
	_send(ev.tip+ev.aim_dir*0.22,ev.aim_dir)


func beam() -> void:
	held = 0.0


func open_beam() -> void:
	_send(jet.from+jet.dir*0.22,jet.dir)


func burst() -> void:
	for i: int in [0,-1,1]:
		var d := ev.aim_dir.rotated(UP,i*deg_to_rad(float(cfg.angle_deg)))
		pending.append({"a":ev.tip+d*0.24+flat_aim().cross(UP)*i*0.34,"d":d})
	stop = age+float(cfg.fan_s)
	_fan()


func nova() -> void:
	for i in 3:
		var d := flat_aim().rotated(UP,i*TAU/3.0)
		pending.append({"a":source.torso.global_position+d*0.63,"d":d})
	stop = age+float(cfg.fan_s)
	_fan()


func _fan() -> void:
	if age>=stop:
		pending.clear()
	while not pending.is_empty() and Bird.Slots.enough(self):
		var q: Dictionary = pending.pop_front()
		_send(q.a,q.d,true)


func _stand(foot: Vector3,offset: Vector3) -> Bird:
	if not foot.is_finite() or not sees(ev.tip,foot+offset):
		return null
	var body := hatch(foot+offset,flat_aim(),spec.duration_s,0,true)
	if body!=null:
		body.mode = "perch"
		body.ready_at = age+float(cfg.arm_s)
		body.route = {"at":foot}
	return body


func wall() -> void:
	var foot := spot_ahead()
	if not foot.is_finite():
		return
	for sign_: float in [-1.0,1.0]:
		var p := ground(foot+flat_aim().cross(UP)*float(cfg.half_m)*sign_)
		_stand(p,UP*1.41)


func raise() -> void:
	var pt := spot_ahead()
	_stand(pt,UP*1.81)


func rune() -> void:
	super()
	if not trap.is_empty() and _stand(trap.at,UP*0.213)==null:
		trap.clear()


func imbue() -> void:
	var body := hatch(_shoulder(),flat_aim(),spec.duration_s,0,true)
	if body!=null:
		body.mode = "shoulder"
		super()


func _shoulder() -> Vector3:
	return source.torso.global_position+UP*0.54+flat_aim().cross(UP)*0.47


func intercept(f: Fighter,_at: Vector3) -> void:
	for body: Bird in birds:
		if body.mode not in ["perch","shoulder"]:
			continue
		var point := EyeLine.point(f)
		if not point.is_finite():
			point = skin_at(f,body.global_position)
		if body.clear(body.global_position,point):
			_launch(body,body.global_position.direction_to(point),f.get_instance_id())
		return


func flock(dt: float) -> void:
	for fall: Dictionary in falls.duplicate():
		fall.v -= UP*9.8*dt
		var next: Vector3 = fall.at+fall.v*dt
		if age>=float(fall.end) or not sees(fall.at,next):
			falls.erase(fall)
		else:
			fall.at = next
	if not pending.is_empty():
		_fan()
	if birds.is_empty():
		trap.clear()
		coat = 0.0


func _perch(body: Bird) -> void:
	if spec.form=="rune":
		return
	for f: Fighter in others():
		if not valid(f) or hits.has(f.get_instance_id()):
			continue
		var foot: Vector3 = body.route.at
		var offset := (f.torso.global_position-foot).slide(UP)
		if spec.form=="wall":
			if absf(offset.dot(flat_aim()))>float(cfg.wall_m) or offset.length()>float(cfg.half_m)*2.01:
				continue
		else:
			if offset.length()>float(cfg.raise_m):
				continue
			# Raise stores the original release at the perch. Later
			# entrants need a fresh aim through the head's column.
			var point: Vector3 = ev.aim_fn.call() if ev.aim_fn.is_valid() else ev.lock_point
			if not point.is_finite() or flat_gap(f,point)>float(cfg.aim_m):
				continue
		var target := EyeLine.point(f)
		if not target.is_finite():
			target = skin_at(f,body.global_position)
		if body.clear(body.global_position,target):
			_launch(body,body.global_position.direction_to(target),f.get_instance_id())
			return


func _dart(body: Bird,dt: float) -> void:
	var start := body.global_position
	var open := body.fly(body.destination,float(cfg.speed_mps),dt)
	var end := body.global_position
	var closest := INF
	var choice := {}
	for f: Fighter in others():
		if not valid(f,body.prey) or hits.has(f.get_instance_id()):
			continue
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or p.severed or p.missing:
				continue
			var middle := Geometry3D.get_closest_point_to_segment(p.global_position,start,end)
			var at := p.to_global(p.to_local(middle).clamp(-p.half_ext,p.half_ext))
			if middle.distance_to(at)>float(cfg.beak_m) or not body.clear(middle,at):
				continue
			var gap := start.distance_squared_to(middle)
			if gap<closest:
				choice = {"f":f,"p":p,"at":at}
				closest = gap
	if not choice.is_empty():
		_bite(body,choice.f,choice.p,choice.at)
	elif not open or end.distance_to(body.destination)<0.015:
		body.retire("miss")


func _cut(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,first: bool,small: bool) -> HitEvent:
	if not valid(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or warded(f,d,at,"telekinesis"):
		return null
	var force := budget*(Tuning.f("combo.payload_share") if first else float(cfg.peck_k))
	if first:
		force = maxf(Tuning.f("combo.min_body_impact"),force*(0.72 if small else 1.0))
	var h := blow(f,p,at,d,force,"beasts","cut")
	if h==null:
		return null
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(clampf(spec.power,0.44,1.3))*(0.79 if first else 0.49))
	var flat := d.slide(UP).normalized()
	var dv := float(cfg.push_mps if first else cfg.peck_mps)*clampf(sqrt(spec.power),0.51,1.0)
	var look := {"kind":"plaster","colors":[VIOLET,TALON,Bird.INK],"fill":0.097,"climb_s":0.13,"burn_s":0.17,"linger_s":0.28}
	pay_off(f,flat if not flat.is_zero_approx() else flat_aim(),dv/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"beasts")
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	cue("bone_click",at)
	return h


func _bite(body: Bird,f: Fighter,p: VoxelPart,at: Vector3) -> void:
	var h := _cut(f,p,at,body.axis,true,body.small)
	if h==null:
		body.retire("repelled")
		return
	if f is Creature and trial_id>0:
		h.set_meta(&"gauge_body",true)
		Arrival.ticket(self,h,f,p)
	body.mode = "receipt"
	body.until = age+0.31
	body.route = {"h":h,"p":p,"f":f,"paid":false}
	hits[f.get_instance_id()] = true
	note("bite",p)


func _paid(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or f is Creature:
		return
	for body: Bird in birds:
		if body.mode=="receipt" and body.route.h==h and body.route.f==f and body.route.p==p:
			body.route.paid = not res.get("blocked",false) and not res.get("cocoon",false) and float(res.get("dmg",0.0))>0.0
			return


func _axis(f: Fighter) -> Vector3:
	var w := Wizardry.wizard_of(self,f)
	if w!=null:
		return Vector3(sin(w.face_yaw),0.0,cos(w.face_yaw))
	if f is Creature and f.brain!=null:
		var front: Vector3 = f.brain.gaze_axis().slide(UP).normalized()
		if not front.is_zero_approx():
			return front
	return -flat_aim()


func _mount(body: Bird) -> void:
	var q := body.route
	if not is_instance_valid(q.f) or not valid(q.f) or q.f.has_meta(RIDER) or not is_instance_valid(q.p) or q.p.missing or q.p.severed or q.p.fighter!=q.f:
		body.retire("lost")
		return
	var f: Fighter = q.f
	if f is Creature:
		var limb := _trial_section(q.h,f)
		if limb==null:
			return
		q.p = limb
		q.paid = true
	if not q.paid:
		return
	var head := EyeLine.brow(f)
	var seat := EyeLine.point(f)
	if not is_instance_valid(head) or not seat.is_finite() or seat.distance_to(body.global_position)>float(cfg.mount_m) or not body.clear(body.global_position,seat):
		body.retire("lost")
		return
	f.set_meta(RIDER,body.get_instance_id())
	body.mode = "ride"
	body.until = age+Tuning.f("combo.tk_beasts.ride_s")
	body.trail.clear()
	body.route = {"f":f,"p":head,"wing":1.0,"visor":null,"last":Vector3.INF,"wand":Vector3.INF,"next":age+float(cfg.peck_s),"n":0,"snap":-2.0}
	if not f is Creature and home.room.mine(f) and DisplayServer.get_name()!="headless":
		var shade := Shade.new()
		shade.place(self,f,1.0)
		body.route.visor = shade
	_seat(body)
	note("mounted",f.get_instance_id())


func _seat(body: Bird) -> void:
	var q := body.route
	var front := _axis(q.f)
	var side := front.cross(UP)
	var at := EyeLine.point(q.f)+UP*0.255+side*float(q.wing)*0.069
	if not body.clear(EyeLine.point(q.f),at):
		body.retire("brush")
		return
	body.global_position = at
	body.face = front
	body.heading = (front*0.38+side*float(q.wing)*0.29-UP*0.83).normalized()


func _held() -> bool:
	var c: Caster = home.room.hand(source.slot)
	if not is_instance_valid(c) or c.last_event!=ev or not is_instance_valid(c.input):
		return false
	if spec.form=="beam" and held<0.0:
		return false
	# Neither a later spell nor an auto-release can steer the rider.
	return c.input.fire_held and c.input.fire_hand>=0 and c.input.fire_hand==c.input.wand_hand()


func _aim(body: Bird,dt: float) -> void:
	var q := body.route
	if not _held() or not ev.aim_fn.is_valid():
		q.last = Vector3.INF
		return
	var target: Vector3 = ev.aim_fn.call()
	var tip := ev.caster.tip()
	if not target.is_finite() or tip.distance_to(target)<0.05:
		q.last = Vector3.INF
		return
	var way := tip.direction_to(target)
	var last: Vector3 = q.last
	q.last = target
	if not last.is_finite() or age<float(q.next) or int(q.n)>=Tuning.i("combo.tk_beasts.pecks"):
		return
	# Compare reticle positions from the same tip. Mere wand sway
	# against a stationary mark cannot turn into a command.
	if tip.distance_to(last)<0.05 or tip.direction_to(last).angle_to(way)<float(cfg.flick_rad_s)*dt:
		return
	var f: Fighter = q.f
	var head := EyeLine.point(f)
	var plane := tip+way*maxf(0.0,(head-tip).dot(way))
	if not body.clear(tip,plane) or head.distance_to(plane)>float(cfg.flick_m):
		return
	var side := _axis(f).cross(UP)
	q.wing = 1.0 if (plane-head).dot(side)>=0.0 else -1.0
	if is_instance_valid(q.visor):
		q.visor.turn(q.wing)
	var p: VoxelPart = q.p
	var w := Wizardry.wizard_of(self,f)
	if w!=null and is_instance_valid(w.held_wand()):
		var hand: VoxelPart = f.arm[w.wand_side()].fore
		if is_instance_valid(hand) and not hand.missing and not hand.severed and hand.global_position.distance_to(head)<float(cfg.hand_m) and plane.distance_to(hand.global_position)<plane.distance_to(head):
			p = hand
	var point := p.to_global(p.to_local(plane).clamp(-p.half_ext,p.half_ext))
	if not body.clear(body.global_position,point):
		return
	var d := body.global_position.direction_to(point)
	if d.is_zero_approx():
		d = -UP
	if _cut(f,p,point,d,false,body.small)!=null:
		q.n += 1
		q.next = age+float(cfg.peck_s)
		q.snap = age
		note("pecks",q.n)
		note("wing",q.wing)


func _ride(body: Bird,dt: float) -> void:
	var q := body.route
	if not is_instance_valid(q.f) or not valid(q.f) or not is_instance_valid(q.p) or q.p.severed or q.p.missing or EyeLine.brow(q.f)!=q.p or q.f.get_meta(RIDER,0)!=body.get_instance_id():
		body.retire("lost")
		return
	_seat(body)
	if body.dead:
		return
	var w := Wizardry.wizard_of(self,q.f)
	if w!=null and is_instance_valid(w.held_wand()):
		var tip := w.tip()
		var old: Vector3 = q.wand
		q.wand = tip
		if old.is_finite() and old.distance_to(tip)>dt*float(cfg.swat_mps) and Geometry3D.get_closest_point_to_segment(body.global_position,old,tip).distance_to(body.global_position)<float(cfg.swat_m):
			body.retire("swatted")
			return
	_aim(body,dt)


func _swat(piece: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or piece.ward_hit or not hit.get("first",false):
		return
	var body := hit.get("collider") as Bird
	if body==null or body not in birds or body.dead:
		return
	if piece.school in ["psychic","arcane"]:
		body.retire("scared" if piece.school=="psychic" else "broken")
		return
	if body.mode!="ride":
		return
	var q := body.route
	if is_instance_valid(q.f) and is_instance_valid(piece.caster) and (piece.caster==q.f or SpellHits.teammate(piece.caster.slot,q.f)):
		body.retire("swatted")
		return
	if is_instance_valid(q.f) and q.f.alive and q.f.get_meta(RIDER,0)==body.get_instance_id() and is_instance_valid(q.p) and q.p.fighter==q.f and not q.p.missing and not q.p.severed and is_instance_valid(HitQueue.current):
		var d: Vector3 = hit.get("dir",piece.vel.normalized())
		if d.is_zero_approx():
			d = -UP
		var direct := HitEvent.new()
		direct.school = piece.school
		direct.caster_id = piece.caster.slot if is_instance_valid(piece.caster) else -1
		direct.kind = piece.kind
		direct.point = q.p.global_position
		direct.normal = -d
		direct.velocity = d*maxf(0.1,float(hit.get("speed",piece.vel.length())))
		direct.mass_kg = piece.mass_kg*float(cfg.transfer_k)
		direct.can_sever = false
		direct.set_meta(&"bone_safe",true)
		HitQueue.current.push(direct,q.f,q.p,direct.momentum(),direct.point,piece.cast,d)
		note("beneath",q.p)
	body.retire("swatted")


func unload(body: Bird) -> void:
	if body.mode!="ride":
		return
	var q := body.route
	if not retired and body.is_inside_tree():
		falls.append({"at":body.global_position,"v":body.face*1.21+UP*0.74,"d":body.face,"end":age+0.72})
	if is_instance_valid(q.f) and q.f.get_meta(RIDER,0)==body.get_instance_id():
		q.f.remove_meta(RIDER)
	if is_instance_valid(q.visor):
		q.visor.hide()
		q.visor.queue_free()


func hides_trace(viewer: Wizard,author: Wizard) -> bool:
	if retired or not is_instance_valid(viewer) or not is_instance_valid(author) or viewer==author:
		return false
	for body: Bird in birds:
		if body.mode!="ride" or body.route.f!=viewer.f or not is_instance_valid(viewer.f):
			continue
		var axis := _axis(viewer.f)
		var d := EyeLine.point(viewer.f).direction_to(author.tip()).slide(UP).normalized()
		return d.dot(axis)>0.0 and d.dot(axis.cross(UP))*float(body.route.wing)>0.41
	return false


func arcane(at: Vector3,r: float) -> void:
	for body: Bird in birds.duplicate():
		if body.global_position.distance_to(at)<=r+0.24 and body.clear(body.global_position,at):
			body.retire("broken")


func advance(body: Bird,dt: float) -> void:
	match body.mode:
		"perch": _perch(body)
		"dart": _dart(body,dt)
		"receipt": _mount(body)
		"ride": _ride(body,dt)
		"shoulder":
			if coat<=0.0 or not body.fly(_shoulder(),float(cfg.speed_mps),dt):
				body.retire("unworn")


func busy() -> bool:
	return not pending.is_empty() or not falls.is_empty() or super()


func retire() -> void:
	pending.clear()
	falls.clear()
	super()


func paint(out: Array) -> void:
	if held>=0.0 and not jet.is_empty():
		Line.line(out,jet.from,jet.to,0.096,VIOLET,1.12)
		Line.line(out,jet.from+UP*0.053,jet.to+UP*0.053,0.046,TALON,0.87)
	var t := 0.0 if quiet else age
	for fall: Dictionary in falls:
		Fold.draw(out,fall.at,fall.d,(fall.v as Vector3).normalized(),t,false,0.61)
	for body: Bird in birds:
		if not is_instance_valid(body) or body.dead:
			continue
		var at := body.global_position
		var side := body.face.cross(UP)
		var ride := body.mode=="ride"
		var k := 0.76 if ride or body.small else 1.0
		Fold.draw(out,at,body.face,body.heading,t,ride or body.mode=="dart",k)
		var wrist := at+UP*(0.176*k)
		Line.line(out,wrist+UP*0.059,wrist-body.face*0.19,0.091*k,VIOLET,0.86)
		for i in range(-2,3):
			var a := wrist+side*i*0.041*k
			Line.line(out,a,a+body.face*0.104*k-UP*0.095*k,0.044*k,VIOLET,1.16)
		if ride:
			var tip := at+side*float(body.route.wing)*0.122-UP*0.291+body.face*0.18
			for j in 6:
				var edge := tip+side*float(body.route.wing)*(0.029*j)+UP*0.021*j
				Line.line(out,at+side*float(body.route.wing)*0.33,edge,0.055,VIOLET if j%3==0 else Bird.INK,0.42)
			if age-float(body.route.snap)<0.13:
				Line.line(out,at+body.heading*0.11,tip,0.071,TALON,1.13)
		if body.mode=="perch":
			var base: Vector3 = body.route.at
			Line.line(out,base,at,0.102,Bird.INK,0.35)
			for s: float in [-1.0,1.0]:
				Line.line(out,at-UP*0.14,at+side*s*0.34-UP*0.14,0.064,VIOLET,0.72)
	if not trap.is_empty():
		for i in 5:
			var d := flat_aim().rotated(UP,i*TAU/5.0)
			Line.quill(out,trap.at+d*0.36+UP*0.063,d.cross(UP),d,0.71)
