extends "res://scripts/duel/pairs/prop_drive.gd"
## A real borrowed prop moves in a straight line. Only the outer
## figure is a lie. It cannot deal a second hit or become a homing target.
const CoatSkin := preload("res://scripts/duel/pairs/silent_twin.gd")
const Marks := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Art := preload("res://scripts/duel/pairs/wing_etch.gd")
const Honey := Color("ffc372")
const Plum := Color("bf86ff")
const Oak := Color("784432")
var strand := {}
var figures := []
var exposed := false
var quiet := false
var sender := {}


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()
	if prop.is_empty() or retired:
		return
	if not trap.is_empty():
		_dress(trap.at+UP*0.91,null,"trap")
	if is_instance_valid(gate):
		for n: int in [-1,0,1]:
			_dress(gate.global_position+UP*0.92+flat_aim().cross(UP)*n*1.06,null,"post")
	if coat>0.0:
		_dress(prop.at,null,"coat")


func release_look() -> Dictionary:
	return {"chunks":[Oak,Honey,Plum],"sparks":[Honey],"light":Plum,"n":13}


func _dress(at: Vector3,p: SolidPieces.Piece,mode: String) -> void:
	if exposed or retired or figures.size()>=int(cfg.skin_n) or not at.is_finite() or not is_instance_valid(source) or Marks.marked(source):
		return
	var image := CoatSkin.new()
	add_child(image)
	image.place(source,at,float(cfg.life_s))
	figures.append({"at":at,"p":p,"image":image,"mode":mode})
	note("dressed",mode)


func _pop(q: Dictionary) -> void:
	figures.erase(q)
	if is_instance_valid(q.image):
		q.image.hide()
		q.image.queue_free()
	note("popped",q.at)


func _fire() -> void:
	var before := thrown.size()
	super()
	if thrown.size()>before:
		var p: SolidPieces.Piece = thrown.back()
		p.g = 0.0
		p.g_after = 0.0
		p.drag = 0.0
		_dress(p.pos,p,"charge")
		cue("rock_knock",p.pos)


func _arrive(p: SolidPieces.Piece,hit: Dictionary,k: float,native: float) -> void:
	for q: Dictionary in figures.duplicate():
		if q.p==p:
			_pop(q)
	if _owns_prop(p):
		super(p,hit,k,native)


func burst() -> void:
	var side := flat_aim().cross(UP)
	var from := ev.tip+side*0.37
	if not sees(ev.tip,from):
		from = ev.tip
	var dir := from.direction_to(ev.lock_point) if ev.lock_point.is_finite() else ev.aim_dir
	_charge(from,dir if not dir.is_zero_approx() else ev.aim_dir,0.93)


func nova() -> void:
	# One object splits on release. Each straight lane locks to where
	# the opponent stood, never to their next position.
	var a := source.torso.global_position
	var candidates := []
	for item: Array in near(a,float(cfg.nova_m)):
		var f: Fighter = item[0]
		if not _opponent(f) or not is_instance_valid(item[2]) or not sees(a,item[2].global_position):
			continue
		candidates.append(item[2].global_position)
		if candidates.size()>=int(cfg.skin_n):
			break
	for to: Vector3 in candidates:
		var d := a.direction_to(to)
		if d.is_zero_approx():
			continue
		var from := a+d*0.39
		if not sees(a,from):
			continue
		_charge(from,d,1.0/candidates.size())
		_fire()
	_break(a,UP)


func _opponent(f: Fighter) -> bool:
	if not is_instance_valid(f) or f==source or not home.can_hit(f) or DuelDodge.passing(f):
		return false
	return int(f.memory.get("summoner",-1))!=source.slot if f is Creature else not friend(f)


func _answer_blow(h: HitEvent,p: VoxelPart) -> void:
	if retired or coat<=0.0 or not is_instance_valid(p) or not sender.is_empty():
		return
	sender = coat_hit(h,p.global_position)
	if not sender.is_empty():
		coat = 0.0
		note("burst_coat")
		note("shed")


func stream(dt: float) -> Dictionary:
	strand = super(dt)
	return strand


func work(dt: float) -> void:
	if not retired and coat>0.0 and is_instance_valid(source) and is_instance_valid(source.grabbed_by):
		var holder: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		if holder is Fighter and _opponent(holder):
			sender = coat_grab(holder,source.torso.global_position)
			coat = 0.0
			note("shed")
	if not retired and not sender.is_empty() and not sender.has("attempted"):
		sender["attempted"] = true
		for f: Fighter in others():
			if not _opponent(f) or not coat_from(f,sender):
				continue
			var p := brushes(f,sender.at,float(cfg.reply_m))
			if is_instance_valid(p) and sees(sender.at,p.global_position):
				var dir: Vector3 = sender.at.direction_to(p.global_position)
				if not dir.is_zero_approx():
					_charge(sender.at+dir*0.16,dir,1.0)
			break
	super(dt)


