extends "res://scripts/duel/pairs/pair_forms.gd"
## A charged bite marks only the struck part. A later sever, from
## any source, can spend that exact limb if the summon cap allows.
const DeathmarkRunner := preload("res://scripts/duel/pairs/night_runner.gd")
const Paws := preload("res://scripts/duel/pairs/night_paws.gd")
const Limb := preload("res://scripts/duel/pairs/deathmark_limb.gd")
const Line := preload("res://scripts/duel/pairs/wing_etch.gd")
const GREEN := Color("7bff91")
const IVORY := Color("eed9ac")
const CREASE := Color("305243")
var pets := []
var posts := []
var wake := Vector3.INF
var reply := {}
var quiet := false
var receipts := []
var marks := []
var crawling := []
var teeth := []
var spent := {}
var born := false
var jet := {}


const Arrival := preload("res://scripts/duel/pairs/forge_contact.gd")


func eligible(f: Fighter) -> bool:
	if retired or not is_instance_valid(source) or not source.alive or not is_instance_valid(f) or not f.alive or f.untouchable:
		return false
	return Arrival.other_side(self,f) and home.can_hit(f) and not DuelDodge.passing(f) and not blocked.has(f.get_instance_id())


func start() -> void:
	lasting = true
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	court.hits.landed.connect(_landed)
	super()


func release_look() -> Dictionary:
	return {"chunks":[IVORY,CREASE],"sparks":[GREEN],"light":GREEN,"n":11}


func concealed(_at: Vector3) -> bool:
	return false


func quarry(_pet: Node,f: Fighter) -> bool:
	if not is_instance_valid(f) or f==source or not f.alive or not home.can_hit(f) or DuelDodge.passing(f) or blocked.has(f.get_instance_id()) or spent.has(f.get_instance_id()) or left_for(f)<0.1:
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=source.slot
	return not friend(f)


func _run(at: Vector3,way: Vector3,prey := 0,heel := false) -> bool:
	if born or not at.is_finite():
		return false
	var foot := ground(at+UP*0.12)
	if not foot.is_finite():
		return false
	var life := Tuning.f("combo.beasts.bite_time") if spec.form=="bolt" else float(cfg.pet_s)
	if spec.form=="raise":
		life = INF
	var d := way.slide(UP).normalized()
	var pet := DeathmarkRunner.make(self,foot,flat_aim() if d.is_zero_approx() else d,false,prey,heel,false,life)
	born = is_instance_valid(pet)
	return born


func bolt() -> void:
	_run(ev.tip+flat_aim()*0.28,flat_aim())


func burst() -> void:
	var at := feet_point()
	var d := flat_aim()
	var best := float(cfg.fan_m)
	var prey := 0
	for f: Fighter in others():
		if not quarry(null,f):
			continue
		var delta := (skin_at(f,at)-at).slide(UP)
		if delta.length()<best and delta.normalized().dot(flat_aim())>cos(deg_to_rad(float(cfg.fan_deg))) and sees(at+UP*0.44,skin_at(f,at)):
			prey = f.get_instance_id()
			best = delta.length()
			d = delta.normalized()
	if prey!=0:
		_run(at+d*0.71,d,prey)


func nova() -> void:
	_run(feet_point()+flat_aim()*0.61,flat_aim())


func wall() -> void:
	posts = row(int(cfg.wall_n),2.26)


func raise() -> void:
	wake = spot_ahead()


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at,float(cfg.rune_m))


func imbue() -> void:
	if _run(feet_point()-flat_aim()*0.62,flat_aim(),0,true):
		set_coat(_shed)
		for pet: DeathmarkRunner in pets:
			pet.until = coat+1.41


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
			for pet: DeathmarkRunner in pets:
				pet.waiting = false
				pet.prey = f.get_instance_id()
				pet.ready_at = age
			break
	reply.clear()


func _grabbing_hand(f: Fighter,pet: DeathmarkRunner) -> VoxelPart:
	var hand: VoxelPart
	var limit := 1.89
	for key: String in ["handR","handL","forearmL","forearmR"]:
		var p: VoxelPart = f.by_name.get(key)
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var gap := pet.global_position.distance_to(p.global_position)
		if gap<limit and pet.clear_line(pet.global_position+UP*0.33,p.global_position):
			hand = p
			limit = gap
	return hand


