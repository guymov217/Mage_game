extends "res://scripts/duel/pairs/shadow_bound.gd"
## A sheet follows the body touched by its paid wisp. It falls first.
## The knot is in one living hand. The tail drags on the floor, so a
## long step or a cut through the hanging fold can free the hand.
const Stock := preload("res://scripts/duel/pairs/cloth_stock.gd")
const HEM := Color("cea370")
const SILK := [Color("24223c"),Color("383756"),Color("53365c"),Color("171628")]
var sheets := []
var _paths: Growth


func busy() -> bool:
	return super() or not sheets.is_empty()


func bolt() -> void:
	var p := throw_body("shadow",budget,_arrived.bind(1.0),_crossbar,ev.tip,ev.aim_dir,by_size("wisp_mps"))
	if p!=null:
		Wisp.launch(self,p)


func _crossbar(t: float,speed: float) -> Array:
	var out := []
	for i in 13:
		var u := i/12.0
		var at := Vector3.BACK*(minf(1.18,speed*t+0.18)*u-0.12)
		var off := Vector3.RIGHT*sin(u*6.4-(0.0 if _quiet else 3.2*t))
		for j in 3:
			out.append(VoxelShape.cube(at+off*0.162+UP*(j-1)*0.089,0.128-j*0.016,HEM if look.bright else SILK[j],0.0))
		if look.haze:
			out.append(VoxelShape.cube(at+off*0.326,0.044,SILK[2],0.0))
	for i in range(-3,4):
		out.append(VoxelShape.cube(Vector3(i*0.078,0.152,-0.143),0.084,HEM,0.0))
		out.append(VoxelShape.cube(Vector3(0,i*0.078+0.077,-0.143),0.084,HEM,0.0))
	return out


func plume(q: Dictionary) -> void:
	if q.kind in ["floor","touch","burst","nova"]:
		q.end = age+0.57


func _after_contact(f: Fighter,at: Vector3,_k: float) -> void:
	if retired or (f is Creature and f.boss) or not is_instance_valid(source):
		return
	var choices := Stock.stock(self,at)
	if choices.is_empty():
		note("bare",at)
		return
	for item: Dictionary in choices:
		var token := take_slot()
		if token==null:
			return
		if not Stock.take(self,item):
			release_slot(token)
			continue
		var q := {"slot":token,"stock":item,"f":f,"at":item.at,"goal":item.foot,
			"phase":"fall","born":age,"end":age+float(cfg.sheet_s),"v":0.0,
			"hp":float(cfg.cloth_hp)*Tuning.f("combo.payload_share"),"stolen":false,
			"hold":null,"w":null,"p":null,"last":Vector3.INF,"side":"",
			"road":PackedVector3Array(),"detour":false,"trail":[item.at]}
		sheets.append(q)
		note("woken",item.kind)
		cue("mud_out",q.at)
		if spec.form!="burst":
			break


func _unbind(q: Dictionary,why: String) -> void:
	if is_instance_valid(q.hold) and not q.hold.done:
		q.hold.release(why)
	if is_instance_valid(q.w) and q.w.hauled.get(q.side)==q.last:
		q.w.hauled.erase(q.side)
	q.w = null
	q.p = null
	q.hold = null
	q.side = ""


func _drop(q: Dictionary,why: String) -> void:
	_unbind(q,why)
	Stock.release(self,q.stock)
	sheets.erase(q)
	release_slot(q.slot)
	if not retired and is_inside_tree():
		note("dropped",why)
		splash(q.at,UP,10,0.85,0.064,SILK,0.0)


func evicted(slot: Node) -> void:
	super(slot)
	for q: Dictionary in sheets.duplicate():
		if q.slot==slot:
			_drop(q,"evicted")


func _pin(q: Dictionary) -> void:
	var shoulder: VoxelPart = q.f.arm[q.side].upper
	q.last = shoulder.global_position-UP*0.53
	q.w.hauled[q.side] = q.last
	q.at = q.p.global_position


