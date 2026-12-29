extends "res://scripts/duel/pairs/pond_cast.gd"
## A leap commits to one place. Only landing on existing water doubles
## the next stride. A frozen frog drops straight down from its real apex.
const CHARTREUSE := Color("b1ed59")
const JADE := Color("229885")
var pending := []
var spent := {}
var blooms := []
var launched := 0
var wave_end := 0.0


func can_bite(f: Fighter,single := 0) -> bool:
	return super(f,single) and not spent.has(f.get_instance_id())


func _send(a: Vector3,d: Vector3,life: float,tiny := false) -> Fold:
	if not a.is_finite():
		return null
	var at := ground(a)
	if not at.is_finite() or not sees(ev.tip,at+UP*0.344):
		return null
	var body := make_pet(at,d,life,0,tiny)
	if body!=null:
		launched += 1
		note("launched",launched)
	return body


func bolt() -> void:
	var pet := _send(ev.tip+flat_aim()*0.32,flat_aim(),Tuning.f("combo.beasts.bite_time"))
	if pet!=null:
		# The first spring begins at the wand. Its low arc still has a
		# real hull and a reachable top, even if fired at a tall foe.
		var a := ev.tip+flat_aim()*0.29-UP*0.27
		if pet.clear_line(pet.global_position+UP*0.28,a+UP*0.28):
			pet.global_position = a


func raise() -> void:
	_send(start_at+flat_aim()*0.77,flat_aim(),INF)


func burst() -> void:
	var d := flat_aim()
	var gap := float(cfg.fan_m)
	for f: Fighter in others():
		if not can_bite(f):
			continue
		var aim := (skin_at(f,start_at)-start_at).slide(UP)
		if aim.length()<gap and flat_aim().dot(aim.normalized())>0.54:
			d = aim.normalized()
			gap = aim.length()
	_send(start_at+d*0.67,d,float(cfg.hop_s)+0.54)


func nova() -> void:
	for offset: float in [0.0,-0.77,0.77]:
		var face := flat_aim().rotated(UP,offset)
		pending.append({"a":start_at+face*0.72,"d":face})
	wave_end = float(cfg.fan_s)
	_fan()


func _fan() -> void:
	if age>=wave_end:
		pending.clear()
	while not pending.is_empty() and Fold.Slots.enough(self):
		var q: Dictionary = pending.pop_front()
		_send(q.a,q.d,1.14,true)


func wall() -> void:
	var at := spot_ahead()
	if not at.is_finite():
		return
	var line := at-flat_aim()*float(cfg.runup_m)
	for sign_: float in [-1.0,1.0]:
		var pet := _send(line+across*sign_*float(cfg.half_m),flat_aim(),float(cfg.hop_s)+0.69)
		if pet!=null:
			pet.ready_at = age+float(cfg.arm_s)


func waterway() -> void:
	if is_instance_valid(jet.hit.get("fighter")):
		var f: Fighter = jet.hit.fighter
		if not can_bite(f) or warded(f,jet.dir,jet.to,"beasts"):
			return
	var path := ((jet.to as Vector3)-start_at).slide(UP)
	var d := path.normalized()
	if d.is_zero_approx():
		d = flat_aim()
	var at := start_at+d*0.67
	var step := minf(Tuning.f("combo.leapfrog.hop_m"),maxf(0.0,path.length()-0.81))
	var stone := ground(at+d*step)
	if stone.is_finite() and sees(jet.from,stone+UP*0.33):
		pour(stone,float(cfg.pool_m),float(cfg.pool_s))
		_send(at,d,float(cfg.pet_s))


func before_step(_dt: float) -> void:
	if not pending.is_empty():
		_fan()
	blooms = blooms.filter(func(q): return age<float(q.until))