func bite(body: Node,f: Fighter,p: VoxelPart,at: Vector3) -> void:
	if retired or not quarry(body,f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return
	var start: Vector3 = body.global_position+UP*0.33
	if spec.form=="imbue" and not f is Creature:
		var hand := _grabbing_hand(f,body)
		if hand!=null:
			p = hand
			at = p.global_position
	var d := start.direction_to(at)
	if d.is_zero_approx():
		d = body.face
	if warded(f,d,at,"beasts"):
		if spec.form!="nova":
			body.retire("repelled")
		return
	var momentum := float(cfg.beast_kg)*float(cfg.step_mps)
	var amount := minf(budget*float(cfg.bite_k),momentum*0.22)
	var h := blow(f,p,at,d,amount*(0.62 if p==f.head else 1.0),"beasts","cut")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(float(cfg.edge_k)*clampf(spec.power,0.44,1.47)))
	var id := f.get_instance_id()
	spent[id] = true
	var look := {"kind":"plaster","colors":[CREASE,IVORY,GREEN],"fill":0.1,"emit":0.29,"climb_s":0.093,"burn_s":0.18,"linger_s":0.37}
	var flat := d.slide(UP).normalized()
	var dv := minf(float(cfg.shove_mps),momentum*0.014)
	pay_off(f,flat if not flat.is_zero_approx() else body.face,dv/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"beasts")
	note("pressure",id)
	note("bite",p)
	if spec.form=="imbue":
		note("returned",id)
	if f is Creature and trial_id>0:
		h.set_meta(&"gauge_body",true)
		Arrival.ticket(self,h,f,p)
	receipts.append({"f":f,"p":p,"h":h,"local":p.to_local(h.point),"axis":p.global_basis.inverse()*d,"paid":false,"end":age+float(cfg.receipt_s)})
	teeth.append({"a":start,"b":h.point,"born":age})
	body.snap = age
	body.ready_at = age+float(cfg.rest_s)
	cue("bone_click",at)
	if spec.form not in ["raise","nova"]:
		body.retire("vanished")


func _landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or f is Creature:
		return
	for q: Dictionary in receipts:
		if q.h==h and q.p==p and q.f==f:
			q.paid = not res.get("blocked",false) and not res.get("cocoon",false) and float(res.get("dmg",0.0))>0.0
			if not q.paid:
				receipts.erase(q)
			return


func _valid(q: Dictionary) -> bool:
	return age<q.end and is_instance_valid(q.f) and is_instance_valid(q.p) and q.p.fighter==q.f and not q.p.missing and court.is_ancestor_of(q.p)


func _ripen() -> void:
	for q: Dictionary in receipts.duplicate():
		if not _valid(q):
			receipts.erase(q)
			continue
		if q.f is Creature:
			var stamp: Dictionary = q.h.get_meta(&"forge_arrival",{})
			if stamp.get("target")!=q.f.get_instance_id() or stamp.get("trial")!=trial_id or int(stamp.get("status",-1))<0:
				receipts.erase(q)
				continue
			if stamp.status==0:
				continue
			var limb := stamp.get("receiver") as VoxelPart
			if not eligible(q.f) or not is_instance_valid(limb) or limb.fighter!=q.f or limb.missing or limb.severed:
				receipts.erase(q)
				continue
			q.local = limb.to_local(q.h.point)
			q.axis = limb.global_basis.inverse() * (q.p.global_basis * q.axis)
			q.p = limb
			q.paid = true
		if not q.paid:
			continue
		receipts.erase(q)
		q.end = age+Tuning.f("combo.deathmark.s")
		marks.append(q)
		note("marked",q.p)
	for q: Dictionary in marks.duplicate():
		if not _valid(q):
			marks.erase(q)
			continue
		var p: VoxelPart = q.p
		if not p.severed:
			continue
		if p.spots.any(func(s):return s.kind=="fire" and s.t>0.0) or p.has_meta(&"ossuary_spent") or Limb.Hands.buried(self,p.global_position):
			marks.erase(q)
			note("lost",p)
			continue
		if not Limb.enough(self):
			if not q.get("waiting",false):
				q["waiting"] = true
				note("waiting",p)
			continue
		if not Limb.cold(p):
			continue
		var claw := Limb.new()
		claw.victim = q.f
		if claw.wake(self,p):
			marks.erase(q)
			crawling.append(claw)
			note("risen",p)
		else:
			claw.free()


