extends "res://scripts/duel/pairs/fourfold.gd"
## The body is the only source of the ambush. The real object stays
## in the level, with its collider intact, until the attacker steps in.
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const Ambush := preload("res://scripts/duel/pairs/prop_drive.gd")
const Wood := preload("res://scripts/duel/pairs/borrowed_coat.gd")
const Claim := &"ord_woken_prop"
var perch: Node
var chair := {}
var fooled := []
var dart: SolidPieces.Piece
var tried := false
var spring := {}
var exposed := false


func _visible(from: Vector3,at: Vector3,b: Node) -> bool:
	if not is_instance_valid(b) or not b is CollisionObject3D:
		return false
	var query := PhysicsRayQueryParameters3D.create(from,at,MASK,[b.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _reserve_prop(at: Vector3) -> void:
	if tried or retired or not at.is_finite() or not is_instance_valid(source):
		return
	tried = true
	var prop := Stock.nearest(court,at,false)
	if prop.is_empty() or prop.body.has_meta(Claim):
		note("no_prop")
		return
	chair = prop
	chair.body.set_meta(Claim,self)
	chair["origin"] = chair.body.global_position
	chair["end"] = age+Tuning.f("combo.illusion_animation.s")
	chair["ready"] = age+float(cfg.arm_s)
	perch = Ambush.Post.new()
	perch.cast = self
	perch.set_meta(&"raised_by",source.get_instance_id())
	court.add_child(perch)
	if duel==null:
		home.room.d.projectiles.register_summon(perch)
	else:
		var mine := []
		for item: Node in court.get_children():
			if not item.is_queued_for_deletion() and item.get_meta(&"raised_by",-1)==source.get_instance_id() and item.has_method("retire"):
				mine.append(item)
		while mine.size()>Tuning.i("duel.max_summons"):
			mine.pop_front().retire()
	if retired:
		return
	note("hidden",chair.at)
	if opened or exposed:
		return
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b==chair.body or not b.is_inside_tree() or not court.is_ancestor_of(b) or not Stock._accept(b,false) or b.has_meta(Claim):
			continue
		var top := Growth.box_of(b).get_center()
		if at.distance_to(top)<float(cfg.decor_m) and _visible(at,top,b):
			fooled.append({"b":b,"at":top})
			if fooled.size()==3:
				break


func _release() -> void:
	if not chair.is_empty() and is_instance_valid(chair.get("body")) and chair.body.has_meta(Claim) and chair.body.get_meta(Claim)==self:
		chair.body.remove_meta(Claim)
	chair.clear()
	fooled.clear()
	spring.clear()
	if is_instance_valid(perch) and not perch.is_queued_for_deletion():
		perch.cast = null
		perch.retire()
	perch = null


func _real() -> bool:
	if chair.is_empty() or age>=float(chair.end) or not is_instance_valid(chair.get("body")):
		return false
	var b: Node3D = chair.body
	return b.is_inside_tree() and not b.is_queued_for_deletion() and b.has_meta(Claim) and b.get_meta(Claim)==self and b.global_position.distance_to(chair.origin)<=0.19 and (not b is Breakable or not b.broken)


func deliver(f: Fighter,p: VoxelPart) -> void:
	if _allowed(f) and _live(p):
		_reserve_prop(p.global_position)


func stopped(hit: Dictionary) -> void:
	if not is_instance_valid(hit.get("fighter")) and hit.has("at"):
		_reserve_prop(hit.at+hit.normal*0.073)


func _watch_prop() -> void:
	if age<float(chair.ready):
		return
	var at: Vector3 = chair.at
	var reach := Tuning.f("combo.illusion_animation.reach_m")
	for f: Fighter in others():
		if not _allowed(f) or left_for(f)<=0.05:
			continue
		var p := brushes(f,at,reach)
		if not _live(p) or p.global_position.distance_to(at)>reach or not _visible(at,p.global_position,chair.body):
			continue
		var d := at.direction_to(p.global_position)
		if d.is_zero_approx():
			continue
		spring = {"at":at,"dir":d,"due":age+float(cfg.lunge_s)}
		note("scrape",at)
		cue("rock_knock",at)
		return


func _leap() -> void:
	var copy := chair.duplicate()
	var at: Vector3 = spring.at
	var d: Vector3 = spring.dir
	_release()
	if not Stock.take(copy):
		return
	var amount := budget*float(cfg.second_k)*float(copy.k)
	dart = throw_body("animation",amount,_arrive,_furniture,at,d,float(cfg.dash_mps))
	if dart!=null:
		dart.g = 0.0
		dart.g_after = 0.0
		dart.drag = 0.0
		dart.hits = dart.bounces+1
		dart.can_sever = false
		note("leap",d)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or p!=dart or p.caster!=source or hit.get("curtain",false) or not hit.get("first",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false):
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	var limb: VoxelPart = hit.get("part")
	if not _allowed(f) or not _live(limb) or limb.fighter!=f or warded(f,hit.dir,hit.at,"animation"):
		return
	var j := minf(p.mass_kg*float(hit.speed),budget*float(cfg.second_k))
	var h := blow(f,limb,hit.at,hit.dir,j,"animation")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.second_m))
	note("ambush",f.get_instance_id())
	splash(hit.at,hit.normal,10,2.25,0.057,[Wood.Honey,Wood.Plum,Wood.Oak])


