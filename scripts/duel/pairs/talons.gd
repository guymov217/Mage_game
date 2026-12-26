extends "res://scripts/duel/pairs/pair_forms.gd"
## Telekinesis then Blades. A violet palm shuts on one limb. Three
## narrow edges follow the same path a finger's width apart. A beam
## renews the scratches only. The pin is never renewed or hauled.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const EDGE := Color("ffe883")
const LIGHT := Color("fffdde")
const BASE := Color("bc762f")
var stands := []
var swipes := []
var pins := {}
var strokes := 0
var _ray := {}
var _next := 0.0
var _burst := false
var _broken := false


func release_look() -> Dictionary:
	return {"chunks":[Hand.DEEP,Hand.MAIN,Hand.RIM],"sparks":[EDGE,LIGHT],"shape":"block","light":Hand.MAIN,"n":13}


func busy() -> bool:
	return not stands.is_empty() or not swipes.is_empty() or (_burst and age<0.38)


func bolt() -> void:
	throw_body("telekinesis",budget*float(cfg.throw_k),_contact,_flying)
	cue("hand_out",ev.tip)


func _contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f) and home.can_hit(f):
		_take(f,hit.part,hit.at,ev.aim_dir,1.0-float(cfg.throw_k))
	else:
		splash(hit.at,-ev.aim_dir,9,1.5,0.05,[BASE,EDGE,Hand.MAIN],0.6)


func beam() -> void:
	super()
	cue("hand_out",ev.tip)


func burst() -> void:
	_burst = true
	cue("release_blades",ev.tip)
	for found: Array in near(ev.tip,by_size("fan_m")):
		var f: Fighter = found[0]
		var at := skin_at(f,ev.tip)
		var dir := ev.tip.direction_to(at)
		if dir.slide(UP).angle_to(flat_aim())<=deg_to_rad(float(cfg.fan_deg)):
			_take(f,found[2],at,dir,0.72)


func nova() -> void:
	var from := source.torso.global_position
	var bodies := near(from,maxf(float(cfg.nova_m),spec.radius_m))
	bodies.sort_custom(func(a: Array,b: Array) -> bool: return a[1]<b[1])
	cue("hand_out",from)
	if not bodies.is_empty():
		var f: Fighter = bodies[0][0]
		var at := skin_at(f,from)
		_take(f,bodies[0][2],at,from.direction_to(at),1.0)
	else:
		splash(from,UP,14,2.2,0.085,[Hand.MAIN,EDGE],0.7)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at,spec.radius_m)
		cue("hand_open",at)


func wall() -> void:
	for at: Vector3 in row(int(cfg.wall_n),float(cfg.wall_half_m)):
		_stand(at,float(cfg.touch_m))


func raise() -> void:
	_stand(spot_ahead(),float(cfg.reach_m))


func _stand(at: Vector3, radius: float) -> void:
	if not at.is_finite():
		return
	lasting = true
	if stands.is_empty():
		cue("hand_open",at)
	stands.append({"at":at,"r":radius})


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at,at,trap.r):
		return trap.at
	for s: Dictionary in stands:
		if near_flat(s.at,at,s.r):
			return s.at
	return Vector3.INF


func imbue() -> void:
	cue("hand_open",ev.tip)
	set_coat(func(h: HitEvent,_part: VoxelPart) -> void:
		coat = 0.0
		var from := source.torso.global_position
		note("burst_coat")
		splash(from,UP,12,2.0,0.06,[EDGE,Hand.DEEP],0.65)
		for found: Array in near(from,float(cfg.coat_m)):
			var f: Fighter = found[0]
			if f.slot!=h.caster_id and not f is Creature:
				continue
			var at := skin_at(f,from)
			_take(f,found[2],at,from.direction_to(at),0.78)
			break)