func _bind(q: Dictionary) -> void:
	var f: Fighter = q.f
	var id := f.get_instance_id()
	var way: Vector3 = (f.torso.global_position-q.at).slide(UP).normalized()
	if attempted.has(id) or Knockback.guarded(f) or DuelDodge.passing(f) or f.state!="stand":
		_drop(q,"resisted")
		return
	if warded(f,way if not way.is_zero_approx() else flat_aim(),f.torso.global_position,"animation"):
		_drop(q,"ward")
		return
	var span := minf(Tuning.f("rune.control_max_s"),float(cfg.bind_s)*float(home.room.dazes(f))*clampf(spec.power,0.68,1.0))
	if span<0.05 or Tuning.i("combo.zone_control_hits")<1:
		_drop(q,"resisted")
		return
	attempted[id] = true
	q.knot = f.torso.global_position
	q.foot = q.at
	if f is Creature or spec.form=="rune":
		var p := leg(f)
		if not is_instance_valid(p) or p.severed or p.missing or not sees(q.at,p.global_position):
			_drop(q,"miss")
			return
		q.p = p
		q.hold = hold(f,q.at,span,{"limbs":[p],"colors":SILK,"width_m":0.072,"turns":2.3,"slow":maxf(0.41,Tuning.f("combo.min_move_mult"))})
		if q.hold==null:
			_drop(q,"resisted")
			return
		q.phase = "ankle"
		q.at = p.global_position
	else:
		var cs: Caster = home.room.hand(f.slot)
		var w := cs.wizard if is_instance_valid(cs) else null
		if not is_instance_valid(w) or w.f!=f:
			_drop(q,"miss")
			return
		var side := w.wand_side()
		if not CastBody.hand_there(w,side) or w.hauled.has(side) or f.weapons.get(side)==null or not sees(q.at,f.arm[side].fore.global_position):
			_drop(q,"miss")
			return
		if not RuneTrap.claim_control(f,span):
			_drop(q,"resisted")
			return
		q.p = f.arm[side].fore
		q.w = w
		q.side = side
		q.phase = "sleeve"
		_pin(q)
	q.end = minf(float(q.end),age+span)
	note(q.phase,id)
	cue("orb_seat",q.at)


func _bound_step(q: Dictionary) -> void:
	var f: Fighter = q.f
	if not is_instance_valid(q.p) or q.p.missing or q.p.severed or f.state!="stand" or DuelDodge.passing(f) or f.torso.global_position.distance_to(q.knot)>float(cfg.tear_m):
		_drop(q,"torn")
		return
	if q.phase=="ankle":
		if not is_instance_valid(q.hold) or q.hold.done:
			_drop(q,"loose")
		else:
			q.at = q.p.global_position
		return
	if not is_instance_valid(q.w) or q.w.hauled.get(q.side)!=q.last or not CastBody.hand_there(q.w,q.side) or not sees(q.foot,q.p.global_position):
		_drop(q,"loose")
		return
	_pin(q)


func _move_cloth(q: Dictionary,pt: Vector3) -> void:
	q.at = pt
	if (q.trail.back() as Vector3).distance_to(pt)>0.09:
		q.trail.append(pt)
		if q.trail.size()>12:
			q.trail.pop_front()


func _advance(q: Dictionary,dt: float) -> void:
	if not is_instance_valid(q.slot) or age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.f.torso) or not home.can_hit(q.f):
		_drop(q,"time")
		return
	if q.phase in ["ankle","sleeve"]:
		_bound_step(q)
		return
	var f: Fighter = q.f
	var head: Vector3 = q.at
	if q.phase=="fall":
		var hem: Vector3 = q.goal+UP*0.081
		q.v = minf(6.6,float(q.v)+9.81*dt)
		var next := head.move_toward(hem,float(q.v)*dt)
		if not sees(head,next):
			_drop(q,"snag")
			return
		_move_cloth(q,next)
		if next.distance_to(hem)<0.012:
			q.phase = "crawl"
			note("landed",next)
		return
	var target := sole(f)
	if not target.is_finite() or not eligible(f,q.stolen):
		return
	if flat_gap(f,head)<float(cfg.reach_arm) and absf(target.y-head.y)<0.36 and sees(head,skin_at(f,head)):
		_bind(q)
		return
	var remaining := minf(0.28,float(cfg.crawl_mps)*dt)
	while remaining>0.001:
		var road: PackedVector3Array = q.road
		while not road.is_empty() and (road[0]-head).slide(UP).length()<0.15:
			road = road.slice(1)
		q.road = road
		var waypoint := target if road.is_empty() else road[0]
		var step := minf(0.104,remaining)
		var tip := head+(waypoint-head).slide(UP).limit_length(step)
		var below := ground(tip,0.37)
		if not below.is_finite() or absf(below.y+0.081-head.y)>float(cfg.crest_m) or not sees(head,below+UP*0.081):
			# One bounded attempt around a table, never through it.
			if not q.detour and head.distance_to(target)<7.3:
				q.detour = true
				if not is_instance_valid(_paths):
					_paths = Growth.new(Tuning.value("lab.rootline"),cast_id,source)
					add_child(_paths)
				q.road = _paths.route(head-UP*0.081,target,1.72)
				if not q.road.is_empty():
					note("detour",head)
					return
			_drop(q,"snag")
			return
		head = below+UP*0.081
		_move_cloth(q,head)
		remaining -= step


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	for q: Dictionary in sheets.duplicate():
		_advance(q,dt)


