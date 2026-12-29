extends "res://scripts/duel/pairs/thicket_cast.gd"
## The paid line is cuttable until its tip reaches the seed. The curled
## creature owns a solid hull and spends one shallow cut per attacker.
var roots := []
var shells := []


func _plant(goal: Vector3) -> void:
	var a := feet_point()
	if not a.is_finite() or not goal.is_finite():
		return
	var delta := (goal-a).slide(UP).limit_length(float(cfg.beam_m))
	if delta.length()<0.11:
		delta = flat_aim()*0.47
	roots.append({"a":a,"b":a+delta,"dir":delta.normalized(),"trail":[a],"until":age+1.38})
	note("root",a)
	cue("root_creep",a)


func bolt() -> void:
	_plant(ev.tip+ev.aim_dir*clampf(ev.tip.distance_to(ev.lock_point),0.51,float(cfg.beam_m)))


func burst() -> void:
	_plant(start_at+flat_aim()*clampf(flat_gap(source,ev.lock_point),0.88,float(cfg.burst_m)))


func waterway() -> void:
	if jet.hit.get("ward",false):
		# The first pane stops the Ray before a root can take hold.
		var f: Fighter = jet.hit.get("fighter")
		if can_bite(f):
			warded(f,jet.dir,jet.to,"nature")
		return
	_plant(jet.to)


func wall() -> void:
	for x: int in [-1,1]:
		var a := spot_ahead()
		if a.is_finite():
			_plant(a+across*x*0.61-flat_aim()*0.39)


func nova() -> void:
	for i: int in [-1,1]:
		send(start_at+across*0.72*i,flat_aim(),float(cfg.pet_s),true)


func raise() -> void:
	send(start_at+flat_aim()*0.76,flat_aim(),INF)


func created(body: Runner) -> void:
	if spec.form in ["wall","nova","imbue"]:
		curl(body)
	if spec.form=="wall":
		body.ready_at = age+float(cfg.arm_s)
	elif spec.form=="beam":
		body.route.poke = age+0.25


func curl(body: Runner) -> void:
	if body.dead or retired or age<body.timer:
		return
	body.timer = age+Tuning.f("combo.nature_beasts.curl_s")
	cue("root_creep",body.global_position)
	note("curled",body.get_instance_id())


func _open(q: Dictionary) -> void:
	roots.erase(q)
	var a: Vector3 = q.a
	shells.append({"at":a,"start":age,"face":q.dir,"trail":q.trail})
	if not blocked.is_empty() or not Fold.Slots.enough(self):
		return
	make_pet(a,q.dir,float(cfg.pet_s))


func _race(q: Dictionary,dt: float) -> void:
	var current: Vector3 = q.a
	var delta := ((q.b as Vector3)-current).slide(UP)
	var move := minf(delta.length(),float(cfg.root_mps)*dt)
	var tip := ground(current+q.dir*move+UP*0.064,0.54)
	if not tip.is_finite() or absf(tip.y-current.y)>float(cfg.step_m) or age>=float(q.until) or not sees(current+UP*0.124,tip+UP*0.124):
		note("stranded",current)
		roots.erase(q)
		return
	q.a = tip
	if tip.distance_to(q.trail.back())>0.16:
		q.trail.append(tip)
	for f: Fighter in others():
		if not can_bite(f) or f.in_air() or flat_gap(f,tip)>float(cfg.root_m) or stamps.has(f.get_instance_id()):
			continue
		var p := brushes(f,tip+UP*0.31,1.35) if f is Creature else leg(f)
		if not is_instance_valid(p) or p.global_position.y>tip.y+1.29 or not sees(tip+UP*0.139,p.global_position):
			continue
		if injure(f,p,p.global_position,q.dir+UP*0.48,float(cfg.root_k),float(cfg.kick_mps),false,true):
			note("sprout",p)
			_open(q)
		else:
			roots.erase(q)
		return
	if move>=delta.length()-0.008:
		_open(q)


