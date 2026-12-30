extends "res://scripts/duel/pairs/scrap_lots.gd"
## One actual body and one finite turn budget. A frame or armour can
## spend the bend before the missile reaches the intended target.
const Ferrous := preload("res://scripts/duel/pairs/ferrous_load.gd")
const LILAC := Color("ed93e6")
var trails := {}
var grounded := false


func _targets(at: Vector3,aim: Vector3) -> Dictionary:
	var reach := Tuning.f("combo.chaos.metal_curve_m")
	var best := {}
	for f: Fighter in others():
		if not Garden.opponent(self,f):
			continue
		var locations := []
		var gear := Ferrous.Iron.armour(f)
		if Ferrous.live(f,gear):
			locations.append(gear.global_position)
		if not f is Creature and Ferrous.Iron.iron(self,f):
			var w: Weapon = home.room.hand(f.slot).wizard.held_wand()
			if is_instance_valid(w) and w.holder==f and not w.freeze:
				locations.append(w.global_position)
		# A real metal stud already lodged in the robe wearer's limb can
		# draw this shot. Empty cloth and wooden wands supply no target.
		if not f is Creature:
			for pin: SolidPieces.Piece in court.solid.lodged_on(f):
				if pin.ward_hit or pin.has_meta(&"catcher_hold") or not (pin.school=="metal" or pin.mat.begins_with("metal")):
					continue
				if Ferrous.pin_live(self,f,pin.part,pin):
					var hole: Vector3 = pin.local*(Vector3.FORWARD*(pin.size_m*0.5-pin.depth))
					locations.append(pin.part.to_global(hole))
		for a: Vector3 in locations:
			var d := a-at
			if d.length()>=reach or d.length()<0.08 or d.normalized().dot(aim)<0.54 or not sees(at,a):
				continue
			reach = d.length()
			best = {"at":a,"id":f.get_instance_id(),"body":true}
	var gate := Ferrous.fitting(self,at,reach,float(cfg.gate_kg))
	if not gate.is_empty():
		var delta: Vector3 = gate.at-at
		if delta.length()>=0.08 and delta.normalized().dot(aim)>0.47:
			return {"at":gate.at,"id":gate.id,"body":false}
	if not best.is_empty():
		return best
	# An unarmoured duel can also bank around real fallen iron.
	# The missile still travels under its one original turn allowance.
	for scrap: SolidPieces.Piece in court.solid.pieces:
		if not Ferrous.loose(scrap) or (scrap.cast==cast_id and scrap.caster==source):
			continue
		var drift := scrap.pos-at
		if drift.length()>=reach or drift.length()<0.08 or drift.normalized().dot(aim)<0.54 or not sees(at,scrap.pos):
			continue
		reach = drift.length()
		best = {"at":scrap.pos,"id":scrap.id,"body":false,"scrap":true}
	return best


func _event(rolled: SpellSpec,index: int,total: int) -> CastEvent:
	var draw := super(rolled,index,total)
	if spec.form!="wall":
		return draw
	var aim := flat_aim()
	var a := ev.lock_point
	if not a.is_finite():
		return draw
	var target := _targets(a+UP*0.71,aim)
	if target.is_empty():
		return draw
	var axis := a.direction_to(target.at).slide(UP).normalized()
	var turn := clampf(aim.signed_angle_to(axis,UP),-float(cfg.lean_rad),float(cfg.lean_rad))
	var to := a+axis*float(cfg.lean_m)
	var floor_ := ground(to+UP*0.24,0.63)
	if floor_.is_finite() and absf(floor_.y-a.y)<0.21 and sees(ev.tip,floor_+UP*0.22):
		draw.lock_point = floor_
		draw.aim_dir = draw.aim_dir.rotated(UP,turn)
		note("lean",target.id)
	return draw


func _bend(p: SolidPieces.Piece,dt: float) -> void:
	if p.caster!=source or p.cast!=cast_id or p.state!=SolidPieces.FLY or p.has_meta(&"catcher_hold") or p.ward_hit or p.vel.length_squared()<0.01:
		return
	var q: Dictionary = trails.get(p.id,{"radians":0.0,"points":[],"piece":p})
	trails[p.id] = q
	var left := float(cfg.max_rad)-float(q.radians)
	if left<=0.0001:
		return
	var aim := p.vel.normalized()
	var target := _targets(p.pos,aim)
	if target.is_empty():
		return
	var toward := p.pos.direction_to(target.at)
	var axis := aim.cross(toward)
	if axis.length_squared()<0.000001:
		return
	var angle := minf(left,minf(aim.angle_to(toward),float(cfg.turn_rad_s)*dt))
	var speed := p.vel.length()
	p.vel = p.vel.rotated(axis.normalized(),angle)
	p.basis = SolidPieces.basis_fwd(p.vel)
	q["turn_loss"] = maxf(float(q.get("turn_loss",0.0)),absf(p.vel.length()-speed))
	q.radians += angle
	if target.get("scrap",false):
		note("scrap_turn",target.id)
	q["at"] = target.at
	q.points.append(p.pos)
	if q.points.size()>7:
		q.points.pop_front()
	if not told.has("curved") or told.curved!=target.id:
		note("curved",target.id)
		note("attracted_body",target.body)


func step(dt: float) -> void:
	super(dt)
	if retired or grounded:
		return
	for id: int in trails.keys():
		var p: SolidPieces.Piece = trails[id].piece
		if not p.in_flight() or _foreign(p):
			trails.erase(id)
	for p: SolidPieces.Piece in _slugs():
		_bend(p,dt)


func spark(at: Vector3,r: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in _slugs():
		if p.in_flight() and _near_iron(at,p.pos,r):
			if p.state!=SolidPieces.FLY or p.ward_hit:
				return
			grounded = true
			trails.clear()
			note("straight",p.id)
			return
	_forward(&"spark",[at,r])


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if retired or energy<=0.0:
		return
	if school=="lightning":
		spark(at,r)
		return
	for p: SolidPieces.Piece in _slugs():
		if p.in_flight() and _near_iron(at,p.pos,r):
			if p.state!=SolidPieces.FLY or p.ward_hit:
				return
			if school=="time":
				super(school,at,r,energy,from_)
			return
	super(school,at,r,energy,from_)


func retire() -> void:
	trails.clear()
	super()


func _marks(out: Array) -> void:
	FacetTrace.facets(self,out,_facet_contacts,3,Color("8d6bd0"),Color("f8caff"))
	if ticket.is_empty():
		return
	var ink := Die.color(ticket.tickets[0].id)
	var t := 0.0 if quiet else age
	if age<float(cfg.mark_s):
		var axis := flat_aim().cross(UP)
		var u := clampf(age/float(cfg.settle_s),0.0,1.0)
		for j in 4:
			var a := ev.tip+ev.aim_dir*(0.28+u*0.76)+axis*(j-1.5)*0.106
			var b := a+UP*(0.071+0.081*sin(t*6.8+j))
			Etch.line(out,a,b,0.072,Die.color(hint).lerp(ink,u),1.24)
	for q: Dictionary in trails.values():
		var points: Array = q.points
		for i in range(1,points.size()):
			Etch.line(out,points[i-1],points[i],0.046,ink if i%2 else LILAC,1.0)