func _within(q: Dictionary,a: Vector3,b: Vector3,r: float) -> bool:
	var pts: Array = q.trail.duplicate()
	pts.append(q.at)
	if q.phase in ["sleeve","ankle"]:
		pts = [q.at,(q.at as Vector3).lerp(q.foot,0.5),q.foot]
	for pt: Vector3 in pts:
		var near_pt := Geometry3D.get_closest_point_to_segment(pt,a,b)
		if near_pt.distance_to(pt)<=r+0.158 and sees(near_pt,pt):
			return true
	return false


func _rip(a: Vector3,b: Vector3,r: float,what: String) -> void:
	if retired:
		return
	for q: Dictionary in sheets.duplicate():
		if _within(q,a,b,r):
			_drop(q,what)
	for m: Dictionary in mounts:
		if m.kind not in ["wall","raise","coat"] or not m.alive:
			continue
		var x := Geometry3D.get_closest_point_to_segment(m.at,a,b)
		if x.distance_to(m.at)>r+0.67 or not sees(x,m.at):
			continue
		m.alive = false
		posts.erase(m.foot)
		if m.kind=="coat":
			coat = 0.0
		if m.kind=="raise":
			rise = Vector3.INF
		note("rent",m.at)
	if not trap.is_empty() and Geometry3D.get_closest_point_to_segment(trap.at,a,b).distance_to(trap.at)<=r+0.17:
		trap.clear()
		note("rent",a)


func flame(at: Vector3,r: float) -> void:
	_rip(at,at,r,"burnt")


func blade(a: Vector3,b: Vector3,r: float) -> void:
	_rip(a,b,r,"cut")


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school in ["blades","fire","light"]:
		return
	for q: Dictionary in sheets.duplicate():
		if not _within(q,at,at,r):
			continue
		if school=="necromancy":
			if q.stolen or not is_instance_valid(source) or not source.alive:
				_drop(q,"unravelled")
				continue
			var foot := ground(q.at)
			if not foot.is_finite():
				_drop(q,"snag")
				continue
			_unbind(q,"seized")
			q.goal = foot
			q.v = 0.0
			q.stolen = true
			q.phase = "fall"
			q.f = source
			q.road = PackedVector3Array()
			q.detour = false
			note("seized",source.get_instance_id())
		elif energy>0.0:
			q.hp -= minf(energy,float(cfg.cloth_hp)/float(cfg.damage_n))
			if float(q.hp)<=0.0:
				_drop(q,"torn")


func retire() -> void:
	for q: Dictionary in sheets.duplicate():
		_drop(q,"retired")
	super()


func _exit_tree() -> void:
	for q: Dictionary in sheets:
		_unbind(q,"retired")
		Stock.release(self,q.stock)
	super()


func paint(out: Array) -> void:
	super(out)
	var side := flat_aim().cross(UP)
	for m: Dictionary in mounts:
		if not m.alive:
			continue
		var big: bool = m.kind in ["wall","raise"]
		var half := 4 if big else 2
		var base: Vector3 = m.foot
		var top := 2.26 if m.kind=="raise" else 1.84
		if m.kind=="coat":
			base = m.at-UP*0.36-flat_aim()*0.22
		var turn := 0.0 if _quiet else sin(2.43*age)
		for j in range(-half,half+1):
			var u := float(j)/half
			var h := top-0.43*(1.0-u*u) if big else 0.58
			var bottom := 0.15+0.48*(1.0-absf(u)) if big else 0.03
			for i: int in 11 if big else 5:
				var v := float(i)/(10.0 if big else 4.0)
				var fold := sin(4.7*u)*0.109+turn*(1.0-v)*0.04
				var pt := base+side*(j*0.134)+UP*lerpf(bottom,h,v)+flat_aim()*fold
				out.append(VoxelShape.cube(pt,0.146 if big else 0.099,HEM if i==0 or (big and i==10) else SILK[absi(j)%4],0.0))
	for q: Dictionary in sheets:
		if q.phase in ["sleeve","ankle"]:
			if not is_instance_valid(q.p):
				continue
			for i in 24:
				var u := i/23.0
				var spiral := side.rotated(UP,u*TAU*2.2)*0.117
				var pt: Vector3 = q.at+spiral+UP*(u-0.5)*0.31
				out.append(VoxelShape.cube(pt,0.084,HEM if i%6==0 else SILK[1],0.0))
			for i in 9:
				out.append(VoxelShape.cube((q.at as Vector3).lerp(q.foot,i/8.0),0.115,SILK[i%4],0.0))
			continue
		for i: int in q.trail.size():
			var u := float(i)/maxi(1,q.trail.size()-1)
			var pt: Vector3 = q.trail[i]
			var bend := 0.0 if _quiet else sin(age*6.2-u*6.1)
			for j in range(-2,3):
				var offset := side*(j*0.116+bend*0.062)+UP*(0.036+absf(j)*0.014)
				out.append(VoxelShape.cube(pt+offset,0.14,HEM if q.stolen or j==2 else SILK[absi(j)],0.0))
