extends "res://scripts/duel/pairs/pond_cast.gd"
## The white seam marks the edge a real eel can reach. An ankle may be
## outside its pool, but every step and every pull starts in actual water.
const RUST := Color("c66a37")
const COPPER := Color("faab5c")
const UMBER := Color("683530")
var posts := []
var veil_end := 0.0
var wake := false
var turn := 0.0
var next_cut := 0.0
var dart := {}
var lane := []


func _pool(a: Vector3) -> bool:
	return pour(a,float(cfg.pool_m),float(cfg.pool_s))


func _guard(a: Vector3) -> void:
	if pets.is_empty() and a.is_finite() and home.soaked(a):
		make_pet(a,flat_aim(),float(cfg.pet_s))


func bolt() -> void:
	var p := throw_body("water",budget,_splash,_jet,ev.tip,ev.aim_dir,float(cfg.speed_mps))
	if p!=null:
		p.hits = p.bounces+1
		p.can_sever = false
		p.kind = "blunt"
		p.g = 0.0
		p.g_after = 0.0


func _splash(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	if is_instance_valid(hit.get("fighter")):
		var f: Fighter = hit.fighter
		if not can_bite(f) or warded(f,hit.dir,hit.at,"water"):
			return
	var at: Vector3 = hit.at+hit.normal*0.091
	var foot := ground(at)
	if not foot.is_finite() or not sees(at,foot+UP*0.1) or not _pool(foot):
		return
	splash(foot,UP,15,3.31,0.094,SEA,0.38,0.88)
	var lip := ground(foot-flat_aim()*0.69)
	_guard(lip if lip.is_finite() and sees(foot+UP*0.25,lip+UP*0.25) and home.soaked(lip) else foot)


func _channel(at: Vector3,goal: Vector3,count: int,guard: Fold = null) -> void:
	var end := at
	for i in range(1,count+1):
		var sample := at.lerp(goal,float(i)/count)
		var point := guard.floor_at(sample,0.82) if guard!=null else ground(sample)
		if not point.is_finite() or absf(point.y-end.y)>0.31:
			break
		var a := end+UP*0.118
		var b := point+UP*0.118
		if not (guard.clear_line(a,b) if guard!=null else sees(a,b)) or not _pool(point):
			break
		end = point
		lane.append(point)


func waterway() -> void:
	if is_instance_valid(jet.hit.get("fighter")):
		var f: Fighter = jet.hit.fighter
		if not can_bite(f) or warded(f,jet.dir,jet.to,"water"):
			return
	var at := ground(jet.to-jet.dir*0.13 if not jet.hit.is_empty() else ev.lock_point)
	if not at.is_finite() or not sees(jet.from,at+UP*0.29) or not _pool(at):
		return
	var run := (start_at-at).slide(UP).limit_length(10.8)
	lane.append(at)
	_channel(at,at+run,clampi(ceili(run.length()/1.67),1,7))
	_guard(lane[1] if lane.size()>1 else at)


func burst() -> void:
	var center := Vector3.INF
	for i: int in [0,-1,1]:
		var d := flat_aim().rotated(UP,float(i)*0.61)
		var a := ground(start_at+d*float(cfg.burst_m))
		if a.is_finite() and sees(ev.tip,a+UP*0.36) and _pool(a):
			if not center.is_finite():
				center = a
			splash(a,UP,9,3.27,0.077,SEA,0.24)
	_guard(center)


func wall() -> void:
	for a: Vector3 in row(int(cfg.wall_n),float(cfg.half_m)):
		if sees(ev.tip,a+UP*0.4) and _pool(a):
			posts.append(a)
	if not posts.is_empty():
		veil_end = float(cfg.zone_s)
		_guard(posts[posts.size()/2])
		for body: Fold in pets:
			body.ready_at = age+float(cfg.arm_s)


func nova() -> void:
	var at := Vector3.INF
	for i in 8:
		var p := ground(start_at+flat_aim().rotated(UP,TAU*i/8.0)*float(cfg.ring_m))
		if p.is_finite() and sees(ev.tip,p+UP*0.29) and _pool(p):
			if not at.is_finite():
				at = p
	_guard(at)


func raise() -> void:
	if _pool(start_at):
		_guard(start_at+flat_aim()*0.71)


func _approach(body: Fold,at: Vector3,dt: float) -> void:
	var d := (at-body.global_position).slide(UP)
	if d.length()<0.045:
		return
	body.face = d.normalized()
	var step := d.limit_length(dt*float(cfg.step_mps)*Tuning.f("combo.eel.wet_speed"))
	var from := body.global_position
	var floor_pt := body.floor_at(from+step)
	if not floor_pt.is_finite() or not home.soaked(floor_pt) or not home.soaked(from.lerp(floor_pt,0.5)):
		return
	body.move_and_collide(floor_pt-from)
	if not home.soaked(body.global_position):
		body.global_position = from
		return
	body.path += body.global_position.distance_to(from)


func _bite(body: Fold,q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	var mouth := body.global_position+UP*0.238
	var way := mouth.direction_to(q.at)
	if way.is_zero_approx():
		way = body.face
	var h := wet_hit(body,q,way,budget*float(cfg.cut_k)*Tuning.f("combo.payload_share"),true)
	if h==null:
		return
	note("cuts",body.strikes)
	var to_water := ((q.at as Vector3)-mouth).slide(UP).normalized()
	if to_water.is_zero_approx():
		to_water = body.face
	body.face = to_water
	dart = {"a":mouth,"b":q.at,"until":age+0.167}
	next_cut = age+float(cfg.rest_s)
	splash(q.at,UP,13,2.8,0.071,[LAGOON,FOAM,COPPER],0.4)
	cue("vine_snap",q.at)
	if body.strikes==1 and Tuning.i("combo.summon_control_hits")>0:
		var can_drag := not Knockback.guarded(f) and f.state not in ["down","rising"] and not is_instance_valid(f.grabbed_by)
		if f is Creature:
			can_drag = can_drag and not f.boss and not f.reactor().guarded() and float(home.room.yields(f))>0.0
		if can_drag and RuneTrap.claim_control(f,float(cfg.drag_s)):
			var speed := float(cfg.pull_mps)*clampf(sqrt(spec.power),0.74,1.0)
			if not f is Creature and not p.freeze:
				p.apply_central_impulse(-to_water*p.mass*speed*0.55)
			wash(f,-to_water,speed)
			note("drag",p)
			note("toward",body.global_position)
		else:
			wash(f,to_water,0.32)
	if spec.form=="imbue" or body.strikes>=int(cfg.cuts_n):
		body.retire("sated")


func advance(body: Fold,dt: float) -> void:
	var a := body.global_position
	if not home.soaked(a):
		body.dry += dt
		if body.dry>=Tuning.f("combo.eel.dry_decay_s"):
			body.retire("dried")
		return
	body.dry = 0.0
	if body.frozen or not trap.is_empty():
		return
	var q := body.target(float(cfg.seek_m),true)
	if not q.is_empty():
		if spec.form=="raise" and not wake and float(q.gap)>float(cfg.bite_m):
			wake = true
			var end := body.floor_at(q.at,2.16)
			if end.is_finite() and body.clear_line(a+UP*0.13,end+UP*0.13):
				_channel(a,end,clampi(ceili(a.distance_to(end)/1.49),1,6),body)
				note("spill",lane.size())
		if age>=next_cut and q.gap<=float(cfg.bite_m):
			_bite(body,q)
			return
		if age>=next_cut:
			_approach(body,q.at,dt)
			return
	if spec.form=="nova":
		turn += dt*2.3
		_approach(body,start_at+flat_aim().rotated(UP,turn)*float(cfg.ring_m),dt)
	elif not posts.is_empty() and age<veil_end:
		_approach(body,posts[0 if sin(3.0*age)>0.0 else -1],dt)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school!="ice":
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<=r:
			p.vel = p.vel.rotated(UP,0.79)*0.81+UP*1.5
			note("deflected")
	for body: Fold in pets:
		for pool: Dictionary in home.water_floor.pools:
			if float(pool.chill)>0.0 and body.global_position.distance_to(pool.at)<=float(pool.r) and body.clear_line(body.global_position+UP*0.1,pool.at+UP*0.1):
				crystal(body)


func break_eel(at: Vector3,r: float,_energy: float) -> void:
	for body: Fold in pets.duplicate():
		var a := body.global_position+UP*0.25
		if body.frozen and a.distance_to(at)<=r and body.clear_line(a,at):
			splash(a,UP,20,3.4,0.095,[LAGOON,FOAM],0.8)
			body.retire("shattered")


func _jet(t: float,_speed: float) -> Array:
	var out := []
	for i in 13:
		var side := UP.rotated(Vector3.FORWARD,0.64*i+(0.0 if quiet else t*10.0))
		var a := Vector3.BACK*(i*0.094)+side*0.113
		out.append(VoxelShape.cube(a,0.22-0.011*i,SEA[i%3],0.68))
		out.append(VoxelShape.cube(a-side*0.23,0.128-0.006*i,RUST if i%3 else FOAM,0.52))
	return out


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for body: Fold in pets:
		var d := body.face
		var side := d.cross(UP)
		var dry := body.dry>0.0
		var phase := 0.0 if body.frozen else t*(17.0 if dry else 7.7)+body.path*2.2
		var at := body.global_position+UP*(0.179+(0.104*absf(sin(phase)) if dry else 0.022))
		for j in 13:
			var a := at+d*(0.263-0.091*j)+side*sin(phase-0.687*j)*(0.017+0.011*j)
			var size := 0.205-0.009*j
			if dry:
				a += UP*0.091*sin(phase+0.5*j)
			out.append(VoxelShape.cube(a,size,LAGOON if body.frozen else (RUST if j%3 else UMBER),0.34))
			out.append(VoxelShape.cube(a+UP*(size*0.5),size*0.47,FOAM,0.87))
			if j>=3 and j<=7:
				Ink.line(out,a+UP*0.101,a+UP*(0.29-0.024*(j-3))-d*0.067,0.079,FOAM if body.frozen else COPPER,0.61)
			if body.frozen and j%2==0:
				out.append(VoxelShape.cube(a+UP*0.113,0.226,FOAM,0.63))
			if j==1:
				for sign_: float in [-1.0,1.0]:
					var eye := a+side*0.095*sign_+UP*0.052
					out.append(VoxelShape.cube(eye,0.076,COPPER,1.14))
					out.append(VoxelShape.cube(eye+d*0.031+side*sign_*0.023,0.043,INK,0.0))
	if not dart.is_empty() and age<dart.until:
		Ink.line(out,dart.a,dart.b,0.14,RUST)
		Ink.line(out,dart.a+UP*0.062,dart.b+UP*0.05,0.055,FOAM,1.16)
	if age<veil_end:
		for at: Vector3 in posts:
			if not home.soaked(at):
				continue
			for i in 4:
				var root := at+across*(i*0.22-0.33)
				var height := 1.27+0.27*cos(i+t*7.2)
				Ink.line(out,root,root+UP*height,0.087,SEA[i%2],0.37)
				out.append(VoxelShape.cube(root+UP*height,0.097,FOAM,0.91))
