extends "res://scripts/duel/pairs/marrow_cast.gd"
## Physical loans are independent of the magnetised flesh. A shock
## clears the pull, releases the iron and conducts into plated ribs.
const Stock := preload("res://scripts/duel/pairs/rib_stock.gd")
const Screen := preload("res://scripts/duel/pairs/rib_screen.gd")
var racks := []
var used_metal := {}
var grits := []
var screen: Screen


func start() -> void:
	screen = Screen.new()
	screen.bind(self)
	super()


func _rack(at: Vector3,body: Guard=null,wearer: Fighter=null,site: Dictionary={}) -> Dictionary:
	for s: Dictionary in racks:
		if (body!=null and s.guard==body) or (wearer!=null and s.f==wearer) or (not site.is_empty() and is_same(s.site,site)):
			return s
	var s := {"guard":body,"f":wearer,"site":site,"at":at,"dir":flat_aim(),"items":[],"check":age,
		"end":age+float(cfg.plate_s),"jam":false}
	if spec.form=="imbue":
		s.end = age+spec.duration_s
	racks.append(s)
	return s


func _on_ribs(body: Guard) -> Dictionary:
	return _rack(body.global_position+UP*1.07,body)


func setup_site(q: Dictionary) -> void:
	if spec.form=="wall":
		_rack(q.at+UP*0.95,null,null,q)


func closed(q: Dictionary) -> void:
	for s: Dictionary in racks.duplicate():
		if is_same(s.site,q):
			_drop_rack(s)


func nova() -> void:
	super()
	_rack(source.torso.global_position,null,source)


func imbue() -> void:
	super()
	_rack(source.torso.global_position,null,source)


func rider(f: Fighter,p: VoxelPart,face: Vector3,d: Vector3,_k: float) -> void:
	var g: Guard
	if spec.form not in ["nova","imbue","wall"]:
		g = rouse(face,f)
	_iron(f,p,face,d,g)


func _iron(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,g: Guard) -> void:
	var link := Lodged.new(f,p,at,-d)
	note("magnetised",f.get_instance_id())
	if not link.holds():
		return
	var span := float(cfg.claim_s)
	var q := {"link":link,"f":f,"guard":g,"end":age+span,"goal":Vector3.INF,"check":age,"claimed":false}
	if spec.form in ["rune","imbue"] and not f is Creature and Iron.iron(self,f):
		var s: Dictionary
		if g!=null:
			s = _on_ribs(g)
		elif spec.form=="rune":
			s = _rack(at,null,null,{"rune":true})
		else:
			s = _rack(source.torso.global_position,null,source)
		var lease := control(f,span)
		if lease>0.0:
			q.claimed = true
			q.end = age+lease
			if Stock.strip(self,s,f):
				s.end = q.end
				for e: Dictionary in s.items:
					if e.f==f:
						e["until"] = q.end
				return
	grits.append(q)


func _pull(q: Dictionary,dt: float) -> void:
	var link: Lodged = q.link
	if age>=float(q.end) or not link.holds() or not _live_foe(q.f) or not mobile(q.f):
		grits.erase(q)
		return
	var f: Fighter = q.f
	var a := link.at()
	var g: Guard = q.guard
	if is_instance_valid(g):
		q.goal = g.global_position+UP*1.04
		if g.dead or not g.clear_to(a):
			return
	elif age>=float(q.check):
		q.check = age+float(cfg.check_s)
		q.goal = Field.attractor(self,f,a)
		if not q.goal.is_finite() and spec.form in ["rune","wall","imbue","nova"]:
			var best := Tuning.f("combo.disarm_max_m")
			for s: Dictionary in racks:
				var gap: float = a.distance_to(s.at)
				if not s.jam and gap<best and sees(a,s.at):
					best = gap
					q.goal = s.at
	if not q.goal.is_finite():
		return
	if not is_instance_valid(g) and not sees(a,q.goal):
		return
	var diff: Vector3 = (q.goal-a).slide(UP)
	if diff.length()>Tuning.f("combo.disarm_max_m") or diff.length()<0.21:
		return
	if not q.claimed:
		var span := control(f,float(q.end)-age)
		if span<=0.0:
			grits.erase(q)
			return
		q.claimed = true
		q.end = age+span
	var v := (diff*5.2).limit_length(float(cfg.draw_mps))
	if carry(f,v,14.8,dt):
		if not link.part.freeze:
			var correction := (v-link.part.linear_velocity.slide(UP)).limit_length(5.29*dt*float(home.room.yields(f)))
			link.part.apply_central_impulse(correction*link.part.mass)
		if not told.has("tug"):
			note("tug",link.part)


func _beat_guard(body: Guard,dt: float) -> void:
	if body.used_hand:
		if age>=body.release_at:
			body.retire()
		return
	var s := _on_ribs(body)
	var f := choose(body)
	if f==null:
		return
	var point := collar(body,f)
	if not point.is_finite():
		return
	var speed := float(cfg.step_mps)/(1.0+0.089*_plates(s))
	if body.pursue(point,dt,speed,float(cfg.claw_m)) and rake(body,f,point):
		body.used_hand = true
		body.release_at = age+0.92
		if not s.jam and not used.has(f.get_instance_id()):
			_iron(f,body.grip_part,point,body.face,body)


func _plates(s: Dictionary) -> int:
	var count := 0
	for e: Dictionary in s.items:
		if e.ready and is_instance_valid(e.b) and not e.b is Weapon:
			count += 1
	return count


