extends "res://scripts/duel/pairs/rib_weight.gd"
## A single moving well in a destructible chest. Field positions, sight
## tests, loose mass and drawing all read the same skeleton transform.
var heart := {}
var tugs := {}
var lifted := {}
var bent := {}


func _point_art(t: float,_speed: float) -> Array:
	var out := []
	Rib.bone(out,Vector3.FORWARD*0.54,Vector3.BACK*0.45,0.113)
	for s: float in [-1.0,1.0]:
		for i in 10:
			var r := 0.056+sin(i*PI/9)*0.104
			var d := UP.rotated(Vector3.FORWARD,i*0.52+(0.0 if quiet else t*5.0))*s
			out.append(VoxelShape.cube(Vector3.FORWARD*(0.29-i*0.063)+d*r,0.084,IRIS if i%3 else INK,0.34))
	return out


func _spear(dir: Vector3,k: float) -> void:
	var p := throw_body("necromancy",budget*k,_pierce.bind(k),_point_art,ev.tip,dir,float(cfg.speed_mps))
	if p==null:
		return
	p.kind = "blunt"
	p.hits = p.bounces+1
	p.can_sever = false
	p.g = 0.0
	p.g_after = 0.0
	p.radius = float(cfg.spear_m)
	p.clash_r = p.radius+0.016
	note("spear",p.id)


func bolt() -> void:
	_spear(ev.aim_dir,1.0)


func burst() -> void:
	for i: int in [0,-1,1]:
		_spear(ev.aim_dir.rotated(UP,i*0.217),0.56 if i==0 else 0.22)


func nova() -> void:
	_point(feet_point(),float(cfg.nova_m),0.76,0.09)


func _pierce(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false):
		note("ward")
		return
	if not is_instance_valid(source) or not source.alive or p.caster!=source:
		return
	var f := hit.get("fighter") as Fighter
	if f!=null and not _impact_bone(f,hit.part,hit.at,hit.dir,k):
		return
	var a: Vector3 = hit.at+hit.normal*0.092
	var foot := ground(a)
	if foot.is_finite() and sees(a,foot+UP*0.07):
		_point(foot,float(cfg.bolt_m),k)


func _impact_bone(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,k: float) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
		return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f,d,at,"necromancy"):
		return false
	var h := blow(f,p,at,d,budget*float(cfg.hit_k)*k,"necromancy")
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*clampf(sqrt(k*spec.power),0.68,1.0))
	var speed := float(cfg.push_mps)*clampf(sqrt(k*spec.power),0.7,1.0)
	var across := d.slide(UP).normalized()
	pay_off(f,flat_aim() if across.is_zero_approx() else across,speed/maxf(0.1,Tuning.f("knockback.gain_hit")),Rib.print_of(),"necromancy")
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	return true


func _open(q: Dictionary) -> void:
	if _denied(q.at):
		return
	q.t = age
	q["end"] = age+(float(cfg.fence_s) if spec.form=="wall" else float(cfg.post_s))
	q.radius = float(cfg.draw_m) if spec.form not in ["nova","imbue","wall"] else float(q.r)
	fields.append(q)
	var origin: Vector3 = q.at+UP*0.87
	for f: Fighter in others():
		if not eligible(f,q.single) or struck.has(f.get_instance_id()) or flat_gap(f,q.at)>float(q.r):
			continue
		var p := brushes(f,origin,float(q.r)+0.73) if f is Creature else f.torso
		if not is_instance_valid(p):
			continue
		var at := p.to_global(p.to_local(origin).clamp(-p.half_ext,p.half_ext))
		if not sees(origin,at) or absf(at.y-origin.y)>1.51:
			continue
		var toward: Vector3 = origin-at if spec.form=="nova" else flat_aim()
		if spec.form=="imbue":
			toward = source.torso.global_position-at
		_impact_bone(f,p,at,toward,float(q.k))
	if spec.form=="wall":
		_fence(q)
		if not is_instance_valid(q.get("rail")):
			finish(q)
	elif spec.form not in ["nova","imbue"] and not frame_used:
		# Bolt and Burst bring their own bone. Other forms must find a
		# cold loose piece or a real severed limb to mobilise the well.
		var stock := Rib.Hands.nearest(self,q.at,float(cfg.draw_m),true)
		if is_instance_valid(stock.get("part")) and (stock.part.has_meta(&"carried_bone") or not court.is_ancestor_of(stock.part)):
			stock = {}
		if stock.is_empty() and spec.form in ["bolt","burst"]:
			var chip := court.solid.spawn({"cls":"bone","mat":"bone_chunk","school":"necromancy","kind":"blunt",
				"cast":cast_id,"pos":q.at+UP*0.091,"size_m":0.14,"mass_kg":0.39,"can_sever":false})
			chip.hits = 1
			chip.state = SolidPieces.LOOSE
			chip.set_meta(&"unique_pair",self)
			stock = {"piece":chip,"part":null}
		if not stock.is_empty() and _rise(q,stock):
			heart = q
			q.end = age+float(cfg.life_s)
			note("walking",runner.global_position)
	if not told.has("opened"):
		cue("charge_hum_rise",origin)
	note("opened",origin)


