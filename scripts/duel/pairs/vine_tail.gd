extends "res://scripts/duel/pairs/living_scale.gd"
## One seed, one little runner, one consumable sprout. A rival can
## tread on the seedling to deny it even with a perfectly intact robe.
const Pet := preload("res://scripts/duel/pairs/sprout_hunter.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const SIENNA := Color("ce6638")
const GOLD := Color("ffcb71")
const LIME := Color("a4f763")
const IVY := Color("287859")
const INK := Color("462638")
var pets := []
var grown := false
var bud := {}
var sprout := {}
var blossom := {}
var paid := {}


func palette() -> Array:
	return [IVY,LIME,GOLD,SIENNA]


func _plan(a: Vector3,d: Vector3,single := 0) -> void:
	if retired or grown or not a.is_finite() or not bud.is_empty():
		return
	bud = {"at":a,"d":d,"single":single}


func received(_f: Fighter,_p: VoxelPart,at: Vector3,d: Vector3,_k: float) -> void:
	if spec.form in ["bolt","beam","burst"]:
		_plan(at-d*0.21,d)


func aid(_f: Fighter,p: VoxelPart,flat: Vector3) -> void:
	_plan(p.global_position-flat*0.34,flat)
	note("safe")


func on_surface(hit: Dictionary,_k: float) -> void:
	if spec.form=="bolt":
		_plan(hit.at-hit.dir*0.26,hit.dir)


func burst() -> void:
	for i: int in [0,-1,1]:
		_send(ev.aim_dir.rotated(UP,i*deg_to_rad(float(cfg.burst_deg))),1.0/3.0)
	_plan(feet_point()+flat_aim()*0.9,flat_aim())


func _lane(dt: float) -> void:
	super(dt)
	if not jet.is_empty() and blocked.is_empty() and not grown:
		_plan(jet.to-jet.dir*0.24,jet.dir)


func setup_site(q: Dictionary) -> void:
	if spec.form=="wall" and fields.size()!=1+(int(cfg.wall_n)>>1):
		return
	if spec.form in ["nova","wall","raise","rune"] and blocked.is_empty():
		var a: Vector3 = q.at
		if spec.form=="nova":
			a += flat_aim()*0.76
		_plan(a,flat_aim())


func imbue() -> void:
	super()
	_plan(feet_point()+flat_aim().cross(UP)*0.74,flat_aim())
	_hatch()


func _hatch() -> void:
	if bud.is_empty() or grown:
		return
	var q := bud
	bud = {}
	grown = true
	var foot := ground(q.at)
	if not foot.is_finite() or not sees(q.at+UP*0.13,foot+UP*0.23):
		return
	var pet := Pet.new()
	var tiny := spec.form=="imbue"
	var span := spec.duration_s+1.32 if tiny else float(cfg.pet_s)
	if not pet.unfold(self,foot,q.d,span,q.single,tiny,float(cfg.hp)):
		pet.free()
		if tiny:
			coat = 0.0
		return
	if not pet.fit(0.69 if tiny else 1.0):
		pet.retire("blocked_floor")
		return
	pet.waiting = tiny
	pet.origin = foot
	if spec.form in ["wall","raise"]:
		pet.ready_at = age+float(cfg.nest_s)
	cue("rune_carve",foot)
	splash(foot,UP,11,1.87,0.067,[SIENNA,GOLD,LIME],0.42)
	note("hatched",pet.get_instance_id())


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Fighter or source.grabbed_by is Wizard):
		var holder: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		_reply = coat_grab(holder,source.torso.global_position)
		coat = 0.0
		note("shed")
	if _reply.is_empty():
		return
	for f: Fighter in others():
		if not eligible(f) or not coat_from(f,_reply) or brushes(f,_reply.at,float(cfg.coat_m))==null:
			continue
		for pet: Pet in pets:
			pet.prey = f.get_instance_id()
			pet.waiting = false
			pet.ready_at = age
			pet.until = age+1.19
		break
	_reply.clear()


func diminish(pet: Pet) -> void:
	pet.fit(maxf(Tuning.f("size.min_scale"),pet.amount*0.81))


func can_bite(f: Fighter,single := 0) -> bool:
	return is_instance_valid(f) and f.alive and eligible(f,single) and not paid.has(f.get_instance_id()) and left_for(f)>0.14


