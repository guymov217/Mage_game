extends "res://scripts/duel/pairs/rewind.gd"
## Reuse the collision fronts and local clocks. This nest never searches
## remains or rewinds a body. Growth belongs to one living, hittable pet.
const Cub := preload("res://scripts/duel/pairs/field_runner.gd")
const Etch := preload("res://scripts/duel/pairs/wing_etch.gd")
const RUSSET := Color("b85629")
const SHADOW := Color("492941")
const HONEY := Color("ffca52")
var pets := []
var nest := {}
var hatched := false
var shoulder_at := Vector3.INF


func can_bite(f: Fighter,single := 0) -> bool:
	return _live_foe(f) and (single==0 or f.get_instance_id()==single) and left_for(f)>0.08


func _glass(t: float,_speed: float) -> Array:
	var out := []
	_egg(out,Vector3.ZERO,t,0.21,0.0)
	return out


func _zone(a: Vector3,b: Vector3,r: float,enemy: Fighter=null) -> void:
	var before := bubbles.size()
	super(a,b,r,enemy)
	if sealed or bubbles.size()==before or hatched or not nest.is_empty() or spec.form=="imbue":
		return
	var travel := float(cfg.roll_s) if spec.form=="beam" else 0.0
	nest = {"from":a,"to":b if spec.form=="beam" else a,"born":age,"due":age+travel,"end":age+float(cfg.window_s)}
	note("egg",b)


func imbue() -> void:
	super()
	_birth(feet_point()+flat_aim().cross(UP)*0.68,age+float(cfg.window_s),true)
	if pets.is_empty():
		coat = 0.0


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard:
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _impact(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,frac: float,frozen: bool) -> bool:
	if spec.form=="imbue":
		if pets.is_empty():
			return false
		var body: Cub = pets[0]
		frac *= 0.43+0.57*_growth_of(body)
		if super(f,p,at,way,frac,frozen):
			note("bite",p)
			body.retire("spent")
			return true
		return false
	return super(f,p,at,way,frac,frozen)


func _birth(position_: Vector3,end: float,shoulder: bool) -> void:
	hatched = true
	var foot := ground(position_)
	if not foot.is_finite() or not sees(position_+UP*0.08,foot+UP*0.09):
		return
	var body := Cub.new()
	var fraction := Tuning.f("combo.time_beasts.start_frac")
	var span := spec.duration_s if shoulder else float(cfg.pet_s)
	if not body.unfold(self,foot,flat_aim(),span,0,false,float(cfg.hp)*fraction):
		body.free()
		return
	body.mode = "shoulder" if shoulder else "hunt"
	body.route = {"start":age,"end":end,"fraction":fraction,"frozen":false,"next":age+float(cfg.first_s)}
	# A popped rolling egg still gives a cub, but there is no
	# time field left to pay for growth after its arrival.
	if sealed:
		body.route.frozen = true
		note("stunted",fraction)
	note("hatch",body.hp)
	if shoulder:
		_perch(body)
	else:
		splash(body.global_position+UP*0.23,UP,11,2.41,0.083,[GOLD,PEARL,RUSSET],0.43)
		cue("bubble_pop",body.global_position)


func _growth_of(body: Cub) -> float:
	return clampf(float(body.route.fraction)/maxf(0.01,Tuning.f("combo.payload_share")),0.0,1.0)


func _grow(body: Cub) -> void:
	if body.route.frozen:
		return
	var span := maxf(0.01,float(body.route.end)-float(body.route.start))
	var u := clampf((age-float(body.route.start))/span,0.0,1.0)
	var portion := lerpf(Tuning.f("combo.time_beasts.start_frac"),Tuning.f("combo.payload_share"),u)
	# Add only the newly grown health. Earlier damage is never healed.
	body.hp += float(cfg.hp)*(portion-float(body.route.fraction))
	body.route.fraction = portion
	if u>=1.0:
		body.route.frozen = true
		note("grown",body.hp)
		cue("bubble_in",body.global_position)


func _perch(body: Cub) -> void:
	if not is_instance_valid(source) or not is_instance_valid(source.torso) or not source.alive:
		body.retire()
		return
	if coat<=0.0 and _reply.is_empty() and marks.is_empty() and fields.is_empty():
		body.retire("spent")
		return
	body.face = flat_aim()
	var a := source.torso.global_position
	shoulder_at = a+source.torso.global_basis.x*0.377+UP*0.232
	if not body.clear_line(a,shoulder_at+UP*0.24):
		body.retire("dislodged")
		coat = 0.0
		return
	body.global_position = shoulder_at