# Each edition of the hand can receive one Ward response per victim. A
# held beam cannot recharge the grip, even after control immunity expires.
func _take(f: Fighter, part: VoxelPart, at: Vector3, dir: Vector3, fraction: float) -> void:
	if _broken or not is_instance_valid(f) or not f.alive or not is_instance_valid(part) or not home.can_hit(f):
		return
	var key := f.get_instance_id()
	var first := not pins.has(key)
	if not first and spec.form!="beam":
		return
	var portion := minf(left_for(f),budget*fraction)
	if portion<=0.18:
		return
	var way := dir.normalized() if dir.length_squared()>0.001 else flat_aim()
	if warded(f,way,at,"telekinesis"):
		return
	var palm: Grip
	if first and not _burst:
		palm = hold(f,part.global_position,by_size("hold_s"),{"limbs":[part],"colors":[Hand.DEEP,Hand.MAIN,Hand.RIM],"turns":1.35})
		if palm!=null:
			note("pinned",f)
	pins[key] = true
	var side := way.cross(UP).normalized()
	if side.is_zero_approx():
		side = flat_aim().cross(UP)
	var up := side.cross(way).normalized()
	# Close on the struck surface, even on a beast whose centre is far
	# behind it. Store it on the limb so the three strokes follow a turn.
	var local := part.to_local(at).clamp(-part.half_ext,part.half_ext)
	var yaw := _yaw(f)
	swipes.append({"f":f,"part":part,"local":local,"way":way,"side":side,"up":up,
		"t":0.0,"n":0,"grip":palm,"yaw":yaw,"first":first,"J":portion/3.0,
		"blunt":false,"let":false,"finished":false})
	note("struck",f)
	cue("hand_close" if first else "release_blades",at)


func _yaw(f: Fighter) -> float:
	for w: Wizard in court.wizards:
		if is_instance_valid(w) and w.f==f:
			return w.face_yaw
	return INF


func _rake(s: Dictionary,dt: float) -> bool:
	if not is_instance_valid(s.f) or not s.f.alive or not is_instance_valid(s.part) or s.part.severed:
		return false
	var f: Fighter = s.f
	var part: VoxelPart = s.part
	var palm := s.grip as Grip
	var at := part.to_global(s.local)
	s.t += dt
	if is_instance_valid(palm) and not palm.done and is_finite(s.yaw):
		var yaw := _yaw(f)
		if is_finite(yaw) and angle_difference(s.yaw,yaw)>deg_to_rad(float(cfg.release_deg)):
			_free(s,"turned")
	if s.let:
		return false
	# Space contacts in time as well as on the skin. Simultaneous hits
	# on a single part of a body would be merged by HitQueue.
	if s.n<3 and float(s.t)>=float(cfg.first_s)+int(s.n)*float(cfg.between_s):
		if not s.blunt:
			var line: Vector3 = s.up
			var offset: Vector3 = s.side*float(cfg.offset_m)*(int(s.n)-1)
			var where := part.to_global(part.to_local(at+offset).clamp(-part.half_ext,part.half_ext))
			var h := blow(f,part,where,s.way,s.J,"blades","cut")
			if h!=null:
				SpellHits.set_edge(h,line)
				# Each tine has a short edge. A default blade reaches the length of
				# a forearm in either direction and the next tine follows the wound.
				h.set_meta("wsz",float(cfg.tine_k))
				h.set_meta("bone_safe",true)
				h.set_meta("depth_k",float(cfg.depth_k))
				strokes += 1
				note("cuts",strokes)
				if s.n==0:
					cue("release_blades",at)
		s.n += 1
	if s.n<3 or (is_instance_valid(palm) and not palm.done):
		return true
	if not s.finished:
		s.finished = true
		if s.first:
			var way: Vector3 = (s.way as Vector3).slide(UP).normalized()
			if way.is_zero_approx():
				way = flat_aim()
			pay_off(f,way,float(cfg.recoil_mps),{"kind":"smoulder","climb_s":0.02,"burn_s":0.05,"linger_s":0.15},"telekinesis")
	return float(s.t)<float(cfg.mark_s)


func _free(s: Dictionary, reason: String) -> void:
	s.let = true
	if is_instance_valid(s.grip):
		s.grip.release(reason)
	note(reason)


func arcane(at: Vector3,r: float) -> void:
	for s: Dictionary in swipes:
		if is_instance_valid(s.part) and s.part.global_position.distance_to(at)<r+0.45:
			_free(s,"dispelled")
			if spec.form=="beam":
				_broken = true
				held = -1.0
	for stand: Dictionary in stands.duplicate():
		if near_flat(stand.at,at,r):
			stands.erase(stand)
	if not trap.is_empty() and near_flat(trap.at,at,r):
		trap = {}


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school!="earth":
		return
	for s: Dictionary in swipes:
		if is_instance_valid(s.part) and s.part.global_position.distance_to(at)<r+0.45:
			s.blunt = true
			note("blunted")


