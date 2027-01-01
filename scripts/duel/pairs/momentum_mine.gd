extends "res://scripts/duel/pairs/hanging_lens.gd"
## THE RING. It hangs in the air and asks nothing of who stands still. Whatever goes through it goes on the way it was going,
## twice as fast: a runner is off his feet and into what stands behind him, a man already thrown goes through the bookcase
## instead of against it, a chair, a stone, a hat likewise. A friend may run through and is hurt by nothing. Shots pass.
## He is hurt by what he hits, never by the ring: it only gives him a small thump when it first touches him.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const Push := preload("res://scripts/duel/pairs/true_push.gd")
const Room := preload("res://scripts/duel/pairs/loose_room.gd")
const WHITE := Color("fffef8")
const LILAC := Color("daa4ff")
var helped := {}
var sped := {}
var trails := []
var sprint := {}


func start() -> void:
	super()
	if is_instance_valid(watch):
		watch.blade_walls.erase(self)


func release_look() -> Dictionary:
	return {"chunks":[LILAC,WHITE],"sparks":[WHITE,LILAC],"light":WHITE,"n":11}


func cross_piece(_p: SolidPieces.Piece,_motion: Vector3) -> Dictionary:
	return {}


func intercept(_p: SolidPieces.Piece,_cut: Dictionary) -> bool:
	return false


func measure(_f: Fighter,_p: VoxelPart) -> float:
	return 1.0


## A ring hangs cfg.zone_s where it stops, whatever it was laid by.
func _gate(a: Vector3,b: Vector3,normal: Vector3,r: float,mode: String,k := 1.0,single := 0) -> Dictionary:
	var q := super(a,b,normal,r,mode,k,single)
	if mode not in ["wand","tow"]:
		q.end = float(q.end)+float(cfg.zone_s)-Tuning.f("levitation.hang_s")
	q["left"] = int(cfg.things_n)
	q["pinch"] = -9.0
	return q


func _park(q: Dictionary) -> void:
	if q.mode=="park":
		return
	super(q)
	q.end = age+float(cfg.zone_s)


func burst() -> void:
	# Three rings one behind the other: a lane, each a little faster than the last.
	var at := ev.tip
	var target := ground(ev.lock_point)
	var d := flat_aim()
	var first := clampf(at.distance_to(ev.lock_point)-float(cfg.lane_gap_m)*0.5,1.4,float(cfg.train_m))
	for i in 3:
		var b := at+d*(first+float(cfg.lane_gap_m)*i)
		if target.is_finite():
			b.y = target.y+float(cfg.high_m)
		_gate(at,b,d,float(cfg.orb_m),"train",0.81)


func nova() -> void:
	var hub := feet_point()+UP*float(cfg.high_m)
	for a: Vector3 in ring(4,float(cfg.ring_m)):
		var target := a+UP*float(cfg.high_m)
		_gate(hub,target,hub.direction_to(target),float(cfg.orb_m),"wheel",0.86)


## The ray lays one ring at its far end, a little before what it meets, and leaves it there when it is let go.
func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	var axis: Vector3 = jet.dir
	var end: Vector3 = jet.from.move_toward(jet.to,maxf(0.8,jet.from.distance_to(jet.to)-(float(cfg.before_m) if not jet.hit.is_empty() else 0.0)))
	if gates.is_empty() and serial==0:
		_gate(end,end,axis,float(cfg.orb_m),"tow")
	if gates.is_empty() or gates[0].mode!="tow":
		return
	gates[0].at = (gates[0].at as Vector3).move_toward(end,float(cfg.orb_mps)*2.0*dt)
	gates[0].n = axis
	if is_instance_valid(jet.hit.get("fighter")) and not struck.has(jet.hit.fighter.get_instance_id()):
		_impact(jet.hit.fighter,jet.hit.part,jet.to,axis,0.91,false)


func _open(q: Dictionary) -> void:
	if spec.form!="raise":
		super(q)
		return
	var a: Vector3 = q.at+UP*float(cfg.high_m)
	if not sees(ev.tip,a):
		return
	var goal := a
	var fastest := 0.23
	for f: Fighter in others():
		if not eligible(f) or flat_gap(f,q.at)>float(cfg.seek_m):
			continue
		var v := f.torso.linear_velocity.slide(UP)
		var where := f.torso.global_position+v*float(cfg.lead_s)
		if v.length()>fastest and sees(a,where):
			goal = a.move_toward(where,float(cfg.seek_m))
			fastest = v.length()
	var d := a.direction_to(goal)
	if d.is_zero_approx():
		d = flat_aim()
	_gate(a,goal,d,float(cfg.orb_m),"slide",float(q.k))
	note("landed",q.at)


