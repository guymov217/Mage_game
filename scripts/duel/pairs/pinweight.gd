extends "res://scripts/duel/pairs/gravity_cast.gd"
## Metal then Size. The flight, the weight and the fallen iron are the
## same SolidPieces.Piece. Only the pair's reserved hit can hurt a body.
const Art := preload("res://scripts/duel/pairs/pinweight_art.gd")
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Field := preload("res://scripts/duel/pairs/iron_field.gd")
const Receipt := preload("res://scripts/duel/pairs/forge_contact.gd")
const SizeBody := preload("res://scripts/duel/pairs/measure_body.gd")
const Dial := preload("res://scripts/duel/pairs/measure_art.gd")
var reverse := false
var pins := {}
var pending := []
var rack := []
var rack_seen := {}
var next_feed := 0.0
var sent := 0
var quiet := false
var skin := []
var tint := Art.HOT


func start() -> void:
	reverse = ev.result.glyphs.size() == 2 and ev.result.glyphs[1].polarity == RecognitionResult.Polarity.REVERSED
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	tint = Art.COOL if reverse else Art.HOT
	skin = Art.spool(spec.form, cfg.length_m, tint)
	super()


func release_look() -> Dictionary:
	var light := Art.COOL if ev.result.glyphs[1].polarity == RecognitionResult.Polarity.REVERSED or spec.form == "imbue" else Art.HOT
	return {"chunks":[Art.BLUE,Art.STEEL,Art.INK],"sparks":[light,Art.EDGE],"light":light,"n":12}


func _live() -> bool:
	return not retired and is_instance_valid(source) and source.alive and source.is_inside_tree() \
		and is_instance_valid(ev.caster) and ev.caster.f == source and ev.slot == source.slot and home.room.fighting() \
		and not source.is_queued_for_deletion() and not ev.caster.is_queued_for_deletion() \
		and (home.room.mine(source) if trial_id > 0 else (ev.slot >= 0 and ev.slot < court.wizards.size() and court.wizards[ev.slot] == ev.caster))


func _enemy(f: Fighter) -> bool:
	return _live() and is_instance_valid(f) and f.is_inside_tree() and not f.is_queued_for_deletion() and eligible(f) and SizeBody.hostile(self,f) \
		and (f is Creature or (f.slot >= 0 and f.slot < court.wizards.size() and is_instance_valid(court.wizards[f.slot]) and court.wizards[f.slot].f == f))


func _launch(at: Vector3, direction: Vector3, share_k := 1.0, speed := -1.0) -> void:
	if not _live() or not at.is_finite() or direction.is_zero_approx():
		return
	var way := direction.normalized()
	var j := budget * float(cfg.impact) * share_k
	var p := SpellPhysics.bolt({"cast":cast_id, "school":"metal", "caster":source, "from":at, "to":at+way,
		"size":spec.size_class, "speed":float(cfg.strike_mps) if speed < 0 else speed,
		"J":j, "on_contact":_arrive, "cubes":skin})
	if p == null:
		return
	p.set_meta(&"unique_pair",self)
	p.set_meta(&"school_trial",true)
	p.set_meta(&"pin_j",j)
	p.set_meta(&"launch",at)
	p.hits = 1 # Disable automatic SolidPieces damage. _arrive owns the only blow.
	p.can_sever = false
	p.size_m = float(cfg.length_m)
	p.radius = p.size_m * 0.5
	p.mass_kg = float(cfg.slug_kg)
	p.p0 = p.mass_kg*p.vel.length()
	p.kind = "blunt"
	SolidPieces.fit(p)
	thrown.append(p)
	sent += 1
	note("slugs",sent)
	if sent == 1:
		cue("pinweight_cast",at)


func bolt() -> void:
	_launch(ev.tip,ev.aim_dir)


func burst() -> void:
	for i in [-1,0,1]:
		_launch(ev.tip,ev.aim_dir.rotated(UP,i*float(cfg.burst_rad)),0.55 if i==0 else 0.225)


func beam() -> void:
	held = 0.0


func _lead(at: Vector3, f: Fighter) -> void:
	var target := f.torso.global_position
	var lead := f.torso.linear_velocity.limit_length(4.0)*at.distance_to(target)/float(cfg.strike_mps)
	var dir := at.direction_to(target+lead)
	_launch(at+dir*minf(0.45,at.distance_to(target)*0.25),dir)


