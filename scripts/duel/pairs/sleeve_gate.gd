extends "res://scripts/duel/pairs/living_scale.gd"
## Size before Space. A smaller mouth admits only the casting hand.
## A large one admits a single vertical drop after a marked escape beat.
const Transit := preload("res://scripts/duel/pairs/portal_transit.gd")
const Cargo := preload("res://scripts/duel/pairs/portal_cargo.gd")
const Lip := preload("res://scripts/duel/pairs/portal_lip.gd")
const Hand := preload("res://scripts/duel/pairs/wand_fastener.gd")
const KEY := &"ord_sleeve"
const COLORS := [Color("174467"),Color("27c4b8"),Color("eaf7e7"),Color("ffa351")]
var cuffs := {}
var announced := {}
var falling := {}
var passed_pieces := {}
var bundles := []
var blink := {}


func palette() -> Array:
	return COLORS


func _picture(t: float,_v: float,lens: Dictionary) -> Array:
	var out := []
	Lip.lip(out,Vector3.ZERO,Vector3.FORWARD,0.17*float(lens.k),0.0 if quiet else t,1.0)
	return out


func _open_above(f: Fighter) -> Vector3:
	if not is_instance_valid(f) or not is_instance_valid(f.torso):
		return Vector3.INF
	var foot := ground(f.torso.global_position)
	if not foot.is_finite():
		return Vector3.INF
	var high := foot+UP*float(cfg.exit_m)
	if not sees(f.torso.global_position,high):
		return Vector3.INF
	var probe := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.29
	probe.shape = sphere
	probe.transform = Transform3D(Basis.IDENTITY,high)
	probe.collision_mask = MASK
	if not get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty():
		return Vector3.INF
	return high


func _wrist(f: Fighter,p: VoxelPart,at: Vector3) -> void:
	if f.has_meta(KEY) or not at.is_finite():
		return
	var q := {"f":f,"part":p,"id":f.get_instance_id(),"exit":at}
	if not f is Creature:
		var w := Hand.wizard_of(self,f)
		if not is_instance_valid(w) or not is_instance_valid(w.held_wand()):
			return
		q["wiz"] = w
		q["rod"] = w.held_wand()
	var span := control(f,Tuning.f("combo.ring_size.arm_s"))
	if span<=0.0:
		return
	q["end"] = age+span
	cuffs[q.id] = q
	f.set_meta(KEY,self)
	note("threaded",q.id)
	cue("bubble_out",at)


func received(f: Fighter,p: VoxelPart,_at: Vector3,_d: Vector3,k: float) -> void:
	if spec.form=="rune":
		k = at_range(ev.tip.distance_to(f.torso.global_position))
	var spot := ground(f.torso.global_position)
	if not spot.is_finite() or not Transit.allowed(self,f):
		return
	var exit := _open_above(f)
	if not exit.is_finite():
		note("roof",spot)
		return
	if k<Tuning.f("combo.ring_size.body_scale"):
		_wrist(f,p,exit)
		return
	var id := f.get_instance_id()
	announced[id] = {"id":id,"f":f,"at":spot,"exit":exit,"due":age+float(cfg.warning_s),"r":0.95}
	note("announced",spot)
	cue("charge_hum_rise",spot)


func _remove(q: Dictionary) -> void:
	if is_instance_valid(q.f) and q.f.has_meta(KEY) and q.f.get_meta(KEY)==self:
		q.f.remove_meta(KEY)
	cuffs.erase(q.id)
	note("freed",q.id)


func _can_cast(q: Dictionary) -> bool:
	if retired or not is_instance_valid(q.f) or not eligible(q.f) or age>=float(q.end):
		return false
	return q.f is Creature or (is_instance_valid(q.wiz) and is_instance_valid(q.rod) and q.wiz.held_wand()==q.rod)


func launch_point(f: Fighter,tip: Vector3) -> Vector3:
	if retired or not cuffs.has(f.get_instance_id()):
		return tip
	var q: Dictionary = cuffs[f.get_instance_id()]
	if not _can_cast(q):
		return tip
	var up := _open_above(f)
	if not up.is_finite() or not sees(tip,up):
		return tip
	q.exit = up
	note("redirected",up)
	return up