func _spines(body: Runner) -> void:
	var a := body.global_position+UP*0.32
	for f: Fighter in others():
		if not can_bite(f,body.prey) or body.route.retaliated.has(f.get_instance_id()):
			continue
		var p := brushes(f,a,float(cfg.thorn_m))
		if not is_instance_valid(p) or not body.clear_line(a,p.global_position):
			continue
		var grab: bool = f.holding!=null and f.holding.get("target")==body
		var swing := false
		for side: String in ["L","R"]:
			if not f is Creature and f.hand_works(side) and f.hand_world(side).distance_to(a)<float(cfg.thorn_m) and (float(f.swing_hold[side])>0.0 or float(f.thrust_amt[side])>0.19):
				p = f.arm[side].fore
				swing = true
				break
		if grab or swing or (not f is Creature and f.kick_strike()):
			curl(body)
		if body.timer<=age:
			continue
		var d := (p.global_position-a).slide(UP)
		if injure(f,p,p.global_position,d,float(cfg.curl_k),1.16,true):
			body.route.retaliated[f.get_instance_id()] = true
			note("thorn",p)
			if spec.form=="imbue":
				body.retire("spent")
				return


func before_step(dt: float) -> void:
	for q: Dictionary in roots.duplicate():
		_race(q,dt)
	shells = shells.filter(func(q):return age-q.start<0.358)


func advance(pet: Fold,dt: float) -> void:
	if not trap.is_empty():
		return
	var body := pet as Runner
	_spines(body)
	if body.dead or age<body.timer:
		return
	var q := body.target(float(cfg.guard_m if spec.form=="raise" else cfg.seek_m),true)
	if q.is_empty():
		return
	if q.gap>float(cfg.bite_m):
		follow(body,q.at,float(cfg.run_mps)*(1.42 if age<body.route.poke else 1.0),dt)
		return
	var f: Fighter = q.f
	if injure(f,q.p,q.at,body.face,float(cfg.hit_k),float(cfg.kick_mps),true):
		note("bite",q.p)
		spent[f.get_instance_id()] = true
		body.retire("spent")
	elif blocked.has(f.get_instance_id()):
		body.retire("repelled")


func _prune(a: Vector3,b: Vector3,r: float,fire: bool) -> void:
	for q: Dictionary in roots.duplicate():
		for p: Vector3 in q.trail+[q.a]:
			var at := p+UP*0.12
			var nearest := Geometry3D.get_closest_point_to_segment(at,a,b) if not a.is_equal_approx(b) else a
			if at.distance_to(nearest)<=r+0.115:
				roots.erase(q)
				note("burned" if fire else "severed",at)
				break
	for body: Runner in pets.duplicate():
		if near_body(body,a,b,r):
			if fire:
				body.retire("burned")
			else:
				curl(body)


func flame(at: Vector3,r: float) -> void:
	_prune(at,at,r,true)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	_prune(a,b,r,false)


func retire() -> void:
	roots.clear()
	shells.clear()
	super()


func busy() -> bool:
	return not roots.is_empty() or not shells.is_empty() or super()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in roots+shells:
		for i in range(1,q.trail.size()):
			var tip: Vector3 = q.trail[i]+UP*0.115
			Ink.line(out,q.trail[i-1]+UP*0.101,tip,0.107,ROOT)
			if i%2==0:
				Ink.line(out,tip,tip+across*(0.123 if i%4==0 else -0.123)+UP*0.157,0.081,LEAF)
	for q: Dictionary in shells:
		var k := clampf((age-q.start)/0.3,0.0,1.0)
		for i in 5:
			var d: Vector3 = q.face.rotated(UP,i*TAU/5.0)
			Ink.line(out,q.at+UP*0.1,q.at+d*(0.16+0.32*k)+UP*0.52*(1.0-k),0.158,LEAF)
	for body: Runner in pets:
		if not body.exposed:
			continue
		var d := body.face
		var side := d.cross(UP)
		var k := clampf((body.timer-age)*12.0,0.0,1.0)
		var at := body.global_position+UP*0.359
		var spin := 0.0 if quiet else body.angle
		for i in 11:
			var axis := d.rotated(side,spin+i*TAU/11.0)
			var a := at+axis*0.171
			Ink.line(out,a-side*0.157,a+side*0.157,0.135,RUST if i%2==0 else ROOT)
			for s: int in [-1,1]:
				var tip: Vector3 = a+axis*(0.135+k*0.159)+side*s*0.183
				Ink.line(out,a+side*s*0.077,tip,0.059,BONE)
				out.append(VoxelShape.cube(tip,0.04,LIME,0.43))
		var nose := at+d*0.211*(1.0-k)
		out.append(VoxelShape.cube(nose,0.229,SHADE,0.0))
		for s: int in [-1,1]:
			out.append(VoxelShape.cube(nose+side*s*0.068+d*0.116,0.043,LIME,0.7))
