extends "res://scripts/duel/pairs/rescue_seed.gd"
## The seed sets a fixed root on a real surface. Metal is pulled toward
## that one stem. Removing a barb from an ally never tears it a second time.
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const STEEL := Color("b9dadf")
const SAP := Color("74ef8b")
const Knot := preload("res://scripts/duel/pairs/suture_knot.gd")
var bare_ties := []
var pulls := {}
var lifts := []
var stripped := {}
var suction := 0.0


func palette() -> Array:
	return [Color("2f6247"),SAP,STEEL,Color("e6cf80")]


func _piece(p: SolidPieces.Piece) -> bool:
	return p.school in ["metal","blades"] or p.mat.begins_with("metal") or p.cls=="metal"


func _treat(f: Fighter,p: VoxelPart) -> bool:
	if not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
		return false
	if Suture.close(p):
		note("closed",p.part_name)
	lifts.append({"a":p.global_position,"born":age})
	note("freed",p.part_name)
	cue("brand_clang",p.global_position)
	return true


func _extract(f: Fighter) -> void:
	var once := spec.form=="beam"
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.severed and not part.missing and part.has_meta(&"ord_bone_pin"):
			var brace: Node = part.get_meta(&"ord_bone_pin")
			if is_instance_valid(brace) and brace.extract() and _treat(f,part) and once:
				return
	for other: Node in home._alive():
		if other==self or other.retired or other.spec==null:
			continue
		if other.spec.subject=="metal" and other.has_method(&"shrink_back") and "changes" in other:
			for q: Dictionary in other.changes.values():
				if q.get("f")!=f or not q.has("weight") or not is_instance_valid(q.get("p")):
					continue
				var limb: VoxelPart = q.p
				if q.get("piece")!=null and (q.piece.state!=SolidPieces.LODGED or q.piece.part!=limb):
					continue
				other.shrink_back(q)
				if _treat(f,limb) and once:
					return
		if other.spec.subject=="metal" and other.has_method(&"_drop") and "slugs" in other:
			for s: Dictionary in other.slugs:
				if s.get("f")==f and s.has("fell") and not s.fell and is_instance_valid(s.get("part")):
					other._drop(s,"rescued")
					if _treat(f,s.part) and once:
						return
		if other.spec.subject=="blades" and "line" in other and other.line is Node:
			var barb: Node = other.line
			if is_instance_valid(barb) and barb.has_method(&"release") and "part" in barb and "f" in barb and barb.f==f and not barb.done:
				barb.release("rescued")
				if _treat(f,barb.part) and once:
					return
	for p: SolidPieces.Piece in court.solid.lodged_on(f):
		if not _piece(p) or not is_instance_valid(p.part):
			continue
		var limb: VoxelPart = p.part
		court.solid._fall_out(p,true)
		p.vel += UP*float(cfg.free_mps)
		if _treat(f,limb) and once:
			return


func aid(f: Fighter,_p: VoxelPart,_flat: Vector3) -> void:
	if Suture.friendly(self,f):
		var id := f.get_instance_id()
		var previous := lifts.size()
		if age>=float(stripped.get(id,-1.0)):
			_extract(f)
			stripped[id] = age+float(cfg.strip_s)
		if spec.form=="beam" or (spec.form=="rune" and lifts.size()==previous):
			assisted.erase(id)


func imbue() -> void:
	super()
	_assist(source)


# Each entry names a real piece of worn metal or a held weapon.
# A replacement on the same hinge does not inherit the original pull.
func _fittings(f: Fighter) -> Array:
	var list := []
	var plate := Iron.armour(f)
	if is_instance_valid(plate):
		for ad: Dictionary in plate.get_meta(&"armor",[]):
			if ad.mat in Iron.METAL and 1 in ad.on:
				list.append({"part":plate,"armor":ad})
				break
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.missing and not part.severed and part.has_meta(&"ord_bone_pin"):
			var pin: Node = part.get_meta(&"ord_bone_pin")
			if is_instance_valid(pin):
				list.append({"part":part,"pin":pin})
	if not f is Creature:
		for side: String in ["L","R"]:
			var weapon: Weapon = f.weapons.get(side)
			var arm: VoxelPart = f.by_name.get("forearm"+side)
			if is_instance_valid(weapon) and is_instance_valid(arm) and not arm.missing and not arm.severed:
				list.append({"part":arm,"weapon":weapon,"side":side})
	return list