func _drop(q: Dictionary) -> void:
	announced.erase(q.id)
	if not is_instance_valid(q.f) or not eligible(q.f):
		return
	var fl := Transit.begin(self,q.f,q.at,q.r)
	if fl.is_empty():
		note("missed_drop",q.id)
		return
	falling[q.id] = fl
	# A second pass may carry one existing loose piece beside the body.
	# Its own outlet is offset to keep the two swept volumes separate.
	var edge := flat_aim().cross(UP)*1.18
	var bundle := {"at":q.at+edge,"exit":fl.exit+edge,"stock":[]}
	Cargo.draw(self,bundle,q.at,1.36)
	if not bundle.stock.is_empty():
		bundles.append(bundle)


# The return through the floor uses the lowest support surface, not
# either shin selected from the spell number. Transit verified the floor.
func _support(f: Fighter, foot: Vector3) -> Dictionary:
	var choice := {}
	var low := INF
	var shins := RuneTrap.shins_of(f)
	for part: VoxelPart in f.parts:
		if not is_instance_valid(part) or part.missing or part.severed or part.freeze:
			continue
		if not f is Creature and not shins.is_empty() and part not in shins:
			continue
		var down := part.global_basis.transposed()*Vector3.DOWN
		var side := down.sign()
		for i in 3:
			if absf(down[i])<0.01:
				side[i]=0
		var at := part.to_global(side*part.half_ext)
		if at.y<low and absf(at.y-foot.y)<=0.42:
			choice={"part":part,"point":at}
			low=at.y
	return choice


func _land(fl: Dictionary) -> void:
	if not is_instance_valid(fl.f) or not eligible(fl.f):
		return
	var f: Fighter = fl.f
	var impact := _support(f,fl.foot)
	if impact.is_empty():
		return
	var p: VoxelPart = impact.part
	var h := blow(f,p,impact.point,-UP,Transit.fall_J(self,fl,0.31),"gravity")
	if h!=null:
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.pit_m)*0.51)
		note("landed",fl.foot)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if coat>0.0 and h.kind!="burn" and h.momentum()>0.0 and mantle_k>=Tuning.f("combo.ring_size.body_scale"):
		blink = {"due":age+0.068,"k":mantle_k}
	super(h,p)


func _step_free() -> void:
	blink.clear()
	if not is_instance_valid(ev.caster) or source is Creature or not mobile(source) or source.in_air() or source.holding!=null:
		return
	var dir := ev.caster.move_world.slide(UP).normalized()
	var a := ground(source.torso.global_position)
	if dir.is_zero_approx() or not a.is_finite() or DuelDodge.passing(source):
		return
	var goal := a
	for i in range(1,10):
		var p := ground(a+dir*float(cfg.blink_m)*i/9.0)
		if not p.is_finite() or absf(p.y-a.y)>0.12 or not Transit.Path.clear(self,source,a,p,0.0):
			break
		goal = p
	if a.distance_to(goal)>0.39:
		Transit.Path.move(self,{"f":source,"base":a,"to":goal,"rise":0.0,"bone":{}})
		note("blink",goal)


func upkeep(dt: float) -> void:
	if not blink.is_empty() and age>=float(blink.due):
		_step_free()
	for q: Dictionary in cuffs.values():
		if not _can_cast(q):
			_remove(q)
			continue
		q.exit = _open_above(q.f)
		if not (q.exit as Vector3).is_finite():
			_remove(q)
	for q: Dictionary in announced.values():
		if age>=float(q.due):
			_drop(q)
	for id: int in falling.keys():
		var fl: Dictionary = falling[id]
		var status := Transit.step(self,fl,dt)
		if not status.is_empty():
			falling.erase(id)
			if status=="landed":
				_land(fl)
	for q: Dictionary in bundles.duplicate():
		Cargo.step(self,q,dt)
		if q.stock.is_empty():
			bundles.erase(q)


