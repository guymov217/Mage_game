extends "res://scripts/duel/pairs/bench_drive.gd"
## One paid bench. Its physical return is committed to the original
## column, even if the rival dashes away during the weightless pause.
const Chair := preload("res://scripts/duel/pairs/air_furniture.gd")
const Proof := preload("res://scripts/duel/pairs/pod_landing.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const LILAC := Color("e6d8ff")
var proof := Proof.new()
var bench: Chair
var ride := {}
var spent := false
var pin := false


func start() -> void:
	court.hits.landed.connect(proof.confirm)
	super()


func eligible(f: Fighter) -> bool:
	return not retired and Garden.opponent(self,f)


func _return_hit() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		backs = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _fire() -> void:
	var before := thrown.size()
	super()
	if thrown.size()>before:
		var p: SolidPieces.Piece = thrown.back()
		p.g = 0.0
		p.g_after = 0.0
		p.drag = 0.0
		p.radius = float(cfg.radius_m)
		p.half = Vector3.ZERO


func _arrive(p: SolidPieces.Piece,hit: Dictionary,k: float,native: float) -> void:
	if _owns_prop(p):
		super(p,hit,k,native)


func _body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if not spent and eligible(f):
		super(f,p,at,d,k)


func _break(at: Vector3,d: Vector3) -> void:
	if proof.pending.is_empty() and not spent:
		super(at,d)


func raise() -> void:
	base = spot_ahead()
	if base.is_finite() and sees(ev.tip,base+UP*0.68):
		lasting = true
		cue("chunk_rise",base)
		note("post",base)
	else:
		base = Vector3.INF


func _repeat() -> void:
	if not spent and proof.pending.is_empty():
		super()


func sprung(settle := false) -> Fighter:
	if trap.is_empty() or age<float(trap.arm):
		return null
	for f: Fighter in others():
		if eligible(f) and not f.in_air() and flat_gap(f,trap.at)<=float(trap.r) and sees(trap.at+UP*0.16,f.torso.global_position):
			if settle and trap.get("landing",0)!=f.get_instance_id():
				trap["landing"] = f.get_instance_id()
				return null
			note("sprung",f)
			return f
	return null


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null and not spent:
		proof.record(self,h,f,p,before,{"at":at,"dir":d,"k":clampf(j/maxf(0.1,budget),0.16,1.0)})
	return h


func _free(f: Fighter) -> bool:
	if not is_instance_valid(f) or not eligible(f) or not is_instance_valid(f.torso) or f.torso.freeze or f.holding!=null or is_instance_valid(f.grabbed_by) or Knockback.guarded(f) or RuneTrap.has_status(f,"rooted") or f.has_meta(&"floor_door_cast"):
		return false
	if f is Creature:
		return not f.boss and not f.reactor().guarded() and home.room.yields(f)>0.0
	return f.state=="stand"


func _rise(f: Fighter,_p: VoxelPart,site: Dictionary) -> void:
	if spent or pin or not _free(f) or prop.is_empty():
		return
	var a := f.torso.global_position
	var dir: Vector3 = site.dir.slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim()
	var start := a-dir*0.68+UP*0.36
	if not sees(site.at,start) or not sees(a,a+UP*0.75) or not sees(a,start):
		return
	var body := Chair.new()
	var place := body.fit(self,start,[])
	var span := minf(float(cfg.share_s),Tuning.f("rune.control_max_s"))*clampf(home.room.dazes(f),0.0,1.0)
	if not place.is_finite() or span<0.05 or not RuneTrap.claim_control(f,span):
		body.free()
		return
	spent = true
	bench = body
	_remove_wall()
	base = Vector3.INF
	bench.load_prop(self,prop,place,false)
	bench.target = a
	bench.foe = f
	bench.reserved = minf(left_for(f),budget*float(cfg.return_k)*float(prop.k))
	bench.next_drop = age+span
	ride = {"f":f,"end":age+span,"at":a,"start":age,"given":0.0}
	if not f is Creature:
		f.jump_t = maxf(f.jump_t,minf(0.26,span))
	note("together",prop.id)
	note("column",a)
	cue("bubble_out",a)


func _share(dt: float) -> void:
	if ride.is_empty():
		return
	var f: Fighter = ride.f
	if bench.releasing or age>=float(ride.end) or not _free(f) or not bench._clear(f.torso.global_position):
		ride.clear()
		return
	var a := f.torso.global_position
	if f.kick_timer>0.0 and a.distance_to(bench.global_position)<float(cfg.kick_m):
		bench.harmless = true
		bench.release_early(true)
		ride.clear()
		note("kicked",f.get_instance_id())
		return
	if a.distance_to(ride.at)>float(cfg.escape_m) or not sees(a,a+UP*0.48):
		ride.clear()
		return
	var cap := minf(Tuning.f("combo.max_push"),float(home.room.limits().dv_mps))
	var desired := float(cfg.rise_mps)*clampf(sqrt(spec.power*Tuning.f("combo.payload_share")),0.47,1.0)
	var boost := clampf(desired-f.torso.linear_velocity.y,0.0,minf(24.0*dt,maxf(0.0,cap-float(ride.given))))
	ride.given += boost
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and p.fighter==f and not p.severed and not p.freeze and not p.missing:
			p.apply_central_impulse(UP*(boost+f.gravity*dt*p.gravity_scale)*p.mass*clampf(home.room.yields(f),0.0,1.0))
	told["lift"] = float(ride.given)


func crash(body: Chair,f: Fighter,p: VoxelPart,at: Vector3,metres: float) -> void:
	if body!=bench or body.dead or body.harmless or not body.releasing or body.reserved<=0.0 or not eligible(f) or p.fighter!=f or p.severed or p.missing or metres<0.14 or warded(f,Vector3.DOWN,at,"animation"):
		return
	var k := clampf(sqrt(metres/float(cfg.ceiling_m)),0.11,1.0)*(0.42 if body.silenced else 1.0)
	var j := body.reserved*k
	body.reserved = 0.0
	var h := blow(f,p,at,Vector3.DOWN,j,"animation")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.chip_m)*sqrt(k))
	note("second",h.momentum())
	note("landed_on",f.get_instance_id())
	cue("impact_floor",at)


