extends "res://scripts/duel/pairs/fire_gate.gd"
## All voices share a single impact budget per target. A direct
## pressure contact is distinct from the optional real flame front.
const Coal := preload("res://scripts/duel/pairs/coal_well_art.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const MINT := Color("73ffe3")
const SKY := Color("50c4ff")
const FIRE := Color("ff8238")
const HOT := Color("fff5bd")
const ASH := Color("7a3551")
var sites := []
var fronts := []
var arcs := []
var glass := {}
var charred := {}
var voices := {}
var controlled := {}
var wet := {}
var muted := false
var quiet := false
var rolling := false
var beat_at := 0.0
var low := 0.0


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	rolling = spec.subject=="sound"
	super()


func release_look() -> Dictionary:
	return {"chunks":[MINT,FIRE,ASH],"sparks":[SKY,HOT],"light":FIRE,"n":13}


func _booming(at: Vector3,r: float) -> void:
	if muted:
		return
	if arcs.size()<8:
		arcs.append({"at":at,"r":r,"born":age})
	if age>=low:
		cue("splinter_burst",at)
		low = age+0.19
	note("clap",at)


func _visible_prop(a: Vector3,b: Vector3,prop: Breakable) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(a,b,MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or SolidPieces.breakable_of(hit.collider)==prop


func _brittle(at: Vector3,r: float,inner := 0.0) -> void:
	if muted or glass.size()>=int(cfg.shatter_n):
		return
	for prop: Breakable in Breakable.all.duplicate():
		if not is_instance_valid(prop) or not prop.is_inside_tree() or prop.is_queued_for_deletion() or prop.broken or prop.kind not in ["glass","ice","crystal"] or glass.has(prop.get_instance_id()) or prop.get_world_3d()!=get_world_3d():
			continue
		var box := Growth.box_of(prop)
		var pt := at.clamp(box.position,box.end)
		if box.size[box.size.min_axis_index()]>0.35 or pt.distance_to(at)>r or pt.distance_to(at)<inner or not _visible_prop(at,box.get_center(),prop):
			continue
		glass[prop.get_instance_id()] = true
		var d := at.direction_to(box.get_center())
		prop.burst_now(pt,flat_aim() if d.is_zero_approx() else d,budget*0.081)
		note("brittle",pt)
		if glass.size()>=int(cfg.shatter_n):
			return
	for c: Node in home._alive():
		if c==self or c.retired:
			continue
		for pt: Vector3 in c.ice_points():
			if glass.has(pt) or at.distance_to(pt)>r or at.distance_to(pt)<inner or not sees(at,pt-at.direction_to(pt)*minf(at.distance_to(pt),0.16)):
				continue
			glass[pt] = true
			c.shatter(pt,0.47)
			note("brittle",pt)
			if glass.size()>=int(cfg.shatter_n):
				return


func _control(f: Fighter,k: float) -> void:
	if muted or not eligible(f) or not f.alive or Knockback.guarded(f) or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by):
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var id := f.get_instance_id()
	if controlled.has(id):
		return
	var mute := not rolling and spec.form=="nova" and not f is Creature
	if mute and RuneTrap.has_status(f,"silenced"):
		return
	var span := Tuning.f("sound.nova_silence_s")*Tuning.f("combo.payload_share") if mute else float(cfg.stagger_s)*k
	span *= clampf(home.room.dazes(f),0.0,1.0)
	if span<=0.04 or not RuneTrap.claim_control(f,span):
		return
	controlled[id] = true
	if mute:
		var until := RuneTrap.clock()+span
		if not RuneTrap._status.has(id):
			RuneTrap._status[id] = {}
		RuneTrap._status[id]["silenced"] = until
		voices[id] = until
		note("silenced",id)
	else:
		f.stagger = maxf(f.stagger,span)
		note("staggered",id)


func _release_voice(id: int) -> void:
	var flags: Dictionary = RuneTrap._status.get(id,{})
	if flags.get("silenced",-1.0)==voices[id]:
		flags.erase("silenced")
	voices.erase(id)


func _thump(f: Fighter,p: VoxelPart,pt: Vector3,d: Vector3,k: float,hot: bool,side_blow := false) -> bool:
	if retired or not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return false
	if muted and (rolling or side_blow):
		return false
	var way := flat_aim() if d.is_zero_approx() else d.normalized()
	var school := "sound" if rolling or side_blow else "fire"
	if warded(f,way,pt,school):
		return false
	var share_ := Tuning.f("combo.payload_share") if side_blow else 1.0
	var force := float(cfg.hit_k)*k*budget*share_*(0.55 if p==f.head else 1.0)
	var h := blow(f,p,pt,way,force,school)
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(k*share_))
	var push := way.slide(UP).normalized()
	if push.is_zero_approx():
		push = flat_aim()
	var v := float(cfg.push_mps)*k*clampf(spec.power,0.78,1.13)
	if side_blow:
		v *= Tuning.f("spell.payload_push_blast")*Tuning.f("combo.payload_share")
	var marks := {"kind":"plaster","colors":[MINT,SKY,FIRE if hot else HOT],"fill":0.18,"emit":0.52,"climb_s":0.14,"burn_s":0.18,"linger_s":0.38}
	pay_off(f,push,v/maxf(0.1,Tuning.f("knockback.gain_hit")),marks,school)
	_control(f,k)
	if hot and ignite(f,p,pt,float(cfg.flame_s)*(Tuning.f("combo.payload_share") if rolling else 1.0)):
		note("lit",f.get_instance_id())
		note("facing",pt)
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	return true


