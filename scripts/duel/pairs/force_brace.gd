extends "res://scripts/duel/pairs/force_order.gd"
## A true splint changes only the use of a fracture. Bone state,
## hit points, voxels and ongoing wounds never change on an ally.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
const JADE := Color("4fea86")
const RAIL := &"ord_straight"
const HELP := &"ord_fracture_support"
const LOCK := &"ord_brace_joint"
const STEP := &"ord_braced_knee"
var rests := {}
var waiting_brace := {}
var response := {}


func _allowed(f: Fighter) -> bool:
	return super(f) and (Suture.friendly(self,f) or Garden.opponent(self,f))


func release_look() -> Dictionary:
	return {"chunks":[Art.WHITE,JADE],"light":JADE,"sparks":[JADE],"n":13}


func _contact(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit,k)


func _joint_ok(f: Fighter,p: VoxelPart) -> bool:
	return _live(p) and p.fighter==f and not p.hanging


func _hinges(f: Fighter) -> Array:
	var out := []
	if f is Creature:
		return out
	for side: String in ["L","R"]:
		for arm: bool in [true,false]:
			var p: VoxelPart = f.arm[side].fore if arm else f.by_name.get("shin"+side)
			var up: VoxelPart = f.arm[side].upper if arm else f.by_name.get("thigh"+side)
			if _joint_ok(f,p) and _joint_ok(f,up) and p.parent_part==up:
				out.append({"p":p,"up":up,"arm":arm,"side":side,"f":f})
	return out


func help(f: Fighter) -> bool:
	if not Suture.friendly(self,f) or f.has_meta(LOCK):
		return false
	var best := {}
	var worst := 0
	for q: Dictionary in _hinges(f):
		var damage := maxi(int(q.p.fracture),int(q.up.fracture))
		if damage>worst:
			best = q
			worst = damage
	if best.is_empty():
		return false
	best.aid = true
	best.end = age+Tuning.f("combo.splint.duration_s")
	best.limit = best.end+float(cfg.channel_s)
	for p: VoxelPart in [best.p,best.up]:
		p.set_meta(HELP,self)
		p.refresh_force_support()
	f.set_meta(LOCK,self)
	rests[f.get_instance_id()] = best
	note("supported",best.p)
	cue("orb_seat",best.p.global_position)
	return true


func clothe() -> void:
	help(source)


func _lock(f: Fighter,p: VoxelPart,at: Vector3) -> void:
	if not Garden.opponent(self,f) or f.has_meta(LOCK) or f.has_meta(&"ord_bark_joint") or Knockback.guarded(f) or is_instance_valid(f.grabbed_by) or f.state!="stand":
		return
	var joint := {}
	if f is Creature:
		if f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0:
			return
		joint = {"p":p,"up":p,"arm":false,"side":"","f":f}
	else:
		var nearest := INF
		var low := spec.form in ["wall","rune"]
		for q: Dictionary in _hinges(f):
			if low and q.arm or q.p.has_meta(RAIL) or (q.arm and q.p.get_meta(&"elbow_locked",false)):
				continue
			var dist := at.distance_squared_to(q.p.to_global(q.p.ca))
			if q.p==p or q.up==p:
				dist = -1.0
			if dist<nearest:
				nearest = dist
				joint = q
	if joint.is_empty():
		return
	var span := minf(Tuning.f("combo.splint.duration_s")*Tuning.f("combo.payload_share"),Tuning.f("rune.control_max_s"))*clampf(float(home.room.dazes(f)),0.0,1.0)
	if span<0.08 or Tuning.i("combo.zone_control_hits")<1 or not RuneTrap.claim_control(f,span):
		return
	joint.end = age+span
	joint.aid = false
	joint.p.set_meta(RAIL,self)
	f.set_meta(LOCK,self)
	if not joint.arm:
		f.set_meta(STEP,self)
	rests[f.get_instance_id()] = joint
	note("elbow" if joint.arm else "knee",joint.p)
	cue("hand_close",joint.p.global_position)


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if not _allowed(f) or not _joint_ok(f,p):
		return false
	if not f is Creature and friend(f):
		return super(f,p,at,d,k)
	var id := f.get_instance_id()
	if _touched.has(id) or waiting_brace.has(id):
		return false
	waiting_brace[id] = {"part":p,"at":at}
	if not super(f,p,at,d,k):
		waiting_brace.erase(id)
		return false
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	return true


func deliver(f: Fighter,p: VoxelPart) -> void:
	if not _allowed(f) or not _joint_ok(f,p):
		return
	var id := f.get_instance_id()
	var q: Dictionary = waiting_brace.get(id,{})
	if q.is_empty() or q.part!=p:
		return
	waiting_brace.erase(id)
	_lock(f,p,q.at)


func _channel(dt: float) -> void:
	super(dt)
	if ray.is_empty():
		return
	var f: Fighter = ray.hit.get("fighter")
	if not is_instance_valid(f) or not Suture.friendly(self,f):
		return
	var q: Dictionary = rests.get(f.get_instance_id(),{})
	if not q.is_empty() and q.aid and _valid_rest(q):
		q.end = minf(float(q.limit),float(q.end)+dt*0.61)


func _valid_rest(q: Dictionary) -> bool:
	if retired or age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not q.f.has_meta(LOCK) or q.f.get_meta(LOCK)!=self:
		return false
	if not _joint_ok(q.f,q.p) or not _joint_ok(q.f,q.up) or (not q.f is Creature and q.p.parent_part!=q.up):
		return false
	if q.aid:
		return Suture.friendly(self,q.f) and (q.p.fracture>0 or q.up.fracture>0)
	return q.f.state=="stand" and not is_instance_valid(q.f.grabbed_by) and Garden.opponent(self,q.f)


