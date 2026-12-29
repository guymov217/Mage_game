extends "res://scripts/duel/pairs/root_gate.gd"
## One grounded root and one spring. Only the landing can trip the
## victim. The crown remains as burnable wood and clears nearby smoke.
const Copse := preload("res://scripts/duel/pairs/dry_copse.gd")
var stand: Copse
var landings := []
var leaves := []
var gust_at := 0.0
var weighted := []
var used_boost := false


func start() -> void:
	stand = Copse.new(self)
	super()


func release_look() -> Dictionary:
	return {"chunks":Leaf.BARK,"sparks":[CYAN,Leaf.LEAVES[3]],"light":Leaf.LEAVES[2],"n":14}


func _soil(at: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(at+UP*0.23,at-UP*0.29,MASK)
	var h := get_world_3d().direct_space_state.intersect_ray(ray)
	if h.is_empty() or h.normal.y<0.71 or h.collider.has_meta(&"bedrock") or h.collider is FloorLayer:
		return {}
	var b := SolidPieces.breakable_of(h.collider)
	if is_instance_valid(b) and (b.broken or b.kind=="wood"):
		return {}
	return h


func _ground_step(a: Vector3,b: Vector3) -> Vector3:
	var next := super(a,b)
	return next if next.is_finite() and not _soil(next).is_empty() else Vector3.INF


func _anchored(f: Fighter,at: Vector3) -> bool:
	for q: Dictionary in weighted:
		if flat_gap(f,q.at)<=float(q.r)+0.24 and absf(at.y-q.at.y)<1.86:
			return true
	var soil := _soil(at)
	if soil.is_empty():
		return true
	var b := SolidPieces.breakable_of(soil.collider)
	if is_instance_valid(b) and b.family!="tile" and b.kind in ["earth","rock","stone","slab"] and not b.has_meta(&"through_layer"):
		return true
	if duel==null or f is Creature:
		return false
	var wearer := duel.wizard(f.slot)
	if not is_instance_valid(wearer) or not wearer.has_meta(&"ordan_imbue"):
		return false
	var mantle: Variant = wearer.get_meta(&"ordan_imbue")
	return is_instance_valid(mantle) and mantle.school=="earth" and mantle.carrier=="body" and mantle.attached()


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip,at+UP*0.19) and not _soil(at).is_empty():
		posts.append(at)
		next_post = age+float(cfg.arm_s)
		cue("orb_seat",at)


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	if spec.form=="imbue":
		var foot := ground(p.global_position)
		if foot.is_finite() and not _soil(foot).is_empty():
			_thrust(f,p,flat_aim(),k)
		return
	super(f,p,from,k)


func _spring(f: Fighter,d: Vector3,foot: Vector3,k: float,own: bool) -> void:
	var id := f.get_instance_id()
	if controlled.has(id) or _anchored(f,foot):
		note("anchored",id)
		return
	var span := float(cfg.trip_s)*clampf(home.room.dazes(f),0.0,1.0)
	if span<=0.081 or not RuneTrap.claim_control(f,span):
		return
	controlled[id] = true
	var angle := deg_to_rad(Tuning.f("combo.nature_air.launch_deg"))
	var unit := d.slide(UP).normalized()
	if unit.is_zero_approx():
		unit = flat_aim()
	var dir := (unit*cos(angle)+UP*sin(angle)).normalized()
	var want := float(cfg.launch_mps)*Tuning.f("combo.payload_share")*sqrt(maxf(0.0,spec.power*k))
	var limit := minf(Tuning.f("combo.max_push"),float(home.room.limits().dv_mps))
	var speed := minf(want,limit)*clampf(home.room.yields(f),0.0,1.0)
	if speed<0.01:
		return
	for limb_: VoxelPart in f.parts:
		if is_instance_valid(limb_) and not limb_.missing and not limb_.severed and not limb_.freeze:
			limb_.apply_central_impulse(dir*speed*limb_.mass)
	if not own:
		landings.append({"f":f,"flying":false,"until":age+float(cfg.air_s),"span":span})
	note("spring_dir",dir)
	note("speed",speed)
	note("boosted" if own else "launched",id)
	_post(foot,unit)