func _new_site(at: Vector3,r: float,k: float) -> void:
	if not at.is_finite() or sites.size()>=int(cfg.posts):
		return
	sites.append({"at":at,"r":r,"k":k,"beat":age,"end":age+minf(spec.duration_s,float(cfg.field_s))})
	note("installed",at)


func advance(dt: float,read: bool) -> void:
	for id: int in voices.keys():
		if RuneTrap.clock()>=float(voices[id]):
			_release_voice(id)
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
	for q: Dictionary in sites.duplicate():
		if age>=float(q.end):
			sites.erase(q)
			continue
		if read and age>=float(q.beat):
			q.beat = age+(float(cfg.beat_s) if spec.form=="raise" else float(cfg.read_s))
			_ring(q)
	arcs = arcs.filter(func(q):return age-float(q.born)<float(cfg.release_s))
	_advance_waves(dt,read)


func _ring(_q: Dictionary) -> void: pass
func _advance_waves(_dt: float,_read: bool) -> void: pass
func _after_water(_at: Vector3,_r: float) -> void: pass
func _details(_out: Array,_t: float) -> void: pass


func active() -> bool:
	return not sites.is_empty() or not fronts.is_empty() or not arcs.is_empty() or not voices.is_empty()


func hazard(at: Vector3) -> Vector3:
	for q: Dictionary in sites:
		if near_flat(q.at,at,float(q.r)):
			return q.at
	return super(at)


func _inside(at: Vector3,r: float) -> bool:
	if not trap.is_empty() and at.distance_to(trap.at)<r+float(trap.r):
		return true
	if coat>0.0 and at.distance_to(source.torso.global_position)<=r+0.63:
		return true
	if not jet.is_empty() and at.distance_to(Geometry3D.get_closest_point_to_segment(at,jet.from,jet.to))<=r+0.3:
		return true
	for q: Dictionary in sites:
		if at.distance_to(q.at+UP*0.54)<=r+float(q.r):
			return true
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos)<=r+p.radius:
			return true
	for q: Dictionary in fronts:
		if at.distance_to(q.at)<=r+float(q.r):
			return true
	return false


func gust(at: Vector3,r: float) -> void:
	if retired:
		return
	for id: int in voices.keys():
		var f := instance_from_id(id) as Fighter
		if is_instance_valid(f) and is_instance_valid(brushes(f,at,r)):
			_release_voice(id)
			note("quieted",id)
	if not _inside(at,r):
		return
	muted = true
	arcs.clear()
	note("dispersed",at)
	if rolling:
		fronts.clear()
		sites.clear()
		coat = 0.0
		trap.clear()
		held = -1.0
		jet.clear()


func water(at: Vector3,r: float) -> void:
	if retired:
		return
	super(at,r)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not wet.has(p.id) and at.distance_to(p.pos)<=r+p.radius and sees(at,p.pos):
			wet[p.id] = true
			p.vel = p.vel.rotated(UP,float(cfg.wet_turn))
			p.basis = SolidPieces.basis_fwd(p.vel)
			note("deflected",p.id)
	for q: Dictionary in sites.duplicate():
		if at.distance_to(q.at)<=r+float(q.r) and sees(at+UP*0.16,q.at+UP*0.28):
			sites.erase(q)
			note("quenched",q.at)
	_after_water(at,r)


