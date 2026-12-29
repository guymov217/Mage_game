extends "res://scripts/duel/pairs/water_mirage.gd"
## A wet hit and one connected pressure event share one cast. Only the
## feet in real liquid at the clap can be lifted. Never sample paint.
const Breaks := preload("res://scripts/duel/pairs/timbre_break.gd")
const CYAN := Color("52ffe4")
var brittle := Breaks.new()
var arrival := INF
var silenced := {}
var lost := false
var sounded := false
var rings := []
var triggered := false
var lips := {}
var sender := {}


func _struck_wall() -> void:
	if triggered or lost or sounded or posts.is_empty():
		return
	for shot: SolidPieces.Piece in court.solid.live():
		if not shot.in_flight() or shot.caster==source or shot.ward_hit or shot.pos.is_equal_approx(shot.prev):
			continue
		for base: Vector3 in posts:
			var edge := Geometry3D.get_closest_points_between_segments(base+UP*0.078,base+UP*1.96,shot.prev,shot.pos)
			if edge.size()==2 and edge[0].distance_to(edge[1])<=0.54+shot.radius and sees(edge[0],edge[1]):
				triggered = true
				note("struck_wall",edge[0])
				return


func _wash(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3) -> bool:
	if not super(f,p,at,d):
		return false
	triggered = true
	return true


func _skin(h: HitEvent,p: VoxelPart) -> void:
	super(h,p)
	if not reply.is_empty():
		sender = reply.duplicate()
		triggered = true


func _slip() -> void:
	super()
	if not reply.is_empty():
		sender = reply.duplicate()
		triggered = true


func place(at: Vector3) -> void:
	if painted:
		return
	var q := _spawn(at,float(cfg.lane_m if spec.form=="beam" else cfg.pool_m))
	if q.is_empty():
		return
	if spec.form!="beam":
		painted = true
	if spec.form not in ["wall","rune"]:
		triggered = true


func _water_step(_dt: float) -> void:
	# Pressure replaces the ordinary skid, so the wet stroke never
	# purchases a second movement control on the same pair of feet.
	pass


func _connected() -> Array:
	var found := []
	var origin := feet_point()
	var pool: Array = home.water_floor.pools
	for q: Dictionary in pool:
		if ponds.has(q) or (spec.form=="nova" and near_flat(origin,q.at,float(cfg.nova_m)) and sees(origin+UP*0.116,q.at+UP*0.12)) or (spec.form=="imbue" and home.water_floor._covers(origin,q.at,q.r)):
			found.append(q)
	var cursor := 0
	while cursor<found.size():
		var a: Dictionary = found[cursor]
		cursor += 1
		if float(a.chill)>0.0:
			continue
		for b: Dictionary in pool:
			if found.has(b) or absf((a.at as Vector3).y-(b.at as Vector3).y)>0.18:
				continue
			if (a.at as Vector3).distance_to(b.at)<=float(a.r)+float(b.r) and sees(a.at+UP*0.093,b.at+UP*0.093):
				found.append(b)
	return found


func _control(f: Fighter) -> void:
	var id := f.get_instance_id()
	var silence := spec.form=="nova" and not f is Creature
	var span := Tuning.f("sound.nova_silence_s") if silence else float(cfg.daze_s)
	span *= Tuning.f("combo.payload_share")*clampf(home.room.dazes(f),0.0,1.0)
	if span<=0.0 or Knockback.guarded(f) or (silence and RuneTrap.has_status(f,"silenced")) or not RuneTrap.claim_control(f,span):
		return
	if silence:
		var until := RuneTrap.clock()+span
		if not RuneTrap._status.has(id):
			RuneTrap._status[id] = {}
		RuneTrap._status[id]["silenced"] = until
		silenced[id] = until
		note("silenced",id)
	else:
		f.stagger = maxf(f.stagger,span)
		note("dazed",id)


func _release_hush(all_now := false) -> void:
	for id: int in silenced.keys():
		if not all_now and RuneTrap.clock()<float(silenced[id]):
			continue
		var flags: Dictionary = RuneTrap._status.get(id,{})
		if flags.get("silenced",-1.0)==silenced[id]:
			flags.erase("silenced")
		silenced.erase(id)