func _start_hop(body: Fold) -> void:
	var guard := spec.form=="raise" and body.steps==0
	var q := body.target(float(cfg.guard_m) if guard else float(cfg.seek_m),false,true)
	if guard and q.is_empty():
		return
	var fixed := spec.form in ["wall","burst"] or (spec.form=="nova" and body.steps==0)
	if not fixed and not q.is_empty():
		var direction := ((q.at as Vector3)-body.global_position).slide(UP).normalized()
		if not direction.is_zero_approx():
			body.face = direction
	var stride := Tuning.f("combo.leapfrog.hop_m")*(2.0 if body.spring else 1.0)
	if body.spring:
		note("doubled",stride)
	body.spring = false
	var run := stride
	if not fixed and not q.is_empty():
		run = minf(stride,maxf(0.16,((q.at as Vector3)-body.global_position).slide(UP).length()))
	var end := body.global_position+body.face*run
	var floor_pt := body.floor_at(end+UP*0.43,4.8)
	if not floor_pt.is_finite():
		# No support beyond a ledge. Commit to the edge and fall if it vanishes.
		floor_pt = end-UP*0.34
	var height := float(cfg.hop_h)*(1.19 if stride>Tuning.f("combo.leapfrog.hop_m") else 1.0)
	if spec.form in ["wall","burst","imbue"]:
		height *= 0.46
	if body.steps==0 and spec.form=="bolt":
		height *= 0.66
	var span := float(cfg.hop_s)*clampf(run/Tuning.f("combo.leapfrog.hop_m"),0.72,1.46)
	body.hop = {"from":body.global_position,"to":floor_pt,"height":height,"span":span,"t":age,"run":run}
	body.steps += 1
	note("hop",body.steps)


func _splash_at(a: Vector3,frost: bool,small: bool) -> void:
	if not a.is_finite():
		return
	var r := float(cfg.pool_m)*(0.77 if small else 1.0)
	splash(a,UP,17 if small else 31,4.32,0.102,SEA,0.59,0.84)
	blooms.append({"at":a,"until":age+0.32,"r":r,"cold":frost})
	if frost:
		if ice==null:
			make_ice(float(cfg.ice_s))
		ice.pour(a,r)
		note("freezing",a)
		cue("prism_split",a)
	else:
		pour(a,r,float(cfg.pool_s))
		cue("hand_open",a)


func _burst(body: Fold,q: Dictionary) -> void:
	var f: Fighter = q.f
	var speed := float(cfg.step_mps)
	if not body.hop.is_empty():
		speed = maxf(speed*0.62,float(body.hop.run)/float(body.hop.span))
	var impulse := float(cfg.beast_kg)*speed*(0.65 if body.small else 1.0)
	var force := minf(budget*float(cfg.bite_k),impulse*0.24)
	var way := body.face
	var h := wet_hit(body,q,way,force,false)
	if h==null:
		return
	spent[f.get_instance_id()] = true
	var boost := float(cfg.push_mps)*0.5*Tuning.f("combo.payload_share")
	var speed_out := clampf(impulse*0.014,0.37,float(cfg.push_mps))+boost
	wash(f,way,speed_out)
	note("shove",speed_out)
	var floor_pt := body.floor_at(q.at,5.1)
	if floor_pt.is_finite() and body.clear_line(q.at,floor_pt+UP*0.127):
		_splash_at(floor_pt,body.frozen,body.small)
	else:
		splash(q.at,UP,13,4.07,0.092,SEA,0.49)
	body.retire("popped")


func _close(body: Fold) -> bool:
	var q := body.target(float(cfg.bite_m)*(0.86 if body.small else 1.0),false)
	if q.is_empty():
		return false
	_burst(body,q)
	return body.dead


func _landing(body: Fold) -> void:
	body.hop.clear()
	var a := body.global_position
	if _close(body):
		return
	if body.frozen:
		_splash_at(a,true,body.small)
		body.retire("dropped")
		return
	if home.soaked(a):
		body.spring = true
		var shore := body.floor_at(a+body.face*0.63)
		if shore.is_finite() and body.clear_line(a+UP*0.106,shore+UP*0.106):
			pour(shore,float(cfg.pool_m),float(cfg.pool_s))
			splash(a,UP,10,2.83,0.08,SEA,0.4)
		note("spring",a)
	if spec.form in ["burst","wall"] or (spec.form=="nova" and body.steps>=2):
		_splash_at(a,false,body.small)
		body.retire("spent")
		return
	body.ready_at = age+float(cfg.rest_s)


func _drop(body: Fold,dt: float) -> void:
	var a := body.global_position
	var support := body.floor_at(a,4.23)
	body.fall += dt*float(cfg.gravity)
	var descent := body.fall*dt
	if support.is_finite() and a.y-support.y<=descent+0.016:
		body.global_position = support
		body.fall = 0.0
		_landing(body)
	elif body.move_and_collide(-UP*descent)!=null or body.fall>21.0:
		body.retire("lost")


