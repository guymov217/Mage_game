extends "res://scripts/duel/pairs/transmute_cast.gd"
## A spring is local. Whoever steps onto the pad, on either side, is thrown three metres straight up and hangs at the top for a
## moment (DESIGN, "Springboard"). A foe pays the bead's small blow first (his Ward stops both). A friend, the caster too, goes up
## as he walks or jumps onto it; one who already stood where it opened is not thrown until he moves onto it himself.
const Proof := preload("res://scripts/duel/pairs/pod_landing.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const LILAC := Color("ecd6ff")
const STEEL := Color("7f99b9")
const NAVY := Color("37425d")
var proof := Proof.new()
var springs := {}
var flights := {}
var footings := {}
var current_pad := {}
var soles := false


func start() -> void:
	court.hits.landed.connect(proof.confirm)
	court.hits.landed.connect(_fit)
	super()


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _send(goal: Vector3,fraction: float) -> void:
	Bead.cast(self,goal,_arrive,fraction,LILAC)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func imbue() -> void:
	super()
	soles = source.on_ground and source.jump_t<=0.0


func _supported(a: Vector3) -> bool:
	var floor_ := ground(a+UP*0.06,0.31)
	return floor_.is_finite() and absf(floor_.y-a.y)<0.13


func _open(q: Dictionary) -> void:
	if _supported(q.at):
		super(q)


func present(q: Dictionary) -> void:
	q.end = age+Tuning.f("combo.springboard.life_s")
	q["until"] = q.end
	q["pressed"] = -2.0
	q["sent"] = {}
	q["stood"] = {}
	for w: Wizard in court.wizards:
		if is_instance_valid(w) and is_instance_valid(w.f) and is_instance_valid(w.f.torso) and friend(w.f) and flat_gap(w.f,q.at)<=float(q.r):
			q.stood[w.f.get_instance_id()] = true
	note("pad",q.at)


func _sweep(q: Dictionary) -> void:
	current_pad = q
	super(q)
	current_pad = {}


func refresh(q: Dictionary,_dt: float,read: bool) -> void:
	if not read:
		return
	if not _supported(q.at):
		finish(q)
		return
	_sweep(q)
	if q.single!=0 or q.get("pinned",false):
		return
	for w: Wizard in court.wizards:
		if not is_instance_valid(w) or not is_instance_valid(w.f) or not is_instance_valid(w.f.torso) or not friend(w.f):
			continue
		if flat_gap(w.f,q.at)>float(q.r):
			q.stood.erase(w.f.get_instance_id())
		elif _asks(w.f) or _steps_on(w.f,q):
			_launch(w.f,q,true)


func _asks(f: Fighter) -> bool:
	return f.alive and f.jump_t>0.72 and not flights.has(f.get_instance_id()) and is_instance_valid(f.torso) and f.torso.linear_velocity.y>0.24


## His feet came onto the pad: walking, running, landing. (The wall is a curtain of spring, not a floor.)
func _steps_on(f: Fighter,q: Dictionary) -> bool:
	return spec.form!="wall" and f.alive and f.on_ground and f.state=="stand" and not q.stood.has(f.get_instance_id()) and not flights.has(f.get_instance_id())


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null:
		var cell := Plate.pick(f,p,h.point,float(cfg.plate_m)*f.S,false)
		if not cell.is_empty() and current_pad.is_empty():
			springs[h.get_instance_id()] = {"f":f,"p":p,"cell":cell,"until":age+0.21}
		var site := {"pad":current_pad,"foot":ground(at),"off":false}
		proof.record(self,h,f,p,before,site)
	return h


func _fit(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	var id := h.get_instance_id()
	if retired or not springs.has(id):
		return
	var q: Dictionary = springs[id]
	springs.erase(id)
	if h.caster_id!=source.slot or age>=float(q.until) or not is_instance_valid(p) or p.fighter!=f or p.freeze or p.stone:
		return
	# A second receipt cannot strand the first lease on another piece.
	if footings.has(f.get_instance_id()) or used.has(f.get_instance_id()):
		return
	if not eligible(f) or q.f!=f or q.p!=p or result.is_empty() or result.get("blocked",false) or result.get("cocoon",false) or result.get("clot",false):
		return
	# A surviving whole fitting can take the transmutation even when
	# it stopped the wound. No fitting gives a free launch.
	if Plate.take(self,q.cell,true):
		q.until = age+Tuning.f("combo.springboard.life_s")
		q["used"] = false
		footings[f.get_instance_id()] = q
		note("spring_plate",p)


func _under(f: Fighter,_p: VoxelPart,site: Dictionary) -> void:
	if site.off or not eligible(f) or footings.has(f.get_instance_id()):
		return
	var q: Dictionary = site.pad
	if q.is_empty():
		var at: Vector3 = site.foot
		if not at.is_finite() or not _supported(at) or not sees(at+UP*0.12,f.torso.global_position):
			return
		# Match the shared field contract so bots see the same edge as the foot sweep.
		var radius := Tuning.f("alchemy.disc_m")
		q = {"at":at,"r":radius,"radius":radius,"k":1.0,"single":0,"t":age,"seen":{},"frozen":false}
		fields.append(q)
		present(q)
	elif q not in fields:
		return
	_launch(f,q,false)


func _launch(f: Fighter,q: Dictionary,willing: bool) -> void:
	var id := f.get_instance_id()
	if (used.has(id) and not willing) or (q.get("sent",{}) as Dictionary).has(id) or q.get("pinned",false) or not mobile(f) or f.holding!=null or RuneTrap.has_status(f,"rooted") or f.has_meta(&"floor_door_cast") or f.torso.freeze:
		return
	var a := f.torso.global_position
	if not _supported(q.at) or flat_gap(f,q.at)>float(q.r)+0.27 or a.y-q.at.y>2.32*f.S or not sees(q.at+UP*0.13,a):
		return
	var vertical := spec.form!="wall" or willing
	var axis := UP if vertical else flat_aim()
	if not vertical and (a-q.at).dot(axis)<0.0:
		axis = -axis
	if not sees(a,a+axis*0.52):
		return
	var span := float(cfg.lift_s)
	if willing:
		if not friend(f):
			return
		used[id] = true
	else:
		if not eligible(f):
			return
		span = control(f,span)
		if span<=0.0:
			return
	var strength := clampf(sqrt(spec.power*float(q.k)),0.56,1.0)*clampf(home.room.yields(f),0.0,1.0)
	var speed := 0.0
	if vertical:
		# The height is the promise, not one shove: his legs, his weight and what he carries all pull at the start of it.
		var rise := Tuning.f("combo.springboard.rise_m")*strength*strength
		speed = sqrt(2.0*f.gravity*rise)
		if speed<0.04:
			return
		var up := speed/f.gravity
		if not f is Creature:
			f.jump_t = maxf(f.jump_t,up)
		flights[id] = {"id":id,"f":f,"q":q,"born":age,"end":age+up*float(cfg.rise_slack)+float(cfg.apex_s),"willing":willing,"peak":-1.0,"top":a.y+rise}
		# Straight up: most of his run stays on the pad, enough of it to carry him over a low cover.
		_kick(f,-f.torso.linear_velocity.slide(UP)*(1.0-float(cfg.carry_k)))
	else:
		var cap := minf(Tuning.f("combo.max_push"),float(home.room.limits().dv_mps))
		speed = clampf(Tuning.f("combo.springboard.launch")*strength-f.torso.linear_velocity.dot(axis),0.0,cap)
		if speed<0.04:
			return
		_kick(f,axis*speed)
	if q.has("sent"):
		q.sent[id] = true
	q.pressed = age
	q["under"] = (a-q.at).slide(UP).limit_length(float(q.r)*0.86)
	note("spring_jump" if willing else ("pad_up" if vertical else "wall_bank"),speed)
	cue("bubble_out",a)


func _kick(f: Fighter,dv: Vector3) -> void:
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.freeze and not p.severed and p.fighter==f:
			p.apply_central_impulse(p.mass*dv)


## He who used the pad of his own will comes down on his feet: the spring lets him down no faster than a jump of
## his own would, and he holds himself as in one.
func _let_down(q: Dictionary,dt: float) -> void:
	var f: Fighter = q.f
	if age>float(q.down) or not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.torso.freeze or f.on_ground:
		flights.erase(q.id)
		return
	f.jump_t = maxf(f.jump_t,0.2)
	var vy := f.torso.linear_velocity.y
	if vy<-float(cfg.soft_mps):
		_kick(f,UP*minf(-float(cfg.soft_mps)-vy,float(cfg.spring_mps2)*dt))


func _float(q: Dictionary,dt: float) -> void:
	var f: Fighter = q.f
	if q.has("down"):
		_let_down(q,dt)
		return
	if age>=float(q.end) or not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.torso.freeze or not mobile(f) or f.holding!=null or q.q.get("pinned",false) or RuneTrap.has_status(f,"rooted") or not _supported(q.q.at) or (friend(f) if q.willing else eligible(f))==false:
		flights.erase(q.id)
		return
	var a := f.torso.global_position
	var vy := f.torso.linear_velocity.y
	if not sees(a,a+UP*0.48):
		flights.erase(q.id)     # (a roof: he meets it with what he has)
		return
	if q.peak<0.0:
		var want := sqrt(2.0*f.gravity*maxf(0.0,float(q.top)-a.y))
		if want>float(cfg.apex_mps):
			_kick(f,UP*clampf(want-vy,0.0,float(cfg.spring_mps2)*dt))
			return
		q.peak = age
		note("apex",q.id)
	if age-float(q.peak)>float(cfg.apex_s)*Tuning.f("combo.payload_share"):
		if q.willing:
			q["down"] = age+1.6
		else:
			flights.erase(q.id)
		return
	if q.willing:
		f.jump_t = maxf(f.jump_t,0.2)
	# No weight for a moment: whatever pulls him, up or down, is taken off him.
	_kick(f,UP*clampf(-vy,-float(cfg.spring_mps2)*dt,float(cfg.spring_mps2)*dt))


func _remove(q: Dictionary) -> void:
	Plate.release(self,q.cell)
	for id: int in footings.keys():
		if is_same(footings[id],q):
			footings.erase(id)


func _bounce(q: Dictionary,dt: float) -> void:
	if not Plate.live(self,q.cell) or age>=float(q.until) or not eligible(q.f):
		_remove(q)
		return
	var f: Fighter = q.f
	if q.used or not mobile(f) or RuneTrap.has_status(f,"rooted") or f.holding!=null:
		return
	var p: VoxelPart = q.p
	var v := f.torso.linear_velocity.slide(UP)
	if v.length()<0.82:
		return
	var ray := PhysicsRayQueryParameters3D.create(p.global_position,p.global_position+v.normalized()*(p.half_ext.length()+0.052)+v*dt,MASK)
	var wall := get_world_3d().direct_space_state.intersect_ray(ray)
	if wall.is_empty() or absf(wall.normal.y)>0.32 or v.dot(wall.normal)>=0.0:
		return
	var cap := minf(Tuning.f("combo.max_push"),float(home.room.limits().dv_mps))
	var impulse := (v.bounce(wall.normal)-v).limit_length(cap)
	_kick(f,impulse)
	q.used = true
	note("plate_bank",impulse)


func travel(dt: float) -> void:
	proof.step(self,_under)
	if soles and coat>0.0 and _asks(source):
		var at := ground(source.torso.global_position)
		if at.is_finite():
			_launch(source,{"at":at,"r":1.22,"k":1.0},true)
			if used.has(source.get_instance_id()):
				soles = false
				coat = 0.0
	for id: int in springs.keys():
		if age>=float(springs[id].until):
			springs.erase(id)
	for q: Dictionary in flights.values():
		_float(q,dt)
	for q: Dictionary in footings.values():
		_bounce(q,dt)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if retired or school!="gravity":
		return
	for q: Dictionary in marks+fields:
		if q.at.distance_to(at)<r+float(q.r) and sees(q.at+UP*0.08,at):
			q["pinned"] = true
			note("pinned",q.at)
	for q: Dictionary in flights.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso) and q.f.torso.global_position.distance_to(at)<r+0.85 and sees(at,q.f.torso.global_position):
			flights.erase(q.id)
			note("grounded",q.id)
	if soles and is_instance_valid(source) and is_instance_valid(source.torso) and source.torso.global_position.distance_to(at)<r+1.08 and sees(at,source.torso.global_position):
		soles = false
		note("grounded",source.slot)
	counter(at,r)


func counter(at: Vector3,r: float) -> void:
	for q: Dictionary in footings.values():
		if is_instance_valid(q.p) and q.p.global_position.distance_to(at)<r+0.37 and sees(at,q.p.global_position):
			_remove(q)
	for id: int in proof.pending.keys():
		var q: Dictionary = proof.pending[id]
		if is_instance_valid(q.p) and q.p.global_position.distance_to(at)<r+0.57 and sees(at,q.p.global_position):
			q.site.off = true
			springs.erase(id)


## A pad unmade under him takes the flight with it. One that merely ran out has already thrown him.
func closed(q: Dictionary) -> void:
	if age<float(q.get("until",INF)):
		q["pinned"] = true


func extra() -> bool:
	return not flights.is_empty() or not footings.is_empty() or not proof.pending.is_empty()


func clear_all() -> void:
	proof.pending.clear()
	springs.clear()
	flights.clear()
	for q: Dictionary in footings.values():
		_remove(q)
	if is_instance_valid(court) and is_instance_valid(court.hits):
		if court.hits.landed.is_connected(proof.confirm):
			court.hits.landed.disconnect(proof.confirm)
		if court.hits.landed.is_connected(_fit):
			court.hits.landed.disconnect(_fit)


func details(out: Array) -> void:
	if not retired and held>=0.0 and not jet.is_empty():
		var gleam_from: Vector3 = jet.from
		var gleam_to: Vector3 = jet.to
		var gleam_axis := gleam_from.direction_to(gleam_to)
		var gleam_span := gleam_from.distance_to(gleam_to)
		var gleam_side := gleam_axis.cross(UP if absf(gleam_axis.y)<0.97 else Vector3.FORWARD).normalized()
		var gleam_steps := clampi(ceili(gleam_span/0.087),1,268)
		var gleam_phase := 0.0 if quiet else age*2.81
		for facet_ix: int in gleam_steps:
			var facet_u := (facet_ix+0.5)/float(gleam_steps)
			var facet_lit := fposmod(facet_u*7.0-gleam_phase,1.0)<0.21
			var facet_p := gleam_from.lerp(gleam_to,facet_u)
			out.append(VoxelShape.cube(facet_p,0.111 if facet_lit else 0.092,Color("fffac7") if facet_lit else Color("769ef8"),1.39 if facet_lit else 0.81))
		# A stopped ray folds back against the pane. Open air gets no impact burst.
		var gleam_hit: Dictionary = jet.get("hit",{})
		if gleam_hit.get("ward",false) and gleam_span>0.24:
			for fold_side: int in [-1,1]:
				for fold_ix: int in 4:
					var folded := gleam_to-gleam_axis*(0.044+0.036*fold_ix)+gleam_side*fold_side*(0.067+0.054*fold_ix)
					out.append(VoxelShape.cube(folded,0.084,Color("b9fcff"),1.41))
	# Glowing shoe at the mechanical hinge. Compress only on a real press.
	if spec.form=="wall":
		for spring_gate: Dictionary in fields:
			var spring_axis := flat_aim().cross(UP)
			var spring_base: Vector3 = spring_gate.at+UP*0.113
			var spring_tick := clampf((age-float(spring_gate.get("pressed",-2.0)))/0.34,0.0,1.0)
			var spring_push := 0.0 if quiet else 0.196*sin(spring_tick*PI)
			for spring_sign: int in [-1,1]:
				var spring_side := spring_base+spring_axis*spring_sign*0.53
				var spring_last := spring_side
				for spring_i: int in 7:
					var spring_link := spring_side+UP*(0.19-spring_push*0.091)*(spring_i+1)+spring_axis*spring_sign*(0.119 if spring_i%2 else -0.119)
					Etch.line(out,spring_last,spring_link,0.079,NAVY if spring_i%2 else STEEL,0.81)
					spring_last = spring_link
				Etch.line(out,spring_last,spring_last-spring_axis*spring_sign*0.42,0.129,Etch.GOLD,0.99)
	var t := 0.0 if quiet else age
	for q: Dictionary in fields:
		var tall := spec.form=="wall"
		var axis := flat_aim() if tall else UP
		var x := axis.cross(UP) if tall else Vector3.RIGHT
		var a: Vector3 = q.at+UP*(0.91 if tall else 0.081)
		# (The coil shoots out after the man it throws: its head leaves the middle and follows his boots up, then folds back.)
		var k := clampf((age-float(q.get("pressed",-2.0)))/(0.34 if tall else float(cfg.coil_s)),0.0,1.0)
		var jump := sin(PI*k)*(0.27 if tall else float(cfg.coil_m)) if not quiet else 0.0
		var lean: Vector3 = q.get("under",Vector3.ZERO)*(minf(1.0,3.0*sin(PI*k)) if not quiet and not tall else 0.0)
		var lift := 1.37 if spec.form=="raise" else 0.13+jump
		var turns := 38 if tall else 96     # (on the floor a whole wire: scattered cubes did not read as a spring)
		for i in turns:
			var u := i/float(turns-1)
			var d := x.rotated(axis,TAU*u*2.66-t*1.24)
			var point := a+axis*lift*u+lean*u+d*float(q.r)*(0.74-0.58*u)
			out.append(VoxelShape.cube(point,0.137,NAVY if (i%3==0 if tall else i%12<3) else STEEL,0.65))
		for j in 6:
			var d := x.rotated(axis,j*TAU/6.0)
			Etch.line(out,a+d*float(q.r)*0.81,a+d*float(q.r),0.096,Etch.GOLD,0.92)
			if not q.get("pinned",false):
				var point := a+d*float(q.r)*0.41+axis*lift+lean
				Etch.line(out,point,point+axis*0.24,0.077,LILAC,1.18)
	for q: Dictionary in flights.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso):
			var a: Vector3 = q.f.torso.global_position
			for i in 5:
				var d := Vector3.RIGHT.rotated(UP,i*TAU/5.0+t*1.18)
				var p := a+d*0.31
				Etch.line(out,p-UP*0.55,p-UP*0.13,0.058,LILAC,1.3)
	for q: Dictionary in footings.values():
		if Plate.live(self,q.cell):
			var point: Vector3 = q.p.to_global(q.cell.lp)
			Etch.line(out,point-UP*0.17,point+UP*0.17,0.072,STEEL,1.07)
