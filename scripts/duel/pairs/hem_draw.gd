extends "res://scripts/duel/pairs/chord_hand.gd"
## The body supplies the strike. This row replaces all normal controls
## with one removable grip. No ankle trip, pin or second native haul.
const Cards := preload("res://scripts/duel/pairs/grip_lots.gd")
const Hem := preload("res://scripts/duel/pairs/loose_hem.gd")
const PINK := Color("fb66cc")
var ticket := {}
var settled := ""
var body_id := ""
var hint := ""
var boost := 1.0
var grips := []
var pending := []
var answers := {}
var rearm := 0.0


func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(Cards.TICKET,{})
	if ticket.is_empty():
		ticket = Cards.deal(home,spec,cast_id,false)
	if not ticket.is_empty():
		var card: Dictionary = ticket.tickets[0]
		hint = card.hint
		body_id = card.id
		settled = card.order


func release_look() -> Dictionary:
	_seed()
	var tint := Cards.Die.color(hint) if not hint.is_empty() else PINK
	return {"chunks":[PINK,Hand.LILAC,tint],"sparks":[tint,PINK],"light":tint,"n":13}


func start() -> void:
	_seed()
	if body_id not in Cards.pool(home.table(),spec.form,true):
		retire()
		return
	boost = Tuning.f("chaos.power_ranked" if duel!=null and duel.opts.get("ranked",false) else "chaos.power")
	if body_id=="telekinesis":
		boost = maxf(boost,Tuning.f("combo.double_power"))
	budget = minf(float(home.room.limits().max_J),budget*boost)
	note("rolled",settled)
	note("tell",hint)
	super()


func _throw(d: Vector3,k: float) -> void:
	var a := ev.tip
	var b := a+d*minf(float(cfg.beam_m),a.distance_to(ev.lock_point))
	if body_id in ["gravity","space"]:
		var span := Tuning.f("combo.gravity_drop_delay_s" if body_id=="gravity" else "combo.space_exit_telegraph_s")
		var origin := b+UP*2.28 if body_id=="gravity" else b-d*2.57
		if sees(a,b) and sees(origin,b):
			pending.append({"at":origin,"b":b,"end":age+span,"k":k})
		return
	_launch(a,d,k)


func _launch(a: Vector3,d: Vector3,k: float) -> void:
	var speed := float(cfg.flight_mps)
	match body_id:
		"metal": speed *= 1.37
		"life","beasts": speed *= 0.83
		"water": speed *= 1.18
		"nature": speed *= 0.91
	var p := throw_body("chaos",budget*k,_contact.bind(k),_shell,a,d,speed)
	if p==null:
		return
	p.can_sever = false
	p.g = 0.0
	p.hits = 1
	p.kind = _kind(body_id)
	p.set_meta(&"grip_body",body_id)
	if body_id=="water":
		p.wet = 1.0


func _kind(id: String) -> String:
	match id:
		"blood","beasts": return "cut"
		"necromancy": return "stab"
		_: return "blunt"


