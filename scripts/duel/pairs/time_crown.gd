extends "res://scripts/duel/pairs/tide_clock.gd"
## An amber second is attached to the PLACE, never to its first occupant.
## Dropping or dodging out of the spray spends the echo. No body slow,
## cast lock, grapple, or second control request is involved.


func radius() -> float:
	return 1.5 * Tuning.f("spell.radius_m.bolt")


func factor() -> float:
	return Tuning.f("combo.time_crown.slow")


func prepare(f: Fighter, p: VoxelPart, h: HitEvent, axis: Vector3, k: float, q: Dictionary) -> void:
	h.wet = 0.5 * clampf(spec.power * k, 0.16, 1.0)
	if not q.is_empty():
		q["mark"] = f
		q["side"] = p
		q["dir"] = axis
		q["k"] = k
		q["wet"] = h.wet
		_sync(0.0)


func stations(at: Vector3) -> void:
	_pocket(at, at)
	_sync(0.0)


func answer() -> void:
	var at := source.torso.global_position
	# A fresh panel, not a damage reply transmitted back to a distant archer.
	_pocket(at, at)
	_sync(0.0)


func _still(q: Dictionary) -> bool:
	if not is_instance_valid(q.mark) or not _allowed(q.mark):
		return false
	var f: Fighter = q.mark
	if Knockback.guarded(f) or (f is Creature and (f as Creature).reactor() != null and (f as Creature).reactor().guarded()):
		return false
	var place := skin_at(f, q.a)
	return place.distance_to(q.a) <= float(q.r) and sees(q.a, place)


func advance(_dt: float) -> void:
	for q: Dictionary in pockets:
		if q.has("mark") and not _still(q):
			q.erase("mark")
			note("escaped", q.a)


func finish(q: Dictionary) -> void:
	var at: Vector3 = q.a
	var way := flat_aim() if spec.form == "wall" else UP
	if not told.has("collapse"):
		note("collapse", at)
		cue("bubble_pop", at)
	splash(at, way, 8, 2.21, 0.064, Art.SPRAY, 0.67)
	prints.append({"at": at, "dir": way, "t": age})
	if not q.has("mark") or not _still(q):
		return
	var f: Fighter = q.mark
	var p: VoxelPart = q.side if is_instance_valid(q.side) else null
	if not _live(p) or p.fighter != f or p.global_position.distance_to(at) > float(q.r) + p.half_ext.length():
		# An arm can swing clear while the chest remains in the splash.
		p = brushes(f, at, float(q.r)) if f is Creature else f.torso
	if not _live(p) or not sees(at, p.global_position):
		return
	var d: Vector3 = q.dir
	if spec.form == "wall":
		d = flat_aim()
	elif (at - f.torso.global_position).slide(UP).length() > 0.18:
		d = (at - f.torso.global_position).slide(UP).normalized()
	if DuelWard.covers(f, d):
		note("screened", at)
		return
	var half := float(cfg.hit_k) * float(q.k)
	var payload := Tuning.f("combo.payload_share")
	var h := blow(f, p, p.global_position, d, budget * half * payload, "water")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"time_echo", true)
	h.wet = float(q.wet) * payload
	# The return is a short material wash. Impulse only, so it cannot
	# start a new stagger, break a bone or extend the first control.
	var v := d * minf(0.91, float(cfg.push_mps) * float(q.k) * payload) * clampf(float(home.room.yields(f)), 0.0, 1.0)
	if f.has_meta(&"hour_grip"):
		v *= float(f.get_meta(&"hour_grip").speed(f))
	for part: VoxelPart in f.parts:
		if _live(part) and not part.freeze:
			part.apply_central_impulse(v * part.mass)
	note("replay", p)
