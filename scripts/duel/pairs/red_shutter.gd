extends "res://scripts/duel/pairs/hot_blood.gd"
## A cut in one side of the brow. No sightline is changed for anyone
## except its owner. Turning the clear side towards danger still works.
const Tissue := preload("res://scripts/duel/pairs/edge_flow.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Lid := preload("res://scripts/duel/pairs/half_veil.gd")
const KEY := &"ord_red_eye"
const INK := [Color("1d1127"),Color("770d39"),Color("b91c46"),Color("ff886a")]
var calm := false
var shutters := {}
var checked := {}
var beasts := []
var remain := -1.0


func start() -> void:
	calm = is_instance_valid(court.hud) and court.hud.reduce_motion
	court.hits.landed.connect(_confirmed)
	super()


func release_look() -> Dictionary:
	return {"chunks":INK,"sparks":[INK[2]],"light":INK[1],"n":12}


func _arrow(t: float,_speed: float) -> Array:
	var out := []
	var spin := 0.0 if calm else t*7.4
	for n in 10:
		var y := sin(PI*n/10.0)
		var at := Vector3(0,0,n*0.098-0.31)
		out.append(VoxelShape.cube(at,0.053+0.081*y,INK[0],0.0))
		for s: float in [1.0,-1.0]:
			var edge := at+Vector3.RIGHT.rotated(Vector3.BACK,spin+n*0.37)*s*0.125*y
			out.append(VoxelShape.cube(edge,0.071,INK[3 if n==1 else 2],0.0))
	return out


func bolt() -> void:
	_needle(ev.aim_dir, 1.0)
	cue("rain_blown", ev.tip)


func burst() -> void:
	var side := flat_aim().cross(UP)
	for i in range(-1, 2):
		_needle((ev.aim_dir + side * (i * tan(deg_to_rad(float(cfg.fan_deg))))).normalized(), 1.0 / 3.0)
	cue("rain_blown", ev.tip)


func _needle(dir: Vector3, k: float) -> void:
	var p := throw_body("blood", budget * k, _land, _arrow, ev.tip, dir, float(cfg.strike_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.g = 0.0
		p.g_after = 0.0
		p.kind = "cut"
		p.mass_kg = float(Grammar.element("blood").mass) * k
		p.can_sever = false


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or p.caster!=source or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if hit.get("fighter") != null:
		receive(hit.fighter, hit.part, hit.at, hit.dir)
	else:
		splash(hit.at, hit.normal, 11, 2.8, 0.055, INK)
		note("spent", hit.at)


func nova() -> void:
	sweep(float(cfg.nova_m),false)
	cue("rain_blown",feet_point())


func imbue() -> void:
	lasting = true
	set_coat(worn)
	coat = minf(coat,float(cfg.coat_s))
	cue("orb_seat",source.torso.global_position)


func worn(h: HitEvent,p: VoxelPart) -> void:
	if retired or coat<=0.0 or not counters.is_empty():
		return
	super(h,p)
	coat = 0.0


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter and supports(source.grabbed_by):
		counters.append(coat_grab(source.grabbed_by,source.torso.global_position))
		coat = 0.0
		note("shed")
	super()


func receive(f: Fighter,p: VoxelPart,at: Vector3,dir: Vector3) -> void:
	if retired or not is_instance_valid(f) or f==source or not f.alive or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return
	var repeat := spec.form=="beam" and struck.has(f.get_instance_id())
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h: HitEvent
	if repeat:
		if not eligible(f) or Suture.friendly(self,f) or left_for(f)<=0.05 or warded(f,dir,at,"blood"):
			return
		h = blow(f,p,at,dir,budget*0.118,"blood","cut")
		if h!=null:
			h.wet = float(Grammar.element("blood").wet)
			h.set_meta(&"bone_safe",true)
			h.set_meta(&"school_trial",true)
	else:
		var mist := {"kind":"plaster","colors":INK,"fill":0.09,"size":0.055,"emit":0.0,
			"climb_s":0.14,"burn_s":0.24,"linger_s":0.4,"top":0.53}
		h = point(f,p,at,dir,mist)
	if h==null:
		return
	h.set_meta(&"depth_k",minf(0.48,by_size("depth")*Tuning.f("blood.power"))*(0.37 if repeat else 1.0))
	SpellHits.set_edge(h,h.velocity.normalized().cross(UP).normalized()*0.13)
	if repeat:
		return
	remain = age+0.21
	h.set_meta(&"red_eye",get_instance_id())
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
		note("sender",f)
	if f is Creature:
		beasts.append({"f":f,"p":p,"before":before,"at":p.to_local(at),"until":remain,"h":h,"ok":false})


func _confirmed(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	if retired or h.get_meta(&"red_eye",0)!=get_instance_id() or not is_instance_valid(f) or not is_instance_valid(p):
		return
	if p.fighter!=f or result.is_empty() or result.get("cocoon",false) or result.get("blocked",false) or result.get("clot",false):
		return
	if f is Creature:
		for q: Dictionary in beasts:
			if q.h==h and q.f==f:
				q.ok = true
	elif Tissue.tissue(result,p):
		_shut(f,p,h.point)


# The view looks along local +Z at zero yaw. The camera's screen
# right is therefore world -X, independently of torso lag.
func _side_at(f: Fighter,p: VoxelPart,at: Vector3) -> float:
	var facing := f.yaw
	for w: Wizard in court.wizards:
		if is_instance_valid(w) and w.f==f:
			facing = w.face_yaw
			break
	var right := Vector3.LEFT.rotated(UP,facing)
	var center := p.global_position if p==f.head else f.torso.global_position
	return 1.0 if (at-center).dot(right)>=0.0 else -1.0


func _shut(f: Fighter,p: VoxelPart,at: Vector3) -> void:
	var id := f.get_instance_id()
	if checked.has(id):
		return
	checked[id] = true
	if not home.can_hit(f) or DuelDodge.passing(f) or Knockback.guarded(f) or home.blinded(f) or Reveal.marked(f):
		return
	if f.has_meta(KEY) and is_instance_valid(f.get_meta(KEY)):
		return
	if f.state in ["down","rising"] or is_instance_valid(f.grabbed_by) or Tuning.i("combo.zone_control_hits")<1:
		return
	var brow := p==f.head and Suture._open(p)
	var span := Tuning.f("combo.blood_shadow.s")*Tuning.f("combo.payload_share") if brow else float(cfg.body_s)
	if f is Creature:
		var beast := f as Creature
		if beast.boss or beast.reactor().guarded() or home.room.yields(f)<=0.0:
			return
		span = minf(span,float(cfg.blink_s))
	span *= clampf(float(home.room.dazes(f)),0.0,1.0)
	if span<0.055 or not RuneTrap.claim_control(f,span):
		return
	var sign_x := _side_at(f,p,at)
	var q := {"id":id,"f":f,"p":p,"side":sign_x,"end":age+span,"brow":brow,"at":p.to_local(at)}
	shutters[id] = q
	f.set_meta(KEY,self)
	if f is Creature:
		(f as Creature).stagger = maxf((f as Creature).stagger,span)
	elif home.room.mine(f) and DisplayServer.get_name()!="headless":
		var mask := Lid.new()
		mask.reveal(self,f,sign_x,span,calm)
		q.mask = mask
	note("shutter",id)
	note("side",sign_x)
	if brow:
		note("brow",id)


func _alive(q: Dictionary) -> bool:
	if retired or age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p):
		return false
	if q.p.severed or q.p.missing or not q.f.has_meta(KEY) or q.f.get_meta(KEY)!=self or Reveal.marked(q.f):
		return false
	return not q.brow or Suture._open(q.p)


func blocks_eye(f: Fighter,origin: Vector3,right: Vector3,target: Vector3) -> bool:
	var q: Dictionary = shutters.get(f.get_instance_id(),{})
	return not q.is_empty() and _alive(q) and origin.direction_to(target).dot(right)*float(q.side)>0.108


func _clear_eye(q: Dictionary) -> void:
	shutters.erase(q.id)
	if is_instance_valid(q.f) and q.f.has_meta(KEY) and q.f.get_meta(KEY)==self:
		q.f.remove_meta(KEY)
	if is_instance_valid(q.get("mask")):
		q.mask.hide()
		q.mask.queue_free()
	note("cleared",q.id)


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	for q: Dictionary in shutters.values():
		if not _alive(q):
			continue
		var f: Fighter = q.f
		var pos := f.head.global_position if is_instance_valid(f.head) else f.torso.global_position
		var closest := Geometry3D.get_closest_point_to_segment(pos,a,b)
		if skin==f or (pos.distance_to(closest)<=width+0.45 and sees(closest,pos)):
			_clear_eye(q)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired:
		return
	if school=="light":
		lit_segment(at,at+UP*0.89,r,null)
	elif school=="life" and is_instance_valid(casting_arm()):
		close_price(at,r,"sealed")
		if told.has("sealed"):
			if spec.form=="beam" and ev.held_fn.is_valid():
				var pen := ev.held_fn.get_object() as Caster
				if pen!=null and pen.beam_state().get("ev")==ev:
					pen.beam_state().clear()
			retire()


func work(dt: float) -> void:
	super(dt)
	if held<0.0:
		jet.clear()
	for q: Dictionary in beasts.duplicate():
		var beast: Creature = q.f
		if age>=float(q.until) or not is_instance_valid(beast) or not beast.alive or not is_instance_valid(q.p):
			beasts.erase(q)
		elif (q.ok or (trial_id>0 and beast.last_spell_id==trial_id)) and beast.visual.cell_count()<int(q.before):
			beasts.erase(q)
			note("skin",beast)
			if not q.p.severed and not q.p.missing:
				_shut(beast,q.p,q.p.to_global(q.at))
	for q: Dictionary in shutters.values():
		if not _alive(q):
			_clear_eye(q)


func busy() -> bool:
	return super() or not shutters.is_empty() or not beasts.is_empty() or age<remain


func retire() -> void:
	if not retired:
		super()
	beasts.clear()
	flashes.clear()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
	for q: Dictionary in shutters.values():
		_clear_eye(q)


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	var t := 0.0 if calm else age
	if not jet.is_empty():
		var side: Vector3 = jet.dir.cross(UP).normalized()
		var steps := clampi(ceili(jet.from.distance_to(jet.to)/0.103),2,154)
		for n: int in steps:
			var at: Vector3 = jet.from.lerp(jet.to,float(n)/steps)
			out.append(VoxelShape.cube(at,0.122,INK[0],0.0))
			var curl := side*cos(n*0.39+t*4.6)+UP*sin(n*0.39+t*4.6)
			out.append(VoxelShape.cube(at+curl*0.076,0.072,INK[2],0.0))
	for q: Dictionary in line:
		var h := (2.45 if q.post else 1.83)*clampf(age/float(cfg.arm_s),0.1,1.0)
		for i: int in (9 if q.post else 3):
			var axis := Vector3.RIGHT.rotated(UP,2.41*i)
			var lip: Vector3 = q.at+UP*h+axis*float(q.r)*(0.72 if q.post else 0.23)
			for j in 13:
				var u := j/12.0
				var a := lip-UP*h*u+axis*(sin(u*PI)*0.21+0.047*cos(i+t*4.9))
				out.append(VoxelShape.cube(a,0.134+0.069*u,INK[0] if j%3==0 else INK[1],0.0))
			out.append(VoxelShape.cube(lip-UP*h*fposmod(t+i*0.27,1.0)+axis*0.28,0.13,INK[3],0.0))
	if not trap.is_empty():
		for i in 7:
			var d := Vector3.RIGHT.rotated(UP,i*TAU/7.0)
			for j in 9:
				var side := d.rotated(UP,0.088*j)
				var a: Vector3 = trap.at+UP*0.058+side*float(trap.r)*(j+1)/9.0
				out.append(VoxelShape.cube(a,0.206-0.014*j,INK[2 if j==8 else i%2],0.0))
	if coat>0.0 and is_instance_valid(source.torso):
		for i in 9:
			var side := Vector3.RIGHT.rotated(UP,TAU*i/9.0)
			var from := source.torso.global_position+side*0.43
			for n in 5:
				out.append(VoxelShape.cube(from+UP*(0.066*n-0.15+sin(t+i)*0.084),0.082,INK[2 if n==0 else 0],0.0))
	for q: Dictionary in flashes:
		var u := clampf((age-float(q.born))/0.44,0.0,1.0)
		for i in 14:
			var d := Vector3.RIGHT.rotated(UP,TAU*i/14.0)
			for n in 4:
				var a: Vector3 = q.at+d*float(q.r)*(u+0.02)*(1.0-n*0.063)+UP*0.43*sin(u*PI)
				out.append(VoxelShape.cube(a,maxf(0.04,0.128-0.076*u),INK[2 if n==0 else 0],0.0))
	for q: Dictionary in shutters.values():
		if not _alive(q):
			continue
		var f: Fighter = q.f
		var part := f.head if is_instance_valid(f.head) else f.torso
		var side := float(q.side)
		for i in 7:
			var lip := part.to_global(Vector3(side*0.074,0.065-i*0.039,-part.half_ext.z-0.018))
			out.append(VoxelShape.cube(lip,0.084-i*0.007,INK[0 if i<3 else 2],0.0))