func _bite(pet: Pet,q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if not can_bite(f,pet.prey) or p.severed or p.missing or p.fighter!=f:
		return
	var a := pet.global_position+pet.hull.position
	var d := a.direction_to(q.at)
	if d.is_zero_approx():
		d = pet.face
	if warded(f,d,q.at,"beasts"):
		pet.retire("repelled")
		return
	var speed := float(cfg.step_mps)
	var k := Tuning.f("combo.payload_share")*clampf(spec.power,0.59,1.14)
	var h := blow(f,p,q.at,d,minf(budget*k*float(cfg.bite_k),speed*pet.mass_kg*0.19),"life","cut")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.pit_m)*sqrt(k))
	var flat := d.slide(UP).normalized()
	var amount := clampf(speed*pet.mass_kg*0.014,0.92,float(cfg.shove_mps))
	pay_off(f,flat if not flat.is_zero_approx() else flat_aim(),amount/maxf(0.1,Tuning.f("knockback.gain_hit")),Ink.pay(false),"beasts")
	pet.snap = age
	pet.strikes += 1
	pet.ready_at = age+float(cfg.rest_s)
	paid[f.get_instance_id()] = true
	note("pressure",f.get_instance_id())
	note("bite",p)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
		pet.until = age+0.34
	cue("vine_snap",q.at)


func _chase(pet: Pet,dt: float) -> void:
	if age>=pet.until:
		pet.retire("withered" if not pet.waiting else "unworn")
		return
	if pet.waiting:
		var goal := source.torso.global_position+flat_aim().cross(UP)*0.48+UP*0.42
		if coat<=0.0 or goal.distance_to(pet.global_position)>2.57 or pet.move_and_collide(goal-pet.global_position)!=null:
			pet.retire("unworn")
			coat = 0.0
		return
	if age<pet.ready_at:
		return
	var jaw := pet.global_position+pet.hull.position
	var q := pet.choose(float(cfg.seek_m),false)
	if not q.is_empty():
		var delta: Vector3 = (q.at-pet.origin).slide(UP)
		if (spec.form in ["raise","wall"] and delta.length()>float(cfg.guard_m)) or (spec.form=="burst" and delta.normalized().dot(flat_aim())<0.47):
			q.clear()
	if q.is_empty():
		if spec.form=="imbue":
			pet.move_and_collide(-UP*3.5*dt)
		elif spec.form=="burst" and pet.strikes==0 and pet.path<float(cfg.burst_m):
			pet.walk(pet.global_position+flat_aim(),dt,float(cfg.step_mps))
		return
	var d: Vector3 = (q.at-jaw).slide(UP).normalized()
	if not d.is_zero_approx():
		pet.face = d
	if q.gap<=float(cfg.bite_m):
		_bite(pet,q)
	elif spec.form=="imbue":
		pet.move_and_collide(((q.at as Vector3)-jaw).limit_length(float(cfg.step_mps)*dt))
	else:
		pet.walk(q.at,dt,float(cfg.step_mps))


func seedling(foot: Vector3) -> void:
	if retired or not sprout.is_empty() or told.has("sprouted") or not home.live():
		return
	sprout = {"at":foot,"ready":age+float(cfg.bloom_s),"end":age+Tuning.f("combo.life_beasts.sprout_s")}
	note("sprouted",foot)
	cue("orb_seat",foot)


func _pluck() -> void:
	if sprout.is_empty() or age<float(sprout.ready):
		return
	if age>=float(sprout.end):
		sprout.clear()
		return
	var a: Vector3 = sprout.at
	var nearest := float(cfg.pick_m)
	var taker: Fighter
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.in_air() or DuelDodge.passing(f):
			continue
		var friendly := Suture.friendly(self,f)
		if not friendly and not eligible(f):
			continue
		var p := brushes(f,a+UP*0.16,nearest)
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		var pt := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
		var gap := a.distance_to(pt)
		if gap>nearest or absf(pt.y-a.y)>0.39 or not sees(a+UP*0.19,pt+UP*0.13):
			continue
		nearest = gap
		taker = f
	if taker==null:
		return
	var friend_ := Suture.friendly(self,taker)
	if friend_:
		var cuts := Suture.wounds(taker)
		if not cuts.is_empty() and Suture.close(cuts[0]):
			note("healed",cuts[0])
			blossom = {"p":cuts[0],"born":age}
			cue("snow_glint",cuts[0].global_position)
	note("picked" if friend_ else "denied",taker.get_instance_id())
	sprout.clear()
	splash(a,UP,11,1.92,0.066,[IVY,LIME,GOLD],0.69)


