extends "res://scripts/duel/pairs/silent_edge.gd"
## The sound has no wound path. Its swept width can catch a sleeve or
## pane even when the one paid metal edge completely misses the body.
const Glass := preload("res://scripts/duel/pairs/timbre_break.gd")
const AMBER := Color("ffb42e")
const HONEY := Color("ffeb95")
var brittle := Glass.new()
var heard := {}
var chipped := {}
var knocked := {}
var wakes := []
var next_pulse := 0.0
var next_whistle := 0.0
var damped := false
var last_radius := 0.0


func release_look() -> Dictionary:
	return {"chunks":[AMBER,HONEY],"sparks":[HONEY,Art.HOT],"light":HONEY,"n":13}


func _send(at: Vector3,way: Vector3,k: float,turn := 0.0,speed := -1.0) -> void:
	var n := thrown.size()
	super(at,way,k,turn+PI/6.0,speed)
	if n<thrown.size():
		thrown.back().set_meta(&"last_sung",at)


func _prepare(h: HitEvent) -> void:
	super(h)
	if h.has_meta(&"illusion_edge"):
		h.remove_meta(&"illusion_edge")


func _thin(f: Fighter,p: VoxelPart,way: Vector3) -> void:
	var id := p.get_instance_id()
	if chipped.has(id) or chipped.size()>=int(cfg.shatter_n):
		return
	for owner_: Node in home._alive():
		if owner_==self or owner_.retired or not owner_.has_method(&"frozen"):
			continue
		var shell: Variant = owner_.frozen(f)
		if shell==null or shell.done or p not in shell.parts:
			continue
		# A pressure crack thins the ice, never the bone. A later
		# qualifying blunt impact remains responsible for a shatter.
		chipped[id] = true
		shell.thick = maxf(0.27,float(shell.thick)*float(cfg.crust_k))
		shell.secs = float(shell.t)+maxf(0.09,(float(shell.secs)-float(shell.t))*float(cfg.crust_k))
		var until := VoxelPart.clock()+maxf(0.09,float(shell.secs)-float(shell.t))
		p.frozen_until = minf(p.frozen_until,until)
		splash(p.global_position,-way,7,1.82,0.039,[HONEY,Color("9ce6ff")])
		cue("ice_crack",p.global_position)
		note("hairline",id)
		return


func _flinch(f: Fighter,p: VoxelPart,way: Vector3) -> void:
	if not _enemy(f) or not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f or DuelWard.covers(f,way):
		return
	_thin(f,p,way)
	var id := f.get_instance_id()
	if heard.has(id) or Knockback.guarded(f) or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by):
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var span := float(cfg.stagger_s)*clampf(spec.power,0.55,1.0)*clampf(home.room.dazes(f),0.0,1.0)
	if span<=0.041 or not RuneTrap.claim_control(f,span):
		return
	heard[id] = true
	f.stagger = maxf(f.stagger,span)
	note("flinch",id)
	splash(p.global_position,-way,4,1.35,0.03,[AMBER,HONEY])


func _tone(a: Vector3,b: Vector3,way: Vector3,only := 0) -> void:
	if retired or damped or dull or not a.is_finite() or not b.is_finite():
		return
	var radius := Tuning.f("combo.siren.path_m")
	var n := maxi(1,ceili(a.distance_to(b)/(radius*0.88)))
	for j: int in n:
		var point := a.lerp(b,(j+0.5)/n)
		brittle.strike(self,point,radius,false)
		for f: Fighter in others():
			if not _enemy(f) or (only!=0 and only!=f.get_instance_id()):
				continue
			var p := brushes(f,point,radius)
			if p==null:
				continue
			var edge := p.to_global(p.to_local(point).clamp(-p.half_ext,p.half_ext))
			if sees(point,edge):
				_flinch(f,p,way)
	if wakes.size()<36:
		wakes.append({"a":b,"d":way,"born":age})
	if age>=next_whistle:
		cue("splinter_hum",b)
		next_whistle = age+0.183
		note("sang",b)


