extends "res://scripts/duel/pairs/bench_drive.gd"
## The animated stool never steers. Feet, scale, speed, collider and
## impact read the distance to the current caster rather than an aim marker.
var shell := {}
var convoy: Post
var wall_go := -1.0
var walk_start := Vector3.INF
var walk_end := Vector3.INF
var tread := -1.0
var largest := 0.0


func start() -> void:
	super()
	if prop.is_empty() or retired or spec.form=="raise":
		return
	# One slot for the whole moving set, including the three feet of
	# a burst and every spoke of a nova. Raise already owns its post.
	convoy = Post.new()
	convoy.cast = self
	convoy.set_meta(&"raised_by",source.get_instance_id())
	court.add_child(convoy)
	if duel==null:
		home.room.d.projectiles.register_summon(convoy)
	else:
		var mine := []
		for child: Node in court.get_children():
			if not child.is_queued_for_deletion() and child.get_meta(&"raised_by",-1)==source.get_instance_id():
				mine.append(child)
		while mine.size()>Tuning.i("duel.max_summons"):
			mine.pop_front().retire()
	note("summon_slot")


func scale_at(point: Vector3) -> float:
	var u := clampf(source.torso.global_position.distance_to(point)/Tuning.f("size.grow_range_m"),0.0,1.0)
	return lerpf(Tuning.f("size.min_scale"),Tuning.f("size.max_scale"),1.0-u if little else u)


func pace(k: float) -> float:
	return clampf(float(cfg.walk_mps)/(1.0+(k-1.0)*Tuning.f("combo.growing_prop.speed_k")),7.0,23.0)


func _weigh(p: SolidPieces.Piece) -> void:
	if not _same_charge(p):
		return
	var k := scale_at(p.pos)
	var s: Dictionary = p.get_meta(&"ord_stool")
	if p.has_meta(&"ord_pinched"):
		k = Tuning.f("size.min_scale")
	if absf(float(s.k)-k)<0.003:
		return
	if float(s.k)>0.0:
		# Keep damage lost to an interception. Never replenish it
		# just because the owner stepped back.
		var left := p.mass_kg*p.vel.length()/maxf(0.01,float(s.J))
		s.fraction = minf(float(s.fraction),clampf(left,0.0,1.0))
	var m := minf(1.0,k/Tuning.f("size.min_scale")/Tuning.f("size.max_mass_mult"))
	s.J = s.native*m
	s.k = k
	var speed := pace(k)
	p.vel = p.vel.normalized()*speed
	p.mass_kg = float(s.J)*float(s.fraction)/speed
	p.radius = float(cfg.radius_m)*k
	p.clash_r = p.radius+0.021
	p.size_m = p.radius*2.0
	p.half = Vector3.ZERO
	if k>largest:
		largest = k


func _walk(a: Vector3,d: Vector3,share_: float) -> void:
	var native := budget*float(cfg.launch_k)*float(prop.k)*share_
	var s := {"k":-1.0,"native":native,"J":native,"fraction":1.0,"share":share_}
	var p := throw_body("size",native,_strike_walk,_figurine.bind(s),a,d,pace(scale_at(a)))
	if p==null:
		return
	p.g = 0.0
	p.g_after = 0.0
	p.kind = "blunt"
	p.hits = p.bounces+1
	p.can_sever = false
	p.set_meta(&"ord_stool",s)
	_weigh(p)
	note("charges",int(told.get("charges",0))+1)
	note("first_scale",s.k)


func _fire() -> void:
	_walk(wake.from,wake.dir,wake.k)
	wake.clear()


func _strike_walk(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or not _same_charge(p) or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false):
		note("ward")
		return
	var s: Dictionary = p.get_meta(&"ord_stool")
	var k := scale_at(hit.at) if not p.has_meta(&"ord_pinched") else Tuning.f("size.min_scale")
	var left := clampf(p.mass_kg*float(hit.speed)/maxf(0.01,float(s.J)),0.0,float(s.fraction))
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f) and not struck.has(f.get_instance_id()) and left>SPENT_SHARE:
		var force := float(prop.k)*left*lerpf(0.42,1.18,clampf((k-0.5)/1.5,0.0,1.0))
		if spec.form in ["burst","nova"]:
			force *= 0.83
		_body(f,hit.part,hit.at,hit.dir,force)
		for q: Dictionary in _bench_contacts.waiting.values():
			if q.f==f:
				q["arrival_scale"]=k
				q["arrival_pace"]=pace(k)
				break
	_break(hit.at,hit.normal)


func burst() -> void:
	for i: int in [0,-1,1]:
		_walk(ev.tip,ev.aim_dir.rotated(UP,i*deg_to_rad(float(cfg.burst_deg))),1.0/3.0)


func nova() -> void:
	# One circle of independent straight spokes. Pick the nearest
	# exposed direction to orient the first one, never home after launch.
	var start_ := source.torso.global_position
	var facing := flat_aim()
	var best := float(cfg.nova_m)
	for row_: Array in near(start_,best):
		if float(row_[1])<best:
			best = row_[1]
			facing = start_.direction_to(row_[2].global_position)
	for i in 8:
		_walk(start_,facing.rotated(UP,i*TAU/8),0.125)


func hold_off() -> bool:
	if tread>=0.0:
		return false
	walk_start = feet_point()
	walk_end = spot_ahead()
	if walk_start.is_finite() and walk_end.is_finite():
		wall_go = age+clampf(walk_start.distance_to(walk_end)/float(cfg.walk_mps),0.14,0.42)
		tread = age
	return true


func _stand_up() -> void:
	wall_go = -1.0
	if not sees(walk_start+UP*0.53,walk_end+UP*0.53):
		note("occupied")
		return
	wall()


func imbue() -> void:
	super()
	var p := source.torso
	if not p.has_meta(&"ord_rubber_carom"):
		shell = preload("res://scripts/duel/pairs/rubber_plate.gd").put(self,p,minf(spec.duration_s,2.14))


func tick_extra(_dt: float) -> void:
	if wall_go>=0.0 and age>=wall_go:
		_stand_up()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.has_meta(&"ord_stool"):
			_weigh(p)
	if not shell.is_empty() and (coat<=0.0 or not preload("res://scripts/duel/pairs/rubber_plate.gd").live(self,shell)):
		preload("res://scripts/duel/pairs/rubber_plate.gd").lift(self,shell)
		shell.clear()


func ongoing() -> bool:
	return wall_go>=0.0


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired:
		return
	if school=="size":
		for p: SolidPieces.Piece in thrown:
			if p.in_flight() and _same_charge(p) and p.pos.distance_to(at)<=r+p.radius:
				p.set_meta(&"ord_pinched",true)
				_weigh(p)
				note("contracted")
		if is_instance_valid(gate) and gate.global_position.distance_to(at)<=r+float(cfg.wall_half_m):
			_remove_wall()
			note("contracted")


func finish_extra() -> void:
	if is_instance_valid(convoy) and not convoy.is_queued_for_deletion():
		convoy.cast = null
		convoy.retire()
	convoy = null
	wall_go = -1.0
	if not shell.is_empty():
		preload("res://scripts/duel/pairs/rubber_plate.gd").lift(self,shell)
		shell.clear()


func detail(out: Array) -> void:
	if wall_go<0.0:
		return
	var pt := walk_start.lerp(walk_end,clampf((age-tread)/(wall_go-tread),0.0,1.0))
	var side := flat_aim().cross(UP)
	for i in range(-2,3):
		_draw_chair(out,pt+UP*0.32+side*i*0.47,side,scale_at(pt),0.0 if rest else age)
