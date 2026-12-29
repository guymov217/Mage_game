extends "res://scripts/duel/pairs/thicket_cast.gd"
## The first bite carries a single control request. An intact stem can
## pull radially beyond the slack. Turning and drawing remain free.
var serial := 0
var stems := []
var stalks := {}


func start() -> void:
	court.solid.contacted.connect(_stalk_hit)
	super()


func created(body: Runner) -> void:
	body.route.fixed = spec.form in ["wall","nova","raise"]
	body.route.flag = -1.0
	body.route.mark = Vector3.INF
	body.route.struck = false
	body.route.bitten = 0
	body.route.lash = {}
	if spec.form in ["wall","nova"]:
		body.ready_at = age+float(cfg.arm_s)


func wall() -> void:
	var a := spot_ahead()
	if not a.is_finite():
		return
	for s: int in [-1,1]:
		send(a+across*0.63*s-flat_aim()*0.56,flat_aim(),float(cfg.pet_s))


func nova() -> void:
	for i in 2:
		var d := flat_aim().rotated(UP,PI*i)
		send(start_at+d*0.89,d,float(cfg.pet_s),true)


func burst() -> void:
	var at := start_at+flat_aim()*clampf(flat_gap(source,ev.lock_point)-0.93,0.54,float(cfg.burst_m))
	send(at,flat_aim(),float(cfg.close_s))


func _wood(body: Runner,a: Vector3) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.185,0.72,0.185)
	var center := UP*0.387
	var space := get_world_3d().direct_space_state
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = shape
	probe.collision_mask = MASK|VoxelPart.LAYER_BODY|VoxelPart.LAYER_CORPSE
	probe.exclude = [body.get_rid()]
	for offset: Vector3 in [Vector3.ZERO,across*0.286,-across*0.286,-body.face*0.29]:
		var foot := body.floor_at(a+offset)
		if not foot.is_finite() or absf(foot.y-a.y)>0.16 or not body.clear_line(a+UP*0.16,foot+UP*0.16):
			continue
		probe.transform = Transform3D(Basis.IDENTITY,foot+center)
		if not space.intersect_shape(probe,1).is_empty():
			continue
		var b := Breakable.make(self,"","wood",foot,0.0,shape,center,[],{},false,float(cfg.wood_hp))
		b.has_chunk_model = false
		serial += 1
		b.pid = 232000000+posmod(cast_id,1000000)*8+serial
		b.local_box = AABB(center-shape.size*0.5,shape.size)
		stalks[b.get_instance_id()] = body
		return b
	return null


func _discard(stem: Breakable) -> void:
	if not is_instance_valid(stem):
		return
	stalks.erase(stem.get_instance_id())
	if is_instance_valid(Matter.current):
		Matter.current.props.erase(stem.pid)
	if not stem.broken and not stem.is_queued_for_deletion():
		stem.away()


func _fasten(body: Runner,f: Fighter,p: VoxelPart) -> void:
	if body.route.struck or retired or body.dead:
		return
	body.route.struck = true
	body.route.bitten = f.get_instance_id()
	if (f.state!="stand" and not f is Creature) or f.in_air() or Knockback.guarded(f):
		note("free",p)
		return
	# Replace the collision envelope with the stem. The living body
	# continues to reserve its slot, so eviction can release the lease.
	body.emerge(false)
	var stem := _wood(body,body.global_position)
	if stem==null:
		body.emerge(true)
		note("no_stalk")
		return
	var span := Tuning.f("combo.lurker.hold_s")
	if not RuneTrap.claim_control(f,span):
		_discard(stem)
		body.emerge(true)
		note("immune",p)
		return
	var q := {"f":f,"p":p,"stem":stem,"id":stem.get_instance_id(),"anchor":stem.global_position,
		"until":age+span,"owner":body,"k":0.0,"serial":stem.pid}
	body.route.lash = q
	body.until = maxf(body.until,age+span+0.31)
	stems.append(q)
	note("leash",p)
	note("wood",stem)
	cue("root_creep",q.anchor)