func nova() -> void:
	var at := source.torso.global_position
	for f: Fighter in others():
		if _enemy(f) and flat_gap(f,at) <= float(cfg.nova_m) and sees(at,f.torso.global_position):
			_lead(at,f)
	for i in 16:
		var d := flat_aim().rotated(UP,TAU*i/16)
		fling(at+d*0.45,d*4.0+UP*1.1,0.052,tint,0.65)


func wall() -> void:
	rack = row(cfg.rack_n,cfg.rack_half)
	cue("pinweight_sink",ev.tip)


func rune() -> void:
	var base := spot_ahead()
	if base.is_finite():
		set_trap(base,cfg.rune_m)
		cue("pinweight_sink",base)


func raise() -> void:
	var base := spot_ahead()
	if base.is_finite() and sees(ev.tip,base+UP*0.17):
		_launch(base+UP*0.16,flat_aim(),1.0,cfg.roll_mps)


func imbue() -> void:
	set_coat(_shed)
	var q := SizeBody.begin(self,source,source.torso,Tuning.f("size.payload_step_up"),coat)
	if not q.is_empty():
		q["born"] = age
		pins[q.id] = q
	cue("pinweight_free",ev.tip)


func _answer_coat() -> void:
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter and _enemy(source.grabbed_by):
		_reply = coat_grab(source.grabbed_by,source.torso.global_position)
		coat = 0.0
		note("shed")
	if _reply.is_empty():
		return
	for f: Fighter in others():
		if _enemy(f) and coat_from(f,_reply) and flat_gap(f,_reply.at) <= float(cfg.coat_m):
			_launch(source.torso.global_position,source.torso.global_position.direction_to(f.torso.global_position))
			break
	_reply.clear()


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first",false) or not Receipt.own_flight(self,p) or p.cast != cast_id:
		return
	p.on_contact = Callable()
	p.clash = false
	if p.ward_hit or hit.get("ward",false):
		note("ward")
		return
	if hit.get("curtain",false) or p.has_meta(&"lightning_bent"):
		return
	var f: Fighter = hit.get("fighter")
	var part: VoxelPart = hit.get("part")
	if not _enemy(f) or not is_instance_valid(part) or part.fighter != f or part.severed or part.missing or part.stone:
		note("stopped")
		return
	if struck.has(f.get_instance_id()) or warded(f,hit.dir,hit.at,"metal"):
		return
	var h := blow(f,part,hit.at,hit.dir,p.get_meta(&"pin_j"),"metal")
	if h == null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.pit_m)*clampf(sqrt(spec.power),0.6,1.0))
	var q := Receipt.ticket(self,h,f,part)
	q.merge({"slug":p,"slot":f.slot,"loc":part.to_local(h.point),"axis":part.global_basis.inverse()*hit.dir})
	pending.append(q)
	if q.story:
		h.set_meta(&"gauge_body",true)
	else:
		court.hits.on_strike(h,f,part,cast_id,_settled.bind(q))


func _settled(h: HitEvent, f: Fighter, part: VoxelPart, res: Dictionary, q: Dictionary) -> void:
	if not pending.has(q):
		return
	pending.erase(q)
	if h != q.h or f != q.f or part != q.p or not _enemy(f) or not is_instance_valid(part):
		return
	if res.get("cocoon",false) or res.get("clot",false) or res.get("blocked",false) or res.get("stopped",false) or res.get("cloth_only",false) or res.get("stone",false):
		return
	if f is Creature:
		if res.get("removed",[]).is_empty():
			return
	elif res.get("injured_part",0) != part.get_instance_id():
		return
	_attach(q,part)


# A broad, flat rivet can bridge its own crater. Check the hub and the
# actual leading flange on the same plane, never a neighbouring limb.
func _supported(p: SolidPieces.Piece, limb: VoxelPart, at: Vector3, way: Vector3, res: Dictionary) -> bool:
	var depth := SolidPieces.sunk_depth(p,limb,way,res)
	var basis := SolidPieces.basis_fwd(way)
	if SolidPieces.flesh_at(limb,at,way,depth):
		return true
	for cell: Array in p.cubes:
		var offset: Vector3 = cell[0]
		if offset.z < -p.size_m*0.3 and SolidPieces.flesh_at(limb,at+basis*offset.slide(Vector3.BACK),way,depth):
			return true
	return false