func _worn(f: Fighter,token: Dictionary) -> bool:
	var part: VoxelPart = token.part
	if not is_instance_valid(part) or part.missing or part.severed or part.fighter!=f:
		return false
	if token.has("weapon"):
		return is_instance_valid(token.weapon) and f.weapons.get(token.side)==token.weapon
	if token.has("pin"):
		return is_instance_valid(token.pin) and part.has_meta(&"ord_bone_pin") and part.get_meta(&"ord_bone_pin")==token.pin
	for ad: Dictionary in part.get_meta(&"armor",[]):
		if is_same(ad,token.armor) and ad.mat in Iron.METAL and 1 in ad.on:
			return true
	return false


func received(f: Fighter,_p: VoxelPart,at: Vector3,d: Vector3,_k: float) -> void:
	var anchor := seat if seat.is_finite() else ground(at-d*float(cfg.trail_m),2.83)
	if not anchor.is_finite() or not sees(at,anchor+UP*0.21):
		return
	var links := _fittings(f)
	if links.is_empty():
		# A bare foot can be caught in place, never towed by its flesh.
		if mobile(f) and not used.has(f.get_instance_id()):
			var tie := Knot.bind(self,f,1.0,float(cfg.draw_s))
			if is_instance_valid(tie):
				used[f.get_instance_id()] = true
				bare_ties.append(tie)
		return
	var span := control(f,float(cfg.draw_s))
	if span<=0.0:
		return
	var id := f.get_instance_id()
	pulls[id] = {"id":id,"f":f,"gear":[],"links":links,"a":anchor,"born":age,"end":age+span,"left":float(cfg.max_dv)}
	note("root",anchor)
	cue("root_creep",anchor)


func _loosen(q: Dictionary,why: String) -> void:
	pulls.erase(q.id)
	note(why,q.id)
	cue("root_snap",q.a)


func _tug(q: Dictionary,dt: float) -> void:
	if age>=float(q.end) or not is_instance_valid(q.f) or not eligible(q.f) or not mobile(q.f) or float(q.left)<0.001:
		_loosen(q,"released")
		return
	q.links = q.links.filter(func(token):return _worn(q.f,token))
	q.gear.clear()
	for token: Dictionary in q.links:
		if not q.gear.has(token.part):
			q.gear.append(token.part)
	if q.gear.is_empty():
		_loosen(q,"escaped")
		return
	var anchor: Vector3 = q.a+UP*0.21
	var delta: Vector3 = (anchor-q.f.torso.global_position).slide(UP)
	if delta.length()>float(cfg.reach_pull_m) or not sees(anchor,q.f.torso.global_position):
		_loosen(q,"escaped")
		return
	if delta.length()<0.095:
		return
	var dv := minf(float(q.left),float(cfg.draw_mps2)*dt*clampf(delta.length(),0.15,1.0))
	dv *= clampf(home.room.yields(q.f),0.0,1.0)
	var direction := delta.normalized()
	var live := false
	for part: VoxelPart in q.gear:
		if not is_instance_valid(part) or part.missing or part.severed or part.freeze or part.fighter!=q.f or not sees(anchor,part.global_position):
			continue
		live = true
		part.apply_central_impulse(direction*dv*part.mass)
	if not live:
		_loosen(q,"escaped")
		return
	if not q.gear.has(q.f.torso) and not q.f.torso.freeze:
		q.f.torso.apply_central_impulse(direction*dv*q.f.torso.mass*0.52)
	q.left -= dv
	note("tow",direction)


func upkeep(dt: float) -> void:
	super(dt)
	bare_ties = bare_ties.filter(func(tie):return is_instance_valid(tie) and not tie.done)
	lifts = lifts.filter(func(q):return age-float(q.born)<0.41)
	for q: Dictionary in pulls.values():
		_tug(q,dt)
	if spec.form=="imbue" and coat>0.0 and age>=float(stripped.get(source.get_instance_id(),-1.0)):
		aid(source,source.torso,flat_aim())
	if spec.form!="raise" or age<suction or roots.is_empty():
		return
	suction = age+float(cfg.read_s)
	var target: Vector3 = roots.front().at+UP*0.22
	for p: SolidPieces.Piece in court.solid.live():
		if p.state not in [SolidPieces.LOOSE,SolidPieces.REST] or not _piece(p) or p.has_meta(&"catcher_hold"):
			continue
		var delta := target-p.pos
		if delta.length()>float(cfg.raise_m) or delta.length()<0.26 or not sees(target,p.pos):
			continue
		p.state = SolidPieces.LOOSE
		p.ground = false
		p.vel = p.vel.move_toward(delta.normalized()*float(cfg.free_mps),0.38)
		note("loose",p.id)