func _contact(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
	elif is_instance_valid(hit.get("fighter")):
		var f: Fighter = hit.fighter
		if valid(f) and not requested.has(f.get_instance_id()):
			var part: VoxelPart = hit.part
			if is_instance_valid(part) and part.fighter==f and not warded(f,hit.dir,hit.at,"chaos"):
				requested[f.get_instance_id()] = true
				_land(f,part,hit.at,hit.dir,k,body_id)


func bolt() -> void:
	_throw(ev.aim_dir,1.0)


func burst() -> void:
	for i: int in int(cfg.burst_n):
		_throw(ev.aim_dir.rotated(UP,deg_to_rad(float(cfg.fan_deg))*(i-1)*0.5),0.59)


func nova() -> void:
	var a := feet_point()+UP*1.06
	for hit: Array in near(a,float(cfg.ring_m)):
		offer(hit[0],a,hit[2].global_position,0.91)


func _next_body() -> String:
	# Per-grabber redraws stay within the committed price. Never create
	# a blood payment after release or borrow a second cast.
	if answers.is_empty():
		return body_id
	var choices := []
	for id: String in Cards.pool(home.table(),spec.form,true):
		if id=="blood":
			continue
		var cost := Cards.Tariff.tariff(Cards.order(id,true))
		if float(cost.total)<=float(ticket.price.total)+0.001:
			choices.append(id)
	return Cards.Die.pick(choices,VfxSeed.rng(cast_id,"hem.grab."+str(answers.size()),home.room.seed_of())) if not choices.is_empty() else body_id


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	var id := body_id
	if spec.form=="imbue":
		if answers.has(f.get_instance_id()):
			return
		id = _next_body()
		answers[f.get_instance_id()] = id
		note("grabber",id)
	var d := from.direction_to(p.global_position)
	_land(f,p,p.global_position,flat_aim() if d.is_zero_approx() else d,k,id)


func _land(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,id: String) -> void:
	if not valid(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return
	var j := minf(left_for(f),budget*k*(0.74 if id=="metal" else 0.61))
	if id=="blood":
		j = minf(left_for(f),j*Tuning.f("blood.power"))
	var h := blow(f,p,at,d,j,id,_kind(id))
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"grip_body",id)
	eats(h,float(cfg.bruise_m)*sqrt(k))
	if id=="water" and not f is Creature:
		ClothLayer.soak(f,p,at,0.51)
	var who := f.get_instance_id()
	pay_off(f,d,0.0,Hand.print_of(),id)
	note("pressure",who)
	note("body",id)
	if spec.form=="imbue":
		note("returned",who)
	if controlled.has(who):
		return
	controlled[who] = true
	var q := Hem.take(f,at)
	if q.is_empty():
		note("bare",who)
		return
	var span := float(cfg.drag_s)*clampf(home.room.dazes(f),0.0,1.0)
	if span<=0.0 or Knockback.guarded(f) or RuneTrap._roots.has(who) or not RuneTrap.claim_control(f,span):
		return
	q.end = age+span
	q.id = id
	grips.append(q)
	note("caught_hem",who)
	cue("hand_close",at)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if coat<=0.0 or retired:
		return
	super(h,p)
	rearm = age+float(cfg.hang_s)


func _sleeve() -> void:
	var grabbed := coat>0.0 and is_instance_valid(source.grabbed_by)
	super()
	if grabbed and coat<=0.0:
		rearm = age+float(cfg.hang_s)


func advance(dt: float) -> void:
	if spec.form=="imbue" and rearm>0.0 and age>=rearm:
		rearm = 0.0
		coat = maxf(0.0,spec.duration_s-age)
	for q: Dictionary in pending.duplicate():
		if age>=float(q.end):
			pending.erase(q)
			_launch(q.at,q.at.direction_to(q.b),q.k)
	for q: Dictionary in grips.duplicate():
		var at := Hem.point(q)
		if age>=float(q.end) or not at.is_finite() or not sees(at,source.torso.global_position) or Knockback.guarded(q.f):
			grips.erase(q)
			note("released")
			continue
		var to: Vector3 = (source.torso.global_position-at).slide(UP)
		if to.length()<=float(cfg.hold_m):
			grips.erase(q)
			continue
		var cap := minf(float(cfg.drag_mps),float(home.room.limits().dv_mps))
		if carry(q.f,to.normalized()*cap,cap*7.0,dt):
			note("towed",q.f.get_instance_id())
		else:
			grips.erase(q)


func arcane(at: Vector3,r: float) -> void:
	super(at,r)
	for q: Dictionary in grips.duplicate():
		var here := Hem.point(q)
		if not here.is_finite() or here.distance_to(at)<=r+0.27:
			grips.erase(q)
			note("released",at)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school!="time" or retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<=r+p.radius:
			p.state = SolidPieces.GONE
			note("rewound",at)
	for q: Dictionary in pending.duplicate():
		if minf(q.at.distance_to(at),q.b.distance_to(at))<=r+0.31:
			pending.erase(q)
			note("rewound",at)
	arcane(at,r)


func moving() -> bool:
	return rearm>0.0 or not pending.is_empty() or not grips.is_empty()


func release_all() -> void:
	rearm = 0.0
	pending.clear()
	grips.clear()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func _shell(t: float,_speed: float) -> Array:
	var out := []
	var tint := Cards.Die.color(body_id)
	var k := smoothstep(0.0,float(cfg.settle_s),t)
	for j in 5:
		var side := Vector3.RIGHT.rotated(Vector3.FORWARD,TAU*j/5.0)
		var p := side*0.135
		var tip := p*(1.13-k*0.64)+Vector3.FORWARD*0.18
		Ink.line(out,p-Vector3.FORWARD*0.15,p,0.059,PINK)
		Ink.line(out,p,tip,0.066,tint,0.82)
		out.append(VoxelShape.cube(tip,0.061,Hand.HOT,1.07))
	return out


func paint(out: Array) -> void:
	super(out)
	if retired or body_id.is_empty():
		return
	if age<float(cfg.mark_s):
		var k := smoothstep(0.0,float(cfg.settle_s),age)
		Hand.palm(out,ev.tip+ev.aim_dir*0.41,flat_aim(),0.43,k)
		Ink.line(out,ev.tip,ev.tip+ev.aim_dir*0.63,0.093,Cards.Die.color(hint).lerp(Cards.Die.color(body_id),k))
	for q: Dictionary in pending:
		Hand.palm(out,q.b+UP*0.167,flat_aim(),0.62,0.71,true)
		Ink.line(out,q.at,q.b,0.056,PINK)
	for q: Dictionary in grips:
		var at := Hem.point(q)
		if not at.is_finite():
			continue
		var d := at.direction_to(source.torso.global_position)
		Hand.palm(out,at+UP*0.072,d,0.32,0.95)
		Ink.line(out,at,at+d*0.63,0.052,Cards.Die.color(q.id))
