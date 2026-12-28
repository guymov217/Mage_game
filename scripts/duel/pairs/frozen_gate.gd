extends "res://scripts/duel/pairs/frost_mouth.gd"
## A raised ice cup hides the shins at the upper body's real position.
## Its reflected boots are a second *contact surface* for the same shins.
## Nobody is stretched across the room and the camera stays attached.
const Trip := preload("res://scripts/duel/pairs/portal_transit.gd")
const Catch := preload("res://scripts/duel/pairs/hanging_water.gd")
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const GATE := &"hip_gate_owner"
var cuffs := {}
var trips := []
var beads := []
var _listener: Node
var _low_id := 0
var _waiting_ice := {}


# The crystal can melt or a Beam can end during the same step that
# queued its first cut. Wait for that exact world-space face to resolve.
func blow(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, J: float, school: String, kind := "blunt", heat := 0.0) -> HitEvent:
	var h := super(f, part, at, way, J, school, kind, heat)
	if h != null and kind == "stab" and (not f is Creature or trial_id <= 0):
		if _waiting_ice.is_empty():
			court.hits.landed.connect(_ice_landed)
		_waiting_ice[f.get_instance_id()] = h
	return h


func _ice_landed(h: HitEvent, f: Fighter, _p: VoxelPart, _result: Dictionary) -> void:
	var id := f.get_instance_id()
	if _waiting_ice.get(id) == h:
		_waiting_ice.erase(id)
		if _waiting_ice.is_empty():
			court.hits.landed.disconnect(_ice_landed)


func _unresolved(f: Fighter) -> bool:
	if f is Creature and trial_id > 0:
		for entry: Dictionary in home.room.waiting:
			if entry.cast == self and entry.a == f and entry.school == "ice":
				return true
	return _waiting_ice.has(f.get_instance_id())


func exit_vector(_at: Vector3) -> Vector3:
	return UP * Tuning.f("space.drop_height_m")


func bolt() -> void:
	var p := throw_body("ice", budget, _arrive, flight, ev.tip, ev.aim_dir, float(cfg.speed_mps))
	if p != null:
		p.g = 0.0
		p.g_after = 0.0
		p.kind = "stab"
		p.mass_kg = 0.4
		p.heat = -1.0
		p.hits = p.bounces + 1
		p.can_sever = false
	cue("ice_crack", ev.tip)


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f):
		if chill(f, hit.part, hit.at, hit.dir, 1.0, true):
			_point(ground(f.torso.global_position), float(cfg.bolt_m), 1.0, 0.0, f.get_instance_id())
		return
	splash(hit.at, hit.normal, 17, 2.67, 0.057, Frost.COLD, 1.07)
	if hit.get("floor", false):
		_point(ground(hit.at + UP * 0.11), float(cfg.bolt_m), 0.89, 0.13)
	else:
		note("splintered")


func imbue() -> void:
	super()
	if not source is Creature and source.state == "stand" and not source.in_air():
		_low_id = source.get_instance_id()
		kneel(source, float(cfg.cuff_s))
		note("crouch", _low_id)


func unfold(q: Dictionary) -> void:
	q["end"] = age + (float(cfg.post_s) if spec.form in ["raise", "wall"] else 0.26)
	q["ankle"] = spec.form in ["nova", "burst"]
	q["vertical"] = spec.form in ["raise", "wall"]
	_capture(q)


func _capture(q: Dictionary) -> void:
	for f: Fighter in others():
		var id := f.get_instance_id()
		if not eligible(f, q.single) or used.has(id) or flat_gap(f, q.at) > float(q.r):
			continue
		var a: Vector3 = q.at + UP * (0.32 if q.ankle else 0.92)
		var p := brushes(f, a, float(q.r) + 1.21) if f is Creature else (leg(f) if q.ankle else f.torso)
		if not is_instance_valid(p) or not sees(a, p.global_position) or absf(p.global_position.y - a.y) > 1.89:
			continue
		if not struck.has(id) and not chill(f, p, skin_at(f, a) if f is Creature else p.global_position, flat_aim(), q.k, true):
			continue
		used[id] = true
		var foot := ground(f.torso.global_position)
		var height := Tuning.f("space.drop_height_m")
		if not Trip.allowed(self, f) or f.has_meta(GATE) or not foot.is_finite() or not Path.clear(self, f, foot, foot, height):
			note("escaped", id)
			continue
		var seconds := Tuning.f("combo.frozen_gate.s") * (0.68 if q.ankle else 1.0)
		if spec.form == "beam":
			seconds *= 1.34
		seconds *= clampf(float(home.room.dazes(f)), 0.0, 1.0)
		var grace := float(Tuning.value("lab.freefall").limit_s)
		if seconds <= 0.0 or Tuning.i("combo.zone_control_hits") < 1 or not RuneTrap.claim_control(f, seconds + grace):
			continue
		var seal := {"id":id, "cast":get_instance_id(), "f":f, "at":foot, "exit":foot + UP * height,
			"until":age + seconds, "start":age, "ankle":q.ankle, "spent":false, "legs":[], "beads":[]}
		f.set_meta(GATE, get_instance_id())
		cuffs[id] = seal
		if not f is Creature:
			for shin: VoxelPart in RuneTrap.shins_of(f):
				if is_instance_valid(shin) and not shin.missing and not shin.severed:
					seal.legs.append(shin)
					if q.ankle:
						break
			_reach(seal)
		cue("ice_crack", foot)
		note("cuffed", id)