func work(dt: float) -> void:
	_ray = stream(dt)
	if not _ray.is_empty() and age>=_next:
		var part := (_ray.hit as Dictionary).get("collider") as VoxelPart
		if part!=null and is_instance_valid(part.fighter):
			_take(part.fighter,part,_ray.to,_ray.dir,float(cfg.beam_k))
			_next = age+float(cfg.beam_every_s)
	if retired or age>=spec.duration_s:
		stands.clear()
	if not trap.is_empty():
		var f := sprung()
		if f!=null:
			var part := leg(f)
			_take(f,part,part.global_position,flat_aim(),1.0)
			trap = {}
	if age>=float(cfg.arm_s):
		for s: Dictionary in stands.duplicate():
			var from: Vector3 = s.at+UP*0.92
			for found: Array in near(from,s.r):
				var f: Fighter = found[0]
				if pins.has(f.get_instance_id()):
					continue
				var at := skin_at(f,from)
				_take(f,found[2],at,flat_aim(),1.0)
				stands.erase(s)
				break
	for s: Dictionary in swipes.duplicate():
		if not _rake(s,dt):
			swipes.erase(s)


# A clenched violet hand with three hooked gold blades. The same curved
# blades stand above a rune and rake down the caught limb at contact.
func _claw(out: Array, t: Transform3D, size: float, curl: float, light := false) -> void:
	if light:
		Hand.far_cubes(out,t,size,curl)
	else:
		Hand.cubes(out,t,size,curl)
	for i in range(-1,2):
		for n in 10:
			var u := n/9.0
			var pos := Vector3(i*(0.23+0.07*u),0.08-0.60*u*u-0.23*curl,-0.4-0.65*u+0.20*u*u*u+curl*0.25)
			out.append(VoxelShape.cube(t*(pos*size),size*(0.125-0.065*u),LIGHT if n>6 else EDGE,1.4))
			if n<6:
				out.append(VoxelShape.cube(t*((pos+Vector3.DOWN*0.085)*size),size*0.085,BASE,0.35))


func _flying(t: float,_v: float) -> Array:
	var out := []
	_claw(out,Transform3D(Basis(Vector3.FORWARD,0.20*sin(t*6.0)),Vector3.ZERO),by_size("hand_m"),0.10)
	return out


func paint(out: Array) -> void:
	var size := by_size("hand_m")
	var way := flat_aim()
	var curl := 0.1+0.08*sin(age*5.0)
	if _burst and age<0.38:
		for i in range(-1,2):
			var fly := way.rotated(UP,i*deg_to_rad(float(cfg.fan_deg))*0.65)
			var at := ev.tip+fly*by_size("fan_m")*smoothstep(0.0,0.38,age)
			_claw(out,Hand.facing(at,fly),size*0.75,0.5,true)
	for s: Dictionary in stands:
		var rise := smoothstep(0.0,float(cfg.arm_s),age)
		var post: Vector3 = s.at+UP*rise*(1.38 if spec.form=="raise" else 1.0)
		_claw(out,Hand.facing(post,way),size*1.18,curl,true)
		for i in 10:
			out.append(VoxelShape.cube(s.at.lerp(post,i/10.0),0.20+0.045*sin(i),Hand.DEEP if i%3 else Hand.MAIN,0.6))
	if not trap.is_empty():
		_claw(out,Hand.facing(trap.at+UP*0.08,UP),size,curl,true)
	if coat>0.0 and is_instance_valid(source.torso):
		for i in 3:
			var ray := way.rotated(UP,TAU*i/3.0+age)
			_claw(out,Hand.facing(source.torso.global_position+ray*0.6,ray),size*0.5,curl,true)
	if not _ray.is_empty():
		var left: Vector3 = _ray.dir.cross(UP).normalized()
		var count := clampi(ceili(_ray.from.distance_to(_ray.to)*11),1,190)
		for i in count:
			var p: Vector3 = _ray.from.lerp(_ray.to,float(i)/count)
			for k in range(-1,2):
				out.append(VoxelShape.cube(p+left*k*0.086,0.065,EDGE if (i+floori(age*26))%6==0 else Hand.MAIN,0.84))
	for s: Dictionary in swipes:
		if not is_instance_valid(s.part) or s.let:
			continue
		var at: Vector3 = s.part.to_global(s.local)
		var close := smoothstep(0.0,0.24,float(s.t))
		var above: Vector3 = at-s.way*size*0.36+s.up*size*(0.86-0.40*close)
		if s.first:
			_claw(out,Hand.facing(above,s.way),size,close)
		if s.blunt:
			continue
		for k in int(s.n):
			var streak: Vector3 = at+s.side*(k-1)*0.19-s.way*0.30
			for n in 14:
				var u := n/13.0
				var pt: Vector3 = streak+s.up*(0.53-u)-s.way*sin(PI*u)*0.13
				out.append(VoxelShape.cube(pt,0.04+0.035*sin(PI*u),LIGHT if n>10 else EDGE,1.22))