func _cut(a: Vector3,b: Vector3,r: float,why: String) -> void:
	for tie: Node in bare_ties:
		Knot.cut(self,tie,a,b,r,why)
	for q: Dictionary in pulls.values():
		var stem: Vector3 = q.a+UP*0.21
		var close := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(stem,a,b)
		if close.distance_to(stem)<r+0.37 and sees(close,stem):
			_loosen(q,why)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	super(a,b,r)
	_cut(a,b,r,"cut")


func flame(at: Vector3,r: float) -> void:
	super(at,r)
	_cut(at,at,r,"burnt")


func spark(at: Vector3,r: float) -> void:
	_cut(at,at,r,"grounded")


func extra() -> bool:
	return super() or not bare_ties.is_empty() or not pulls.is_empty() or not lifts.is_empty()


func stop_all() -> void:
	super()
	for tie: Node in bare_ties:
		if is_instance_valid(tie) and not tie.done:
			tie.release("gone")
	bare_ties.clear()
	pulls.clear()
	lifts.clear()


func paint(out: Array) -> void:
	if spec.form!="wall":
		super(out)
		return
	# Each warning grows at the real planting site. At bloom its live actor takes over.
	var across := flat_aim().cross(UP)
	for site: Dictionary in marks:
		var foot: Vector3 = site.at+UP*0.055
		var reach := clampf(float(site.r)*0.63,0.32,0.55)
		var pulse := 0.65 if quiet else clampf((age-float(site.born))/maxf(0.01,float(site.due)-float(site.born)),0.0,1.0)
		var yoke := foot+UP*(0.16+0.09*pulse)
		Ink.line(out,foot,yoke,0.10,Hedge.BARK,0.15)
		for sign_ in [-1.0,1.0]:
			var arm: Vector3 = across*sign_*reach*0.56
			var pole := yoke+arm+UP*(0.36+0.12*pulse)
			Ink.line(out,yoke,yoke+arm,0.102,SAP,0.47)
			Ink.line(out,yoke+arm,pole,0.105,STEEL,0.73)
			out.append(VoxelShape.cube(pole,0.138,Hedge.GOLD if sign_>0.0 else SAP,1.10))
			out.append(VoxelShape.cube(pole+(UP-arm)*0.18*(1.0-pulse),0.065,STEEL,1.0))
	details(out)


func details(out: Array) -> void:
	if held>=0.0 and not retired and not jet.is_empty():
		for segment in 8:
			var stem_a: Vector3 = jet.from.lerp(jet.to,segment/8.0)
			var stem_b: Vector3 = jet.from.lerp(jet.to,(segment+1)/8.0)
			Ink.line(out,stem_a,stem_b,0.084,SAP if segment%4==1 else STEEL,1.09)
	if spec.form=="wall":
		var pole_axis := flat_aim().cross(UP)
		var sway := 0.0 if quiet else age
		for stem: Dictionary in roots:
			var rise := Hedge.height(self,stem)
			if rise<0.22 or not Hedge.living(self,stem):
				continue
			var phase := int(stem.i)
			var lean := flat_aim().rotated(UP,2.41*phase)
			var socket: Vector3 = stem.at+UP*(0.041+rise)+lean*(float(stem.r)*0.46+0.059*sin(sway*3.21+phase))
			var pole_scale := minf(1.0,rise/float(stem.high))
			for polarity: float in [-1.0,1.0]:
				var elbow := socket+pole_axis*polarity*0.23*pole_scale
				var pole := elbow+UP*0.29*pole_scale
				Ink.line(out,socket,elbow,0.102,STEEL,0.71)
				Ink.line(out,elbow,pole,0.102,STEEL,0.71)
				Ink.line(out,pole,pole+UP*0.13*pole_scale,0.109,SAP if polarity>0.0 else Color("ffbd77"),1.17)
	super(out)
	for q: Dictionary in pulls.values():
		var apex: Vector3 = q.a+UP*0.23
		for n in 5:
			var dir := flat_aim().rotated(UP,n*TAU/5.0)
			Ink.line(out,q.a+dir*0.34+UP*0.064,apex,0.078,Hedge.BARK)
			Ink.line(out,apex,apex+dir*0.16+UP*0.17,0.064,STEEL,0.84)
		for part: VoxelPart in q.gear:
			if not is_instance_valid(part):
				continue
			var point := part.global_position
			for i in 6:
				var u := fmod(i/6.0+age*1.3,1.0)
				Ink.line(out,point.lerp(apex,u),point.lerp(apex,minf(u+0.077,1.0)),0.049,SAP if i%2 else STEEL,1.09)
	for drop: Dictionary in lifts:
		var tip: Vector3 = drop.a+UP*(age-float(drop.born))*1.21
		Ink.line(out,drop.a,tip,0.044,SAP,0.79)
		Ink.line(out,tip,tip+UP*0.12,0.081,STEEL,0.91)