func advance(body: Fold,dt: float) -> void:
	if body.frozen or body.fall>0.0:
		_drop(body,dt)
		return
	if not trap.is_empty():
		return
	if _close(body):
		return
	if body.hop.is_empty():
		_start_hop(body)
		return
	var q := body.hop
	var u := clampf((age-float(q.t))/float(q.span),0.0,1.0)
	var next := (q.from as Vector3).lerp(q.to,u)+UP*(4.0*u*(1.0-u)*float(q.height))
	var strike := body.move_and_collide(next-body.global_position)
	if strike!=null:
		if not _close(body):
			body.retire("blocked")
		return
	if _close(body):
		return
	if u>=1.0:
		var foot := body.floor_at(body.global_position)
		if foot.is_finite() and foot.distance_to(body.global_position)<0.2:
			body.global_position = foot
			_landing(body)
		else:
			body.hop.clear()
			body.fall = 0.01


func flame(at: Vector3,r: float) -> void:
	if ice!=null:
		melt(at,r)
	for body: Fold in pets:
		if at.distance_to(body.global_position+UP*0.3)<=r and not body.frozen:
			note("doused")


func busy() -> bool:
	return super() or not pending.is_empty() or not blooms.is_empty()


func retire() -> void:
	pending.clear()
	blooms.clear()
	super()


func _paint_frog(out: Array,body: Fold,t: float) -> void:
	var d := body.face
	var x := d.cross(UP)
	var k := 0.81 if body.small else 1.0
	var at := body.global_position+UP*0.308*k
	var puff := 0.5+0.5*sin(7.2*t)
	var stretch := 0.0
	if not body.hop.is_empty():
		stretch = sin(PI*clampf((age-float(body.hop.t))/float(body.hop.span),0.0,1.0))
	if body.frozen:
		puff = 0.0
	var leaf := FOAM if body.frozen else CHARTREUSE
	for h in range(-2,3):
		for i in 12:
			var angle := i*TAU/12.0
			var radial := d*cos(angle)+x*sin(angle)
			var r := (0.248-0.032*h*h)*(1.0+0.094*puff)
			var center := at+(radial*r+UP*0.08*h)*k
			var col := LAGOON if h==0 else (FOAM if h<0 else leaf)
			out.append(VoxelShape.cube(center,0.123*k,col,0.47 if h==0 else 0.21))
	Ink.line(out,at+d*0.147*k+UP*0.196*k,at-d*0.191*k+UP*0.171*k,0.075*k,FOAM,0.68)
	Ink.line(out,at+d*0.273*k-x*0.119*k,at+d*0.273*k+x*0.119*k,0.033*k,INK,0.12)
	for sign_: float in [-1.0,1.0]:
		var eye := at+(d*0.157+x*sign_*0.142+UP*0.186)*k
		out.append(VoxelShape.cube(eye,k*0.13,leaf,0.39))
		out.append(VoxelShape.cube(eye+d*k*0.068,0.081*k,INK,0.0))
		out.append(VoxelShape.cube(eye+(d*0.097+UP*0.035)*k,0.031*k,FOAM,1.2))
		var hip := at+(x*0.209*sign_-d*0.097-UP*0.08)*k
		var knee := hip+(x*0.13*sign_+d*(0.17-0.29*stretch))*k
		var heel := hip+(-d*(0.188+0.24*stretch)-UP*(0.164-stretch*0.11))*k
		Ink.line(out,hip,knee,0.108*k,leaf)
		Ink.line(out,knee,heel,0.089*k,JADE)
		for i in range(-1,2):
			Ink.line(out,heel,heel+(d*0.127+x*i*0.073)*k,0.052*k,LAGOON,0.79)
		if body.frozen:
			Ink.line(out,heel,eye,0.141,FOAM,0.88)


func paint(out: Array) -> void:
	super(out)
	for body: Fold in pets:
		_paint_frog(out,body,0.0 if quiet else age)
	for q: Dictionary in blooms:
		var u := clampf(1.0-(float(q.until)-age)/0.32,0.0,1.0)
		for i in 11:
			var d := across.rotated(UP,TAU*i/11.0)
			var a: Vector3 = q.at+d*float(q.r)*u
			var spout := 0.79*sin(PI*u)*(1.0+0.23*sin(7.0*i))
			Ink.line(out,a,a+UP*spout+d*0.177,0.091,FOAM if q.cold else SEA[i%3],0.64)