func _centre(q: Dictionary) -> Vector3:
	if is_same(q,heart) and is_instance_valid(runner):
		return runner.global_position+UP*(1.03*runner.growth)
	if spec.form=="imbue":
		return source.torso.global_position
	return q.at+UP*0.78


func _clear_of_ribs(q: Dictionary,a: Vector3,b: Vector3,skip: RID=RID()) -> bool:
	if a.distance_squared_to(b)<0.0001:
		return true
	var excluded: Array[RID] = []
	if skip.is_valid():
		excluded.append(skip)
	if is_same(q,heart) and is_instance_valid(runner):
		excluded.append(runner.get_rid())
	elif is_instance_valid(q.get("rail")):
		excluded.append(q.rail.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(a,b,MASK,excluded)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _capture(q: Dictionary,f: Fighter,dt: float) -> void:
	var id := f.get_instance_id()
	if lifted.has(id) or not eligible(f,q.single) or not mobile(f) or f.in_air():
		return
	var a := _centre(q)
	var at := skin_at(f,a)
	var delta := (a-at).slide(UP)
	if delta.length()<0.29 or delta.length()>float(q.radius) or absf(at.y-a.y)>1.56 or not _clear_of_ribs(q,a,at):
		return
	if not used.has(id):
		var span := control(f,minf(float(cfg.draw_s),float(q.end)-age))
		if span>0.0:
			tugs[id] = {"spot":q,"until":age+span,"f":f}
			note("claimed",id)
	if not tugs.has(id) or not is_same(tugs[id].spot,q):
		return
	if age>=float(tugs[id].until):
		f.slow(dt*2.0,maxf(Tuning.f("combo.min_move_mult"),float(cfg.drag_k)))
		return
	var v := (delta*4.6).limit_length(float(cfg.draw_mps))
	if carry(f,v,float(cfg.haul_mps2),dt) and not told.has("drawn"):
		note("drawn",id)


func _debris(q: Dictionary) -> void:
	var a := _centre(q)
	var n := 0
	for p: SolidPieces.Piece in court.solid.pieces:
		if n>=10:
			break
		if p in thrown or p.state not in [SolidPieces.LOOSE,SolidPieces.REST] or p.heat>0.0 or p.energy or p.fade_s>0.0 or p.has_meta(&"catcher_hold"):
			continue
		var delta := a-p.pos
		if delta.length()>float(q.radius) or not _clear_of_ribs(q,a,p.pos):
			continue
		n += 1
		if p.cls=="bone" and is_same(q,heart) and is_instance_valid(runner) and runner.hp<runner_hp and delta.length()<0.62:
			if Rib.Hands.spend({"piece":p,"part":null}):
				runner.hp = minf(runner_hp,runner.hp+runner_hp*float(cfg.mend_k))
				note("mended",p.id)
				cue("bone_click",a)
			continue
		if delta.length()<0.39:
			continue
		p.hits = maxi(1,p.hits)
		p.ground = false
		p.state = SolidPieces.LOOSE
		p.vel = (delta*7.6).limit_length(float(cfg.crumb_mps))
		if not told.has("debris"):
			note("debris",p.id)
	for node: Node in get_tree().get_nodes_in_group(&"ammo"):
		var b := node as Breakable.Piece
		if b==null or b.freeze or not b.visible or not court.is_ancestor_of(b) or b.has_meta(&"hour_debris") or b.has_meta(&"ord_scavenged"):
			continue
		var delta := a-b.global_position
		if delta.length()<0.47 or delta.length()>float(q.radius) or not _clear_of_ribs(q,a,b.global_position,b.get_rid()):
			continue
		var dv := (delta*3.0).limit_length(float(cfg.crumb_mps))-b.linear_velocity
		b.apply_central_impulse(dv.limit_length(0.91)*b.mass)
		n += 1
		if n>=12:
			break


func _bend(dt: float) -> void:
	for p: SolidPieces.Piece in court.solid.pieces:
		if p.state!=SolidPieces.FLY or p.caster==source or p.ward_hit or p.has_meta(&"catcher_hold") or p.vel.length()<0.12:
			continue
		var best := float(cfg.bend_m)
		var goal := Vector3.INF
		for q: Dictionary in fields:
			if not is_instance_valid(q.get("rail")):
				continue
			var a := _centre(q)
			if a.distance_to(p.pos)<best and (a-p.pos).dot(p.vel)>0.0 and _clear_of_ribs(q,a,p.pos):
				best = a.distance_to(p.pos)
				goal = a
		if not goal.is_finite():
			continue
		var speed := p.vel.length()
		var dv := (p.pos.direction_to(goal)*speed-p.vel).limit_length(dt*float(cfg.bend_mps2))
		if dv.length_squared()<0.00001:
			continue
		p.vel = (p.vel+dv).normalized()*speed
		p.basis = SolidPieces.basis_fwd(p.vel)
		if not bent.has(p.id):
			bent[p.id] = true
			note("bent",p.id)


func refresh(q: Dictionary,dt: float,read: bool) -> void:
	if is_same(q,heart) and is_instance_valid(runner):
		q.at = runner.global_position
		if runner.growth<0.42:
			return
	if spec.form=="imbue":
		q.at = feet_point()
		q.radius = float(cfg.coat_m)+0.31
	for f: Fighter in others():
		_capture(q,f,dt)
	if read and spec.form!="imbue":
		_debris(q)


func after(dt: float) -> void:
	super(dt)
	if spec.form=="wall" and not fields.is_empty():
		_bend(dt)
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")


func closed(q: Dictionary) -> void:
	for id: int in tugs.keys():
		if is_same(tugs[id].spot,q):
			tugs.erase(id)
	if is_same(q,heart):
		heart = {}
		if is_instance_valid(runner):
			runner.retire()
	super(q)


func dismiss(g: Guard) -> void:
	super(g)
	if not heart.is_empty():
		finish(heart)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if retired:
		return
	if school=="levitation":
		for f: Fighter in others():
			if brushes(f,at,r)!=null:
				var id := f.get_instance_id()
				lifted[id] = true
				tugs.erase(id)
				note("freed",id)
	elif school=="life":
		for q: Dictionary in fields.duplicate():
			if _centre(q).distance_to(at)<r+0.36:
				finish(q)
				note("dust",at)
		for p: SolidPieces.Piece in thrown:
			if p.in_flight() and p.pos.distance_to(at)<=r+p.radius:
				p.state = SolidPieces.GONE
				note("dust",at)
		if coat>0.0 and source.torso.global_position.distance_to(at)<r+0.53:
			coat = 0.0


func _spiral(out: Array,centre: Vector3,axis: Vector3,k: float) -> void:
	var t := 0.0 if quiet else age*5.9
	var side := axis.cross(UP)
	out.append(VoxelShape.cube(centre,0.252*k,INK,0.08))
	for hand: float in [-1.0,1.0]:
		for j in 17:
			var u := float(j)/16
			var a := u*4.81+t
			var v := (UP*cos(a)+side*sin(a))*hand
			var pt := centre+v*k*(0.393-0.284*u)+axis*0.13*k
			out.append(VoxelShape.cube(pt,k*(0.072+0.024*u),IRIS if j%4 else Rib.Hands.IVORY,0.64))


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in fields:
		var a := _centre(q)
		if is_same(q,heart) and is_instance_valid(runner):
			_spiral(out,a+runner.face*0.19,runner.face,runner.growth)
		else:
			_spiral(out,a,flat_aim(),0.82 if spec.form=="wall" else 1.02)
		if spec.form!="wall":
			for i in 7:
				var u := 0.51 if quiet else fposmod(age*1.43+i*0.37,1.0)
				var d := Vector3.RIGHT.rotated(UP,TAU*i/7.0)
				var pt := a+d*(1.0-u)*float(q.radius)*0.9-UP*(1.0-u)*0.53
				Rib.bone(out,pt,pt+d*0.19,0.062)
	for q: Dictionary in marks:
		_spiral(out,q.at+UP*0.36,flat_aim(),0.57)
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		_spiral(out,source.torso.global_position+flat_aim()*0.22,flat_aim(),0.68)


func glows() -> Array:
	var lights := []
	for q: Dictionary in fields:
		lights.append({"at":_centre(q),"e":1.47,"r":1.86,"c":IRIS})
		if lights.size()>=2:
			break
	return lights