func tick_extra(dt: float) -> void:
	proof.step(self,_rise)
	if not is_instance_valid(bench) or bench.dead:
		ride.clear()
		return
	_share(dt)
	bench.carry(dt)


func _points() -> Array:
	var points := super()
	if is_instance_valid(bench) and not bench.dead:
		points.append(bench.global_position)
	return points


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if retired:
		return
	if school=="necromancy":
		if is_instance_valid(bench) and not bench.dead and bench.global_position.distance_to(at)<r+0.51 and bench._clear(at):
			note("seized",bench.origin_id)
			retire()
		else:
			for a: Vector3 in _points():
				if a.distance_to(at)<r+0.34 and sees(a,at):
					note("seized",a)
					retire()
					break
	elif school=="gravity":
		if is_instance_valid(bench) and not bench.dead and bench._clear(at) and (at.distance_to(bench.global_position)<r+0.56 or (not ride.is_empty() and is_instance_valid(ride.f) and at.distance_to(ride.f.torso.global_position)<r+0.67)):
			bench.release_early(true)
			ride.clear()
			note("weight",bench.origin_id)
		for q: Dictionary in proof.pending.values():
			if at.distance_to(q.site.at)<r+0.42 and sees(at,q.site.at):
				pin = true


func ongoing() -> bool:
	return not proof.pending.is_empty() or (is_instance_valid(bench) and not bench.dead)


func finish_extra() -> void:
	if is_instance_valid(bench):
		bench.retire()
	ride.clear()
	proof.pending.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(proof.confirm):
		court.hits.landed.disconnect(proof.confirm)