func _thrust(f: Fighter,p: VoxelPart,d: Vector3,k: float) -> void:
	if not valid(f) or struck.has(f.get_instance_id()) or (not f is Creature and f.in_air() and spec.form!="imbue"):
		return
	var foot := ground(p.global_position,3.62)
	if not foot.is_finite() or _soil(foot).is_empty():
		return
	var way := (d+UP*0.17).normalized()
	var h := blow(f,p,p.global_position,way,budget*float(cfg.impact)*k,"nature")
	if h==null:
		return
	eats(h,float(cfg.bruise_m)*k)
	h.set_meta(&"bone_safe",true)
	note("thorn",p)
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	pay_off(f,way,0.0,{"kind":"plaster","colors":Leaf.LEAVES,"emit":0.29,"size":0.066,"fill":0.127,"top":0.93,"climb_s":0.1,"burn_s":0.13,"linger_s":0.47},"nature")
	_spring(f,d,foot,k,false)


func _post(foot: Vector3,d: Vector3) -> void:
	if stand.planted>=int(cfg.max_posts):
		return
	var seen := foot+UP*0.24
	var side := d.cross(UP)*0.57
	var offsets := [Vector3.ZERO,-d*0.64,side]
	if spec.form=="beam":
		# The rooted stems remain physical. Grow them beside their own
		# travelling channel so a long cast can reach the next foot.
		if stand.planted%2==1:
			side = -side
		offsets = [side,-side,side-d*0.64,-side-d*0.64]
	for offset: Vector3 in offsets:
		if _soil(foot+offset).is_empty() or not stand.plant(foot+offset,1.0,seen):
			continue
		if spec.form=="beam":
			foot += offset
		leaves.append({"at":foot,"d":d,"born":age})
		splash(foot+UP*0.37,d+UP*0.97,17,2.36,0.081,Leaf.LEAVES,0.69)
		cue("root_snap",foot)
		return


func _lift(q: Dictionary) -> void:
	races.erase(q)
	var at: Vector3 = q.road[-1]
	if _soil(at).is_empty():
		return
	var radius := float(cfg.burst_m) if q.full else float(cfg.tip_m)
	for f: Fighter in others():
		if not valid(f) or struck.has(f.get_instance_id()) or (int(q.restrict)!=0 and f.get_instance_id()!=int(q.restrict)):
			continue
		var p := _shin(f,at)
		if not is_instance_valid(p) or flat_gap(f,at)>radius or not sees(at+UP*0.19,p.global_position):
			continue
		var d: Vector3 = (p.global_position-at).slide(UP).normalized() if q.full else q.d
		if d.is_zero_approx():
			d = q.d
		if not warded(f,d,p.global_position,"nature"):
			_thrust(f,p,d,q.k)
	_post(at,q.d)


func _settle() -> void:
	for q: Dictionary in landings.duplicate():
		var f: Fighter = q.f
		if not is_instance_valid(f) or not f.alive or age>=float(q.until) or DuelDodge.passing(f):
			landings.erase(q)
			continue
		if f.in_air():
			q.flying = true
		elif q.flying:
			landings.erase(q)
			if f is Creature:
				f.stagger = maxf(f.stagger,float(q.span))
			elif f.state=="stand":
				f.fall(q.span)
			note("landed",f.get_instance_id())