## He goes on the way he was going, twice as fast, up to the one ceiling.
func _boost(f: Fighter,v: Vector3,ally: bool,flat_ring := false) -> bool:
	var speed := v.length()
	var id := f.get_instance_id()
	if speed<float(cfg.walk_mps):
		note("quiet_step",id)
		return false
	var flying := f.state=="down" and speed>float(cfg.flying_mps)
	# (a man on his back is guarded against being thrown again; one already on his way only goes on, faster)
	if (not flying and Knockback.guarded(f)) or is_instance_valid(f.grabbed_by) or f.holding!=null or RuneTrap._roots.has(id) or not (flying or f.state=="stand") or (f is Creature and not mobile(f)):
		return false
	var k := clampf(spec.power,0.7,1.15) if not ally else 1.0
	var out := Push.speed(self,f,speed*lerpf(1.0,Tuning.f("combo.momentum_mine.mult"),k))
	var axis := v/speed
	var dv := axis*maxf(0.0,out-speed)+(UP*float(cfg.hop_mps) if flat_ring else Vector3.ZERO)
	if dv.length()<=0.04 or (not ally and Tuning.i("combo.zone_control_hits")<1):
		return false
	if not ally and not flying and not RuneTrap.claim_control(f,float(cfg.boost_s)):
		return false
	# From here he is a thrown man, whom every wall and every shelf knows; a walker only stumbles on.
	if ally or out<float(cfg.throw_mps) or not Push.launch(self,f,axis*out+UP*float(cfg.hop_mps if flat_ring else 1.1),-1.0 if flying else float(cfg.down_s)):
		# (a friend leaps on: with his soles on the floor the next step would eat what the ring gave him)
		if ally and f.state=="stand":
			f.jump_t = maxf(f.jump_t,float(cfg.leap_s))
			Push.kick(f,UP*float(cfg.leap_mps))
		Push.kick(f,dv)
	sped[id] = true
	trails.append({"f":f,"a":f.torso.global_position,"d":axis,"born":age})
	cue("hand_open",f.torso.global_position)
	cue("impact_air_body",f.torso.global_position)
	note("borrowed",v)
	note("impulse",dv)
	note("boosted",id)
	return true


func _moving(f: Fighter) -> Vector3:
	var v := Knockback.com_velocity(f)
	return v if f.state=="down" else v.slide(UP)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	if not is_instance_valid(f) or not is_instance_valid(f.torso):
		return false
	var v := _moving(f)
	if not super(f,p,at,d,k,frozen):
		return false
	_boost(f,v,false,spec.form=="rune")
	return true


func _spend(q: Dictionary,at: Vector3) -> void:
	_flash(at,q.n,1.0)
	q.pinch = age
	q.end = minf(float(q.end),age+0.3)
	q.mode = "spent"


func _touch_gate(q: Dictionary) -> void:
	if q.mode=="spent":
		return
	_things(q)
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.torso.get_world_3d()!=get_world_3d():
			continue
		var id := f.get_instance_id()
		var ally := not f is Creature and friend(f)
		if sped.has(id) or helped.has(id) or (ally and (q.single!=0 or (f==source and (q.mode!="park" or age-float(q.born)<0.35)))) or (not ally and not eligible(f,q.single)):
			continue
		var v := _moving(f)
		var fast := v.length()>=float(cfg.walk_mps)
		if (ally or struck.has(id)) and not fast:
			continue
		var p := brushes(f,q.at,float(q.r))
		if not is_instance_valid(p):
			continue
		var at := p.to_global(p.to_local(q.at).clamp(-p.half_ext,p.half_ext))
		var thick := maxf(float(cfg.thick_m if q.mode=="park" else cfg.near_m)*(0.62 if q.mode=="park" and fast else 1.0),v.length()*float(cfg.read_s)*1.5)
		if absf((at-q.at).dot(q.n))>thick or not sees(q.at,at):
			continue
		if ally:
			# (a protected or tethered friend does not spend the ring until something can be given him)
			if _boost(f,v,true,spec.form=="rune"):
				helped[id] = true
				note("assisted",id)
				_spend(q,at)
				return
			continue
		if not struck.has(id):
			var way: Vector3 = flat_aim() if absf(q.n.dot(UP))>0.96 else q.n
			var hit := _impact(f,p,at,way,float(q.k),false)
			if blocked.has(id):
				gates.erase(q)
				return
			if hit and not sped.has(id) and q.mode=="sail":
				_park(q)
				return
		elif _boost(f,v,false,spec.form=="rune"):
			note("again",id)
		if sped.has(id):
			_spend(q,at)
			return


