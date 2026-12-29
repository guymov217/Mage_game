extends "res://scripts/duel/pairs/prop_drive.gd"
## Same stock and weight as Firewood. One material item, one paid cast.
## Some yards have no usable stock. In that case not even Imbue fires.
const Opposed := preload("res://scripts/duel/pairs/measure_body.gd")
const SPENT_SHARE := 0.02
const BRASS := Color("ecae4f")
const OAK := Color("884d34")
const GRAIN := Color("f7d687")
const INK := Color("442536")
const STAR := Color("fffbd6")
var strand := {}
var little := false
var walking := false
var rest := false
var backs := {}
var plumes := []
var cover_until := 0.0


var _bench_contacts := Opposed.Contacts.new()


func start() -> void:
	court.hits.landed.connect(_bench_landed)
	walking = spec.subject=="size"
	var i := 0 if walking else 1
	if ev.result!=null and ev.result.glyphs.size()>i:
		little = ev.result.glyphs[i].polarity == RecognitionResult.Polarity.REVERSED
	rest = is_instance_valid(court.hud) and court.hud.reduce_motion
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks":[OAK,BRASS,GRAIN],"sparks":[BRASS,STAR],"light":BRASS,"n":11}


func _flash() -> Dictionary:
	return {"kind":"plaster","colors":[OAK,BRASS,GRAIN],"climb_s":0.16,"burn_s":0.15,
		"linger_s":0.46,"top":0.69,"size":0.077,"fill":0.16,"run_m":0.22}


# A catcher, a different hand or a new release owns its own effects.
func _same_charge(p: SolidPieces.Piece) -> bool:
	return is_instance_valid(source) and p.caster==source and p.cast==cast_id and not p.has_meta(&"catcher_hold") \
			and p.has_meta(&"unique_pair") and p.get_meta(&"unique_pair")==self


func _arrive(p: SolidPieces.Piece, hit: Dictionary, k: float, native: float) -> void:
	if not _same_charge(p):
		return
	# Still resolve the collision, debris and Ward. A spent prop has no
	# charge for a second magical hit, even if its physical shell arrives.
	if p.mass_kg*float(hit.get("speed",0.0))<=SPENT_SHARE*maxf(0.01,native):
		k = 0.0
	super(p,hit,k,native)


func retire() -> void:
	_bench_contacts.waiting.clear()
	# Ending this summon must not destroy a transferred piece.
	thrown = thrown.filter(_same_charge)
	super()


func eligible(f: Fighter) -> bool:
	return not retired and Opposed.hostile(self,f) and not f.untouchable and home.can_hit(f) and not DuelDodge.passing(f)


# Preserve PropDrive's charge and deflection rules, while separating
# a paid attempt from an actual hit on these two physical props.
func _body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if not eligible(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or struck.has(f.get_instance_id()):
		return
	if k<=0.0 or not is_finite(k) or not at.is_finite() or not d.is_finite() or d.is_zero_approx():
		return
	d = d.normalized()
	k = minf(k,1.24)
	if warded(f,d,at,"animation"):
		return
	var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id<=0 else 0
	var h := blow(f,p,at,d,budget*(float(cfg.body_k)+float(cfg.launch_k))*k,spec.payload)
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"gauge_body",true)
	eats(h,float(cfg.chip_m)*sqrt(k))
	_bench_contacts.watch(h,f,p,cells,self,{"at":h.point,"d":d,"k":k})