func loosen(body: Runner,why: String) -> void:
	var q: Dictionary = body.route.get("lash",{})
	if q.is_empty():
		return
	stems.erase(q)
	stalks.erase(q.id)
	body.route.lash = {}
	if is_instance_valid(Matter.current):
		Matter.current.props.erase(q.serial)
	if is_instance_valid(q.stem):
		_discard(q.stem)
	if not body.dead and not retired:
		body.emerge(true)
		body.ready_at = age+0.25
	note("loose",why)


func _stalk_hit(piece: SolidPieces.Piece,hit: Dictionary) -> void:
	var b: Variant = hit.get("collider")
	if retired or not hit.get("first",false) or not is_instance_valid(b) or piece.ward_hit:
		return
	var owner: Runner = stalks.get(b.get_instance_id()) as Runner
	if is_instance_valid(owner) and not owner.dead:
		if piece.school=="psychic":
			owner.retire("scared")
		else:
			loosen(owner,"shot")


func _pull(body: Runner,q: Dictionary,dt: float) -> void:
	if not is_instance_valid(q.stem) or q.stem.broken or q.stem.is_queued_for_deletion():
		loosen(body,"broken")
		return
	if age>=float(q.until):
		loosen(body,"time")
		return
	if not is_instance_valid(q.f) or not is_instance_valid(q.p):
		loosen(body,"gone")
		return
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if not f.alive or not home.can_hit(f) or p.fighter!=f or p.missing or p.severed or not is_instance_valid(f.torso):
		loosen(body,"gone")
		return
	var a: Vector3 = q.anchor
	var skip: Array[RID] = [q.stem.get_rid()]
	var floor_ray := PhysicsRayQueryParameters3D.create(a+UP*0.109,a-UP*0.24,MASK,skip)
	var line := PhysicsRayQueryParameters3D.create(a+UP*0.32,p.global_position,MASK,skip)
	var space := get_world_3d().direct_space_state
	if space.intersect_ray(floor_ray).is_empty() or not space.intersect_ray(line).is_empty():
		loosen(body,"blocked")
		return
	var d := (p.global_position-a).slide(UP)
	var slack := Tuning.f("combo.lurker.leash_m")
	if d.length()>slack+float(cfg.tear_m) or absf(p.global_position.y-a.y)>2.7:
		loosen(body,"torn")
		return
	q.k = clampf((d.length()-slack)*2.4,0.0,1.0)
	if q.k<=0.0 or DuelDodge.passing(f):
		return
	var axis := d.normalized()
	var step := float(cfg.pull_mps2)*dt*float(q.k)*float(home.room.yields(f))
	for part: VoxelPart in [p,f.torso]:
		if part.freeze:
			continue
		var radial := part.linear_velocity.slide(UP).dot(axis)
		var limit := maxf(0.0,float(cfg.return_mps)+radial)
		if limit>0.0:
			part.apply_central_impulse(-axis*part.mass*minf(step,limit))
			note("taut",p)
		if p==f.torso:
			break


func advance(pet: Fold,dt: float) -> void:
	if not trap.is_empty():
		return
	var body := pet as Runner
	if not body.route.lash.is_empty():
		_pull(body,body.route.lash,dt)
		return
	var fixed := bool(body.route.fixed)
	var near_m := float(cfg.guard_m if spec.form=="raise" else cfg.fan_m)
	# A rooted guard leaves its thick tail where it was planted. Only a
	# visible running tip can reach the ankle. A step beats the lunge.
	if fixed and body.route.flag>=0.0:
		if age<body.route.flag:
			return
		if body.global_position.distance_to(body.route.mark)>0.094:
			follow(body,body.route.mark,float(cfg.lunge_mps),dt)
			return
	var q := body.target(near_m if fixed and body.route.flag<0.0 else (float(cfg.bite_m) if fixed else float(cfg.seek_m)),true)
	if q.is_empty():
		if fixed and body.route.flag>=0.0:
			body.retire("evaded")
		return
	var f: Fighter = q.f
	if fixed and body.route.flag<0.0:
		var mark := body.floor_at(q.at,1.72)
		if mark.is_finite():
			body.route.flag = age+float(cfg.tell_s)
			body.route.mark = mark
			note("lunge",mark)
		return
	if not fixed and q.gap>float(cfg.bite_m):
		follow(body,q.at,float(cfg.run_mps),dt)
		return
	var axis := ((q.at as Vector3)-body.global_position).slide(UP)
	if not axis.is_zero_approx():
		body.face = axis.normalized()
	if not injure(f,q.p,q.at,body.face,float(cfg.hit_k),float(cfg.kick_mps),true):
		if blocked.has(f.get_instance_id()):
			body.retire("repelled")
		return
	spent[f.get_instance_id()] = true
	note("bite",q.p)
	cue("root_burst",q.at)
	if body.route.struck:
		body.retire("spent")
	else:
		body.route.fixed = false
		_fasten(body,f,q.p)