## Chairs, stones, a hat, whatever flies or rolls through it on its own way: twice as fast. Three whole things to a ring; the
## splinters and the rubble that come along go through it for nothing (or the first broken chair would shut it).
func _things(q: Dictionary) -> void:
	if q.mode not in ["park","tow"] or q.single!=0:
		return
	var tag := StringName("ring_%d_%d" % [cast_id,q.id])
	for l: RefCounted in Room.moving:
		if int(q.left)>0 and l.alive() and l.vel.length()>1.0 and l.mid().distance_to(q.at)<float(q.r)+0.35 and not l.b.has_meta(tag):
			l.b.set_meta(tag,true)
			l.fly(l.vel.normalized()*minf(l.vel.length()*Tuning.f("combo.momentum_mine.mult"),Tuning.f("combo.true_push.max_mps")),l.spin*1.5)
			_whip(q,l.mid(),l.b)
	var ball := SphereShape3D.new()
	ball.radius = float(q.r)
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = ball
	ask.transform = Transform3D(Basis(),q.at)
	ask.collision_mask = 0x7fffffff
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(ask,24):
		var b := hit.collider as RigidBody3D
		if b==null or b.freeze or b.has_meta(tag) or b.linear_velocity.length()<1.0 or (b is VoxelPart and is_instance_valid((b as VoxelPart).fighter)):
			continue
		b.set_meta(tag,true)
		b.linear_velocity = b.linear_velocity.normalized()*minf(b.linear_velocity.length()*Tuning.f("combo.momentum_mine.mult"),Tuning.f("combo.true_push.max_mps"))
		_whip(q,b.global_position,b,0)
	for s: SolidPieces.Piece in court.solid.live():
		if s.state==SolidPieces.LOOSE and not s.energy and s.vel.length()>1.0 and s.pos.distance_to(q.at)<float(q.r) and not s.has_meta(tag):
			s.set_meta(tag,true)
			s.vel = s.vel.normalized()*minf(s.vel.length()*Tuning.f("combo.momentum_mine.mult"),Tuning.f("combo.true_push.max_mps"))
			_whip(q,s.pos,s,0)


func _whip(q: Dictionary,at: Vector3,what: Variant,costs := 1) -> void:
	q.left = int(q.left)-costs
	q.pinch = age
	_flash(at,q.n,0.7)
	note("thing",what)
	if int(q.left)<=0:
		_spend(q,at)


## The next dash goes on: nearly twice as far, never a longer moment without harm, never a second charge.
func _stride(dt: float) -> void:
	var dash := DuelDodge.of_fighter(source)
	if not is_instance_valid(dash):
		sprint.clear()
		return
	if coat>0.0 and sprint.is_empty():
		if dash.dashing():
			coat = 0.0
			sprint = {"d":dash.dash_dir,"until":float(dash.dash_until)+float(cfg.coast_s),"from":dash.dash_from}
			note("dash",source.get_instance_id())
			trails.append({"f":source,"a":source.torso.global_position,"d":dash.dash_dir,"born":age})
		else:
			_own_throw()
	if sprint.is_empty() or dash.dashing():
		return
	var axis: Vector3 = sprint.d
	var gone := (source.torso.global_position-(sprint.from as Vector3)).dot(axis)
	if dash.clock>=float(sprint.until) or gone>=Tuning.f("defense.dodge_m")*float(cfg.dash_k) or source.state!="stand" or is_instance_valid(source.grabbed_by) or source.torso.linear_velocity.dot(axis)<0.0:
		sprint.clear()
		return
	var drive := dash._clear(axis*Push.speed(self,source,float(cfg.dash_mps)),dt).dot(axis)
	if drive<=0.06:
		sprint.clear()
		return
	var gain := clampf(drive-source.torso.linear_velocity.dot(axis),0.0,float(cfg.dash_mps2)*dt)
	Push.kick(source,axis*gain)
	note("coast",gain)


