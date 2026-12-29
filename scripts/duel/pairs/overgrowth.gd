extends "res://scripts/duel/pairs/hand_puppet.gd"
## The short-lived walker uses a single control claim. On collapse
## an existing knot keeps its remaining time. No grip is renewed.
const Walker := preload("res://scripts/duel/pairs/rib_walker.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const VINE := Color("5ca940")
const BUD := Color("acd756")
var walker: Walker
var knots := []
var tried := {}
var reached := {}
var end_at := 0.0
var single_id := 0
var leaves := true
var gathered := false
var swing_at := 0.0
var target: Fighter


func start() -> void:
	court.solid.contacted.connect(_chipped)
	super()


func release_look() -> Dictionary:
	return {"chunks":[VINE,BUD,Rib.Hands.BONE],"sparks":[VINE],"light":VINE,"n":11}


func busy() -> bool:
	return super() or is_instance_valid(walker) or not knots.is_empty()


func _lance(t: float,_speed: float) -> Array:
	var out := []
	Rib.bone(out,Vector3.FORWARD*0.41,Vector3.BACK*0.64,0.112)
	for i in 18:
		var phi := i*0.69+(0.0 if _quiet else 2.4*t)
		var pt := Vector3.BACK*(i*0.055-0.29)+Vector3.UP.rotated(Vector3.BACK,phi)*0.112
		out.append(VoxelShape.cube(pt,0.093,BUD if i%4==1 else VINE,0.069))
	return out


func _search(at: Vector3,reach: float,single := 0) -> bool:
	if retired or gathered or not leaves or not is_instance_valid(source) or not source.alive or not Slots.enough(self) or Rib.Hands.buried(self,at):
		return false
	var stock := Rib.Hands.nearest(self,at,reach,true)
	if stock.is_empty() or Rib.Hands.buried(self,stock.at):
		return false
	if is_instance_valid(stock.part) and (stock.part.has_meta(&"carried_bone") or not court.is_ancestor_of(stock.part)):
		return false
	var body := Walker.new()
	for d: Vector3 in [Vector3.ZERO,flat_aim().cross(UP)*0.64,-flat_aim().cross(UP)*0.64,-flat_aim()*0.78]:
		var foot := ground(stock.at+d+UP*0.14)
		if not body.can_stand(self,foot) or Rib.Hands.buried(self,foot) or not sees(stock.at+UP*0.15,foot+UP*0.51):
			continue
		if not Rib.Hands.spend(stock):
			break
		walker = body
		gathered = true
		single_id = single
		end_at = age+float(cfg.life_s)*Tuning.f("combo.overgrowth.life_mult")
		walker.wake(self,foot,flat_aim(),stock.at,Tuning.f("necromancy.skeleton_J"))
		if duel==null:
			home.room.d.projectiles.register_summon(walker)
		note("overgrown",walker.get_instance_id())
		cue("bone_click",foot)
		return true
	body.free()
	return false


func _living(f: Fighter,at: Vector3) -> void:
	if spec.form=="imbue":
		_grip(f,false)
		return
	if not is_instance_valid(walker) and not _search(at,float(cfg.flesh_m)):
		_grip(f,false)


func _grip(f: Fighter,by_hand: bool) -> void:
	var id := f.get_instance_id()
	if tried.has(id) or not leaves or not home.can_hit(f) or DuelDodge.passing(f) or blocked.has(id) or Tuning.i("combo.summon_control_hits")<1:
		return
	if f is Creature and (f.boss or f.reactor().guarded()):
		return
	var shin := leg(f)
	if not is_instance_valid(shin) or shin.severed or shin.missing:
		return
	var foot := ground(shin.global_position,0.87)
	if not foot.is_finite() or not sees(shin.global_position,foot+UP*0.073):
		return
	tried[id] = true
	var duration := float(cfg.leg_s)
	if by_hand:
		duration = minf(duration+0.38,maxf(0.0,end_at-age)+Tuning.f("combo.overgrowth.knot_s"))
	duration *= float(home.room.dazes(f))
	var g := hold(f,foot,duration,{"limbs":[shin],"colors":[VINE,BUD,Rib.Hands.IVORY],"turns":2.38,"width_m":0.058})
	if g!=null:
		knots.append({"g":g,"body":f,"at":foot,"p":shin,"linked":by_hand})
		note("rooted",id)
		cue("root_burst",foot)


func dismiss(body: Walker) -> void:
	if body!=walker:
		return
	walker = null
	target = null
	if retired:
		return
	for q: Dictionary in knots:
		if q.linked and is_instance_valid(q.g) and not q.g.done:
			q.g.left = minf(q.g.left,Tuning.f("combo.overgrowth.knot_s"))
			q.linked = false
			note("knot",q.at)
	splash(body.global_position+UP*0.67,UP,13,1.72,0.087,[VINE,BUD,Rib.Hands.IVORY])
	note("collapsed",body.global_position)


func _chipped(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if not is_instance_valid(walker) or hit.get("collider")!=walker or not hit.get("first",false) or p.ward_hit:
		return
	walker.hp -= maxf(float(hit.get("J",0.0)),p.mass_kg*float(hit.get("speed",0.0)))
	if p.school=="fire":
		leaves = false
	if p.school=="life" or walker.hp<=0.0:
		walker.retire()


func _foe() -> Fighter:
	var closest: Fighter
	var nearest := 7.3
	for f: Fighter in others():
		var id := f.get_instance_id()
		if not f.alive or blocked.has(id) or DuelDodge.passing(f) or reached.has(id) or (single_id!=0 and id!=single_id):
			continue
		if f is Creature:
			if int(f.memory.get("summoner",-1))==source.slot:
				continue
		elif friend(f):
			continue
		var gap := flat_gap(f,walker.global_position)
		if gap<nearest and walker.clear_to(f.torso.global_position):
			closest = f
			nearest = gap
	return closest


func _swing(f: Fighter) -> void:
	var p := leg(f)
	if not is_instance_valid(p) or p.severed or p.missing or not walker.clear_to(p.global_position) or walker.gap(p.global_position)>1.04:
		return
	var id := f.get_instance_id()
	reached[id] = true
	if warded(f,walker.face,p.global_position,"necromancy"):
		return
	var h := blow(f,p,p.global_position,walker.face,budget*float(cfg.bite_k),"necromancy")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,0.033)
	pay_off(f,walker.face,1.18,Rib.print_of(),"necromancy")
	_grip(f,true)
	note("swing",id)


func work(dt: float) -> void:
	super(dt)
	for q: Dictionary in knots.duplicate():
		if not is_instance_valid(q.g) or q.g.done:
			knots.erase(q)
		elif not is_instance_valid(q.p) or q.p.missing or q.p.severed:
			q.g.release("gone")
			knots.erase(q)
	if retired or not is_instance_valid(walker):
		return
	if age>=end_at or not is_instance_valid(source) or not source.alive or Rib.Hands.buried(self,walker.global_position):
		walker.retire()
		return
	if not walker.step(dt):
		return
	if not is_instance_valid(target) or not target.alive or not home.can_hit(target) or DuelDodge.passing(target):
		target = _foe()
		swing_at = 0.0
	if not is_instance_valid(target):
		return
	var d := (target.torso.global_position-walker.global_position).slide(UP)
	if not d.is_zero_approx():
		walker.face = d.normalized()
	if flat_gap(target,walker.global_position)<1.04:
		if swing_at<=0.0:
			swing_at = age+0.19
		walker.fist = clampf(1.0-(swing_at-age)/0.19,0.0,1.0)
		if age>=swing_at:
			_swing(target)
			target = null
			walker.fist = 0.0
			swing_at = 0.0
		return
	swing_at = 0.0
	var ahead := walker.global_position+walker.face*0.33
	if walker.floor_at(ahead).is_finite():
		walker.move_and_collide(walker.face*dt*float(cfg.step_mps))
		walker.stride += dt*6.1


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="life" and not retired:
		if is_instance_valid(walker) and walker.gap(at)<=r:
			walker.retire()
			note("dust",at)
		super(school,at,r,energy,from)


func _prune(a: Vector3,b: Vector3,r: float) -> void:
	for q: Dictionary in knots.duplicate():
		var pt: Vector3 = q.at+UP*0.28
		if is_instance_valid(q.g) and Geometry3D.get_closest_point_to_segment(pt,a,b).distance_to(pt)<=r+0.41:
			q.g.release("pruned")
			knots.erase(q)
			note("pruned",pt)
	if is_instance_valid(walker):
		var tip := Geometry3D.get_closest_point_to_segment(walker.global_position+UP,a,b)
		if walker.gap(tip)<=r:
			leaves = false
			note("bare_bone",tip)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and Geometry3D.get_closest_point_to_segment(p.pos,a,b).distance_to(p.pos)<=r+p.radius:
			leaves = false
			note("bare_bone",p.pos)
	for q: Dictionary in mounts:
		if q.alive and Geometry3D.get_closest_point_to_segment(q.at,a,b).distance_to(q.at)<=r+0.66:
			q.alive = false
			posts.erase(q.foot)
			if q.kind=="raise":
				rise = Vector3.INF
			if q.kind=="coat":
				coat = 0.0
			note("pruned",q.foot)
	if not trap.is_empty() and Geometry3D.get_closest_point_to_segment(trap.at,a,b).distance_to(trap.at)<=r+0.21:
		note("pruned",trap.at)
		trap.clear()


func flame(at: Vector3,r: float) -> void:
	_prune(at,at,r)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	_prune(a,b,r)


func _release_wood() -> void:
	for q: Dictionary in knots:
		if is_instance_valid(q.g) and not q.g.done:
			q.g.release("retired")
	knots.clear()
	if is_instance_valid(walker):
		walker.pair = null
		walker.retire()
		walker = null


func retire() -> void:
	_release_wood()
	super()


func _exit_tree() -> void:
	_release_wood()
	super()


func _braid(out: Array,base: Vector3,top: Vector3,r: float,fill: float) -> void:
	var axis := base.direction_to(top)
	if axis.is_zero_approx():
		return
	var side := flat_aim().cross(UP)
	for i in 23:
		var u := i/22.0
		var p := base.lerp(top,u)+side.rotated(axis,u*PI*4.1)*r
		out.append(VoxelShape.cube(p,0.074+fill*0.106,BUD if i%4==1 else VINE,0.037))


func paint(out: Array) -> void:
	if is_instance_valid(walker):
		var wrists := Rib.body(out,walker,0.0 if _quiet else age,Rib.Role.THORNS)
		var base := walker.global_position
		var k := clampf(1.0-(end_at-age)/(float(cfg.life_s)*Tuning.f("combo.overgrowth.life_mult")),0.0,1.0)
		if leaves:
			_braid(out,base,base+UP*1.58*walker.growth,0.213,k)
			for wrist: Vector3 in wrists:
				_braid(out,base+UP*walker.growth,wrist,0.057,k*0.41)
	for q: Dictionary in mounts:
		if q.alive:
			var foot: Vector3 = q.foot
			if q.kind=="coat":
				foot = q.at-UP*0.32
			var height := 1.38 if q.kind in ["wall","raise"] else 0.61
			for s: float in [-1.0,1.0]:
				var across := flat_aim().cross(UP)*s*height*0.29
				var tip := foot+UP*height+across
				Rib.bone(out,foot-across,tip,0.092)
				_braid(out,foot-across,tip,0.095,0.39)
	if not trap.is_empty():
		_braid(out,trap.at,trap.at+UP*0.21,0.27,0.17)
	if not ray.is_empty():
		Night.LINE.line(out,ray.from,ray.to,0.071,VINE,0.08)