func _attach(q: Dictionary, limb: VoxelPart) -> void:
	var f: Fighter = q.f
	var p: SolidPieces.Piece = q.slug
	if not _enemy(f) or f.slot != q.slot or q.h.caster_id != source.slot or not Receipt.own_flight(self,p) or p.cast != cast_id:
		return
	if not is_instance_valid(limb) or limb.fighter != f or limb.missing or limb.severed or limb.stone or limb.freeze or limb.is_queued_for_deletion():
		return
	if not is_instance_valid(q.p) or q.p.fighter != f or p not in court.solid.pieces or p.state == SolidPieces.GONE or p.has_meta(&"lightning_bent"):
		return
	var at: Vector3 = q.p.to_global(q.loc)
	var way: Vector3 = (q.p.global_basis*q.axis).normalized()
	var site: Lodged
	var res := {"kind":"lodge"}
	if f is Creature:
		# A creature's broad collider can cover several named sections.
		# Resolve the live rim within the section the director actually hit.
		var beast := f as Creature
		if q.story and (beast.last_spell_id != trial_id or beast.body_for(beast.last_part) != limb):
			return
		var key := beast._nearest(q.h.point,beast.last_part if q.story else "")
		if not beast.visual.cells.has(key):
			return
		site = Lodged.of_cell(beast,key,-way)
		if not site.holds() or site.part != limb or site.at().distance_to(q.h.point) > 2.0*p.size_m:
			return
		at = site.at()
	elif not _supported(p,limb,at,way,res):
		note("hollow")
		return
	var seconds := Tuning.f("combo.unshrunk_slug.wriggle_s")
	seconds *= float(cfg.burst_hold) if spec.form=="burst" else (float(cfg.beam_hold) if spec.form=="beam" else 1.0)
	seconds = minf(seconds,Tuning.f("metal.lodge_s")*clampf(spec.power*Tuning.f("combo.payload_share"),0.0,1.0))
	var k := Tuning.f("size.payload_step_up" if reverse else "size.min_scale")
	var lease := SizeBody.begin(self,f,limb,k,seconds)
	if lease.is_empty():
		note("resisted")
		_recoil(f,way)
		return
	SizeBody.track_pose(lease)
	p.outcome = "lodge"
	p.ground = false
	court.solid._lodge(p,limb,at,way,res)
	p.vox0 = 0 if site != null else 1
	court.solid.stats.lodge += 1
	lease.merge({"slug":p,"born":age,"site":site,"anchor":f.torso.global_position,"slot":f.slot,"floor":Vector3.INF})
	pins[lease.id] = lease
	note("grew" if reverse else "pinned",lease.id)
	note("pressure",lease.id)
	if spec.form == "imbue":
		note("returned",lease.id)
	cue("pinweight_sink",at)
	_recoil(f,way)


func _recoil(f: Fighter, way: Vector3) -> void:
	var flat := way.slide(UP).normalized()
	pay_off(f,flat if not flat.is_zero_approx() else flat_aim(),float(cfg.push_mps)/maxf(0.1,Tuning.f("knockback.gain_hit")),Dial.pay(reverse),"metal")


func _free(q: Dictionary, why: String) -> void:
	pins.erase(q.id)
	SizeBody.finish(self,q)
	if not q.has("slug"):
		coat = 0.0
		return
	var p: SolidPieces.Piece = q.slug
	if p.state == SolidPieces.LODGED and is_instance_valid(court) and is_instance_valid(court.solid):
		court.solid._fall_out(p,true)
	if not retired and is_inside_tree():
		splash(p.pos,UP,8,1.45,0.04,[Art.EDGE,tint,Art.BLUE])
		cue("pinweight_free",p.pos)
	note("released",why)


