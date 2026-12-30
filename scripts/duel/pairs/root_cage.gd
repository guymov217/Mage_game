extends "res://scripts/duel/pairs/force_order.gd"
## Each bar has its own ordinary wood collider and health. No invisible
## prison, movement override or second control keeps someone inside.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const BARK := Color("582f25")
const STRIPE := Color("ba7839")
const LEAF := Color("9fe359")
var stand: Garden
var pending := {}
var response := {}
var next_seed := 0.0
var supports := []
var ready_row := INF


func start() -> void:
	stand = Garden.new(self)
	super()


func _contact(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit,k)


func _allowed(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func _bar(a: Vector3,h: float,span: float) -> void:
	if not a.is_finite() or stand.planted>=int(cfg.bar_n):
		return
	var s := stand.plant(a,h)
	if not s.is_empty():
		s.until = age+span
		note("bar",a)
		if stand.planted==1:
			cue("root_creep",a)


func _enclose(a: Vector3,span: float) -> void:
	if not a.is_finite():
		return
	var count := Tuning.i("combo.arcane_nature.bars")
	var radius := Tuning.f("combo.arcane_nature.cage_m")
	var before := stand.planted
	for i: int in count:
		var d := flat_aim().rotated(UP,TAU*(i+0.5)/count)
		var p := ground(a+d*radius+UP*0.13)
		if p.is_finite() and absf(p.y-a.y)<0.36 and sees(a+UP*0.26,p+UP*0.26):
			_bar(p,float(cfg.height_m),span)
	if stand.planted>before:
		note("centre",a)
		note("bars",stand.planted-before)


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if not super(f,p,at,d,k):
		return false
	var id := f.get_instance_id()
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	elif spec.form in ["bolt","rune"]:
		pending[id] = {"f":f,"start":f.torso.global_position,"ready":age+float(cfg.stick_s)}
	return true


func _cage(f: Fighter,start_at: Vector3) -> void:
	if not _allowed(f) or not is_instance_valid(f.torso) or f.torso.global_position.distance_to(start_at)>float(cfg.break_m):
		return
	if f.state!="stand" or Knockback.guarded(f) or is_instance_valid(f.grabbed_by) or (f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0)):
		return
	var a := ground(f.torso.global_position)
	var span := float(cfg.stand_s)*clampf(float(home.room.dazes(f)),0.0,1.0)
	if not a.is_finite() or span<0.12 or not sees(a+UP*0.18,f.torso.global_position) or Tuning.i("combo.zone_control_hits")<1 or not RuneTrap.claim_control(f,span):
		return
	_enclose(a,span)


func burst() -> void:
	super()
	var a := feet_point()
	var side := flat_aim().cross(UP)
	var mid := a+flat_aim()*clampf(flat_gap(source,ev.lock_point),1.47,float(cfg.burst_m))
	for i: int in int(cfg.post_n):
		var foot := ground(mid+side*(i-int(cfg.post_n)/2)*0.56+UP*0.13)
		if foot.is_finite() and sees(ev.tip,foot+UP*0.47):
			supports.append(foot)
	ready_row = age+float(cfg.arm_s)


func wall() -> void:
	super()
	for q: Dictionary in sites:
		supports.append(q.at)
	ready_row = age+float(cfg.arm_s)


func raise() -> void:
	super()
	if not sites.is_empty():
		supports.append(sites[0].at)
		ready_row = age+float(cfg.rise_s)


func line(_dt: float) -> void:
	if ray.is_empty() or age<next_seed:
		return
	next_seed = age+float(cfg.beat_s)
	var a: Vector3 = ray.from
	var d: Vector3 = ray.dir
	var n := 1.36+float(stand.planted)*0.57
	if n>a.distance_to(ray.to):
		return
	var p := ground(a+d*n+d.cross(UP).normalized()*0.48,4.7)
	if p.is_finite() and sees(a,p+UP*0.35):
		_bar(p,float(cfg.height_m),float(cfg.stand_s))


func stations(_at: Vector3) -> void:
	_enclose(feet_point(),float(cfg.stand_s))


func clothe() -> void:
	_enclose(feet_point(),float(cfg.stand_s))


func answer(h: HitEvent,p: VoxelPart) -> void:
	response = coat_hit(h,p.global_position)
	coat = 0.0


func _own_opening(a: Vector3,b: Vector3) -> bool:
	var skip: Array[RID] = []
	for s: Dictionary in stand.trees:
		if is_instance_valid(s.body):
			skip.append(s.body.get_rid())
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,MASK,skip)).is_empty()


func _reply() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by):
		var grabbing_body: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		response = coat_grab(grabbing_body,source.torso.global_position)
		coat = 0.0
		note("shed")
	if response.is_empty():
		return
	for f: Fighter in others():
		if not _allowed(f) or not coat_from(f,response):
			continue
		var p := brushes(f,response.at,float(cfg.coat_m))
		if _live(p) and _own_opening(response.at,p.global_position):
			_touch(f,p,p.global_position,p.global_position-response.at,0.88)
		break
	response.clear()