func detail(out: Array) -> void:
	if not retired and held>=0.0 and not strand.is_empty():
		var gleam_from: Vector3 = strand.from
		var gleam_to: Vector3 = strand.to
		var gleam_axis := gleam_from.direction_to(gleam_to)
		var gleam_span := gleam_from.distance_to(gleam_to)
		var gleam_side := gleam_axis.cross(UP if absf(gleam_axis.y)<0.97 else Vector3.FORWARD).normalized()
		var gleam_steps := clampi(ceili(gleam_span/0.087),1,268)
		var gleam_phase := 0.0 if rest else age*2.81
		for facet_ix: int in gleam_steps:
			var facet_u := (facet_ix+0.5)/float(gleam_steps)
			var facet_lit := fposmod(facet_u*6.0-gleam_phase,1.0)<0.21
			if not facet_lit:
				continue
			var facet_p := gleam_from.lerp(gleam_to,facet_u)+gleam_side*sin(facet_u*PI*10.0-gleam_phase)*0.057
			out.append(VoxelShape.cube(facet_p,0.109 if facet_lit else 0.072,Color("ffebba") if facet_lit else Color("c99368"),1.39 if facet_lit else 0.81))
		# A stopped ray folds back against the pane. Open air gets no impact burst.
		var gleam_hit: Dictionary = strand.get("hit",{})
		if gleam_hit.get("ward",false) and gleam_span>0.24:
			for fold_side: int in [-1,1]:
				for fold_ix: int in 4:
					var folded := gleam_to-gleam_axis*(0.044+0.036*fold_ix)+gleam_side*fold_side*(0.067+0.054*fold_ix)
					out.append(VoxelShape.cube(folded,0.084,Color("b9fcff"),1.41))
	# Two interlocked catches above the live timber.
	if spec.form=="wall" and is_instance_valid(gate) and not gate.broken:
		var catch_axis := flat_aim().cross(UP)
		var catch_top := gate.global_position+UP*float(cfg.wall_height_m)
		for catch_side: int in [-1,1]:
			var catch_root := catch_top+catch_axis*catch_side*minf(0.57,float(cfg.wall_half_m)*0.61)
			Ink.line(out,catch_root,catch_root+UP*0.33,0.128,BRASS,0.87)
			Ink.line(out,catch_root+UP*0.33,catch_top-catch_axis*catch_side*0.113+UP*0.051,0.112,LILAC,1.19)
			out.append(VoxelShape.cube(catch_root+UP*0.38,0.181,GRAIN,0.77))
	if not ride.is_empty() and is_instance_valid(ride.f) and is_instance_valid(ride.f.torso) and is_instance_valid(bench) and not bench.dead:
		var shared_centre: Vector3 = ride.f.torso.global_position
		var shared_axis := flat_aim().cross(UP)
		for shared_at: Vector3 in [shared_centre,bench.global_position]:
			for shared_side: int in [-1,1]:
				var shared_tip := shared_at+shared_axis*shared_side*0.291
				Ink.line(out,shared_tip+UP*0.19,shared_tip+UP*0.42,0.072,LILAC,1.09)
				Ink.line(out,shared_tip+UP*0.19,shared_tip+UP*0.249+shared_axis*shared_side*0.087,0.081,BRASS,1.28)
	if is_instance_valid(bench) and not bench.dead:
		bench.paint(out,0.0 if rest else age)
		var point := ground(bench.target)
		if point.is_finite():
			for i: int in [-1,1]:
				var a: Vector3 = point+flat_aim().cross(UP)*0.36*i+UP*0.08
				Ink.line(out,a-flat_aim()*0.28,a+flat_aim()*0.28,0.082,LILAC,0.94)
	if not ride.is_empty() and is_instance_valid(ride.f) and is_instance_valid(ride.f.torso):
		var a: Vector3 = ride.f.torso.global_position
		for i in 6:
			var d := Vector3.RIGHT.rotated(UP,TAU*i/6.0+age*1.62)
			Ink.line(out,a+d*0.39-UP*0.57,a+d*0.36-UP*0.27,0.065,LILAC,1.04)
