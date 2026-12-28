extends "res://scripts/duel/pairs/stepped_slab.gd"
## Ice then Size. A single control ticket buys either the slow or the
## shell. Re-aiming the ray can end it early but never refresh its clock.
const SHELL := &"ord_puck_skin"
const TURN := &"frost_turn_rps"
const Crystal := preload("res://scripts/duel/pairs/wing_etch.gd")


func _send(dir: Vector3, part: float) -> void:
	var p := throw_body("ice", budget * part, _arrive, Crystal.ice_needle.bind(quiet), ev.tip, dir, float(cfg.speed_mps))
	if p == null:
		return
	p.kind = "stab"
	p.hits = p.bounces + 1
	p.mass_kg = 0.4 * part
	p.can_sever = false
	p.heat = -1.0
	p.radius = float(cfg.shard_m)
	p.clash_r = p.radius + 0.017
	p.g = 0.0
	p.g_after = 0.0
	note("launched", p.id)


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not _original_body(p) or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false):
		note("ward")
		return
	if is_instance_valid(hit.get("fighter")):
		_impact(hit.fighter, hit.part, hit.at, hit.dir, 0.56 if spec.form == "burst" else 1.0, false)
		return
	flare(hit.at, 0.84)
	# UniquePairs._contact already sends the surface ice to nearby actors.
	if spec.form == "burst":
		_pebbles(hit.at + hit.normal * 0.17, 1.41, true, hit.dir)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	if is_instance_valid(jet.hit.get("fighter")):
		_impact(jet.hit.fighter, jet.hit.part, jet.to, jet.dir, 0.92, false)


func measure(f: Fighter, p: VoxelPart) -> float:
	var puck := f != source and (reverse or spec.form == "rune")
	if f.has_meta(SHELL) or (puck and RuneTrap.has_status(f,"paralysed")):
		return 1.0
	var k := Tuning.f("size.payload_step_down") if puck else step_k()
	var span := Tuning.f("combo.ice_puck.s") if puck else float(cfg.step_s) * Tuning.f("combo.payload_share")
	var q := BodyStep.begin(self, f, p, k, span)
	if q.is_empty():
		return 1.0
	q["puck"] = puck
	q["braced"] = false
	q["launched"] = age
	q["sight"] = age
	q["start"] = f.torso.linear_velocity.slide(UP)
	q["vel"] = q.start
	q["guard"] = f == source and not reverse
	changes[q.id] = q
	f.set_meta(SHELL, self)
	if puck:
		var length := float(q.end) - age
		if not f is Creature:
			var controls: Dictionary = RuneTrap._status.get(q.id, {})
			q["deadline"] = RuneTrap.clock() + length
			controls["paralysed"] = q.deadline
			RuneTrap._status[q.id] = controls
		else:
			q["old_daze"] = f.stagger
			f.stagger = maxf(f.stagger, length)
		note("puck", q.id)
	elif f != source:
		if not f.has_meta(TURN):
			q["turn"] = deg_to_rad(float(cfg.turn_deg_s))
			f.set_meta(TURN, q.turn)
		if not f is Creature:
			q["pace"] = float(cfg.pace)
			f.mods.speed *= float(q.pace)
		note("creak", q.id)
	return k


func received(f: Fighter, _p: VoxelPart, at: Vector3, d: Vector3, k: float) -> void:
	if changes.has(f.get_instance_id()):
		var q: Dictionary = changes[f.get_instance_id()]
		if q.puck:
			q.vel = (q.start + d * float(cfg.glide_mps)).limit_length(4.31)
	flare(at, k)


func stop_puck(f: Fighter, _part: VoxelPart, type: String, J: float) -> bool:
	if retired or not changes.has(f.get_instance_id()):
		return false
	var q: Dictionary = changes[f.get_instance_id()]
	if q.puck and type == "blunt" and J >= float(cfg.blunt_J):
		shrink_back(q)
		note("shell_cracked")
		return true
	if q.guard and type in ["edge", "point"] and J <= float(cfg.guard_J):
		q.guard = false
		note("turned_edge")
		return true
	return false


# The frost skin slows the intended stride, including a slow walker.
# Keep a free shove intact. Only a sealed puck steers the actual velocity.
func _stride_limit(q: Dictionary) -> float:
	if q.puck or not q.f.has_meta(SHELL) or q.f.get_meta(SHELL) != self:
		return 1.0
	return float(cfg.pace)