func _body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if spec.form=="imbue" and (sender.is_empty() or not is_instance_valid(f) or not coat_from(f,sender)):
		return
	if not _opponent(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing or warded(f,d,at,"animation"):
		return
	var j := budget*(float(cfg.launch_k)+float(cfg.body_k))*k
	var h := blow(f,p,at,d,j,"animation")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.chip_m)*sqrt(k))
	if not _touched.has(f.get_instance_id()):
		_touched[f.get_instance_id()] = true
		var flat := d.slide(UP).normalized()
		pay_off(f,flat_aim() if flat.is_zero_approx() else flat,float(cfg.recoil_mps)*sqrt(k),_flash(),"animation")
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	for q: Dictionary in figures.duplicate():
		if q.mode in ["post","trap"]:
			_pop(q)


func _flash() -> Dictionary:
	return {"kind":"plaster","colors":[Oak,Honey,Plum],"fill":0.16,"emit":0.28,"climb_s":0.12,"burn_s":0.1,"linger_s":0.43,"top":0.77}


func _break(at: Vector3,way: Vector3) -> void:
	splash(at,way+UP*0.27,11,3.4,0.064,[Oak,Honey,Plum])


func _advance(_dt: float) -> void:
	for q: Dictionary in figures.duplicate():
		var gone := exposed or not is_instance_valid(source) or not source.alive or Marks.marked(source)
		if q.mode=="charge":
			gone = gone or not q.p.in_flight() or not _owns_prop(q.p)
			q.at = q.p.pos
		elif q.mode=="post":
			gone = gone or not is_instance_valid(gate) or gate.broken
		elif q.mode=="trap":
			gone = gone or trap.is_empty()
		else:
			gone = gone or coat<=0.0
		if gone or not is_instance_valid(q.image):
			_pop(q)
		else:
			q.image.global_position = q.at
			q.image.track(0.27)


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	for q: Dictionary in figures.duplicate():
		var pt := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(q.at,a,b)
		if skin==source or (pt.distance_to(q.at)<=width+0.61 and sees(pt,q.at)):
			_pop(q)
			exposed = true


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if school=="light":
		lit_segment(at,at,r,null)
	elif school=="necromancy":
		for point: Vector3 in _points():
			if point.distance_to(at)<=r+0.34 and sees(at,point):
				super(school,at,r,energy,from_)
				return


func _drop_payload() -> void:
	for q: Dictionary in figures.duplicate():
		_pop(q)


func _exit_tree() -> void:
	_drop_payload()
	super()


func _flight() -> Callable:
	return _wood


func _wood(t: float,_speed: float) -> Array:
	return furniture(t,quiet)


static func furniture(t: float,calm: bool) -> Array:
	var out := []
	var roll := 0.0 if calm else t*5.26
	for s: int in [-1,1]:
		for i in 5:
			var a := Vector3(s*0.109,i*0.066-0.122,0.046).rotated(Vector3.FORWARD,roll)
			out.append(VoxelShape.cube(a,0.082,Honey if i==4 else Oak,0.13))
		for i in 4:
			var seat := Vector3(i*0.065-0.097,0.018,s*0.071).rotated(Vector3.FORWARD,roll)
			out.append(VoxelShape.cube(seat,0.093,Oak,0.08))
	return out


func paint(out: Array) -> void:
	if retired:
		return
	if held>=0.0 and not strand.is_empty():
		var tip: Vector3 = strand.from
		var stop: Vector3 = strand.to
		for i in 9:
			Art.line(out,tip.lerp(stop,i/9.0),tip.lerp(stop,(i+1)/9.0),0.081,Honey if i%3 else Plum,1.22)
	var t := 0.0 if quiet else age
	for q: Dictionary in figures:
		var a: Vector3 = q.at+flat_aim()*0.41+UP*0.33
		for i in 12:
			var u := i*0.13+t*5.1
			var b := a+flat_aim().cross(UP)*cos(u)*0.25+UP*sin(u*2.0)*0.16
			out.append(VoxelShape.cube(b,0.033+0.002*i,Plum if i%2 else Honey,0.87))
	if not wake.is_empty():
		Art.line(out,prop.at,wake.from,0.031,Honey,0.33)
	for point: Vector3 in _points():
		for i in 4:
			var foot := point+flat_aim().rotated(UP,i*TAU/4.0)*0.173
			out.append(VoxelShape.cube(foot,0.077,Honey,0.46))