func _nip(body: Cub,q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if not can_bite(f,body.prey) or warded(f,body.face,q.at,"beasts"):
		body.retire("repelled")
		return
	var portion := float(body.route.fraction)
	var h := blow(f,p,q.at,body.face,budget*float(cfg.claw_k)*portion,"beasts","cut")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(clampf(spec.power*portion,0.14,1.11)))
	var speed := minf(Tuning.f("combo.max_push"),float(cfg.swat_mps)*sqrt(portion))
	var look := {"kind":"plaster","colors":[RUSSET,HONEY,PEARL],"emit":0.54,"fill":0.116,"climb_s":0.087,"burn_s":0.17,"linger_s":0.33}
	pay_off(f,body.face,speed/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"beasts")
	note("pressure",f.get_instance_id())
	note("bite",p)
	note("share",portion)
	cue("impact_air_body",q.at)
	body.snap = age
	body.strikes += 1
	body.route.next = age+float(cfg.recover_s)
	if body.strikes>=2:
		body.retire("spent")


func _hunt(body: Cub,dt: float) -> void:
	if body.dead or age>=body.until:
		body.retire("expired")
		return
	_grow(body)
	if body.mode=="shoulder":
		_perch(body)
		return
	var q := body.target(float(cfg.seek_m),false)
	if q.is_empty():
		return
	var a := body.global_position
	var delta := ((q.at as Vector3)-a).slide(UP)
	if not delta.is_zero_approx():
		body.face = delta.normalized()
	if q.gap<=float(cfg.claw_m):
		if age>=body.route.next:
			_nip(body,q)
		return
	var next := body.floor_at(a+delta.limit_length(float(cfg.step_mps)*dt))
	if not next.is_finite() or absf(next.y-a.y)>0.14 or not body.clear_line(a+UP*0.12,next+UP*0.12):
		return
	body.move_and_collide(next-a)
	body.path += (a-body.global_position).slide(UP).length()


func _after_guard(dt: float) -> void:
	if retired:
		return
	if not nest.is_empty() and age>=float(nest.due):
		_birth(nest.to,nest.end,false)
		nest.clear()
	slow.clear()
	for q: Dictionary in bubbles.duplicate():
		if age>=float(q.until):
			bubbles.erase(q)
		else:
			slow.add(q.a,q.b,float(q.r),float(cfg.rate),float(q.until)-age)
	# HourField normally admits the whole room. The nest protects its
	# owner and team. Restore Ward rejections exactly as they were.
	var skip := []
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f):
			continue
		if f is Creature:
			if int(f.memory.get("summoner",-1))!=source.slot:
				continue
		elif f!=source and not friend(f):
			continue
		var id := f.get_instance_id()
		if not blocked.has(id):
			skip.append(id)
			blocked[id] = true
	slow.step(dt)
	for id: int in skip:
		blocked.erase(id)
	for body: Cub in pets.duplicate():
		_hunt(body,dt)
	if spec.form=="imbue" and pets.is_empty():
		coat = 0.0


func extra() -> bool:
	return not nest.is_empty() or not pets.is_empty() or super()


func _leave() -> void:
	nest.clear()
	for body: Cub in pets.duplicate():
		if is_instance_valid(body):
			body.retire()
	super()


func repel(body: Cub) -> void:
	body.retire("scared")


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school not in ["psychic","chaos"]:
		return
	if school=="psychic":
		for body: Cub in pets.duplicate():
			var a := body.global_position+UP*0.26
			if at.distance_to(a)<=r and body.clear_line(a,at):
				repel(body)
		return
	for q: Dictionary in bubbles:
		var a: Vector3 = q.a if q.a==q.b else Geometry3D.get_closest_point_to_segment(at,q.a,q.b)
		if at.distance_to(a)<=r+float(q.r):
			_pop("popped")
			break
	for body: Cub in pets:
		if sealed or (body.mode=="shoulder" and at.distance_to(body.global_position)<=r+0.34):
			body.route.frozen = true
			note("stunted",body.route.fraction)
	if sealed:
		slow.step(0.0)
		cue("bubble_pop",at)


