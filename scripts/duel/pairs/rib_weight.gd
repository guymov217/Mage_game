extends "res://scripts/duel/pairs/sky_cast.gd"
## Shared bones. A fan, line or crown spends at most one summon slot.
## The physical ribs of a fence never spend a creature slot.
const Guard := preload("res://scripts/duel/pairs/marrow_guard.gd")
const Rib := preload("res://scripts/duel/pairs/rib_walker_art.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const INK := Color("291543")
const IRIS := Color("b780ff")
const JADE := Color("80ffad")
var runner: Guard
var frame_used := false
var runner_hp := 0.0
var runner_side := 0
var quiet := false
var rails := {}
var next_claw := INF


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	court.solid.contacted.connect(_chipped)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Rib.Hands.IVORY,Rib.Hands.BONE,INK],"sparks":[JADE if sky else IRIS],"light":JADE if sky else IRIS,"n":12}


func busy() -> bool:
	return is_instance_valid(runner) or super()


func _denied(at: Vector3) -> bool:
	return Rib.Hands.buried(self,at)


func _rise(q: Dictionary, stock: Dictionary) -> bool:
	if retired or frame_used or not is_instance_valid(source) or not source.alive or _denied(q.at):
		return false
	if not Slots.enough(self):
		note("full")
		return false
	var origin := Rib.Hands.position(stock)
	if not origin.is_finite() or _denied(origin):
		return false
	var g := Guard.new()
	var axis: Vector3 = q.axis
	var side := axis.cross(UP)
	var pt := Vector3.INF
	for offset: Vector3 in [Vector3.ZERO,-axis*0.91,side*0.92,-side*0.92,axis*0.97,side*1.37,-side*1.37]:
		var foot := ground(q.at+offset+UP*0.13)
		if g.can_stand(self,foot) and absf(foot.y-q.at.y)<0.21 and not _denied(foot) and sees(origin+UP*0.06,foot+UP*0.61) and sees(q.at+UP*0.17,foot+UP*0.63):
			pt = foot
			break
	if not pt.is_finite() or not Rib.Hands.spend(stock):
		g.free()
		return false
	frame_used = true
	runner = g
	runner_side = int(q.single)
	runner_hp = Tuning.f("necromancy.skeleton_J")*(Tuning.f("combo.payload_share") if sky else 1.0)
	g.wake(self,pt,axis,origin,runner_hp)
	if duel==null:
		home.room.d.projectiles.register_summon(g)
	home.scar.mark(pt,0.41,"soil")
	cue("bone_click",pt)
	note("risen",g.get_instance_id())
	return true


func _fence(q: Dictionary) -> void:
	if retired or _denied(q.at):
		return
	var axis: Vector3 = q.axis
	var box := BoxShape3D.new()
	box.size = Vector3(0.86,1.32,0.21)
	var xf := Transform3D(Basis.looking_at(axis,UP),q.at+UP*0.69)
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.collision_mask = MASK | VoxelPart.LAYER_BODY
	probe.shape = box
	probe.transform = xf
	if not get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty():
		note("fence_blocked",q.at)
		return
	var b := StaticBody3D.new()
	b.collision_layer = VoxelPart.LAYER_WORLD
	var shape := CollisionShape3D.new()
	shape.shape = box
	b.add_child(shape)
	add_child(b)
	b.global_transform = xf
	q["rail"] = b
	q["hp"] = float(cfg.fence_J)
	rails[b] = q
	note("fenced",q.at)


func closed(q: Dictionary) -> void:
	if is_instance_valid(q.get("rail")):
		var rail: StaticBody3D = q.rail
		rails.erase(rail)
		rail.collision_layer = 0
		rail.queue_free()
		q.erase("rail")