func _furniture(t: float,_speed: float) -> Array:
	return Wood.furniture(t,quiet)


func _detach_dart() -> void:
	if dart!=null and (dart.caster!=source or dart.has_meta(&"catcher_hold")):
		thrown.erase(dart)
		dart = null


func retire() -> void:
	_detach_dart()
	super()


func advance(dt: float) -> void:
	_detach_dart()
	super(dt)
	if not chair.is_empty():
		if not _real():
			_release()
		elif spring.is_empty():
			_watch_prop()
		elif age>=float(spring.due):
			_leap()
	if dart!=null and dart.in_flight() and dart.age>float(cfg.dash_s):
		dart.state = SolidPieces.GONE


func _expose() -> void:
	super()
	exposed = true
	fooled.clear()


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	super(a,b,width,skin)
	if not _real():
		return
	var q := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(chair.at,a,b)
	if q.distance_to(chair.at)<width+0.48 and _visible(q,chair.at,chair.body):
		_expose()
		note("unmasked",chair.at)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	_detach_dart()
	super(school,at,r,energy,from_)
	if retired or school!="necromancy":
		return
	if _real() and at.distance_to(chair.at)<=r+0.42 and _visible(at,chair.at,chair.body):
		note("seized",chair.at)
		_release()
	elif dart!=null and dart.in_flight() and _crosses(at,at,dart.pos,r+0.27):
		dart.state = SolidPieces.GONE
		note("seized",dart.pos)


func active() -> bool:
	return super() or not chair.is_empty()


func clear_objects() -> void:
	_release()
	super()


func picture(out: Array,t: float) -> void:
	super(out,t)
	if not _real():
		return
	for q: Dictionary in fooled:
		if not is_instance_valid(q.b) or q.b.broken:
			continue
		for side: int in [-1,1]:
			var dir := flat_aim().cross(UP)*side
			var pt: Vector3 = q.at+dir*0.35+UP*(0.24+0.054*sin(t*6.3+side))
			Etch.line(out,pt,pt+dir*0.072+UP*0.139,0.046,Wood.Plum,0.69)
	if exposed or not spring.is_empty():
		for i in 5:
			var d := flat_aim().rotated(UP,i*TAU/5.0)
			var bit: Vector3 = chair.at+d*0.31+UP*0.34
			Etch.line(out,bit,bit+UP*(0.27+0.078*sin(t*6.1+i)),0.05,Wood.Honey)
