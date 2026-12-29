extends "res://scripts/duel/pairs/felled_tree.gd"
## Only the first real arc can unfold a charged hunting animal. Its
## secondary links burn normally and never create more summons.
const Fur := preload("res://scripts/duel/pairs/charged_hide.gd")
const Runner := preload("res://scripts/duel/pairs/field_runner.gd")
var pets := []
var pending := []
var hatched := false
var targets := {}
var control_spent := false
var launch_count := 0
var delay_end := 0.0


func can_bite(f: Fighter,single := 0) -> bool:
	return eligible(f,single) and not targets.has(f.get_instance_id()) and left_for(f)>0.08


func _impact(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,frac: float,frozen: bool) -> bool:
	# Leave one nip in reserve even when the player keeps the Beam held.
	if spec.form=="beam" and struck.has(f.get_instance_id()) and left_for(f)<=budget*0.36:
		return false
	return super(f,p,at,way,frac,frozen)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard:
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _queue(at: Vector3,d: Vector3,single := 0) -> void:
	if at.is_finite():
		pending.append({"at":at,"d":d,"id":single})
		delay_end = age+float(cfg.queue_s)


func _hatch() -> void:
	if age>=delay_end:
		pending.clear()
	while not pending.is_empty() and Runner.Slots.enough(self):
		var q: Dictionary = pending.pop_front()
		var foot := ground(q.at)
		if not foot.is_finite() or not sees(q.at+UP*0.097,foot+UP*0.114):
			continue
		var body := Runner.new()
		var small := spec.form in ["burst","nova"]
		if not body.unfold(self,foot,q.d,float(cfg.pet_s),q.id,small,float(cfg.hp)*Tuning.f("combo.payload_share")):
			body.free()
			continue
		launch_count += 1
		body.direction = q.d
		body.route = {"born":age,"store":0.0,"center":foot,"turn":0.0,"exit":age+float(cfg.pace_s)}
		body.ready_at = age+(float(cfg.bite_delay_s) if spec.form=="bolt" else float(cfg.read_s))
		note("born",launch_count)


func react_to_arc(f: Fighter,p: VoxelPart,d: Vector3,linked: bool,_k: float) -> void:
	if hatched or linked or retired:
		return
	hatched = true
	note("primary",f.get_instance_id())
	if spec.form=="imbue":
		# The shoulder animal has no stride and spends a single nip
		# in the arc's already-paid contact, only on the sender.
		note("released",0.0)
		return
	if spec.form=="burst":
		for i: int in [0,-1,1]:
			_queue(p.global_position+d.cross(UP)*i*0.68,d)
	elif spec.form not in ["wall","nova","raise"]:
		_queue(p.global_position,d,f.get_instance_id() if spec.form=="rune" else 0)


func setup_site(q: Dictionary) -> void:
	if spec.form not in ["nova","wall","raise"] or launch_count+pending.size()>=2:
		return
	var d := flat_aim()
	if spec.form=="nova":
		for i: int in [-1,1]:
			var radial := d.rotated(UP,i*1.29)
			var start := feet_point()+radial*float(cfg.ring_m)
			if sees(feet_point()+UP*0.41,start+UP*0.41):
				_queue(start,-radial)
		return
	elif spec.form=="wall":
		d = d.cross(UP)
	elif launch_count+pending.size()>0:
		return
	_queue(q.at,d)


func update_site(_q: Dictionary,_dt: float) -> void: pass


func _goal(body: Runner,q: Dictionary,dt: float) -> Vector3:
	var root: Vector3 = body.route.center
	var t := age-float(body.route.born)
	var d := body.direction
	if spec.form=="beam" and held>=0.0:
		return root+d.rotated(UP,t*6.6)*float(cfg.loop_m)
	if spec.form=="rune" and age<body.route.exit:
		return root+d.rotated(UP,TAU*t/float(cfg.pace_s))*float(cfg.loop_m)
	if spec.form=="wall" and (q.is_empty() or age<body.route.exit):
		return root+d*(1.28+sin(t*4.82)*1.21)
	if spec.form=="nova" and age<body.route.exit:
		return feet_point()
	if spec.form=="raise" and q.is_empty():
		return root+d.cross(UP)*sin(t*4.76)*1.2
	if not q.is_empty():
		return q.at
	body.route.turn += dt*3.9
	return root+d.rotated(UP,body.route.turn)*0.74