func flame(at: Vector3,r: float) -> void:
	for q: Dictionary in stems.duplicate():
		if (q.anchor+UP*0.35).distance_to(at)<=r+0.31:
			loosen(q.owner,"burned")


func blade(a: Vector3,b: Vector3,r: float) -> void:
	for q: Dictionary in stems.duplicate():
		var root: Vector3 = q.anchor+UP*0.35
		if root.distance_to(Geometry3D.get_closest_point_to_segment(root,a,b) if not a.is_equal_approx(b) else a)<=r+0.35:
			loosen(q.owner,"cut")


func repel(body: Runner) -> void:
	body.retire("scared")


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="psychic":
		for q: Dictionary in stems.duplicate():
			if (q.anchor+UP*0.33).distance_to(at)<=r+0.29:
				repel(q.owner)
	super(school,at,r,energy,from)


func before_step(_dt: float) -> void:
	for q: Dictionary in stems.duplicate():
		if not is_instance_valid(q.owner):
			stalks.erase(q.id)
			stems.erase(q)
			if is_instance_valid(q.stem):
				_discard(q.stem)


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for body: Runner in pets:
		var d := body.face
		var side := d.cross(UP)
		var a := body.global_position+UP*0.327
		if not body.exposed:
			continue
		var bob := 0.031*sin(t*10.81)
		var head := a+UP*bob+d*0.17
		for i in 6:
			var axis := d.rotated(UP,i*TAU/6.0)
			Ink.line(out,a,head+axis*0.215+UP*(0.126+bob),0.142,LEAF if i%2==0 else ROOT)
		out.append(VoxelShape.cube(head,0.217,SHADE,0.0))
		for s: int in [-1,1]:
			out.append(VoxelShape.cube(head+side*0.086*s+UP*0.047+d*0.116,0.059,LIME,0.88))
			for i in 3:
				var hip := a+side*s*0.11+d*(i-1)*0.117
				var knee := hip+side*s*0.141+UP*(0.107+sin(t*11.0+i*s)*0.069)
				Ink.line(out,hip,knee,0.087,LEAF)
				Ink.line(out,knee,knee-UP*0.337+d*(i-1)*0.18,0.067,ROOT)
		if body.route.fixed:
			var foot := body.origin+UP*0.068
			roots_on_ground(out,foot,0.64,d,1.0)
			if body.route.flag>=0.0:
				Ink.line(out,foot,a,0.094,ROOT)
				roots_on_ground(out,body.route.mark+UP*0.053,0.36,d,1.0)
	for q: Dictionary in stems:
		if not is_instance_valid(q.p):
			continue
		var a: Vector3 = q.anchor+UP*0.069
		var b: Vector3 = q.p.global_position
		roots_on_ground(out,a,0.53,flat_aim(),1.0)
		var middle := a+UP*0.61
		Ink.line(out,a,middle,0.187,ROOT)
		var last := middle
		for i in 12:
			var u := float(i+1)/12.0
			var end := middle.lerp(b,u)+UP*(0.23-float(q.k)*0.2)*sin(u*PI)
			Ink.line(out,last,end,0.063,LIME if q.k>0.0 else LEAF)
			last = end
		for i in 9:
			var d := flat_aim().rotated(UP,i*TAU/9.0)
			Ink.line(out,b+d*0.121,b+d.rotated(UP,0.7)*0.121,0.053,LEAF)
			var at := a+d*Tuning.f("combo.lurker.leash_m")
			Ink.line(out,at,at+d.rotated(UP,1.57)*0.173,0.052,ROOT)