func _bench_landed(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	if retired or not _bench_contacts.waiting.has(h):
		return
	if not robe_contact(result) or result.get("blocked",false) or (not f is Creature and not result.has("dmg")):
		_bench_contacts.waiting.erase(h)
	elif _bench_contacts.read(h,f,p,result) and not f is Creature:
		_finish_bench()


func _finish_bench() -> void:
	if retired or not is_instance_valid(source) or not source.alive:
		_bench_contacts.waiting.clear()
		return
	for q: Dictionary in _bench_contacts.take(self):
		var f: Fighter = q.f
		var p: VoxelPart = q.h.get_meta(&"forge_arrival",{}).get("receiver") if q.has("arrival") else q.p
		if not eligible(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or p.freeze or p.stone:
			continue
		if _touched.has(f.get_instance_id()):
			continue
		_touched[f.get_instance_id()] = true
		var way: Vector3 = q.d.slide(UP).normalized()
		if way.is_zero_approx():
			way=flat_aim()
		pay_off_at(f,way,float(cfg.recoil_mps)*sqrt(float(q.k)),_flash(),spec.payload,p,q.at)
		if q.has("arrival_scale"):
			note("arrival_scale",q.arrival_scale)
			note("arrival_pace",q.arrival_pace)
		_payload(f,p,q.at,q.d,q.k)


func _payload(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	if plumes.size()<8:
		plumes.append({"at":at,"dir":d,"born":age,"power":k})
	on_arrival(f,p,at,d,k)


func on_arrival(_f: Fighter,_p: VoxelPart,_at: Vector3,_d: Vector3,_k: float) -> void: pass


func _break(at: Vector3,way: Vector3) -> void:
	splash(at,way,9,2.26,0.071,[GRAIN,OAK,BRASS],0.72)
	cue("rock_knock",at)


func _answer_blow(h: HitEvent,_p: VoxelPart) -> void:
	backs = coat_hit(h,source.torso.global_position)
	coat = 0.0
	note("shed")


func _return_hit() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		backs = coat_grab(source.grabbed_by,source.torso.global_position)
		coat = 0.0
		note("shed")
	if backs.is_empty():
		return
	var at: Vector3 = backs.at
	for item: Array in near(at,float(cfg.coat_m)):
		var f: Fighter = item[0]
		if not coat_from(f,backs):
			continue
		var p: VoxelPart = item[2]
		var d := at.direction_to(p.global_position)
		_body(f,p,p.global_position,d,float(prop.k))
		_break(p.global_position,d)
		break
	backs.clear()


func hold_off() -> bool: return false


func wall() -> void:
	if hold_off():
		return
	super()
	if is_instance_valid(gate):
		gate.pid = 221000000 + posmod(cast_id,1000000)
		cover_until = age+spec.duration_s


func _wall_contacts() -> void:
	if spec.form=="wall":
		super()


func _advance(dt: float) -> void:
	_finish_bench()
	while not plumes.is_empty() and age-float(plumes[0].born)>0.47:
		plumes.pop_front()
	if is_instance_valid(gate) and (gate.broken or age>=cover_until):
		_remove_wall()
	_return_hit()
	tick_extra(dt)


func tick_extra(_dt: float) -> void: pass
func ongoing() -> bool: return false
func finish_extra() -> void: pass


func _busy_payload() -> bool:
	return not _bench_contacts.waiting.is_empty() or not backs.is_empty() or not plumes.is_empty() or ongoing()


func _drop_payload() -> void:
	backs.clear()
	plumes.clear()
	finish_extra()


func _exit_tree() -> void:
	if not retired:
		retire()
	super()


func _flight() -> Callable:
	return _figurine.bind({"k":0.86})


func _figurine(t: float,_speed: float,state: Dictionary) -> Array:
	var out := []
	_draw_chair(out,Vector3.ZERO,Vector3.RIGHT,float(state.k),0.0 if rest else t)
	return out


func _draw_chair(out: Array,a: Vector3,s: Vector3,k: float,t: float) -> void:
	var fore := s.cross(UP).normalized()
	var stride := sin(t*15.0/maxf(k,0.48))*0.059*k if walking else 0.0
	var wood := Color("799195") if prop.get("kind","") in ["iron","bronze"] else OAK
	var seat := a+UP*(0.014*k)
	for i in range(-2,3):
		for j in range(-1,2):
			out.append(VoxelShape.cube(seat+(s*i+fore*j)*0.082*k,0.091*k,GRAIN if j==0 else wood,0.38))
	for i: int in [-1,1]:
		for j: int in [-1,1]:
			var foot := seat+(s*i*0.138+fore*j*0.089)*k
			for z in 3:
				out.append(VoxelShape.cube(foot-UP*(z+1)*0.071*k+fore*(stride*i*j*z*0.43),0.078*k,wood if z<2 else BRASS,0.28))
		for h in 3:
			out.append(VoxelShape.cube(seat+(s*i*0.138+UP*(h+1)*0.086-fore*0.064)*k,0.088*k,wood,0.33))
		out.append(VoxelShape.cube(seat+(s*i*0.074+UP*0.218+fore*0.019)*k,0.069*k,STAR,1.34))
	for i in range(-2,3):
		out.append(VoxelShape.cube(seat+(s*i*0.071+UP*0.264-fore*0.028)*k,0.084*k,BRASS if i%2 else wood,0.58))


func stream(dt: float) -> Dictionary:
	strand = super(dt)
	return strand


func paint(out: Array) -> void:
	if not retired and held>=0.0 and not strand.is_empty():
		var origin: Vector3 = strand.from
		var stop: Vector3 = strand.to
		var side_ray := origin.direction_to(stop).cross(UP).normalized()
		var count_ray := clampi(ceili(origin.distance_to(stop)/0.076),1,192)
		var pulse_ray := 0.0 if rest else age*5.2
		for i_ray in count_ray:
			var u_ray := (i_ray+0.5)/count_ray
			var point_ray := origin.lerp(stop,u_ray)
			var lit_ray := fposmod(u_ray*4.0-pulse_ray*0.43,1.0)<0.22
			out.append(VoxelShape.cube(point_ray,0.094 if lit_ray else 0.080,STAR if lit_ray else GRAIN,1.32 if lit_ray else 0.86))
			if i_ray%7==3:
				var tooth := side_ray*0.091*(1.0 if walking else -1.0)
				out.append(VoxelShape.cube(point_ray+tooth,0.082,BRASS,0.63))
				out.append(VoxelShape.cube(point_ray-tooth,0.052,INK,0.16))
	if prop.is_empty() or retired:
		return
	var side := flat_aim().cross(UP)
	var t := 0.0 if rest else age
	if not wake.is_empty():
		_draw_chair(out,wake.from,side,0.64,t)
	if not trap.is_empty():
		_draw_chair(out,trap.at+UP*0.21,side,0.89,t)
		for i in 8:
			var pt: Vector3 = trap.at+flat_aim()*(i-4)*0.16+side*(0.18 if i%2 else -0.18)
			out.append(VoxelShape.cube(pt+UP*0.048,0.114,BRASS if i%2 else INK,0.61))
	if base.is_finite():
		_draw_chair(out,base+UP*0.4,side,1.56,t)
	if coat>0.0 and is_instance_valid(source):
		_draw_chair(out,source.torso.global_position-side*0.45,side,1.15,t)
	if is_instance_valid(gate) and not gate.broken:
		var width := float(cfg.wall_half_m)
		var high := float(cfg.wall_height_m)
		var size := float(cfg.wall_depth_m)
		var n := ceili(2.0*width/size)
		for i: int in n:
			var pos := gate.global_position+side*lerpf(-width+size/2,width-size/2,float(i)/maxi(1,n-1))
			for j: int in ceili(high/size):
				out.append(VoxelShape.cube(pos+UP*minf(high-size*0.5,size*(j+0.5)),size,OAK if (i+j)%3 else INK,0.22))
			var band := pos+UP*(high-0.27)+flat_aim()*size*0.51
			for sign_: int in [-1,1]:
				out.append(VoxelShape.cube(band+side*sign_*size*0.24,0.074,STAR,1.28))
			out.append(VoxelShape.cube(pos+UP*high,size*0.37,BRASS,0.63))
	for q: Dictionary in plumes:
		var u := clampf((age-float(q.born))/0.47,0.0,1.0)
		var k := lerpf(0.48,0.065,u) if little else lerpf(0.78,2.17,minf(u*4.0,1.0))*(1.0-smoothstep(0.54,1.0,u))
		_draw_chair(out,q.at,side,k,t)
	detail(out)


func detail(_out: Array) -> void: pass