func refresh(q: Dictionary, _dt: float, read: bool) -> void:
	if read and q.vertical:
		_capture(q)


func _reach(s: Dictionary) -> void:
	if not is_instance_valid(_listener):
		_listener = Catch.new()
		_listener.bind(self)
	for j in s.legs.size():
		var p: VoxelPart = s.legs[j]
		for i in 3:
			var b := {"id":s.id, "p":p, "r":float(cfg.limb_r), "at":s.exit, "j":j, "i":i}
			beads.append(b)
			s.beads.append(b)
	_boots(s)


func _boot_frame(s: Dictionary, j: int) -> Transform3D:
	var side := flat_aim().cross(UP)
	var t := age - float(s.start)
	var sign_ := -1.0 if j == 0 else 1.0
	var base: Vector3 = s.exit + side * sign_ * 0.17 - UP * 0.32
	var shift := 0.35 * sin(t * 10.3 + PI * j)
	var axis := Basis(UP, atan2(flat_aim().x, flat_aim().z)).rotated(side, shift)
	return Transform3D(axis, base + flat_aim() * shift * 0.34)


func _boots(s: Dictionary) -> void:
	for b: Dictionary in s.beads:
		if is_instance_valid(b.p):
			b.at = _boot_frame(s, b.j) * Vector3(0.0, float(b.i - 1) * b.p.half_ext.y * 0.69, 0.0)


func accepts(b: Dictionary, p: SolidPieces.Piece) -> bool:
	if retired or p.form not in ["bolt", "burst"] or not cuffs.has(b.id) or not is_instance_valid(b.p):
		return false
	var f: Fighter = cuffs[b.id].f
	return is_instance_valid(f) and f.alive and f != p.caster and not b.p.severed and not b.p.missing and not DuelDodge.passing(f)


func catch_piece(b: Dictionary, p: SolidPieces.Piece, at: Vector3) -> bool:
	if not accepts(b, p):
		return false
	var s: Dictionary = cuffs[b.id]
	var part: VoxelPart = b.p
	var frame := _boot_frame(s, b.j)
	var local := (frame.affine_inverse() * at).clamp(-part.half_ext, part.half_ext)
	var point := part.to_global(local)
	var normal: Vector3 = (part.global_basis * (frame.basis.inverse() * (at - b.at))).normalized()
	if normal.is_zero_approx():
		normal = -p.vel.normalized()
	p.pos = point + normal * p.radius
	p.prev = p.pos
	# Preserve this exact projectile, collision law, caster and contact
	# callback. The new point is on the original shin's actual voxels.
	court.solid._contact(p, {"collider":part, "point":point, "normal":normal, "overlap":false}, get_physics_process_delta_time())
	splash(at, UP, 6, 1.6, 0.046, Frost.COLD, 0.91)
	note("leg_contact", part)
	return true


func consume_frost_seal(f: Fighter, s: Dictionary) -> bool:
	var id := f.get_instance_id()
	if retired or not cuffs.has(id) or not is_same(cuffs[id], s) or s.cast != get_instance_id() or s.spent or f.get_meta(GATE, 0) != get_instance_id():
		return false
	s.spent = true
	return true


func _open_cuff(id: int, drop: bool) -> void:
	if not cuffs.has(id):
		return
	var s: Dictionary = cuffs[id]
	if drop and is_instance_valid(s.f) and _unresolved(s.f):
		# Never extend a lease for a missing or discarded hit.
		if age < float(s.until):
			s["release_due"] = true
			return
		drop = false
	for b: Dictionary in s.beads:
		beads.erase(b)
	if is_instance_valid(s.f) and s.f.get_meta(GATE, 0) == get_instance_id():
		if drop and not retired and eligible(s.f) and not s.spent:
			var a := Trip.begin(self, s.f, s.at, 0.93, s)
			if not a.is_empty():
				trips.append(a)
		s.f.remove_meta(GATE)
	cuffs.erase(id)
	note("opened" if s.spent else "freed", id)