## Worn on the hand it doubles, once, the man you throw.
func _own_throw() -> void:
	var k := Knockback.current
	if not is_instance_valid(k):
		return
	for fl: Dictionary in k.flights.values():
		if int(fl.get("thrower",-1))!=source.slot or float(fl.age)>0.06 or not is_instance_valid(fl.f) or fl.f==source or not eligible(fl.f):
			continue
		var v := Knockback.com_velocity(fl.f)
		if v.length()<float(cfg.flying_mps):
			continue
		coat = 0.0
		_boost(fl.f,v,false)
		note("returned",fl.f.get_instance_id())
		return


func upkeep(dt: float) -> void:
	if spec.form=="imbue":
		_stride(dt)
	super(dt)
	trails = trails.filter(func(q):return age-float(q.born)<0.55 and is_instance_valid(q.f) and is_instance_valid(q.f.torso))


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if retired:
		return
	if school=="gravity":
		super(school,at,r,energy,from)
	elif school=="space":
		for q: Dictionary in gates.duplicate():
			if q.at.distance_to(at)>r+float(q.r) or not sees(at,q.at):
				continue
			if q.mode=="wand":
				coat = 0.0
			elif q.mode=="tow":
				held = -1.0
				jet.clear()
			gates.erase(q)
			note("swallowed",q.id)


func extra() -> bool:
	return super() or not trails.is_empty() or not sprint.is_empty()


func stop_all() -> void:
	trails.clear()
	sprint.clear()
	super()


func paint(out: Array) -> void:
	if held>=0.0 and not retired and not jet.is_empty():
		for i in 24:
			var u := fposmod(i/24.0+age*1.8,1.0)
			var a: Vector3 = (jet.from as Vector3).lerp(jet.to,u)
			Ink.line(out,a,a+(jet.dir as Vector3)*0.22,0.04,WHITE if i%3 else LILAC,1.0)
	if not trap.is_empty() or not marks.is_empty():
		super(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in gates:
		var axis := UP if absf(q.n.y)<0.83 else Vector3.RIGHT
		var wing: Vector3 = q.n.cross(axis).normalized()
		var tight := 1.0-0.62*sin(PI*clampf((age-float(q.pinch))/0.3,0.0,1.0))      # (it closes about what goes through)
		var r := float(q.r)*minf(1.0,(age-float(q.born)+0.05)*6.0 if q.mode!="park" else 1.0)*(0.5 if q.mode=="wand" else 1.0)
		if q.mode=="spent":
			r *= clampf((float(q.end)-age)/0.3,0.0,1.0)*0.3+0.7
		var n := clampi(int(r*TAU/0.052),16,130)
		var hot := 2.0 if age-float(q.pinch)<0.3 else 0.95
		for i in n:
			var d := wing.rotated(q.n,TAU*i/n)
			out.append(VoxelShape.cube(q.at+d*r*lerpf(1.0,tight,0.35),0.05,WHITE,hot))
		# Six spokes that do not meet: the way through is open, and points on.
		for i in 6:
			var d := wing.rotated(q.n,TAU*i/6.0+t*1.4)
			for j in 7:
				var u := 1.0-j*0.095*(2.0-tight)
				out.append(VoxelShape.cube(q.at+d*r*u*lerpf(1.0,tight,0.35)+q.n*j*0.035,0.048-j*0.003,LILAC,0.95))
	for q: Dictionary in trails:
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var b: Vector3 = q.f.torso.global_position
		var fade := 1.0-(age-float(q.born))/0.55
		var way: Vector3 = (b-(q.a as Vector3))
		var far := way.length()
		if far<0.2:
			continue
		var side := way.normalized().cross(UP).normalized()
		for i in 7:
			var off := side*(rnd(i,2)-0.5)*0.9+UP*(rnd(i,4)-0.5)*1.3
			var start := rnd(i,6)*0.45
			Ink.line(out,(q.a as Vector3).lerp(b,start)+off,b+off-way.normalized()*0.25,0.034*fade+0.012,WHITE if i%3 else LILAC,1.25*fade)
	for flash: Dictionary in flashes:
		var u := float(age-flash.born)
		var wing: Vector3 = (flash.n as Vector3).cross(UP if absf(flash.n.y)<0.83 else Vector3.RIGHT).normalized()
		for i in 14:
			var d := wing.rotated(flash.n,TAU*i/14.0)
			out.append(VoxelShape.cube(flash.at+d*(0.2+u*4.5)+(flash.n as Vector3)*u*2.0,0.06,WHITE,1.6))


func glows() -> Array:
	return gates.slice(0,2).map(func(q): return {"at":q.at,"e":2.2 if age-float(q.pinch)<0.25 else 0.9,"r":2.0,"c":WHITE})
