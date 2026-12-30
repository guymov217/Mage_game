extends "res://scripts/duel/pairs/bench_drive.gd"
## The entry uses the usual real charge. Its second piece stays in
## the yard and may be destroyed, stolen or blocked before the exit.
const Trip := preload("res://scripts/duel/pairs/ring_shuttle.gd")
const Lip := preload("res://scripts/duel/pairs/portal_lip.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
var trips := []
var exits := {}
var shut := false


func eligible(f: Fighter) -> bool:
	if retired or not home.can_hit(f) or f==source or DuelDodge.passing(f) or blocked.has(f.get_instance_id()):
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=source.slot
	return not friend(f)


func _container(model: String) -> bool:
	for word: String in ["cupboard","chest","barrel","coffer","trunk","cabinet","crate","drawer","shelf","box"]:
		if model.contains(word):
			return true
	return false


func _real(b: Breakable) -> bool:
	return is_instance_valid(b) and b.is_inside_tree() and court.is_ancestor_of(b) and _container(b.model) and Stock._accept(b,false)


func wake_stock() -> Dictionary:
	var tune: Dictionary = Tuning.value("combo.animation")
	var dist := float(tune.prop_reach)
	var best := {}
	for b: Breakable in Breakable.all:
		if not _real(b) or b.global_position.distance_to(ev.tip)>dist+4.0:
			continue
		var box := Growth.box_of(b)
		var at := box.get_center()
		var d := at.distance_to(ev.tip)
		if d>dist or at.y-ev.tip.y>4.2 or box.size.length()<0.09:
			continue
		var ray := PhysicsRayQueryParameters3D.create(ev.tip,at,MASK,[b.get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		var litres := b.litres_total if b.litres_total>0.0 else box.get_volume()*127.0
		var kg := litres*float(Breakable.KINDS[b.kind].density)
		best = {"body":b,"kind":b.kind,"at":at,"d":d,"model":b.model,"kg":kg,
			"k":clampf(sqrt(kg/float(tune.weight_kg)),float(tune.min_k),1.0)}
		dist = d
	return best if not best.is_empty() else Stock.nearest(court,ev.tip,false)


func _fire() -> void:
	var n := thrown.size()
	super()
	if thrown.size()>n:
		var p: SolidPieces.Piece = thrown.back()
		p.g = 0.0
		p.g_after = 0.0
		p.drag = 0.0
		p.radius = float(cfg.radius_m)
		p.half = Vector3.ZERO


func _arrive(p: SolidPieces.Piece,hit: Dictionary,k: float,native: float) -> void:
	if _owns_prop(p):
		super(p,hit,k,native)


func _far(at: Vector3) -> Breakable:
	var greatest := 2.18
	var far: Breakable
	for b: Breakable in Breakable.all:
		if not _real(b) or exits.has(b.get_instance_id()):
			continue
		var d := Growth.box_of(b).get_center().distance_to(at)
		if d>greatest and d<=Tuning.f("combo.furniture_door.range_m"):
			far = b
			greatest = d
	return far


func _exit_for(b: Breakable,at: Vector3,f: Fighter) -> Dictionary:
	var box := Growth.box_of(b)
	var a := box.get_center()
	var d := (at-a).slide(UP).normalized()
	if d.is_zero_approx():
		d = -flat_aim()
	var base_ := ground(f.torso.global_position)
	for angle: float in [0.0,1.57,-1.57,PI]:
		var dir := d.rotated(UP,angle)
		var radius := box.size.dot(dir.abs())*0.5
		var point := ground(a+dir*(radius+float(cfg.clear_m))+UP*0.42)
		if not point.is_finite() or point.distance_to(base_)<1.71 or not Trip.passable(self,f,base_,point,0.14):
			continue
		var lip := a+dir*(radius+0.14)
		if not sees(lip,point+UP*0.88):
			continue
		return {"to":point,"dir":dir,"lip":lip}
	return {}


func on_arrival(f: Fighter,_p: VoxelPart,at: Vector3,_d: Vector3,_k: float) -> void:
	if shut or not _container(prop.model) or not Trip.eligible(self,f) or int(Tuning.value("lab.snatch").pass_limit)<1:
		return
	var next := _far(at)
	if not is_instance_valid(next):
		note("alone",at)
		return
	var q := _exit_for(next,at,f)
	if q.is_empty():
		note("obstructed",at)
		return
	exits[next.get_instance_id()] = true
	q["body"] = next
	q["at"] = at
	q["f"] = f
	q["ready"] = age+float(cfg.open_s)
	trips.append(q)
	cue("hand_out",q.lip)
	note("door",next.get_instance_id())


func _eject(q: Dictionary) -> void:
	if not is_instance_valid(q.body) or not _real(q.body) or not is_instance_valid(q.f) or not Trip.eligible(self,q.f):
		note("lost",q.lip)
		return
	var f: Fighter = q.f
	var start := ground(f.torso.global_position)
	var spot: Vector3 = q.to
	if f.torso.global_position.distance_to(q.at)>float(cfg.escape_m) or not Trip.passable(self,f,start,spot,0.14) or not sees(q.lip,spot+UP*0.88):
		note("obstructed",spot)
		return
	var span := float(cfg.down_s)*clampf(home.room.dazes(f),0.0,1.0)
	if span<=0.05 or Tuning.i("combo.zone_control_hits")<1 or not RuneTrap.claim_control(f,span):
		note("immune",spot)
		return
	Trip.move(f,spot-start)
	if f is Creature:
		var body := (f as Creature).reactor()
		body.reel_t = maxf(body.reel_t,span)
	else:
		f.fall(span)
	var kick := minf(float(cfg.spit_mps)*Tuning.f("combo.payload_share"),float(home.room.limits().dv_mps))
	var d: Vector3 = (q.dir+UP*0.19).normalized()
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
			p.apply_central_impulse(d*kick*p.mass)
	cue("rock_knock",spot)
	splash(spot+UP*0.71,d,16,2.66,0.079,[OAK,BRASS,Lip.JADE],1.16)
	note("ejected",spot)
	note("tumble",span)


func tick_extra(_dt: float) -> void:
	for q: Dictionary in trips.duplicate():
		if age>=float(q.ready):
			trips.erase(q)
			_eject(q)


func ongoing() -> bool:
	return not trips.is_empty()


func _points() -> Array:
	var out := super()
	for q: Dictionary in trips:
		out.append(q.at)
		out.append(q.lip)
	return out


func fold_mouths() -> Array:
	var out := []
	for q: Dictionary in trips:
		out.append(q.at)
		out.append(q.lip)
	return out


func arcane(at: Vector3,r: float) -> void:
	for a: Vector3 in _points():
		if a.distance_to(at)<=r+0.59:
			trips.clear()
			shut = true
			note("sealed",a)
			return


func finish_extra() -> void:
	trips.clear()


func _draw_chair(out: Array,a: Vector3,s: Vector3,k: float,t: float) -> void:
	if prop.is_empty() or not _container(prop.model):
		super(out,a,s,k,t)
		return
	var front := s.cross(UP).normalized()
	var tilt := (0.48+0.32*sin(t*11.0)) if not rest else 0.42
	for i in range(-2,3):
		for j in range(-1,2):
			for row_: int in [-1,1]:
				var pos := a+(s*i+UP*j+front*row_)*0.092*k
				out.append(VoxelShape.cube(pos,0.103*k,BRASS if abs(i)==2 else OAK,0.52))
			var lid := a+(s*i+UP*(2.16+tilt*(j+1))+front*j)*0.093*k
			out.append(VoxelShape.cube(lid,0.105*k,GRAIN,0.72))
	for i: int in [-1,1]:
		out.append(VoxelShape.cube(a+(s*0.094*i+UP*0.18+front*0.094)*k,0.082*k,Lip.JADE,1.51))


func detail(out: Array) -> void:
	for q: Dictionary in trips:
		var t := 0.0 if rest else age
		Lip.lip(out,q.lip,q.dir,0.46,t,0.92)
		Lip.lip(out,q.at,flat_aim(),0.46,t,0.87)
		Ink.line(out,q.lip,q.to+UP*0.66,0.053,Lip.JADE,0.73)
		_draw_chair(out,q.lip+UP*0.4,q.dir.cross(UP),1.42,t)