func _after_guard(dt: float) -> void:
	for q: Dictionary in grits.duplicate():
		_pull(q,dt)
	for s: Dictionary in racks.duplicate():
		if is_instance_valid(s.guard):
			s.at = s.guard.global_position+UP*1.07
			s.dir = s.guard.face
		elif age>=float(s.end):
			_drop_rack(s)
			continue
		elif is_instance_valid(s.f):
			if not s.f.alive or not is_instance_valid(s.f.torso):
				_drop_rack(s)
				continue
			s.at = s.f.torso.global_position
		if s.jam:
			continue
		if age>=float(s.check):
			s.check = age+float(cfg.check_s)
			Stock.collect(self,s)
		for e: Dictionary in s.items.duplicate():
			if age>=float(e.get("until",INF)):
				Stock.release(self,s,e)
		Stock.follow(self,s,dt)


func extra() -> bool:
	return not racks.is_empty() or not grits.is_empty() or super()


func lose_plate(s: Dictionary,e: Dictionary) -> void:
	Stock.release(self,s,e)
	note("shed_plate")


func _drop_rack(s: Dictionary) -> void:
	for e: Dictionary in s.items.duplicate():
		Stock.release(self,s,e)
	racks.erase(s)


func cut_loose(body: Guard) -> void:
	super(body)
	for s: Dictionary in racks.duplicate():
		if s.guard==body:
			_drop_rack(s)
	for q: Dictionary in grits.duplicate():
		if q.guard==body:
			grits.erase(q)


func _leave() -> void:
	for s: Dictionary in racks.duplicate():
		_drop_rack(s)
	grits.clear()


func harm_guard(body: Guard,amount: float,school: String) -> void:
	var s := _on_ribs(body)
	var n := _plates(s)
	if school=="lightning":
		_shock(s,amount)
		return
	var k := 1.0/(1.0+0.59*n)
	if amount>8.0 and n>0:
		for e: Dictionary in s.items.duplicate():
			if e.ready and is_instance_valid(e.b) and not e.b is Weapon:
				lose_plate(s,e)
				break
	super(body,amount*k,school)


func _shock(s: Dictionary,amount: float) -> void:
	if s.jam:
		return
	s.jam = true
	var plated: bool = _plates(s)>0 or s.items.any(func(e):return e.ready and e.b is Weapon)
	for e: Dictionary in s.items.duplicate():
		Stock.release(self,s,e)
	if is_instance_valid(s.guard):
		var g: Guard = s.guard
		g.hp -= amount*(2.0 if plated else 1.0)
		if g.hp<=0.0:
			g.retire()
	note("conducted" if plated else "scrambled")


func spark(at: Vector3,r: float) -> void:
	if retired:
		return
	for q: Dictionary in grits.duplicate():
		if not q.link.holds() or q.link.at().distance_to(at)<=r or (is_instance_valid(q.guard) and q.guard.gap(at)<=r):
			grits.erase(q)
			note("demagnetised")
	for s: Dictionary in racks.duplicate():
		if s.at.distance_to(at)<=r+0.43 or (is_instance_valid(s.guard) and s.guard.gap(at)<=r):
			_shock(s,0.34*Tuning.f("necromancy.skeleton_J"))


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if retired or school!="life":
		return
	for s: Dictionary in racks.duplicate():
		if s.at.distance_to(at)<=r+0.43:
			_drop_rack(s)
	for q: Dictionary in grits.duplicate():
		if not q.link.holds() or q.link.at().distance_to(at)<=r:
			grits.erase(q)


func iron_sites(list: Array,ignore: Fighter) -> void:
	if retired:
		return
	for q: Dictionary in grits:
		if q.f!=ignore and q.link.holds():
			list.append({"at":q.link.at(),"f":q.f})


func _decorate(out: Array,body: Guard,hands: PackedVector3Array) -> void:
	for p: Vector3 in hands:
		for j in 6:
			var d := UP.rotated(body.face,j*TAU/6.0)
			out.append(VoxelShape.cube(p+d*body.growth*0.127,body.growth*0.092,STEEL,0.31))


func _extras(out: Array) -> void:
	for q: Dictionary in grits:
		if not q.link.holds():
			continue
		var a: Vector3 = q.link.at()
		var xf: Transform3D = q.link.frame()
		for i in 10:
			var d := Vector3.RIGHT.rotated(UP,TAU*i/10.0)
			out.append(VoxelShape.cube(xf*(d*0.135),0.061,STEEL if i%2 else SOUL,0.26))
		if q.claimed and q.goal.is_finite():
			for j in 11:
				var u := j/11.0
				out.append(VoxelShape.cube(a.lerp(q.goal,u)+UP*0.21*sin(PI*u),0.043,STEEL,0.52))
	for s: Dictionary in racks:
		if not is_instance_valid(s.f):
			continue
		var side: Vector3 = s.dir.cross(UP)
		for j in 4:
			var a: Vector3 = s.at+s.dir*0.214+UP*(0.112*j-0.18)
			Anatomy.bone(out,a-side*0.25,a+side*0.25,0.069)


func _wall_art(out: Array,at: Vector3,across: Vector3,_t: float,primed: bool) -> void:
	var h := 0.25 if primed else 1.48
	Anatomy.bone(out,at,at+UP*h,0.118,Fingers.BONE)
	for j in 5:
		for s: float in [-1.0,1.0]:
			var a := at+UP*h*(0.25+j*0.16)
			var elbow := a+across*s*0.32+UP*0.08
			Anatomy.bone(out,a,elbow,0.082)
			Anatomy.bone(out,elbow,elbow+flat_aim()*0.24,0.079,STEEL)