func retire() -> void:
	if retired:
		return
	for id: int in voices.keys():
		_release_voice(id)
	sites.clear()
	fronts.clear()
	arcs.clear()
	super()


func _flame(out: Array,at: Vector3,k: float,t: float,seed: int) -> void:
	var side := flat_aim().cross(UP)
	for i in 5:
		var u := (i+1)/5.0
		var sway := sin(t*8.36+seed+u*2.72)
		var tip := at+UP*u*k+side*0.091*sway*u
		out.append(VoxelShape.cube(tip,0.162-i*0.019,HOT if i<2 else FIRE,1.16))


func _bell(out: Array,at: Vector3,t: float) -> void:
	for i in 9:
		var d := flat_aim().rotated(UP,i*TAU/9.0)
		for j in 4:
			var point := at+d*(0.331-0.044*j)+UP*j*0.11
			out.append(VoxelShape.cube(point,0.132,MINT if j==0 else ASH,0.62))
		Ink.line(out,at+d*0.27,at+d*0.44-UP*0.096,0.078,HOT,1.01)
	out.append(VoxelShape.cube(at+flat_aim()*sin(t*7.2)*0.142-UP*0.19,0.151,FIRE,1.15))


func paint(out: Array) -> void:
	if retired:
		return
	var t := 0.0 if quiet else age
	var axis := flat_aim().cross(UP)
	for q: Dictionary in sites:
		var a: Vector3 = q.at
		if spec.form=="raise":
			_bell(out,a+UP*1.49,t)
			for j in 3:
				var d := flat_aim().rotated(UP,j*TAU/3.0)
				Ink.line(out,a+d*0.39,a+UP*1.26+d*0.154,0.113,ASH)
				_flame(out,a+UP*1.75+d*0.16,0.63,t,j)
		elif spec.form=="wall" and spec.subject=="sound" and spec.payload=="fire":
			# A low bank of coals carries an advancing crest of pressure.
			var phase := 0.09*sin(t*6.0+a.dot(axis)*2.6)
			var crest := a+UP*(1.19+phase)+flat_aim()*0.17
			for sign_: float in [-1.0,1.0]:
				var coal := a+axis*sign_*0.19
				_flame(out,coal,0.54-phase,t,1 if sign_>0.0 else 0)
				var flank := a+axis*sign_*0.51+UP*(0.64+phase)
				Ink.line(out,flank,crest,0.109,MINT,1.08)
				Ink.line(out,flank+UP*0.26,crest+UP*0.26,0.063,HOT,1.16)
		else:
			for j in 4:
				var foot := a+axis*(j-1.5)*0.218
				_flame(out,foot,1.22+0.227*sin(t*8.91+j),t,j)
				Ink.line(out,foot+UP*1.39,foot+UP*1.71,0.074,MINT,1.22)
	for q: Dictionary in arcs:
		var u := clampf((age-float(q.born))/float(cfg.release_s),0.0,1.0)
		for j in 3:
			for i in 25:
				var a := TAU*i/25.0
				var d := flat_aim().rotated(UP,a)
				var tip: Vector3 = q.at+d*float(q.r)*u*(1.0-j*0.117)+UP*(sin(a*3.0)*0.086+0.156*j)
				out.append(VoxelShape.cube(tip,0.124-0.082*u,MINT if j%2 else SKY,1.16))
	if not trap.is_empty():
		for i in 6:
			var edge := flat_aim().rotated(UP,i*TAU/6.0)
			var foot: Vector3 = trap.at+edge*0.53
			for j in 4:
				out.append(VoxelShape.cube(foot+edge.cross(UP)*0.091*j+UP*0.066,0.107,MINT,1.09))
			_flame(out,foot,0.41,t,i)
	if coat>0.0 and is_instance_valid(source):
		_bell(out,source.torso.global_position+axis*0.51,t)
	if not jet.is_empty():
		Ink.line(out,jet.from,jet.to,0.071,HOT,1.14)
	for e: Dictionary in embers:
		if is_instance_valid(e.p):
			_flame(out,e.p.to_global(e.lp),0.42,t,2)
	_details(out,t)


func glows() -> Array:
	var lamps := []
	for q: Dictionary in sites:
		lamps.append({"at":q.at+UP*0.71,"c":FIRE,"e":1.36,"r":2.22})
		if lamps.size()==2:
			return lamps
	for q: Dictionary in fronts:
		if q.hot:
			lamps.append({"at":q.at,"c":FIRE,"e":1.21,"r":1.92})
			if lamps.size()==2:
				break
	return lamps