func upkeep(dt: float) -> void:
	if spec.form=="burst":
		for p: SolidPieces.Piece in thrown:
			if p.in_flight() and ev.tip.distance_to(p.pos)>float(cfg.burst_m):
				p.state = SolidPieces.GONE
	_hatch()
	for pet: Pet in pets.duplicate():
		if is_instance_valid(pet):
			_chase(pet,dt)
		else:
			pets.erase(pet)
	if pets.is_empty() and grown:
		coat = 0.0
	_pluck()
	if not blossom.is_empty() and (not is_instance_valid(blossom.p) or age-float(blossom.born)>0.48):
		blossom.clear()


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school not in ["fire","psychic"]:
		return
	for pet: Pet in pets.duplicate():
		if (pet.global_position+pet.hull.position).distance_to(at)<=r+0.29*pet.amount:
			pet.retire("scared" if school=="psychic" else "scorched")
	if school!="fire":
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<r+p.radius:
			p.state = SolidPieces.GONE
			note("burned")
	for q: Dictionary in fields.duplicate():
		if q.at.distance_to(at)<=r+0.34:
			fields.erase(q)
	if not trap.is_empty() and trap.at.distance_to(at)<=r+0.22:
		trap.clear()
	if not sprout.is_empty() and sprout.at.distance_to(at)<r+0.31:
		sprout.clear()
		note("burned")
	if not bud.is_empty() and bud.at.distance_to(at)<r+0.29:
		bud.clear()
		grown = true


func flame(at: Vector3,r: float) -> void:
	felt("fire",at,r,0.0,Vector3.INF)


func extra() -> bool:
	return not pets.is_empty() or not bud.is_empty() or not sprout.is_empty() or not blossom.is_empty()


func stop_all() -> void:
	for pet: Pet in pets.duplicate():
		if is_instance_valid(pet):
			pet.retire()
	bud.clear()
	sprout.clear()
	blossom.clear()


func _leaves(out: Array,a: Vector3,h: float,t: float) -> void:
	var crown := a+UP*h
	Ink.line(out,a,crown,0.061,IVY)
	for i in 5:
		var d := Vector3.RIGHT.rotated(UP,i*2.4+t*0.54)
		var b := crown+(d*0.41+UP*(0.056*i-0.19))*h
		Ink.line(out,crown,b,0.079,LIME,0.82)
		Ink.line(out,b,b-d*h*0.216+d.cross(UP)*0.103,0.062,IVY)
	out.append(VoxelShape.cube(crown+UP*0.081,0.145,GOLD,1.16))


func details(out: Array) -> void:
	var t := 0.0 if quiet else age
	for q: Dictionary in fields:
		if spec.form in ["wall","raise"]:
			_leaves(out,q.at,0.82 if spec.form=="wall" else 1.19,t)
	if not sprout.is_empty():
		_leaves(out,sprout.at,0.49+0.056*sin(t*5.27),t)
		for i in 5:
			var side := Vector3.RIGHT.rotated(UP,t*1.84+i*TAU/5.0)
			out.append(VoxelShape.cube(sprout.at+side*0.34+UP*(0.23+0.139*sin(t*6.17+i)),0.061,LIME,1.14))
	if not blossom.is_empty() and is_instance_valid(blossom.p):
		_leaves(out,blossom.p.global_position,0.247,t)
	for pet: Pet in pets:
		if not is_instance_valid(pet) or pet.dead:
			continue
		var d := pet.face
		var x := d.cross(UP)
		var a := pet.global_position+pet.hull.position
		var k := pet.amount
		var snap := clampf(1.0-(age-pet.snap)/0.26,0.0,1.0)
		var step := pet.path*8.27 if not quiet else 0.0
		var tail := a-d*0.17*k
		Ink.line(out,tail,a+(d*0.272+UP*0.065)*k,0.213*k,SIENNA)
		for i in 7:
			var u := (i+1)/7.0
			var knot := a+(-d*(0.17+0.49*u)+x*sin(t*6.1+u*3.91)*0.136+UP*u*u*0.32)*k
			Ink.line(out,tail,knot,0.081*k,IVY)
			if i%2:
				Ink.line(out,knot,knot+(UP*0.147+x*0.093)*k,0.057*k,LIME,0.74)
			tail = knot
		for side: float in [-1.0,1.0]:
			var eye := a+(d*0.246+x*side*0.118+UP*0.106)*k
			Ink.line(out,eye,eye+(x*side*0.065+UP*0.185-d*0.111)*k,0.091*k,GOLD)
			out.append(VoxelShape.cube(eye+d*0.054*k,0.064*k,INK,0.0))
			var jaw := eye+(d*0.113-UP*(0.096+snap*0.121))*k
			Ink.line(out,eye,jaw,0.092*k,SIENNA)
			out.append(VoxelShape.cube(jaw,0.078*k,GOLD,0.0))
			for j: float in [-1.0,1.0]:
				var hip := a+(d*j*0.166+x*side*0.118)*k
				var pad := hip+(d*sin(step)*0.081*side*j-UP*(0.246+0.034*j*side*cos(step)))*k
				Ink.line(out,hip,pad,0.082*k,SIENNA)
				out.append(VoxelShape.cube(pad,0.092*k,INK,0.0))
