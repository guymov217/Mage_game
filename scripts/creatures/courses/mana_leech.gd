extends "res://scripts/creatures/courses/course.gd"
## The vault's ink rises for its leeches. When the first pair is gone the pools swell over the floor, three times, and every
## time another part of the hall stays dry: one half, an island, a strip between two banks. In the ink he wades and is bitten,
## and the brood swims as fast as he runs, only its lit sacs above the surface; on the dry stones a leech crawls. The ink
## carries lightning: one struck in it, or the ink itself, and all that swims in it bursts with it. So does whoever wades.
var tide := {}       # {phase, at, pools, left, next}
var _done := false


func falls(a: Creature) -> bool:
	if tide.is_empty() and part < row.tides.size() and d.active.size() == 1:
		_rise(a)
	elif not tide.is_empty() and d.active.size() == 1 and int(tide.left) > 0:
		_surface()
	elif not tide.is_empty() and d.active.size() == 1 and part < row.tides.size():
		# (the last of this brood: the ink runs off and comes again elsewhere)
		_ebb()
		_rise(a)
	elif d.active.size() == 1:
		_ebb()
	return false


func _rise(a: Creature) -> void:
	var lead: Creature = a
	turn(part+1)
	var from := him()
	tide = {"at":d.clock,"left":int(row.brood[part-1]),"next":d.clock+num("tell_s")+0.2,"pools":[],"kind":String(row.tides[part-1])}
	# (the ground belongs to one who lives: the first of the new brood)
	lead = _hatch(_bank(from))
	if lead == null:
		return
	tide.left -= 1
	lead.stagger = num("tell_s")
	var g := Ground.of(lead)
	var pool: Dictionary = row.pool
	match String(tide.kind):
		"half":
			var side := 1.0 if from.z >= 0.0 else -1.0
			tide.pools.append(g.open(pool,{"shape":"lane","dir":Vector3.RIGHT,"at":Vector3(-num("hall_m"),0.0,side*num("hall_m")*0.5),"r1":num("hall_m")*2.0,"half":num("hall_m")*0.5}))
		"island":
			var way := Vector3.FORWARD.rotated(U,rng.randf()*TAU)
			var at := from+way*num("island_off_m")
			if keep(at,5.5) != at:
				at = from-way*num("island_off_m")
			at = keep(at,5.5)
			tide.pools.append(g.open(pool,{"shape":"ring","at":at,"r0":num("island_m"),"r1":num("hall_m")*1.4}))
		_:
			var off := clampf(from.x+(num("strip_off_m") if from.x < 0.0 else -num("strip_off_m")),-4.0,4.0)
			for k: float in [-1.0,1.0]:
				var wide := num("hall_m")-k*off-num("strip_m")
				tide.pools.append(g.open(pool,{"shape":"lane","dir":Vector3.BACK,"at":Vector3(off+k*(num("strip_m")+wide*0.5),0.0,-num("hall_m")),"r1":num("hall_m")*2.0,"half":wide*0.5}))
	for a2: Creature in d.active:
		a2.memory.act = part
	tide.owner = lead


## A place in the ink-to-be, at the edge of the hall and in his picture.
func _bank(from: Vector3) -> Vector3:
	var look: Vector3 = d.aim().slide(U).normalized()
	for i in 24:
		var at := keep(from+look.rotated(U,rng.randf_range(-1.1,1.1))*rng.randf_range(4.5,7.5))
		if _wet(at) or tide.pools.is_empty():
			return at
	for i in 40:
		var at := Vector3(rng.randf_range(-7.0,7.0),0.0,rng.randf_range(-7.0,7.0))
		if _wet(at) and at.distance_to(from) > 3.5:
			return at
	return keep(from+look*6.0)


func _wet(p: Vector3) -> bool:
	return tide.has("pools") and tide.pools.any(func(h: Dictionary) -> bool: return h.phase in ["tell","live"] and Ground.inside(h,p))


## Over its strike: the ink stands there and carries.
func flooded(p: Vector3) -> bool:
	return tide.has("pools") and tide.pools.any(func(h: Dictionary) -> bool: return h.phase == "live" and Ground.inside(h,p))