func stride_rate(f: Fighter) -> float:
	var q: Dictionary = rests.get(f.get_instance_id(),{})
	if q.is_empty() or q.aid or q.arm or not _valid_rest(q):
		return 1.0
	return float(cfg.step_k)


func quill_rate(f: Fighter,hand: int) -> float:
	var q: Dictionary = rests.get(f.get_instance_id(),{})
	if q.is_empty() or q.aid or not q.arm or not _valid_rest(q) or q.side!=CastBody.side_of(hand):
		return 1.0
	return Tuning.f("combo.brace.stiff_draw")


func _release_rest(id: int) -> void:
	var q: Dictionary = rests[id]
	rests.erase(id)
	if is_instance_valid(q.f):
		for tag: StringName in [LOCK,STEP]:
			if q.f.has_meta(tag) and q.f.get_meta(tag)==self:
				q.f.remove_meta(tag)
	for p: VoxelPart in [q.p,q.up]:
		if not is_instance_valid(p):
			continue
		if p.has_meta(HELP) and p.get_meta(HELP)==self:
			p.remove_meta(HELP)
			p.refresh_force_support()
		if p.has_meta(RAIL) and p.get_meta(RAIL)==self:
			p.remove_meta(RAIL)
			if q.arm and is_instance_valid(q.f) and q.f.arm.has(q.side) and q.f.arm[q.side].fore==p and is_instance_valid(q.up):
				q.f._hold_elbow(q.side,0.0,false,0.0)
	note("released",id)


func answer(h: HitEvent,p: VoxelPart) -> void:
	response = coat_hit(h,p.global_position)
	coat = 0.0


func _reply() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by):
		var grabbing_body: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		response = coat_grab(grabbing_body,source.torso.global_position)
		coat = 0.0
		note("shed")
	if response.is_empty():
		return
	for f: Fighter in others():
		if not Garden.opponent(self,f) or not coat_from(f,response):
			continue
		var p := brushes(f,response.at,float(cfg.coat_m))
		if _live(p) and sees(response.at,p.global_position):
			_touch(f,p,p.global_position,p.global_position-response.at,0.88)
		break
	response.clear()


func advance(dt: float) -> void:
	if not home.live():
		retire()
		return
	_reply()
	for id: int in rests.keys():
		var q: Dictionary = rests[id]
		if not _valid_rest(q):
			_release_rest(id)
		elif q.arm and not q.aid:
			q.f._hold_elbow(q.side,0.0,true,dt)


func cancel_at(at: Vector3,r: float,_school: String) -> void:
	if coat>0.0 and source.torso.global_position.distance_to(at)<=r+0.47:
		coat = 0.0
		response.clear()
	for id: int in rests.keys():
		var q: Dictionary = rests[id]
		if not _valid_rest(q):
			_release_rest(id)
			continue
		var b: Vector3 = q.p.global_position
		var a: Vector3 = q.up.global_position
		var mid := Geometry3D.get_closest_point_to_segment(at,a,b) if a!=b else b
		if mid.distance_to(at)<=r+0.27 and sees(at,mid):
			_release_rest(id)
			note("unbound",id)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if not retired and school=="fire":
		cancel_at(at,r,school)
	else:
		super(school,at,r,energy,from)


func clear_objects() -> void:
	waiting_brace.clear()
	for id: int in rests.keys():
		_release_rest(id)
	response.clear()


func active() -> bool:
	return not rests.is_empty() or not response.is_empty()


func picture(out: Array,t: float) -> void:
	if spec.form=="wall":
		var rail_side: Vector3 = flat_aim().cross(UP).normalized()
		for post: Dictionary in sites:
			var rail_k := clampf(age/maxf(0.01,float(post.ready)),0.0,1.0)
			var band: Vector3 = post.at+UP*(0.58+0.46*rail_k)
			for flank: int in [-1,1]:
				var strut := band+rail_side*flank*(0.41-0.082*rail_k)
				var crown := strut+UP*(0.38+0.46*rail_k)
				Ink.line(out,strut-UP*0.50,crown,0.088,JADE,0.94)
				Ink.line(out,crown,crown-rail_side*flank*0.16,0.106,Art.WHITE,1.04)
				Ink.line(out,strut-UP*0.19,band-rail_side*flank*0.33+UP*0.39,0.071,JADE,0.87)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			Ink.line(out,p.pos,p.pos-p.vel.normalized()*0.36,0.138,JADE,1.0)
	for q: Dictionary in rests.values():
		if not _valid_rest(q):
			continue
		var a: Vector3 = q.up.global_position
		var b: Vector3 = q.p.global_position
		if a==b:
			a += UP*0.29
			b -= UP*0.29
		var axis := a.direction_to(b)
		var cross := axis.cross(Vector3.FORWARD).normalized()
		if cross.is_zero_approx():
			cross = Vector3.RIGHT
		for i in 4:
			var r := cross.rotated(axis,i*PI*0.5)*0.147
			var s := cross.rotated(axis,(i+1)*PI*0.5)*0.147
			Ink.line(out,a-axis*0.13+r,b+axis*0.13+r,0.056,Art.WHITE,1.11)
			for j in 3:
				var point := a.lerp(b,j*0.44+0.06)
				Ink.line(out,point+r,point+s,0.074,JADE,1.0+0.13*sin(t*5.5+j))
			if not q.aid:
				Ink.line(out,a+r,b+s,0.039,JADE,1.09)
