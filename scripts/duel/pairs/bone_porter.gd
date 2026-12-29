extends "res://scripts/duel/pairs/marrow_scale.gd"
## The bearer and its passenger keep their own physical bodies. A stagger,
## broken sight or lost footing releases both without a queued slam.
const Sizing := preload("res://scripts/duel/pairs/measure_body.gd")
var sizes := {}
var lifting := false


func mobile(f: Fighter) -> bool:
	if Knockback.guarded(f) or is_instance_valid(f.grabbed_by) or f.state in ["down","rising"]:
		return false
	if f is Creature:
		return not (f as Creature).boss and not (f as Creature).reactor().guarded() and float(home.room.yields(f)) > 0.0
	return true


func control(f: Fighter, span: float) -> float:
	span *= clampf(float(home.room.dazes(f)),0.0,1.0)
	if span < 0.08:
		return 0.0
	if lifting:
		return span if _reserve(f,span) else 0.0
	return span if RuneTrap.claim_control(f,span) else 0.0


func reach(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, e: Dictionary) -> void:
	if contact(f,p,at,way,float(cfg.hit_k),float(cfg.soft_mps),false,{"frame":e}) and not e.is_empty():
		e.mode = "waiting"


func room_for(at: Vector3) -> bool:
	if not reverse or spec.form == "raise":
		return true
	# Check the first stride before spending the bone. The normal
	# collision checks still stop a moving porter at any obstruction.
	var toward := (source.torso.global_position - at).slide(UP).normalized()
	var stride := float(cfg.marshal_mps) * float(cfg.rise_s)
	return Walker.clear_path(self, at, toward * stride)


func _accepted_bone(receipt: Dictionary) -> void:
	var f: Fighter = receipt.f
	var at: Vector3 = receipt.at
	var way: Vector3 = receipt.way
	var e: Dictionary = receipt.follow.frame
	if spec.form == "imbue" and source.grabbed_by == f and f.holding != null and f.holding.target and f.holding.target.f == source:
		# Free only the joint actually attached to this wearer.
		Social.new(court).let_go(f)
	if e.is_empty() and spec.form not in ["raise","nova","imbue"]:
		# Keep the bone search at impact, but stand beside the torso so
		# recoil from a hit on an extended limb cannot break the hold.
		e = build(at, at if f is Creature else f.torso.global_position)
	var small := reverse or spec.form in ["nova","imbue"]
	var k := Tuning.f("size.payload_step_down" if small else "size.payload_step_up")
	var heft := clampf(k * k,1.0,1.52)
	lifting = not e.is_empty() or spec.form == "imbue"
	var span := Tuning.f("combo.carry.s") if lifting and small else float(cfg.snare_s) * heft
	span *= Tuning.f("combo.payload_share")
	var q := Sizing.begin(self,f,f.torso,k,span)
	lifting = false
	if q.is_empty():
		if not e.is_empty():
			e.w.retire()
		return
	if q.feet and not f is Creature:
		# Here the step is the trigger. The porter needs a full passenger,
		# including the arms. Reuse this lease and its additive cleanup.
		var legs := RuneTrap.shins_of(f)
		for part: VoxelPart in f.parts:
			if not is_instance_valid(part) or part.has_meta(Sizing.PART_OWNER) or part == q.p or part in legs or part.freeze or part.missing or part.severed:
				continue
			var delta := part.mass * clampf((k - 1.0) * 0.46,-0.14,0.19)
			delta = maxf(delta,-0.14 * minf(part.mass,part.nominal_mass))
			part.mass += delta
			part.set_meta(Sizing.BULK,k)
			part.set_meta(Sizing.PART_OWNER,get_instance_id())
			q.parts.append([part,delta])
		q.feet = false
	q["born"] = age
	q["travel"] = 0.0
	q["way"] = way
	q["held"] = spec.form == "imbue"
	q["start"] = f.torso.global_position
	q["w"] = null
	q["small"] = small
	sizes[q.id] = q
	if not e.is_empty():
		var w: Walker = e.w
		e.mode = "bear"
		e.victim = f
		e["k"] = 1.0
		q.w = w
		var limb: VoxelPart = receipt.p
		q["grasp_part"] = limb
		q["grasp_local"] = limb.to_local(at)
		w.palm = at
		q["side"] = (f.torso.global_position - w.global_position).slide(UP).limit_length(1.06)
		if q.side.length() < 0.61:
			q.side = flat_aim().cross(UP) * 0.65
		w.face = -flat_aim() if small else Vector3(q.side).normalized()
		w.curl = 1.0
		note("bound",f.get_instance_id())
	else:
		note("tucked" if q.held else "sized",q.id)