func _reach(p: SolidPieces.Piece,to: Vector3) -> void:
	if p.has_meta(&"blunted"):
		return
	var prev: Vector3 = p.get_meta(&"last_sung",p.prev)
	var way := prev.direction_to(to)
	_tone(prev,to,flat_aim() if way.is_zero_approx() else way)
	p.set_meta(&"last_sung",to)


func _edge_reached(p: SolidPieces.Piece,at: Vector3) -> void:
	if not p.ward_hit:
		_reach(p,at)


func _slice(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,k: float,turn := 0.0) -> void:
	if not _enemy(f) or not is_instance_valid(p):
		return
	var first := not struck.has(f.get_instance_id())
	super(f,p,at,way,k,turn)
	if not first or not struck.has(f.get_instance_id()) or dull or damped:
		return
	var d := way.normalized() if not way.is_zero_approx() else flat_aim()
	_flinch(f,p,d)
	if spec.form in ["rune","imbue"]:
		_tone(at,at,d,f.get_instance_id())
	var id := f.get_instance_id()
	if not knocked.has(id):
		knocked[id] = true
		Knockback.push_only(f,budget*Tuning.f("combo.payload_share")*float(cfg.voice_k)*k,d,at,"sound")
		note("concussion",id)


func _ring() -> void:
	var radius := spec.radius_m*minf(1.0,age/float(cfg.ring_s))
	if not damped and (radius-last_radius>0.65 or radius>=spec.radius_m):
		var n := maxi(6,ceili(radius*TAU/1.52))
		for i: int in n:
			var axis := flat_aim().rotated(UP,TAU*i/n)
			var pt := fan+axis*radius
			if sees(fan,pt):
				_tone(pt,pt,axis)
		last_radius = radius
	super()


func animate(_dt: float) -> void:
	wakes = wakes.filter(func(q):return age-float(q.born)<0.213)
	if damped or age<next_pulse:
		return
	next_pulse = age+float(cfg.pulse_s)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			_reach(p,p.pos)
	if not saw.is_empty():
		_tone(saw.from,saw.to,saw.dir)
	if not posts.is_empty() and age>=float(cfg.arm_s):
		for at: Vector3 in posts:
			_tone(at+UP*0.31,at+UP*1.54,flat_aim())


func gust(at: Vector3,r: float) -> void:
	if retired or damped:
		return
	var points := []
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			points.append(p.pos)
	if not saw.is_empty():
		points.append(Geometry3D.get_closest_point_to_segment(at,saw.from,saw.to))
	if not trap.is_empty():
		points.append(trap.at+UP*0.19)
	if hunt.is_finite():
		points.append(hunt+UP*float(cfg.rise_m))
	if fan.is_finite():
		var d := fan.direction_to(at).slide(UP).normalized()
		points.append(fan+(d if not d.is_zero_approx() else flat_aim())*last_radius)
	for a: Vector3 in posts:
		points.append(a+UP*0.84)
	if coat>0.0 and is_instance_valid(source):
		points.append(source.torso.global_position)
	for pt: Vector3 in points:
		if pt.distance_to(at)<=r+0.36 and sees(pt,at):
			damped = true
			wakes.clear()
			note("hushed",pt)
			return


func busy() -> bool:
	return super() or not wakes.is_empty()


func dismiss() -> void:
	wakes.clear()


func paint(out: Array) -> void:
	super(out)
	if damped:
		return
	for q: Dictionary in wakes:
		var u := clampf((age-float(q.born))/0.213,0.0,1.0)
		var side: Vector3 = q.d.cross(UP).normalized()
		if side.is_zero_approx():
			side = flat_aim().cross(UP)
		var r := 0.216+0.533*(0.32 if quiet else u)
		for i in 13:
			var arc: Vector3 = side.rotated(q.d,TAU*i/13)
			var point: Vector3 = q.a+arc*r
			Ink.line(out,point,point+arc.cross(q.d)*r*0.243,0.051*(1.0-u),AMBER if i%3 else HONEY,1.08)