func after(dt: float) -> void:
	if _low_id != 0 and (coat <= 0.0 or age >= float(cfg.cuff_s)):
		rise(_low_id)
		_low_id = 0
	for id: int in cuffs.keys():
		var s: Dictionary = cuffs[id]
		if not is_instance_valid(s.f) or not eligible(s.f) or s.f.get_meta(GATE, 0) != get_instance_id() or not Trip.allowed(self, s.f) or flat_gap(s.f, s.at) > 0.93:
			_open_cuff(id, false)
			continue
		if age >= float(s.until) or s.get("release_due", false) or (spec.form == "beam" and held < 0.0):
			_open_cuff(id, true)
			continue
		var return_v: Vector3 = ((s.at as Vector3) - s.f.torso.global_position).slide(UP).limit_length(0.29) * 3.8
		carry(s.f, return_v, 23.4, dt)
		_boots(s)
	for a: Dictionary in trips.duplicate():
		var status := Trip.step(self, a, dt)
		if status == "":
			continue
		trips.erase(a)
		if status == "landed" and eligible(a.f):
			var p := leg(a.f)
			if is_instance_valid(p) and not p.severed and not p.missing:
				var h := blow(a.f, p, p.global_position, Vector3.DOWN, Trip.fall_J(self, a, float(cfg.fall_k)), "ice")
				if h != null:
					h.set_meta(&"bone_safe", true)
					h.set_meta(&"school_trial", true)
					eats(h, 0.036)
					note("landing", p)
			splash(a.foot, UP, 11, 1.76, 0.055, Frost.COLD, 0.82)


func _release_at(at: Vector3, r: float, drop: bool) -> void:
	for id: int in cuffs.keys():
		var s: Dictionary = cuffs[id]
		var point: Vector3 = s.at + UP * (0.23 if s.ankle else 0.83)
		if at.distance_to(s.at) <= r + 0.52 or at.distance_to(point) <= r + 0.61 or at.distance_to(s.exit) <= r + 0.62:
			_open_cuff(id, drop)
			note("melted" if drop else "sealed", id)


func arcane(at: Vector3, r: float) -> void:
	if retired:
		return
	_release_at(at, r, false)
	super(at, r)


func flame(at: Vector3, r: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos) <= r:
			p.state = SolidPieces.GONE
			note("melted", p.id)
	_release_at(at, r, true)
	for q: Dictionary in fields.duplicate():
		if near_door(q, at, r):
			finish(q)


func busy() -> bool:
	return super() or not cuffs.is_empty() or not trips.is_empty()


func retire() -> void:
	for id: int in cuffs.keys():
		_open_cuff(id, false)
	for a: Dictionary in trips:
		Trip.end(self, a)
	trips.clear()
	beads.clear()
	super()


func details(out: Array) -> void:
	if _low_id != 0:
		collar(out, feet_point() + UP * 0.49, UP, 0.45, age)
	for q: Dictionary in fields:
		if q.vertical:
			collar(out, q.at + UP * 1.04, q.axis, 0.83, age)
		else:
			Lip.lip(out, q.at + UP * 0.081, UP, 0.71, age, 1.0)
	for s: Dictionary in cuffs.values():
		var h := 0.23 if s.ankle else 0.83
		collar(out, s.at + UP * h, UP, 0.47, age * 0.34)
		collar(out, s.exit, Vector3.DOWN, 0.44, age)
		for i in 19:
			var axis := Vector3.RIGHT.rotated(UP, TAU * i / 19.0)
			for j in (2 if s.ankle else 6):
				var p: Vector3 = s.at + axis * (0.44 - 0.057 * sin(i * 2.46)) + UP * (0.073 + j * 0.136)
				out.append(VoxelShape.cube(p, 0.151, Lip.ABYSS if j % 3 else Frost.LAKE, 0.71))
		for i in s.legs.size():
			if not is_instance_valid(s.legs[i]):
				continue
			var leg_: VoxelPart = s.legs[i]
			if leg_.severed or leg_.missing:
				continue
			var frame := _boot_frame(s, i)
			var centres := leg_.local_positions()
			var step_ := maxi(1, ceili(float(centres.size()) / 174.0))
			for j in range(0, centres.size(), step_):
				if leg_.alive[j]:
					var col := leg_.colors[j].lerp(Frost.SEA, 0.13)
					out.append(VoxelShape.cube(frame * centres[j], leg_.vf * leg_.part_scale * 1.79, col, 0.61))