func actor(e: Dictionary, dt: float) -> void:
	var w: Walker = e.w
	if e.mode == "waiting":
		for q: Dictionary in _receipts.waiting.values():
			if q.follow.get("frame",{}) == e:
				return
		w.retire()
		return
	if e.mode == "walk":
		var target := _walk(e, dt)
		if is_instance_valid(target):
			var grip: Dictionary = e.grip
			e.erase("grip")
			reach(target,grip.part,grip.at,grip.way,e)
			if e.mode == "walk" and not w.dead:
				w.retire()
		return
	if not is_instance_valid(e.victim) or not sizes.has(e.victim.get_instance_id()):
		w.retire()
		return
	var f: Fighter = e.victim
	var q: Dictionary = sizes[f.get_instance_id()]
	if not eligible(f) or not mobile(f) or age >= float(q.end) or not w.clear_to(f.torso.global_position) or flat_gap(f,w.global_position) > float(cfg.grapple_m):
		w.retire()
		return
	# The passenger travels as a whole, but the wrist stays on the
	# moving limb that made the original contact.
	var limb := q.grasp_part as VoxelPart
	if not is_instance_valid(limb) or limb.fighter != f or limb.severed or limb.missing:
		w.retire()
		return
	w.palm = limb.to_global(q.grasp_local)
	if not q.small:
		f.slow(dt * 2.5,0.43)
		if not carry(f,Vector3.ZERO,14.0,dt):
			w.retire()
		return
	var path := (source.torso.global_position - w.global_position).slide(UP)
	if path.length() < 1.24:
		w.retire()
		return
	w.face = path.normalized()
	var start_at := w.global_position
	var next := w.floor_at(start_at + w.face * dt * float(cfg.marshal_mps))
	if not next.is_finite() or absf(next.y - start_at.y) > 0.15 or w.move_and_collide(next - start_at) != null:
		w.retire()
		return
	var step := start_at.distance_to(w.global_position)
	w.stride += step * 6.8
	q.travel += step
	var wanted: Vector3 = w.global_position + q.side
	var aim := (wanted - f.torso.global_position).slide(UP)
	if not carry(f,(w.face * float(cfg.marshal_mps) + aim * 6.0).limit_length(2.67),22.0,dt):
		w.retire()
		return
	# Support only while the floor is close. Ordinary collisions still
	# stop the carrier and the passenger separately.
	var rise: float = q.start.y + float(cfg.lift_m) - f.torso.global_position.y
	var vy := clampf(rise * 6.5,-0.62,1.04)
	var dv := clampf(vy - Knockback.com_velocity(f).y,-11.0 * dt,16.0 * dt)
	for piece: VoxelPart in f.parts:
		if is_instance_valid(piece) and not piece.missing and not piece.severed and not piece.freeze:
			piece.apply_central_impulse(UP * piece.mass * dv)
	if float(q.travel) > 0.13 and not told.has("carried"):
		note("carried",q.id)


func _contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not retired and hit.get("first",false) and not p.ward_hit and p not in thrown:
		for e: Dictionary in frames.duplicate():
			if is_instance_valid(e.w) and hit.get("collider") == e.w and e.mode == "bear" and walker_impact(p, hit) >= float(cfg.stagger_J):
				note("staggered")
				e.w.retire()
	super(p,hit)


func dropped(e: Dictionary) -> void:
	for q: Dictionary in sizes.values():
		if q.w == e.w:
			_free_size(q)


func _free_size(q: Dictionary) -> void:
	sizes.erase(q.id)
	Sizing.finish(self,q)
	note("free",q.id)


func _release(q: Dictionary) -> void:
	if is_instance_valid(q.w) and not q.w.dead:
		q.w.retire()
	if sizes.has(q.id):
		_free_size(q)


func custom(dt: float) -> void:
	for q: Dictionary in sizes.values():
		if not is_instance_valid(q.f) or not eligible(q.f) or age >= float(q.end):
			_release(q)
		elif q.held:
			var gap: Vector3 = (q.f.torso.global_position - source.torso.global_position).slide(UP)
			if gap.length() > float(cfg.coat_m) or not sees(source.torso.global_position,q.f.torso.global_position) or not carry(q.f,gap.normalized() * clampf((1.48 - gap.length()) * 6.4,-1.45,2.16),14.0,dt):
				_release(q)
		elif not q.small and q.w == null:
			q.f.slow(dt * 2.5,0.79)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school in ["size","life"]:
		for q: Dictionary in sizes.values():
			if is_instance_valid(q.f) and q.f.torso.global_position.distance_to(at) <= r + 0.5:
				_release(q)


func more() -> bool:
	return not sizes.is_empty()


func retire() -> void:
	if retired:
		return
	super()
	for q: Dictionary in sizes.values():
		_free_size(q)


func _exit_tree() -> void:
	retire()
	super()