func advance(dt: float) -> void:
	for q: Dictionary in races.duplicate():
		_run(q,dt)
		if spec.form=="beam" and races.has(q):
			var index := int(q.get("next",8))
			if q.road.size()>index:
				_post(q.road[index],q.d)
				q["next"] = index+8
	if spec.form=="raise" and not posts.is_empty() and age>=float(cfg.arm_s) and not used_boost and source.on_ground and flat_gap(source,posts[0])<float(cfg.self_m):
		if sees(posts[0]+UP*0.21,source.torso.global_position):
			used_boost = true
			_spring(source,flat_aim(),posts[0],1.0,true)
	_settle()
	stand.step(dt)
	leaves = leaves.filter(func(q):return age-q.born<0.41)
	weighted = weighted.filter(func(q):return age<q.end)
	if age<gust_at:
		return
	gust_at = age+float(cfg.read_s)
	for tree: Dictionary in stand.trees:
		if not is_instance_valid(tree.body) or tree.body.broken:
			continue
		var at: Vector3 = tree.at+UP*tree.tall*tree.rise
		for other: Node in home._alive():
			if other==self or other.retired or not (other.spec.subject in ["shadow","fire","water","alchemy"] or other.spec.payload in ["shadow","fire","water","alchemy"]):
				continue
			other.gust(at,float(cfg.crown_m))


func moving() -> bool:
	return not races.is_empty() or not landings.is_empty() or not leaves.is_empty() or (stand!=null and not stand.trees.is_empty())


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="earth" and weighted.size()<8:
		weighted.append({"at":at,"r":r,"end":age+float(cfg.ballast_s)})


func blade(a: Vector3,b: Vector3,r: float) -> void:
	super(a,b,r)
	stand.cut(a,b,r)
	for foot: Vector3 in posts.duplicate():
		if _snipped(a,b,r,foot,0.51,0.58):
			posts.erase(foot)
			note("snipped",foot)
	if not trap.is_empty() and _snipped(a,b,r,trap.at,0.35,0.39):
		note("snipped",trap.at)
		trap.clear()


func _snipped(a: Vector3,b: Vector3,r: float,at: Vector3,bend: float,high: float) -> bool:
	var p := at+UP*0.055
	var q := at-flat_aim()*bend+UP*high
	var closest := Geometry3D.get_closest_points_between_segments(a,b,p,q)
	return closest[0].distance_to(closest[1])<=r+0.077


func flame(at: Vector3,r: float) -> void:
	super(at,r)
	stand.fire(at,r)


func water(at: Vector3,r: float) -> void:
	stand.water(at,r)


func release_all() -> void:
	super()
	landings.clear()
	leaves.clear()
	weighted.clear()
	if stand!=null:
		stand.clear()


func _exit_tree() -> void:
	if stand!=null:
		stand.dispose()
	super()


func paint(out: Array) -> void:
	if not retired and held>=0.0 and not jet.is_empty():
		var start_: Vector3 = jet.from
		var end_: Vector3 = jet.to
		var links := maxi(1,ceili(start_.distance_to(end_)/0.074))
		for j: int in links:
			out.append(VoxelShape.cube(start_.lerp(end_,(j+0.5)/links),0.087,CYAN if j%5==0 else Color("eaf6bf"),1.14))
	if retired:
		return
	if stand!=null:
		stand.paint(out,0.0 if quiet else age,false)
	for foot: Vector3 in posts:
		_branch(out,foot+UP*0.058,foot-flat_aim()*0.51+UP*0.58)
	for q: Dictionary in races:
		for j in range(1,q.road.size(),2):
			_branch(out,q.road[j-1]+UP*0.062,q.road[mini(j+1,q.road.size()-1)]+UP*0.077)
	if not trap.is_empty():
		_branch(out,trap.at+UP*0.051,trap.at-flat_aim()*0.35+UP*0.39)
	if coat>0.0 and is_instance_valid(casting_arm()):
		_branch(out,casting_arm().global_position,casting_arm().global_position+UP*0.42)
	for q: Dictionary in leaves:
		var k := clampf((age-float(q.born))/0.41,0.0,1.0)
		for j in 5:
			var d: Vector3 = q.d.rotated(UP,TAU*j/5.0)
			var a: Vector3 = q.at+(d+UP*1.62)*k
			Ink.line(out,a,a+d*0.19+UP*0.25,0.059,CYAN,1.12)