func _chipped(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or p.ward_hit or not hit.get("first",false) or p in thrown:
		return
	# A paid fragment can bounce after its own frame has appeared.
	# Its first floor contact cannot damage those same ribs.
	if p.has_meta(&"unique_pair") and p.get_meta(&"unique_pair")==self:
		return
	var col: Object = hit.get("collider")
	var energy := maxf(float(hit.get("J",0.0)),p.mass_kg*float(hit.get("speed",0.0)))
	if is_instance_valid(runner) and col==runner:
		var y: float = (hit.at.y-runner.global_position.y)/maxf(0.03,runner.growth)
		if not sky and p.kind=="blunt" and y>=0.77 and y<=1.31 and energy>0.05:
			note("cracked",hit.at)
			runner.retire()
			return
		runner.hp -= energy
		if p.school=="life" or runner.hp<=0.0:
			runner.retire()
	elif is_instance_valid(col) and rails.has(col):
		var q: Dictionary = rails[col]
		q.hp -= energy
		if p.school=="life" or float(q.hp)<=0.0:
			finish(q)


func dismiss(g: Guard) -> void:
	if g!=runner:
		return
	if is_instance_valid(g.chain) and not g.chain.done:
		g.chain.release("dust")
	runner = null
	if retired:
		return
	cue("bone_crack",g.global_position)
	splash(g.global_position+UP,UP,15,2.65,0.073,Rib.BONE)
	note("collapsed",g.global_position)


func _nearest_body(a: Vector3,single: int,r: float,g: Guard=null) -> Fighter:
	var best: Fighter
	for f: Fighter in others():
		if not eligible(f,single) or not f.alive:
			continue
		var gap := flat_gap(f,a)
		if gap>r:
			continue
		var skin := skin_at(f,a+UP)
		var visible_path := g.clear_to(skin) if g!=null else sees(a+UP*0.17,skin)
		if visible_path:
			r = gap
			best = f
	return best


func _claw(g: Guard,dt: float) -> void:
	if g.used_hand or (is_instance_valid(g.chain) and not g.chain.done):
		return
	var f := _nearest_body(g.global_position,runner_side,float(cfg.seek_m),g)
	if f==null:
		next_claw = INF
		g.fist = 0.0
		return
	var chest := g.global_position+UP*1.09
	var p := brushes(f,chest,float(cfg.seek_m)) if f is Creature else f.torso
	if not is_instance_valid(p) or p.missing or p.severed:
		return
	var at := p.to_global(p.to_local(chest).clamp(-p.half_ext,p.half_ext))
	if not g.pursue(at,dt,float(cfg.step_mps),float(cfg.claw_m)):
		next_claw = INF
		g.fist = 0.0
		return
	if not is_finite(next_claw):
		next_claw = age+0.18
	g.fist = clampf(1.0-(next_claw-age)/0.18,0.0,1.0)
	if age<next_claw:
		return
	g.used_hand = true
	if warded(f,g.face,at,"necromancy"):
		return
	var h := blow(f,p,at,g.face,budget*float(cfg.claw_k),"necromancy")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.pit_m)*0.68)
	if not told.has("paid_off") or told.paid_off!=f:
		pay_off(f,g.face,1.29/maxf(0.1,Tuning.f("knockback.gain_hit")),Rib.print_of(),"necromancy")
	note("clawed",f.get_instance_id())


func after(dt: float) -> void:
	if not is_instance_valid(runner):
		return
	if _denied(runner.global_position):
		runner.retire()
		return
	if runner.step(dt):
		runner.breath = 0.41 if quiet else 0.48+0.41*sin(age*5.1)
		runner.fist = move_toward(runner.fist,0.0,dt*3.3)
		_claw(runner,dt)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if retired or school!="life":
		return
	if is_instance_valid(runner) and runner.gap(at)<=r:
		runner.retire()
		note("dust",at)
	for q: Dictionary in fields.duplicate():
		if is_instance_valid(q.get("rail")) and (q.rail.to_local(at).abs()-Vector3(0.43,0.66,0.105)).max(Vector3.ZERO).length()<=r:
			finish(q)
			note("dust",at)
	for q: Dictionary in marks.duplicate():
		if q.at.distance_to(at)<=r+0.29:
			marks.erase(q)
			cancel_mark(q)
			note("dust",at)
	if not trap.is_empty() and trap.at.distance_to(at)<=r+0.13:
		trap.clear()
		note("dust",at)


func cancel_mark(_q: Dictionary) -> void: pass


func retire() -> void:
	if retired:
		return
	super()
	if is_instance_valid(runner):
		var g := runner
		runner = null
		g.pair = null
		if is_instance_valid(g.chain) and not g.chain.done:
			g.chain.release("retired")
		g.retire()


func _fence_art(out: Array,q: Dictionary) -> void:
	var side: Vector3 = q.axis.cross(UP)
	var mid: Vector3 = q.at
	Rib.bone(out,mid+UP*0.07,mid+UP*1.36,0.132)
	for i in 5:
		for sign_: float in [-1.0,1.0]:
			var hinge := mid+UP*(0.31+i*0.245)
			var elbow := hinge+side*0.29*sign_-UP*0.092
			Rib.bone(out,hinge,elbow,0.078)
			Rib.bone(out,elbow,elbow+side*0.126*sign_+q.axis*0.119+UP*0.11,0.074)
			out.append(VoxelShape.cube(elbow,0.072,JADE if sky else IRIS,0.36))


func paint(out: Array) -> void:
	var clock := 0.0 if quiet else age
	if is_instance_valid(runner):
		runner.pose(out,clock,Rib.Role.CATCHER if sky else Rib.Role.WRESTLER)
	for q: Dictionary in fields:
		if is_instance_valid(q.get("rail")):
			_fence_art(out,q)
	if not trap.is_empty():
		for i in 6:
			var d := Vector3.RIGHT.rotated(UP,i*TAU/6.0)
			var heel: Vector3 = trap.at+UP*0.054+d*trap.r*0.49
			Rib.bone(out,heel,heel+d*float(trap.r)*0.44,0.063)
			Rib.Hands.hand(out,heel,UP,d,0.44,0.53)
	if not jet.is_empty():
		var n := clampi(ceili(jet.from.distance_to(jet.to)/0.24),2,83)
		for i: int in n:
			var a: Vector3 = jet.from.lerp(jet.to,float(i)/n)
			Rib.bone(out,a,a+jet.dir*0.17,0.068)
			out.append(VoxelShape.cube(a+UP*0.073*sin(i-clock*5.4),0.079,JADE if sky else IRIS,0.51))
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		for sign_: float in [-1.0,1.0]:
			var shoulder := source.torso.global_position+flat_aim().cross(UP)*0.37*sign_
			Rib.Hands.hand(out,shoulder,UP,flat_aim(),0.81,0.52)