func _remove(s: Dictionary,why: String) -> void:
	for q: Dictionary in sites.duplicate():
		if q.at.distance_to(s.at)<0.17:
			sites.erase(q)
	stand._fell(s,why)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	if retired:
		return
	var nearest := INF
	var chosen := {}
	for s: Dictionary in stand.trees:
		var base: Vector3 = s.at+UP*0.06
		var top: Vector3 = s.at+UP*maxf(0.11,s.tall*s.rise)
		var p := Geometry3D.get_closest_point_to_segment(a,base,top)
		var edge := a
		if a!=b:
			var pts := Geometry3D.get_closest_points_between_segments(a,b,base,top)
			edge = pts[0]
			p = pts[1]
		if p.distance_to(edge)>r+float(s.width)*0.5 or not stand.visible(s,edge,p):
			continue
		var gap := p.distance_to(a)
		if gap<nearest:
			chosen = s
			nearest = gap
	if not chosen.is_empty():
		_remove(chosen,"cut")


func flame(at: Vector3,r: float) -> void:
	if retired:
		return
	for s: Dictionary in stand.trees.duplicate():
		var top: Vector3 = s.at+UP*maxf(0.12,s.tall*s.rise)
		var p := Geometry3D.get_closest_point_to_segment(at,s.at,top)
		if p.distance_to(at)<=r+float(s.width)*0.5 and stand.visible(s,at,p):
			_remove(s,"burnt")


func cancel_at(at: Vector3,r: float,_school: String) -> void:
	if coat>0.0 and source.torso.global_position.distance_to(at)<r+0.48:
		coat = 0.0
	for id: int in pending.keys():
		if at.distance_to(pending[id].start)<r+0.53:
			pending.erase(id)
	supports = supports.filter(func(a):return a.distance_to(at)>r+0.81)


func advance(dt: float) -> void:
	if not home.live():
		retire()
		return
	_reply()
	for id: int in pending.keys():
		var q: Dictionary = pending[id]
		if age>=float(q.ready):
			pending.erase(id)
			if is_instance_valid(q.f):
				_cage(q.f,q.start)
	if age>=ready_row and not supports.is_empty():
		for foot: Vector3 in supports:
			_bar(foot,3.24 if spec.form=="raise" else float(cfg.height_m),float(cfg.stand_s))
		supports.clear()
	if not stand.trees.is_empty():
		stand.step(dt)
	if is_instance_valid(stand.cover) and (stand.cover.done or stand.trees.is_empty()):
		sites.clear()


func active() -> bool:
	return not pending.is_empty() or not response.is_empty() or not supports.is_empty() or not stand.trees.is_empty()


func clear_objects() -> void:
	if stand!=null:
		if is_inside_tree() and is_instance_valid(home) and home.live():
			stand.clear()
		else:
			stand.dispose()
	pending.clear()
	supports.clear()
	response.clear()


func picture(out: Array,t: float) -> void:
	if spec.form=="wall":
		# Small curled shoots mark the ground before the actual wood rises.
		var vine_axis := flat_aim().cross(UP)
		for post: Dictionary in sites:
			for sign_: int in [-1,1]:
				var vine_dir := vine_axis*float(sign_)
				var bud_at: Vector3 = post.at+vine_dir*0.38+UP*0.05
				var elbow_at := bud_at+vine_dir*0.16+UP*0.34
				var leaf_at := elbow_at-vine_dir*0.21+UP*(0.34+0.08*sin(t*4.3))
				Ink.line(out,bud_at,elbow_at,0.136,BARK,0.3)
				Ink.line(out,elbow_at,leaf_at,0.102,STRIPE,0.5)
				Ink.line(out,leaf_at,leaf_at+vine_dir*0.28+UP*0.22,0.144,LEAF,0.63)
				Ink.line(out,leaf_at,leaf_at+UP*0.35-vine_dir*0.12,0.121,LEAF,0.53)
	for s: Dictionary in stand.trees:
		var h := float(s.tall)*float(s.rise)
		if h<0.04:
			continue
		var a: Vector3 = s.at
		var b := a+UP*h
		var x := flat_aim().rotated(UP,int(s.n)*2.13)
		Ink.line(out,a,b,float(s.width)*0.88,BARK)
		for j in 3:
			var d := x.rotated(UP,TAU*j/3.0)
			Ink.line(out,a+d*0.074,b+d*0.074,0.088,STRIPE)
			Ink.line(out,a+d*0.117,b+d*0.117,0.032,Art.WHITE,1.04)
			Ink.line(out,a+d*0.29+UP*0.043,a+UP*0.26,0.097,BARK)
		Ink.line(out,b,b+UP*0.24,0.087,Art.WHITE,0.92)
		Ink.line(out,b,b+x*0.114+UP*0.114,0.081,LEAF,0.53)