func on_size(q: Dictionary, dt: float) -> void:
	var f: Fighter = q.f
	if f == source:
		return
	if not is_instance_valid(f.torso) or not mobile(f) or not is_instance_valid(q.p) or q.p.missing or q.p.severed:
		shrink_back(q)
		return
	if not q.puck:
		return
	var v := f.torso.linear_velocity.slide(UP)
	if spec.form == "beam":
		if jet.get("hit",{}).get("fighter") == f:
			q.sight = age
		elif age - float(q.sight) > 0.092:
			shrink_back(q)
			return
	# Keep the direction of an outside shove, never accelerate because
	# friction or an ordinary walking command slowed the puck.
	var diff := v - (q.start as Vector3)
	if diff.length() > 0.46 and (v.length() > q.vel.length() or diff.dot(q.vel) < -0.48):
		q.vel = (q.vel + diff).limit_length(4.31)
	q.start = v
	var d: Vector3 = q.vel.normalized()
	if (not d.is_zero_approx() and (Brace.braced(f, d, 0.41) or not thing_ahead(f, d, 0.4).is_empty())) or not carry(f, q.vel, float(cfg.slip_accel), dt):
		shrink_back(q)
		note("wall_stop")


func shrink_back(q: Dictionary) -> void:
	if q.get("finished",false):
		return
	if is_instance_valid(q.f):
		var f: Fighter = q.f
		if f.has_meta(SHELL) and f.get_meta(SHELL) == self:
			f.remove_meta(SHELL)
		if q.has("turn") and f.get_meta(TURN, -1.0) == q.turn:
			f.remove_meta(TURN)
		if q.has("pace"):
			f.mods.speed /= float(q.pace)
		if q.has("old_daze") and f.stagger <= float(q.end) - age + 0.035:
			f.stagger = minf(f.stagger, maxf(0.0, float(q.old_daze) - (age - float(q.launched))))
	if q.has("deadline"):
		var controls: Dictionary = RuneTrap._status.get(q.id,{})
		if controls.get("paralysed", -1.0) == q.deadline:
			controls.erase("paralysed")
			if controls.is_empty():
				RuneTrap._status.erase(q.id)
	super(q)


func _pebbles(at: Vector3, r: float, small: bool, d: Vector3) -> void:
	for b: Node3D in Loose.objects(self):
		if taken >= 4:
			break
		if not b is Breakable.Piece or b.global_position.distance_to(at) > r or not Haul.clear(self, at, b.global_position, b):
			continue
		if borrow(b, Tuning.f("size.payload_step_down") if small else step_k(), float(cfg.zone_s)):
			var body := b as Breakable.Piece
			var way := at.direction_to(b.global_position) if d.is_zero_approx() else d
			body.apply_central_impulse(way.slide(UP).normalized() * float(cfg.glide_mps) * body.mass)
			note("ice_chip", b)


func setup_site(q: Dictionary) -> void:
	match spec.form:
		"wall": slab(q.at, Vector3(0.94, float(cfg.slab_m), 0.94), true, float(cfg.zone_s))
		"raise": slab(q.at, Vector3(0.91, float(cfg.slab_m) * 1.47, 0.91), true, float(cfg.zone_s))
		"nova": _pebbles(q.at + UP * 0.25, q.r, reverse, Vector3.ZERO)


func flame(at: Vector3, r: float) -> void:
	if retired:
		return
	felt("size", at, r, 0.0, at)
	disperse(at, r)
	note("melt", at)


func details(out: Array) -> void:
	super(out)
	for q: Dictionary in changes.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var a: Vector3 = q.f.torso.global_position
		if q.puck:
			var floor_y: float = q.f.ground_level
			var at := Vector3(a.x, floor_y + 0.08, a.z)
			for i in 10:
				var side := Vector3.RIGHT.rotated(UP, TAU * i / 10.0)
				var shoulder := at + side * 0.43 + UP * 0.64
				Crystal.line(out, at + side * 0.61, shoulder, 0.083, Crystal.TEAL)
				Crystal.line(out, shoulder, at + UP * 1.24, 0.071, Crystal.WHITE, 0.74)
				out.append(VoxelShape.cube(at + side * 0.62, 0.18, Crystal.SKY, 0.64))
		else:
			for i in 6:
				var radial := Vector3.RIGHT.rotated(UP, TAU * i / 6.0)
				Crystal.shard(out, a + radial * 0.29, UP + radial * 0.28, radial.cross(UP), 0.45)
	for q: Dictionary in loans:
		if Loose.valid(q):
			DrawGauge.clamps(out, q.body.global_position, 0.23, DrawGauge.ICE)