func _ride(q: Dictionary, dt: float) -> void:
	if not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or q.p.is_queued_for_deletion() or q.p.missing or q.p.severed \
			or q.f.get_meta(SizeBody.BUSY,0) != get_instance_id() or age >= float(q.end):
		_free(q,"expired")
		return
	if not q.has("slug"):
		if coat <= 0:
			_free(q,"shed")
		return
	var f: Fighter = q.f
	var p: SolidPieces.Piece = q.slug
	if not _enemy(f) or f.slot != q.slot or p.part != q.p or p.state != SolidPieces.LODGED or q.p.fighter != f or q.p.stone or q.p.freeze \
			or not Receipt.own_flight(self,p) or p not in court.solid.pieces or DuelDodge.passing(f):
		_free(q,"loose")
		return
	if q.site != null:
		if not q.site.holds():
			_free(q,"lost cell")
			return
		p.local.origin = q.p.to_local(q.site.at()+q.site.out()*(p.size_m*0.5-p.depth))
	if reverse:
		return
	if f.torso.global_position.distance_to(q.anchor) > float(cfg.break_m):
		_free(q,"torn")
		return
	q.floor = ground(p.pos)
	if not f is Creature:
		f.slow(dt*1.5,float(cfg.brake))
	var force := Tuning.f("metal.lodge_mass") * 9.81
	q.p.apply_central_impulse(Vector3.DOWN*force*dt)
	var sway := sin((age-float(q.born))*TAU*float(cfg.wriggle_hz))
	var side := f.torso.global_basis.x
	f.torso.apply_central_impulse((side*sway*float(cfg.effort)-f.torso.linear_velocity.slide(UP))*f.torso.mass*dt*6.0)
	if not f is Creature and not quiet:
		for arm: Variant in f.arm.values():
			var hand: VoxelPart = arm.fore
			if is_instance_valid(hand) and not hand.severed and not hand.freeze:
				hand.apply_central_impulse(hand.global_position.direction_to(p.pos)*hand.mass*dt*(8.0+7.0*sway))


func measured_stride(f: Creature) -> float:
	return float(cfg.brake) if not reverse and pins.has(f.get_instance_id()) else 1.0


func _rack() -> void:
	if age >= float(cfg.zone_s):
		rack.clear()
	if rack.is_empty() or age < float(cfg.arm_s):
		return
	for f: Fighter in others():
		if not _enemy(f) or rack_seen.has(f.get_instance_id()):
			continue
		for base: Vector3 in rack:
			var top := base + UP*float(cfg.rack_height)
			if flat_gap(f,base) <= float(cfg.rack_reach) and sees(top,f.torso.global_position):
				_launch(top,top.direction_to(f.torso.global_position))
				rack_seen[f.get_instance_id()] = true
				break


func _roll(p: SolidPieces.Piece, dt: float) -> void:
	var best := float(cfg.seek_m)
	var dir := p.vel.slide(UP).normalized()
	for f: Fighter in others():
		var gap := flat_gap(f,p.pos)
		if gap < best and _enemy(f) and sees(p.pos,f.torso.global_position):
			best = gap
			dir = p.pos.direction_to(f.torso.global_position).slide(UP).normalized()
	var base := ground(p.pos)
	if base.is_finite():
		p.vel = dir*float(cfg.roll_mps)+UP*clampf((base.y+0.16-p.pos.y)/dt,-2.0,2.0)
	p.basis = p.basis.rotated(dir.cross(UP).normalized(),-dt*float(cfg.roll_mps)/p.radius) if not dir.is_zero_approx() else p.basis


# Keep the press visible while held. Once the initial train has reached
# every opponent, avoid piling up spent physics bodies under their feet.
func _feeding() -> bool:
	if sent < 2 or struck.is_empty():
		return true
	for f: Fighter in others():
		if not struck.has(f.get_instance_id()) and _enemy(f):
			return true
	return false


func work(dt: float) -> void:
	if retired:
		return
	if not _live():
		retire()
		return
	for q: Dictionary in pending.duplicate():
		if not q.story:
			if age > q.until:
				pending.erase(q)
			continue
		var status := Receipt.outcome(self,q)
		if status != 0:
			pending.erase(q)
			if status > 0:
				_attach(q,q.h.get_meta(&"forge_arrival").get("receiver"))
	if held >= 0.0:
		jet = stream(dt)
		if jet.is_empty():
			retire()
			return
		if age >= next_feed and thrown.size() < 4:
			next_feed = age+float(cfg.feed_s)
			if _feeding():
				_launch(jet.from,jet.dir)
	if not trap.is_empty():
		var f := sprung(true)
		if is_instance_valid(f) and _enemy(f):
			var at: Vector3 = trap.at+UP*0.12
			if f is Creature:
				_lead(at,f)
			else:
				_launch(at,at.direction_to(f.torso.global_position))
			trap.clear()
	_rack()
	_answer_coat()
	for q: Dictionary in pins.values():
		_ride(q,dt)
	var sites := []
	var magnets := []
	var read := false
	for p: SolidPieces.Piece in thrown:
		if p.state != SolidPieces.FLY or not Receipt.own_flight(self,p):
			continue
		if p.age > float(cfg.zone_s) or (spec.form == "beam" and p.pos.distance_to(p.get_meta(&"launch")) > float(cfg.beam_m)):
			p.state = SolidPieces.GONE
			continue
		if not read:
			read = true
			sites = Iron.targets(self)
			magnets = Field.active(self)
		if Field.field(self,p,magnets,dt) or p.has_meta(&"lightning_bent"):
			continue
		if spec.form == "raise":
			_roll(p,dt)
		elif Iron.steer(self,p,sites,dt,cfg.turn_deg):
			note("steered")