func _egg(out: Array,a: Vector3,t: float,r: float,crack: float) -> void:
	var axis := Vector3.RIGHT.rotated(UP,t)
	for j in range(-2,3):
		var mid := a+UP*r*(0.44*j+signf(float(j))*crack)
		var radius := r*sqrt(1.0-j*j*0.185)
		for i in 9:
			if crack>0.0 and j==0 and i%2==0:
				continue
			var d := axis.rotated(UP,i*TAU/9.0+j*0.35)
			out.append(VoxelShape.cube(mid+d*radius,r*0.49,PEARL if i%4==0 else HONEY,0.53))


func _cub(out: Array,body: Cub,t: float) -> void:
	var k := 0.38+0.66*_growth_of(body)
	var d := body.face
	var side := d.cross(UP)
	var beat := sin(body.path*6.6) if not quiet else 0.0
	var snap := clampf(1.0-(age-body.snap)*4.6,0.0,1.0)
	var base := body.global_position
	var spine := base+UP*k*(0.277+absf(beat)*0.047)
	for i in 5:
		var a := spine+d*k*(0.19-i*0.09)
		out.append(VoxelShape.cube(a,k*(0.262 if i in [1,2,3] else 0.19),RUSSET if i%2 else SHADOW,0.0))
		out.append(VoxelShape.cube(a+UP*k*0.093,k*0.14,HONEY,0.39))
	var head := spine+(UP*0.093+d*(0.272+0.118*snap))*k
	out.append(VoxelShape.cube(head,k*0.261,RUSSET,0.0))
	out.append(VoxelShape.cube(head+(d*0.151-UP*0.04)*k,k*0.136,PEARL,0.0))
	for sign_: float in [-1.0,1.0]:
		var eye := head+(side*0.102*sign_+d*0.11+UP*0.034)*k
		out.append(VoxelShape.cube(eye,k*0.067,SHADOW,0.0))
		var ear := head+(side*sign_*0.097+UP*0.117-d*0.05)*k
		Etch.line(out,ear,ear+(UP*0.148+side*sign_*0.046-d*0.087)*k,0.091*k,HONEY)
		for j: int in [-1,1]:
			var hip := spine+(side*sign_*0.088+d*0.152*float(j))*k
			var foot := hip+(d*0.114*beat*sign_*float(j)-UP*0.252)*k
			Etch.line(out,hip,foot,0.094*k,RUSSET)
			out.append(VoxelShape.cube(foot,k*0.093,PEARL,0.0))
	var tail := spine-d*0.26*k
	for i in 7:
		var end := tail+(-d*0.085+UP*(0.096-0.014*i)+side*0.046*sin(t*4.6+i*0.28))*k
		Etch.line(out,tail,end,0.135*k,PEARL if i>=5 else RUSSET)
		tail = end


func paint(out: Array) -> void:
	var t := 0.0 if quiet else age
	if held>=0.0 and not jet.is_empty():
		# Distinguish the moving hand of the clock from the residual glass.
		Etch.line(out,jet.from,jet.to,0.094,HONEY,1.17)
		for i: int in 12:
			var point: Vector3 = jet.from.lerp(jet.to,(i+0.5)/12.0)
			Etch.line(out,point-UP*0.069,point+UP*(0.138 if i%3==0 else 0.077),0.052,Color("fff6db"),1.01)
	for body: Cub in pets:
		_cub(out,body,t)
	for q: Dictionary in bubbles:
		var u := clampf((age+float(cfg.window_s)-float(q.until))/float(cfg.window_s),0.0,1.0)
		if spec.form=="beam":
			Etch.line(out,q.a,q.b,0.058,GOLD,0.78)
		var a: Vector3 = q.a.lerp(q.b,0.5)
		var r := minf(1.6,float(q.r))
		_shell(out,a,r,t*0.29,14)
		if u<0.42:
			_egg(out,q.b,t,r*0.234,u*2.2)
		if spec.form in ["wall","raise"]:
			for i in 3:
				var shift := flat_aim().cross(UP)*(i-1)*0.122
				Etch.line(out,q.a+shift-UP*0.61,q.b+shift,0.093,HONEY,0.46)
	if not nest.is_empty():
		var u := clampf((age-float(nest.born))/maxf(0.01,float(nest.due)-float(nest.born)),0.0,1.0)
		_egg(out,nest.from.lerp(nest.to,u),t*5.6,0.241,0.0)
	for q: Dictionary in marks+([] if trap.is_empty() else [trap]):
		_egg(out,q.at+UP*0.26,t,0.23,0.0)
		for i in 7:
			var d := flat_aim().rotated(UP,i*TAU/7.0)
			Etch.line(out,q.at+d*0.31+UP*0.09,q.at+d*0.56+UP*0.24,0.066,RUSSET)