func _seal(at: Vector3,r: float) -> void:
	for q: Dictionary in cuffs.values():
		if q.exit.distance_to(at)<=r+0.48 or (is_instance_valid(q.f) and q.f.torso.global_position.distance_to(at)<=r+0.59):
			_remove(q)
	for q: Dictionary in announced.values():
		if minf(q.at.distance_to(at),q.exit.distance_to(at))<=r+float(q.r):
			announced.erase(q.id)
			note("sealed",q.id)
	for fl: Dictionary in falling.values():
		if minf(fl.at.distance_to(at),fl.exit.distance_to(at))<=r+1.1:
			fl.soft = true
	for q: Dictionary in bundles.duplicate():
		if minf(q.at.distance_to(at),q.exit.distance_to(at))<=r+1.1:
			Cargo.close(self,q)
			bundles.erase(q)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if not retired and school in ["size","arcane"]:
		_seal(at,r)
		disperse(at,r)


func arcane(at: Vector3,r: float) -> void:
	if not retired:
		_seal(at,r)
		disperse(at,r)


func extra() -> bool:
	return not blink.is_empty() or not cuffs.is_empty() or not announced.is_empty() or not falling.is_empty() or not bundles.is_empty()


func stop_all() -> void:
	for q: Dictionary in cuffs.values():
		_remove(q)
	for q: Dictionary in falling.values():
		Transit.end(self,q)
	for q: Dictionary in bundles:
		Cargo.close(self,q)
	announced.clear()
	blink.clear()
	falling.clear()
	bundles.clear()


## Five pairs of cut-open sleeves. Each warning has a turquoise inlet
## at the ground and a gold outlet at the actual height of the drop.
## The moving thread reverses direction when the body can pass.
func paint(out: Array) -> void:
	if spec.form != "wall":
		super(out)
		return
	var forward := flat_aim()
	var side := forward.cross(UP)
	var t := 0.0 if quiet else age
	var threshold := Tuning.f("combo.ring_size.body_scale")
	for q: Dictionary in marks + fields:
		var foot: Vector3 = q.at + UP*0.08
		var height := float(cfg.exit_m)
		var crown := foot + UP*(height-0.08)
		var broad := float(q.get("measure",ratio(float(cfg.arm_s) if not reverse else 0.0))) >= threshold
		var span := 0.43 if broad else 0.28
		for hand: float in [-1.0,1.0]:
			var across := side*hand
			var heel := foot + across*span
			var lip := crown + across*span
			Stencil.Line.line(out,foot,heel,0.10,COLORS[0],0.42)
			Stencil.Line.line(out,heel,heel+UP*0.42-across*0.13,0.093,COLORS[1],0.95)
			Stencil.Line.line(out,crown,lip,0.095,COLORS[3],0.98)
			Stencil.Line.line(out,lip,lip-UP*0.34-across*0.12,0.084,COLORS[2],0.85)
			# Opposed ground spurs indicate the swept depth, including
			# while the spell is still arming and its throat is empty.
			var toe := foot + forward*hand*float(q.r)
			Stencil.Line.line(out,heel,toe,0.092,COLORS[1],0.56)
			out.append(VoxelShape.cube(toe,0.126,COLORS[2],1.02))
		for i in 9:
			var u := fposmod(t*0.73 + i/9.0,1.0)
			var centre := foot.lerp(crown,1.0-u if broad else u)
			var bend := sin(u*TAU)*span*0.44
			out.append(VoxelShape.cube(centre+side*bend,0.079+0.046*u,COLORS[3] if broad else COLORS[1],0.87))
	details(out)


func details(out: Array) -> void:
	var t := 0.0 if quiet else age
	for q: Dictionary in cuffs.values():
		if not _can_cast(q):
			continue
		var point: Vector3 = q.wiz.tip() if q.has("wiz") else q.f.torso.global_position
		Lip.lip(out,point,flat_aim(),0.23,t,1.0,true)
		Lip.lip(out,q.exit,UP,0.33,t,1.0)
		for i in 9:
			var u := fposmod(t+i/9.0,1.0)
			out.append(VoxelShape.cube(point.lerp(q.exit,u),0.059,COLORS[3],0.71))
	for q: Dictionary in announced.values()+falling.values():
		Lip.lip(out,q.at+UP*0.08,UP,0.92,t,1.0,true)
		Lip.lip(out,q.exit,UP,0.95,t,1.0)