func caught_magnet(p: SolidPieces.Piece, at: Vector3) -> void:
	if Receipt.own_flight(self,p) and p.in_flight():
		p.state = SolidPieces.GONE
		note("caught")
		splash(at,UP,6,1.5,0.05,[Art.STEEL,Art.BLUE])


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or school not in ["size","lightning"]:
		return
	for q: Dictionary in pending.duplicate():
		if q.h.point.distance_to(at) <= r + q.slug.radius:
			pending.erase(q)
	for q: Dictionary in pins.values():
		if (q.has("slug") and q.slug.pos.distance_to(at) <= r + q.slug.radius) or (is_instance_valid(q.p) and q.p.global_position.distance_to(at) <= r + q.p.half_ext.length()):
			_free(q,school)
	for p: SolidPieces.Piece in thrown:
		if not Receipt.own_flight(self,p) or p.pos.distance_to(at)>r+p.radius:
			continue
		if school == "lightning" and p.state == SolidPieces.FLY and not p.has_meta(&"lightning_bent"):
			p.vel = (UP + p.vel.normalized().cross(UP)).normalized()*p.vel.length()
			p.set_meta(&"lightning_bent",true)
			note("deflected")
			cue("pinweight_free",p.pos)


func busy() -> bool:
	return not pins.is_empty() or not pending.is_empty() or not rack.is_empty() or not _reply.is_empty()


func retire() -> void:
	if retired:
		return
	retired = true
	held = -1.0
	coat = 0.0
	trap.clear()
	rack.clear()
	_reply.clear()
	pending.clear()
	jet.clear()
	for q: Dictionary in pins.values():
		_free(q,"retired")
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and Receipt.own_flight(self,p):
			p.state = SolidPieces.GONE


func hazard(at: Vector3) -> Vector3:
	for base: Vector3 in rack:
		if at.distance_to(base) <= float(cfg.rack_reach):
			return base
	return trap.at if not trap.is_empty() and at.distance_to(trap.at)<float(trap.r) else Vector3.INF


func glows() -> Array:
	return []


func paint(out: Array) -> void:
	for base: Vector3 in rack:
		Art.rail(out,base+UP*float(cfg.rack_height),flat_aim().cross(UP),tint,age>=float(cfg.arm_s))
	if not trap.is_empty():
		for i in 24:
			var axis := Vector3.RIGHT.rotated(UP,i*TAU/24)
			out.append(VoxelShape.cube(trap.at+UP*0.046+axis*(0.37 if i%3 else 0.26),0.089,tint if i%3==0 else Art.STEEL,0.52))
	if not jet.is_empty():
		for i in 12:
			var pos: Vector3 = jet.from.lerp(jet.to,(i+fmod(age*3.0,1.0))/12.0)
			out.append(VoxelShape.cube(pos,0.035,tint,0.72))
	for q: Dictionary in pins.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var u := clampf((age-float(q.born))/0.35,0.0,1.0)
		Art.jaws(out,q.f.torso.global_position,u,float(q.k)>1.0,quiet)
		if q.has("slug") and not reverse:
			var base: Vector3 = q.floor
			if base.is_finite():
				for j in 9:
					var a := j*TAU/9
					var dust := Vector3(cos(a),0,sin(a))*(0.1+u*0.21)
					out.append(VoxelShape.cube(base+dust+UP*(0.04+absf(sin(age*8.0+a))*0.06),0.067,Art.HOT if j%3==0 else Art.BLUE,0.36))
