extends "res://scripts/duel/pairs/red_shutter.gd"
## One paid release uses one mark. Synchronous dispatch lets us find
## the original missile without touching older or later spells.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const SIGN := &"ord_sigil"
const WHITE := Color("fffaf2")
var signs := {}
var spent := false
var chosen := {}
var release_id := 0
var first_piece := -1
var arrow: SolidPieces.Piece
var channel: CastEvent
var arc := 0.0


func eligible(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func _arrow(t: float,v: float) -> Array:
	var out := super(t,v)
	for i in 5:
		out.append(VoxelShape.cube(Vector3(0,0,0.19-i*0.064),0.105,WHITE,1.21))
	return out


func _shut(f: Fighter,p: VoxelPart,at: Vector3) -> void:
	if spent or retired or not Garden.opponent(self,f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return
	if source.has_meta(SIGN) and source.get_meta(SIGN)!=self:
		var old: Node = source.get_meta(SIGN)
		if is_instance_valid(old):
			if old.cast_id>cast_id:
				return
			old.forget_sigil()
	source.set_meta(SIGN,self)
	var id := f.get_instance_id()
	signs[id] = {"f":f,"p":p,"lp":p.to_local(at),"until":age+Tuning.f("combo.blood_arcane.s")}
	note("marked",id)
	note("stamped",p)


func _valid_sign(q: Dictionary) -> bool:
	return not retired and not q.is_empty() and age<float(q.until) and Garden.opponent(self,q.f) and is_instance_valid(q.p) and q.p.fighter==q.f and not q.p.missing and not q.p.severed


func _point_on(q: Dictionary) -> Vector3:
	return q.p.to_global(q.lp).lerp(q.p.global_position,0.31)


func _bend(a: Vector3,d: Vector3,dt: float) -> Vector3:
	if not _valid_sign(chosen):
		return d
	var mark := _point_on(chosen)
	var dir := a.direction_to(mark)
	if not sees(a,mark) or dir.is_zero_approx():
		return d
	var gap := d.angle_to(dir)
	if gap<0.00001 or gap>deg_to_rad(float(cfg.accept_deg)):
		return d
	var turn := minf(gap,deg_to_rad(Tuning.f("combo.blood_arcane.home_deg_s"))*maxf(0.0,dt))
	note("turn",turn)
	return d.slerp(dir,turn/gap).normalized()


func _unhook() -> void:
	if is_instance_valid(source) and source.has_meta(SIGN) and source.get_meta(SIGN)==self:
		source.remove_meta(SIGN)


func choose_sigil(shot: CastEvent,dt: float) -> void:
	if retired or spent or shot==ev or not is_instance_valid(source) or not is_instance_valid(shot.caster) or shot.caster.f!=source or shot.spec.backfire or shot.spec.form not in ["bolt","beam"] or (shot.mana_before<=shot.mana_after and shot.blood_debt<=0.0):
		return
	spent = true
	_unhook()
	var distance := INF
	for q: Dictionary in signs.values():
		if not _valid_sign(q):
			continue
		var point := _point_on(q)
		var gap := shot.tip.distance_squared_to(point)
		if gap<distance and shot.aim_dir.angle_to(shot.tip.direction_to(point))<=deg_to_rad(float(cfg.accept_deg)) and sees(shot.tip,point):
			distance = gap
			chosen = q
	signs.clear()
	if chosen.is_empty():
		note("missed_sigil")
		return
	var id: int = chosen.f.get_instance_id()
	signs[id] = chosen
	release_id = shot.get_instance_id()
	shot.aim_dir = _bend(shot.tip,shot.aim_dir,dt)
	shot.lock_point = shot.tip+shot.aim_dir*maxf(1.0,shot.tip.distance_to(shot.lock_point))
	if shot.spec.form=="beam":
		channel = shot
		shot.set_meta(&"ord_guided_beam",self)
	elif is_instance_valid(court.solid):
		first_piece = court.solid._next
	note("guided",id)
	note("release",release_id)
	cue("hand_open",shot.tip)


func after_release(shot: CastEvent) -> void:
	if retired or shot.get_instance_id()!=release_id or channel!=null or chosen.is_empty():
		return
	if is_instance_valid(court.solid) and first_piece>=0:
		for p: SolidPieces.Piece in court.solid.pieces:
			if p.id<first_piece or p.caster!=source or p.form!="bolt" or not p.in_flight() or p.ward_hit or p.has_meta(&"catcher_hold"):
				continue
			# Nested releases can add another piece in the same signal.
			# An owned pair carries both the paid serial and CastEvent.
			if p.has_meta(&"unique_pair") or shot.has_meta(&"unique_pair"):
				var actor: Variant = p.get_meta(&"unique_pair",null) if p.has_meta(&"unique_pair") else null
				if not is_instance_valid(actor) or actor.cast_id!=p.cast or shot.get_meta(&"unique_pair",-1)!=p.cast:
					continue
				if actor.ev!=shot:
					# A rolled pair owns a native copy of its paid event.
					# Follow only its immediate, same-hand, same-serial child.
					var receipt_owner: Node = actor.get_parent()
					if actor.get_meta(&"rolled_receipt","")!=shot.spec.subject+"+"+shot.spec.payload or not is_instance_valid(receipt_owner):
						continue
					if receipt_owner.get("ev")!=shot or receipt_owner.get("source")!=source or receipt_owner.get("cast_id")!=p.cast or actor.source!=source:
						continue
			arrow = p
			note("follow",p.id)
			return
	forget_sigil()


func follow_beam(shot: CastEvent,a: Vector3,d: Vector3,dt: float) -> Vector3:
	if shot!=channel or not _valid_sign(chosen):
		return d
	var dir := a.direction_to(_point_on(chosen))
	var gap := d.angle_to(dir)
	if gap>deg_to_rad(float(cfg.accept_deg)) or not sees(a,_point_on(chosen)) or dir.is_zero_approx():
		forget_sigil()
		return d
	arc = minf(gap,arc+deg_to_rad(Tuning.f("combo.blood_arcane.home_deg_s"))*dt)
	note("beam_arc",arc)
	return d.slerp(dir,arc/gap).normalized() if gap>0.00001 else d


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	for id: int in signs.keys():
		if not _valid_sign(signs[id]):
			signs.erase(id)
	if signs.is_empty():
		_unhook()
	if not spent or chosen.is_empty():
		return
	if not _valid_sign(chosen):
		forget_sigil()
	elif channel!=null:
		if not channel.held_fn.is_valid() or not channel.held_fn.call():
			forget_sigil()
	elif arrow!=null:
		if arrow.caster!=source or not arrow.in_flight() or arrow.ward_hit or arrow.has_meta(&"catcher_hold") or arrow.vel.is_zero_approx() or not sees(arrow.pos,_point_on(chosen)):
			forget_sigil()
			return
		var speed := arrow.vel.length()
		var dir := _bend(arrow.pos,arrow.vel/speed,dt)
		if arrow.vel.angle_to(dir)>0.00001:
			arrow.vel = dir*speed
			arrow.basis = SolidPieces.basis_fwd(dir)
			note("curved",arrow.id)
			note("speed_before",speed)
			note("speed_after",arrow.vel.length())


func forget_sigil() -> void:
	_unhook()
	if channel!=null and channel.has_meta(&"ord_guided_beam") and channel.get_meta(&"ord_guided_beam")==self:
		channel.remove_meta(&"ord_guided_beam")
	channel = null
	arrow = null
	signs.clear()
	chosen = {}
	spent = true


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school not in ["space","water"]:
		return
	for id: int in signs.keys():
		var q: Dictionary = signs[id]
		if _valid_sign(q) and _point_on(q).distance_to(at)<=r+0.38 and sees(at,_point_on(q)):
			signs.erase(id)
			note("washed",id)
	if signs.is_empty() and told.has("marked"):
		forget_sigil()


func busy() -> bool:
	return super() or not signs.is_empty()


func retire() -> void:
	forget_sigil()
	super()


func _exit_tree() -> void:
	forget_sigil()
	super()


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if calm else age
	for q: Dictionary in signs.values():
		if not _valid_sign(q):
			continue
		var a: Vector3 = q.p.to_global(q.lp)
		var d := (source.torso.global_position-a).slide(UP).normalized()
		var side := d.cross(UP)
		a += d*0.081
		for n: int in [-1,1]:
			var b := a+side*0.196*n
			Ink.line(out,a+UP*0.256,b,0.077,INK[2],1.09)
			Ink.line(out,a-UP*0.256,b,0.077,INK[2],1.09)
			Ink.line(out,b,b+side*n*0.137+UP*(0.17+0.053*cos(t*3.7)),0.063,WHITE,1.11)
		Ink.line(out,a-UP*0.164,a+UP*0.164,0.093,WHITE,1.17)
	if arrow!=null and arrow.in_flight():
		var d := arrow.vel.normalized()
		for i in 4:
			var a := arrow.pos-d*(0.22+0.157*i)
			Ink.line(out,a,a-d*0.113,0.068,INK[2] if i%2 else WHITE,1.0)