func grasp(body: Limb,f: Fighter,foot: VoxelPart) -> Grip:
	var span := float(cfg.grasp_s)*clampf(home.room.dazes(f),0.0,1.0)
	if retired or (f is Creature and f.boss) or span<0.09 or Tuning.i("combo.zone_control_hits")<1:
		return null
	var anchor := foot.global_position
	var chain := hold(f,anchor,span,{"colors":[GREEN,IVORY],"limbs":[foot],"slow":0.29,"turns":1.54,"width_m":0.046})
	if is_instance_valid(chain):
		note("ankle",foot)
		cue("bone_click",body.part.global_position)
	return chain


func _nova(body: DeathmarkRunner) -> void:
	var origin := source.torso.global_position
	for f: Fighter in others():
		if not quarry(body,f):
			continue
		var p := brushes(f,origin,float(cfg.nova_m))
		if not is_instance_valid(p) or not body.clear_line(origin,p.global_position) or not body.clear_line(body.global_position+UP*0.33,p.global_position):
			continue
		bite(body,f,p,p.global_position)
	body.retire("vanished")


func _open() -> void:
	if born or age<float(cfg.arm_s):
		return
	if wake.is_finite():
		if _run(wake,flat_aim()):
			wake = Vector3.INF
	elif not posts.is_empty():
		for foot: Vector3 in posts:
			for f: Fighter in others():
				if not quarry(null,f) or flat_gap(f,foot)>float(cfg.wall_hit_m) or not sees(foot+UP*0.29,skin_at(f,foot)):
					continue
				if _run(foot-flat_aim()*0.74,flat_aim(),f.get_instance_id()):
					posts.clear()
					return
	elif not trap.is_empty():
		var f := sprung(true)
		if is_instance_valid(f) and quarry(null,f):
			var at: Vector3 = trap.at
			if _run(at-flat_aim()*0.78,flat_aim(),f.get_instance_id()):
				trap.clear()


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not home.live():
		retire()
		return
	if held>=0.0:
		jet = stream(dt)
		if not jet.is_empty() and not born:
			_run(jet.from+jet.dir*0.27,jet.dir)
	_answer()
	if age>=spec.duration_s:
		posts.clear()
		wake = Vector3.INF
	_open()
	for body: DeathmarkRunner in pets.duplicate():
		if not is_instance_valid(body):
			pets.erase(body)
		elif body.waiting and coat<=0.0:
			body.retire("unworn")
		elif spec.form=="nova":
			if age>=body.ready_at:
				_nova(body)
		else:
			body.advance(dt)
	_ripen()
	for limb: Limb in crawling.duplicate():
		if not is_instance_valid(limb):
			crawling.erase(limb)
			continue
		limb.step(dt)
		if limb.done:
			crawling.erase(limb)
	teeth = teeth.filter(func(row):return age-float(row.born)<0.23)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired:
		return
	if school=="psychic":
		Paws.contact(self,school,at,at,r)
		if spec.form=="imbue" and pets.is_empty():
			coat = 0.0
	if school not in ["life","fire"]:
		return
	for queue: Array in [receipts,marks]:
		for q: Dictionary in queue.duplicate():
			if not _valid(q) or ((school=="life" or q.p.severed) and q.p.global_position.distance_to(at)<=r+q.p.half_ext.length()):
				queue.erase(q)
				note("cleansed")
	for limb: Limb in crawling.duplicate():
		if not is_instance_valid(limb):
			crawling.erase(limb)
		elif not is_instance_valid(limb.part) or limb.part.global_position.distance_to(at)<=r+0.21 or (is_instance_valid(limb.line) and limb.line.anchor.distance_to(at)<=r):
			limb.retire()
			crawling.erase(limb)
			note("still")


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(at,trap.at,trap.r):
		return trap.at
	for a: Vector3 in posts:
		if near_flat(at,a,cfg.wall_hit_m):
			return a
	return Vector3.INF