func _drain(body: Runner) -> void:
	if body.route.store>0.0:
		note("drained",body.route.store)
		splash(body.global_position,UP,8,2.15,0.059,[Fur.SPARK,Fur.LEMON],0.62)
	body.route.store = 0.0


func _advance(body: Runner,dt: float) -> void:
	if age>=body.until:
		body.retire("expired")
		return
	var a := body.global_position
	if home.soaked(a):
		_drain(body)
	if age<body.ready_at:
		return
	var q := body.target(float(cfg.seek_m),false)
	var pacing: bool = (spec.form=="beam" and held>=0.0) or (spec.form in ["rune","wall","nova"] and age<body.route.exit)
	if not q.is_empty() and not pacing and q.gap<=float(cfg.bite_m):
		var ratio := float(body.route.store)/maxf(0.001,Tuning.f("combo.lt_beasts.max"))
		if Fur.bite(self,body,q,ratio,not control_spent,false):
			control_spent = true
			targets[q.f.get_instance_id()] = true
			note("distance",body.path)
			body.retire("spent")
		return
	var delta := (_goal(body,q,dt)-a).slide(UP)
	if delta.length()<0.055:
		return
	body.face = delta.normalized()
	var next := body.floor_at(a+delta.limit_length(dt*float(cfg.crawl_mps)))
	if not next.is_finite() or absf(a.y-next.y)>0.14 or not body.clear_line(a+UP*0.13,next+UP*0.13):
		return
	body.move_and_collide(next-a)
	var metres := (a-body.global_position).slide(UP).length()
	body.path += metres
	if home.soaked(body.global_position):
		_drain(body)
	else:
		body.route.store = minf(Tuning.f("combo.lt_beasts.max"),float(body.route.store)+metres*Tuning.f("combo.lt_beasts.charge_per_m"))
		if body.route.store>=Tuning.f("combo.lt_beasts.max"):
			note("charged",body.path)


func upkeep(dt: float) -> void:
	super(dt)
	if retired:
		return
	if not pending.is_empty():
		_hatch()
	for body: Runner in pets.duplicate():
		_advance(body,dt)


func repel(body: Runner) -> void:
	body.retire("scared")


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if retired:
		return
	if school in ["psychic","earth","water"]:
		for body: Runner in pets.duplicate():
			var a := body.global_position+UP*0.244
			if a.distance_to(at)>r or not body.clear_line(a,at):
				continue
			if school=="psychic":
				repel(body)
			elif school=="earth":
				body.retire("grounded")
			else:
				_drain(body)
	if school=="earth":
		super(school,at,r,energy,from)


func extra() -> bool:
	return not pets.is_empty() or not pending.is_empty()


func stop_all() -> void:
	pending.clear()
	for body: Runner in pets.duplicate():
		if is_instance_valid(body):
			body.retire()


func _exit_tree() -> void:
	stop_all()
	super()


func paint(out: Array) -> void:
	if held>=0.0 and not jet.is_empty():
		Fur.Line.line(out,jet.from,jet.to,0.082,Fur.SPARK,1.06)
	var t := 0.0 if quiet else age
	for body: Runner in pets:
		Fur.animal(out,body,t,float(body.route.store)/maxf(0.001,Tuning.f("combo.lt_beasts.max")),false)
	for flash: Dictionary in arcs:
		Fur.arc_line(out,flash.a,flash.b,t,0.06 if flash.link else 0.092)
	for q: Dictionary in marks+fields+([] if trap.is_empty() else [trap]):
		var high := 1.5 if spec.form=="raise" else 0.48
		var a: Vector3 = q.at
		for i in range(-1,2):
			var tip := a+flat_aim().cross(UP)*i*0.218+UP*(high-absf(i)*0.14)
			Fur.Line.line(out,a,tip,0.083,Fur.INK)
			out.append(VoxelShape.cube(tip,0.118,Fur.GOLD,0.81))
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		var p := source.torso.global_position+UP*0.339+source.torso.global_basis.x*0.262
		out.append(VoxelShape.cube(p,0.213,Fur.SIENNA,0.0))
		for sign_: float in [-1.0,1.0]:
			var ear := p+UP*0.11+source.torso.global_basis.x*0.071*sign_
			out.append(VoxelShape.cube(ear,0.071,Fur.GOLD,0.78))
			Fur.Line.line(out,ear,ear+UP*0.115,0.043,Fur.CREAM)