func _hatch(at: Vector3) -> Creature:
	var a: Creature = d.spawn("mana_leech",at+U*0.15)
	if a != null:
		a.memory.act = part
		d.flash(at,Color("5b8cff"),0.4)
		sound("spell.water.cast",at,-4.0)
	return a


func _surface() -> void:
	tide.left -= 1
	tide.next = d.clock+num("every_s")
	_hatch(_bank(him()))


func _ebb() -> void:
	for h: Dictionary in tide.get("pools",[]):
		if h.phase in ["tell","live"]:
			h.phase = "gone"
			h.age = 0.0
	tide = {}


func tick(_dt: float) -> void:
	if tide.is_empty():
		return
	if int(tide.left) > 0 and d.clock >= float(tide.next) and d.active.size() < int(num("most")):
		_surface()
	# The one the ground belonged to is dead: the ink stays for as long as any of them lives.
	if not is_instance_valid(tide.owner) or not (tide.owner as Creature).alive:
		_hand_over()


func _hand_over() -> void:
	var heir: Creature = null
	for a: Creature in d.active:
		if a.alive:
			heir = a
	if heir == null:
		return
	var g := Ground.of(heir)
	var kept := []
	for h: Dictionary in tide.pools:
		var where := h.duplicate()
		for key in ["id","art","turn","next","landed"]:
			where.erase(key)
		if h.phase == "over":
			continue
		var again: Dictionary = g.open(row.pool,{"shape":h.shape,"at":h.at,"dir":h.dir,"r0":h.r0,"r1":h.r1,"half":h.half})
		if is_instance_valid(tide.owner):
			Ground.of(tide.owner)._drop(h)
		again.phase = "live"
		again.age = maxf(float(h.age),float(h.active)+0.31) if h.phase != "tell" else float(row.pool.active)+0.31
		kept.append(again)
	tide.pools = kept
	tide.owner = heir


## Lightning in the ink runs through all of it.
func took(a: Creature, school: String, payload: String, _form: String, _at: Vector3) -> bool:
	if "lightning" in [school,payload] and flooded(a.pos()):
		_shock(a)
	return false


func sent(ev: CastEvent) -> void:
	if ev.spec.subject == "lightning" or ev.spec.payload == "lightning":
		if ev.spec.form == "bolt" and ev.lock_point.is_finite() and ev.lock_point.y < 0.25 and flooded(ev.lock_point):
			_shock(null)


func _shock(first: Creature) -> void:
	for h: Dictionary in tide.pools:
		for i in 10:
			var p: Vector3 = him()+Vector3.FORWARD.rotated(U,TAU*i/10.0)*rng.randf_range(1.5,6.0)
			if Ground.inside(h,p):
				d.flash(p+U*0.1,Color("bfe4ff"),0.5)
	sound("spell.lightning.impact",him())
	for b: Creature in d.active.duplicate():
		if b != first and b.alive and flooded(b.pos()) and b.pos().y < num("swim_m"):
			b.memory.died = "lightning"
			b.brain._die()
	if flooded(him()) and CastBody.stance(d.wizard) != CastContext.AIRBORNE:
		d.strike_at(d.player()+U*0.3-d.aim(),"lightning",num("shock_J")/float(d._balance.enemy_impulse))


## In the ink it swims at him, most of it under the surface.
func drives(a: Creature, dt: float) -> bool:
	if tide.is_empty() or bool(a.memory.get("attached",false)) or a.moves.busy() or not flooded(a.pos()) or (a.rx != null and a.rx.busy()):
		return false
	if flat(a.pos()).distance_to(him()) < num("spring_m") or a.brain.flee_until > a.age or a.brain.frozen_until > a.age:
		return false
	var side := a.pos().direction_to(d.player()).cross(U)*sin(a.age*5.0+a.serial)*0.8
	a.seek(him()+side,num("swim_mps"),dt)
	a.face(d.player(),dt*2.0)
	a.brain.go("approach")
	return true