func busy() -> bool:
	return not pets.is_empty() or not posts.is_empty() or wake.is_finite() or not reply.is_empty() or not receipts.is_empty() or not marks.is_empty() or not crawling.is_empty() or not teeth.is_empty()


func retire() -> void:
	if retired:
		return
	super()
	held = -1.0
	coat = 0.0
	trap.clear()
	posts.clear()
	reply.clear()
	marks.clear()
	receipts.clear()
	teeth.clear()
	wake = Vector3.INF
	for body: DeathmarkRunner in pets.duplicate():
		if is_instance_valid(body):
			body.retire()
	for limb: Limb in crawling:
		if is_instance_valid(limb):
			limb.retire()
	crawling.clear()


func _exit_tree() -> void:
	retire()
	super()


func _jaw(out: Array,point: Vector3,d: Vector3,x: Vector3,up: Vector3,k: float,open: float) -> void:
	for sign_: float in [-1.0,1.0]:
		for j in range(-4,5):
			var arch := 1.0-0.047*j*j
			var root := point+(x*j*0.041+up*sign_*arch*(0.086+open*0.11))*k
			var fang := root+(d*0.044-up*sign_*(0.037+0.041*int(abs(j)==3)))*k
			out.append(VoxelShape.cube(root,0.061*k,IVORY,0.14))
			Line.line(out,root,fang,0.041*k,GREEN,1.28)


func paint(out: Array) -> void:
	if not jet.is_empty() and held>=0.0:
		Line.line(out,jet.from,jet.to,0.094,GREEN,0.96)
		Line.line(out,jet.from+UP*0.059,jet.to+UP*0.059,0.048,IVORY,0.73)
	var t := 0.0 if quiet else age
	for body: DeathmarkRunner in pets:
		if not is_instance_valid(body) or body.dead:
			continue
		var at := body.global_position
		var d: Vector3 = body.face
		var side := d.cross(UP)
		var stride: float = 0.0 if quiet else body.stride
		var gape := 0.39+0.36*sin(8.4*t)
		Paws._fold(out,at,d,stride,gape)
		var chin := at+UP*0.31+d*0.47
		_jaw(out,chin,d,side,UP,1.13,gape)
		for sign_: float in [-1.0,1.0]:
			var ear := chin+side*sign_*0.162+UP*0.152
			Line.line(out,ear,ear-d*0.27+UP*0.31+side*sign_*0.151,0.104,CREASE,0.12)
			out.append(VoxelShape.cube(ear,0.078,GREEN,1.1))
			for i in 5:
				var root := at+UP*0.39-d*(0.03+0.077*i)
				Line.line(out,root,root+side*sign_*(0.23-0.02*i)-UP*0.18,0.048,IVORY,0.13)
	for q: Dictionary in marks:
		if not _valid(q):
			continue
		var p: VoxelPart = q.p
		var axis := (p.global_basis*(q.axis as Vector3)).normalized()
		var side := axis.cross(UP).normalized()
		if side.is_zero_approx():
			side = Vector3.RIGHT
		_jaw(out,p.to_global(q.local)-axis*0.053,axis,side,side.cross(axis),0.69,0.21+0.16*sin(t*7.7))
	for limb: Limb in crawling:
		if is_instance_valid(limb):
			limb.paint(out)
	for tooth: Dictionary in teeth:
		var u := clampf((age-float(tooth.born))/0.23,0.0,1.0)
		Line.line(out,tooth.a.lerp(tooth.b,u),tooth.b,0.083-0.047*u,GREEN,0.69)
	var face := flat_aim()
	var across := face.cross(UP)
	for foot: Vector3 in posts:
		for s: float in [-1.0,1.0]:
			Line.line(out,foot+across*0.37*s,foot+UP*1.52,0.12,CREASE,0.14)
		_jaw(out,foot+UP*1.07,face,across,UP,1.92,0.41)
	if not trap.is_empty():
		_jaw(out,trap.at+UP*0.08,UP,across,face,2.82,0.78)
	if wake.is_finite():
		_jaw(out,wake+UP*0.27,face,across,UP,1.49,0.64)
