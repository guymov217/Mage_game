extends "res://scripts/duel/pairs/pair_forms.gd"
## Water + Levitation. A pierced droplet is gone for both duelists.
## Unlike Bubble there is no prison and no delayed knockback ring.
const Catch := preload("res://scripts/duel/pairs/hanging_water.gd")
const Art := preload("res://scripts/duel/pairs/floating_screen_art.gd")
var beads: Array = []
var rises: Array = []
var jet := {}
var falls: Array = []
var hang := 0.0
var _next := 0.0


func start() -> void:
	hang = Tuning.f("levitation.hang_s")
	lasting = true
	Catch.new().bind(self)
	super()


func release_look() -> Dictionary:
	return {"light": Art.BLUE, "chunks": Art.WATER, "sparks": [Art.WHITE, Art.RIM], "n": 17}


func busy() -> bool:
	return not beads.is_empty() or not rises.is_empty() or not falls.is_empty()


func bolt() -> void:
	_send(ev.aim_dir)
	cue("rain_blown", ev.tip)


func burst() -> void:
	for i in [0, -1, 1]:
		_send(ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.jet_deg)) * float(i)))
	cue("rain_blown", ev.tip)


func _send(dir: Vector3) -> void:
	var p := throw_body("water", budget * float(cfg.jet_k), _meet, Art.jet, ev.tip, dir, float(cfg.speed_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false


func _meet(p: SolidPieces.Piece, h: Dictionary) -> void:
	if retired or not h.get("first", false) or h.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var f: Fighter = h.get("fighter")
	var at: Vector3 = h.at
	var centre := at + (h.normal as Vector3) * 0.38
	if is_instance_valid(f):
		if not _wash(f, h.part, at, h.dir):
			return
		centre = at if f is Creature else f.torso.global_position
	if spec.form == "burst":
		# Three short curtains across the spread, not three whole screens.
		for i in 3:
			_bead(centre + UP * ((i - 1) * 0.64), float(cfg.bead_m))
	else:
		_ring_at(centre)
	splash(at, h.normal, 16, 2.3, 0.079, Art.WATER, 0.22)
	cue("bubble_out", at)


func beam() -> void:
	super()
	cue("rain_blown", ev.tip)


func wall() -> void:
	for foot: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		# A low prop can sit above the floor sample. Keep the lower bead
		# and its bob above the surface, with the upper bead in the same column.
		var low := foot + UP * (float(cfg.wall_h) - 0.74)
		var shelf := ground(low, 1.0)
		if shelf.is_finite():
			low.y = maxf(low.y, shelf.y + float(cfg.bead_m) + 0.06)
		for offset: float in [0.0, 0.74]:
			var at := low + UP * offset
			if sees(low - UP * 0.06, at + UP * 0.06):
				_bead(at, float(cfg.bead_m))
	cue("bubble_out", ev.tip)


func nova() -> void:
	var centre := source.torso.global_position
	_ring_at(centre)
	for row_: Array in near(centre, float(cfg.nova_m)):
		var p: VoxelPart = row_[2]
		_wash(row_[0], p, p.global_position, centre.direction_to(p.global_position))
	splash(centre, UP, 25, 4.7, 0.073, Art.WATER)
	cue("bubble_out", centre)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, float(cfg.rune_m))
		cue("rune_carve", at)


func raise() -> void:
	# A rising arch of water opens over a step-through gap.
	var foot := spot_ahead()
	if not foot.is_finite():
		return
	var side := flat_aim().cross(UP)
	for i in 11:
		var a := PI * i / 10.0
		var end := foot + UP * (0.31 + sin(a) * 2.06) + side * cos(a) * float(cfg.raise_m)
		var b := _bead(foot + UP * 0.18, float(cfg.bead_m))
		b["from"] = b.at
		b["to"] = end
	for row_: Array in near(foot + UP * 0.78, float(cfg.raise_m)):
		var p: VoxelPart = row_[2]
		_wash(row_[0], p, p.global_position, foot.direction_to(p.global_position))
	cue("bubble_out", foot)


func imbue() -> void:
	set_coat(_shed)
	_ring_at(source.torso.global_position, true)
	cue("bubble_out", source.torso.global_position)


func _shed(_h: HitEvent, part: VoxelPart) -> void:
	# A shot through the open water rattles the remaining pearls.
	if not beads.is_empty() and is_instance_valid(part):
		note("shed")
		_drop(beads[0], false)


func _bead(at: Vector3, r: float) -> Dictionary:
	var b := {"at": at, "r": r, "origin": at, "born": age, "end": age + hang, "seed": beads.size()}
	beads.append(b)
	return b


func _ring_at(centre: Vector3, follows := false) -> void:
	var n := int(cfg.screen_n)
	for i in n:
		var d := flat_aim().rotated(UP, TAU * i / n)
		var pos := centre + d * float(cfg.orbit_m if follows else cfg.ring_m) + UP * (0.17 * (i % 3 - 1))
		if sees(centre, pos):
			var b := _bead(pos, float(cfg.bead_m))
			if follows:
				b["orbit"] = pos - centre


func _wash(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3) -> bool:
	if not is_instance_valid(p) or p.severed or p.missing or not home.can_hit(f) or DuelDodge.passing(f):
		return false
	var way := flat_aim() if dir.is_zero_approx() else dir.normalized()
	if warded(f, way, at, "water"):
		return false
	var first := not struck.has(f.get_instance_id())
	if not first and spec.form != "beam":
		return false
	var k := float(cfg.beam_k if spec.form == "beam" else cfg.jet_k)
	var h := blow(f, p, at, way, budget * k, "water", "blunt")
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.wet = float(cfg.wet)
	eats(h, float(cfg.opening_m) * (1.0 if first else 0.36))
	if not first:
		return true
	var flat := way.slide(UP).normalized()
	pay_off(f, flat_aim() if flat.is_zero_approx() else flat, float(cfg.recoil_mps), Art.wash(), "water")
	var duration := hang * Tuning.f("combo.payload_share") * float(home.room.dazes(f))
	var gain := float(home.room.yields(f))
	var top := f.head.global_position if is_instance_valid(f.head) else f.torso.global_position
	if gain > 0.0 and not Knockback.guarded(f) and sees(top, top + UP * (float(cfg.lift_m) + 0.24)) and RuneTrap.claim_control(f, duration):
		rises.append({"f": f, "start": f.torso.global_position, "scale": gain, "end": age + duration})
		note("weightless", f)
	return true


func _rise(q: Dictionary, dt: float) -> void:
	if not is_instance_valid(q.f) or age >= float(q.end) or not home.can_hit(q.f):
		rises.erase(q)
		return
	var f: Fighter = q.f
	var start_at: Vector3 = q.start
	var pos := f.torso.global_position
	if (not f is Creature and f.state != "stand") or (pos - start_at).slide(UP).length() > Tuning.f("levitation.max_drift_m"):
		rises.erase(q)
		return
	# Cancel exactly the downward impulse for this tick. Never toggle
	# gravity on a node, steer lateral motion or take the drawing hand.
	var target := start_at.y + float(cfg.lift_m) * float(q.scale)
	var speed := clampf((target - pos.y) * 4.8, -1.1, 1.94)
	var rate := minf(1.0, dt * Tuning.f("rune.drive_hz"))
	if not f is Creature:
		f.jump_t = maxf(f.jump_t, dt * 3.0)
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing and not p.freeze:
			var lift := (speed - p.linear_velocity.y) * rate + f.gravity * p.gravity_scale * dt
			p.apply_central_impulse(UP * p.mass * lift)


func accepts(b: Dictionary, p: SolidPieces.Piece) -> bool:
	return p.form in ["bolt", "burst"] and b in beads


func catch_piece(b: Dictionary, p: SolidPieces.Piece, at: Vector3) -> bool:
	# A neutral catch even when it is the caster's next bolt.
	p.pos = at
	p.state = SolidPieces.GONE
	p.outcome = "screen"
	_drop(b, p.school == "ice")
	note("absorbed", int(told.get("absorbed", 0)) + 1)
	if spec.form == "imbue":
		note("burst_coat")
	return true


func _drop(b: Dictionary, frozen: bool) -> void:
	beads.erase(b)
	var at: Vector3 = b.at
	var foot := ground(at, 6.0)
	if foot.is_finite() and foot.y < at.y and not retired:
		falls.append({"from": at, "to": foot, "born": age, "time": maxf(0.032, sqrt(2.0 * at.distance_to(foot) / 9.8)), "ice": frozen})
	if frozen:
		note("iced", at)
	if beads.is_empty():
		coat = 0.0
		cue("ice_crack" if frozen else "bubble_pop", at)


func _move(b: Dictionary) -> void:
	var origin: Vector3 = b.origin
	if age >= float(b.end) or (b.has("orbit") and (coat <= 0.0 or not is_instance_valid(source))):
		_drop(b, false)
		return
	var t := age - float(b.born)
	if b.has("to"):
		origin = (b.from as Vector3).lerp(b.to, smoothstep(0.0, 0.37, t))
	if b.has("orbit"):
		var dest := source.torso.global_position + (b.orbit as Vector3).rotated(UP, t * float(cfg.spin))
		if not sees(source.torso.global_position, dest):
			_drop(b, false)
			return
		origin = dest
	var target := origin + UP * (sin(t * 4.7 + float(b.seed)) * 0.058)
	if not sees(b.at, target):
		_drop(b, false)
		return
	b.at = target


func _cross() -> void:
	if spec.form not in ["wall", "raise", "nova", "imbue"]:
		return
	for f: Fighter in others():
		var id := f.get_instance_id()
		if struck.has(id) or blocked.has(id):
			continue
		for b: Dictionary in beads:
			var p := brushes(f, b.at, float(b.r))
			if p != null and sees(b.at, p.global_position):
				_wash(f, p, p.global_position, (b.at as Vector3).direction_to(p.global_position))
				break


func _rain() -> void:
	for q: Dictionary in falls.duplicate():
		if age - float(q.born) < float(q.time):
			continue
		falls.erase(q)
		if q.ice:
			home.scar.mark(q.to, 0.27, "frost")
		else:
			home.water_floor.lay(q.to, float(cfg.pool_m), float(cfg.pool_s))
			note("pool", q.to)
		splash(q.to, UP, 6, 1.6, 0.061, Art.WATER, 0.16)


func work(dt: float) -> void:
	if retired:
		rises.clear()
		beads.clear()
		falls.clear()
		coat = 0.0
		held = -1.0
		jet.clear()
		return
	_rain()
	for q: Dictionary in rises.duplicate():
		_rise(q, dt)
	for b: Dictionary in beads.duplicate():
		_move(b)
	_cross()
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at + UP * 0.43
		var p := brushes(f, at, float(trap.r) + 0.68)
		if p != null and sees(at, p.global_position):
			trap.clear()
			if _wash(f, p, p.global_position, at.direction_to(p.global_position)):
				_ring_at(f.torso.global_position)
				cue("bubble_out", at)
	jet = stream(dt)
	if jet.is_empty() or age < _next:
		return
	_next = age + float(cfg.beam_step_s)
	var hit: Dictionary = jet.hit
	if not hit.is_empty() and hit.get("fighter") != null:
		if not _wash(hit.fighter, hit.part, jet.to, jet.dir):
			return
	if beads.size() < int(cfg.screen_n):
		var side := flat_aim().cross(UP) * (sin(age * 9.0) * 0.88)
		_bead((jet.to as Vector3) - (jet.dir as Vector3) * 0.47 + side, float(cfg.bead_m))


func _drain(at: Vector3, r: float, frozen: bool) -> void:
	for b: Dictionary in beads.duplicate():
		if at.distance_to(b.at) <= r + float(b.r) and sees(at, b.at):
			_drop(b, frozen)
	if not trap.is_empty() and at.distance_to(trap.at) <= r + float(trap.r):
		trap.clear()
	if not frozen:
		for q: Dictionary in rises.duplicate():
			if is_instance_valid(q.f) and brushes(q.f, at, r + 0.24) != null:
				rises.erase(q)
				note("grounded", q.f)


func cold(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.has_meta(&"veered") or at.distance_to(p.pos) > r + p.radius or not sees(at, p.pos):
			continue
		p.vel = p.vel.rotated(UP, float(cfg.deflect_rad))
		p.set_meta(&"veered", true)
		note("veered", p.pos)
		cue("ice_crack", p.pos)
	_drain(at, r, true)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "gravity":
		_drain(at, r, false)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, trap.r):
		return trap.at
	for b: Dictionary in beads:
		if near_flat(b.at, at, float(b.r)):
			return b.at
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)