func _jolt(f: Fighter,q: Dictionary) -> void:
	if not viable(f) or f.in_air() or not is_instance_valid(f.torso):
		return
	var id := f.get_instance_id()
	if lips.has(id) or blocked.has(id) or (spec.form=="imbue" and not coat_from(f,sender)):
		return
	var at := f.torso.global_position
	at.y = f.ground_level
	if not home.water_floor._covers(at,q.at,q.r):
		return
	var p := brushes(f,at+UP*0.27,1.31) if f is Creature else leg(f)
	if not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing or not sees(at+UP*0.094,p.global_position):
		return
	var k := float(cfg.boom_k)*Tuning.f("combo.payload_share")
	var h := blow(f,p,p.global_position,(UP+flat_aim()*0.061).normalized(),budget*k,"sound")
	if h==null:
		return
	lips[id] = p
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.bruise_m)*sqrt(k)*0.78)
	var speed := float(cfg.up_mps)*clampf(sqrt(spec.power),0.42,1.0)
	var look := {"kind":"plaster","colors":[CYAN,WHITE,BLUE],"fill":0.136,"emit":0.36,"climb_s":0.068,"burn_s":0.16,"linger_s":0.27}
	# The room's generic horizontal push would choose a world axis for
	# a vertical vector. Apply the capped rise directly to movable parts.
	if not Knockback.guarded(f) and not RuneTrap._roots.has(id):
		speed = minf(speed,float(home.room.limits().dv_mps))*clampf(home.room.yields(f),0.0,1.0)
		for part: VoxelPart in f.parts:
			if is_instance_valid(part) and not part.freeze and not part.severed and not part.missing:
				part.apply_central_impulse(UP*part.mass*maxf(0.0,speed-maxf(0.0,part.linear_velocity.y)))
	pay_off(f,UP,0.0,look,"sound")
	_control(f)
	note("soles",p)
	if not told.has("pressure"):
		note("pressure",id)


func _clap() -> void:
	sounded = true
	for patch: Dictionary in _connected():
		var a: Vector3 = patch.at+UP*0.079
		brittle.strike(self,a,float(patch.r),true)
		if float(patch.chill)>0.0:
			# Frozen water cracks here instead of transmitting to feet.
			remove_pool(patch)
			splash(a,UP,13,2.77,0.117,[WHITE,BLUE],0.36)
			cue("ice_crack",a)
			note("cracked",a)
			continue
		rings.append({"a":a,"r":patch.r,"birth":age})
		for f: Fighter in others():
			_jolt(f,patch)
	if not rings.is_empty():
		note("clap",rings.size())
		cue("rock_knock",rings[0].a)


func update_images(_dt: float) -> void:
	_release_hush()
	if spec.form=="wall" and age>=float(cfg.arm_s):
		_struck_wall()
	if not lost and not sounded and triggered:
		if not is_finite(arrival):
			arrival = age+float(cfg.delay_s)
		if age>=arrival:
			_clap()
	rings = rings.filter(func(q):return age-float(q.birth)<float(cfg.ring_s))


func gust(at: Vector3,r: float) -> void:
	if lost or sounded or retired:
		return
	for patch: Dictionary in _connected():
		if home.water_floor._covers(at,patch.at,float(patch.r)+r):
			lost = true
			note("dispersed",at)
			return


func running() -> bool:
	return super() or not rings.is_empty() or not silenced.is_empty() or (not lost and triggered and not sounded)


func clean_up() -> void:
	_release_hush(true)
	rings.clear()


func _exit_tree() -> void:
	_release_hush(true)
	super()


func paint(out: Array) -> void:
	super(out)
	if retired:
		return
	for q: Dictionary in rings:
		var u := (age-float(q.birth))/float(cfg.ring_s)
		var k := minf(1.0,u*1.68)
		for j in 21:
			var dir := side.rotated(UP,TAU*j/21.0)
			var tip: Vector3 = q.a+dir*float(q.r)*k
			var crest := (0.34+0.36*rnd(j,cast_id))*sin(PI*u)*k
			var high := tip+UP*crest-dir*0.102
			Ink.line(out,tip-dir*0.22,tip,0.075,CYAN,1.19)
			Ink.line(out,tip,high,0.066,BLUE)
			out.append(VoxelShape.cube(high+UP*0.063,0.071,WHITE,1.11))
