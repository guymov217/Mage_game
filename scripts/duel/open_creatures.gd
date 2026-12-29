extends Node3D
## Open arena and shared creature transport. One authoritative timeline. Replicas animate the same
## voxel models but never acquire targets, choose a pad or inflict damage.
const SPECIES := ["alchemy_toad", "living_bell", "glyph_moth"]
const RADII := {"alchemy_toad": "open.toad_radius_m", "living_bell": "open.bell_radius_m", "glyph_moth": "open.moth_radius_m"}
const Pulse := preload("res://scripts/duel/party_rules.gd")
const SCARS := 128
var active: Array[Creature] = []
var arrival := {}
var m: DuelMatch
var _audio: Node
var _last := 0
var _lift := 0.0
var _gate: PhysicsShapeQueryParameters3D
var _retry := 0.0
var _pages := {}
var _reserve := {}


func setup(duel: DuelMatch) -> void:
	_setup_common(duel)
	# Build the finite set of bodies behind the room's ready barrier.
	# The toad alone has 58,250 cells. No mesh loading or voxel partitioning
	# should interrupt input when a minute turns over.
	var visits := ceili(m.round_s() / Tuning.f("open.creature_every_s")) - 1
	for serial in range(1, visits + 1):
		_reserve[serial] = _prepare(serial, SPECIES[(serial - 1) % SPECIES.size()])


func _setup_common(duel: DuelMatch) -> void:
	m = duel
	CreatureDirector.encounters()
	if not m.headless():
		_audio = preload("res://scripts/creatures/trial_audio.gd").new()
		add_child(_audio)
	set_process(m.opts.get("replica", false) and not m.headless())


func _process(dt: float) -> void:
	for a in active:
		a.visual.animate(a, dt)


func _sound(a: Creature, cue: String) -> void:
	if is_instance_valid(_audio):
		_audio.play(a, cue)


func upcoming() -> Dictionary:
	return arrival


func clear_of_creatures(at: Vector3) -> bool:
	var gap := Tuning.f("open.creature_gap_m")
	for a in active:
		var delta := at - a.pos()
		if Vector2(delta.x, delta.z).length() < gap:
			return false
		if a.memory.warn_until > m.clock and at.distance_to(a.memory.aim) < a.memory.radius:
			return false
	return arrival.is_empty() or at.distance_to(arrival.at) > gap


func _live(slot: int) -> bool:
	return not m.is_out(slot) and m.wizard(slot).f.alive and m.protected_until[slot] <= m.clock


func nearest(at: Vector3) -> int:
	var slot := -1
	var best := INF
	for i in m.score.size():
		if _live(i):
			var gap := at.distance_squared_to(m.wizard(i).f.torso.global_position)
			if gap < best:
				slot = i
				best = gap
	return slot


func _visible(origin: Vector3, target: Vector3) -> bool:
	if origin.is_equal_approx(target):
		return true
	var ray := PhysicsRayQueryParameters3D.create(origin, target, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _gate_radius(cid: String) -> float:
	return float(CreatureDirector._profiles[cid].radius)


## Prefer a clear approach at the encounter's native range. A door that
## gets covered or melts during the warning can never spawn a body inside it.
func _entry(cid: String, serial: int, high := false) -> Vector3:
	var stats: Dictionary = CreatureDirector._profiles[cid]
	var pads := m.court.return_points()
	var cost := INF
	var best := Vector3.INF
	_gate = PhysicsShapeQueryParameters3D.new()
	var shape := CylinderShape3D.new()
	shape.height = CreatureDirector._art[cid].y
	shape.radius = _gate_radius(cid)
	_lift = Tuning.f("open.bell_loft_m") if high else maxf(shape.height * 0.5 + 0.05, stats.lift)
	_gate.shape = shape
	_gate.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY
	for k in pads.size():
		var p: Vector3 = pads[(k + serial) % pads.size()]
		var gap := INF
		for i in m.score.size():
			if not m.is_out(i):
				var d := p - m.wizard(i).f.torso.global_position
				gap = minf(gap, Vector2(d.x, d.z).length())
		if gap < Tuning.f("open.creature_gap_m") or not clear_of_creatures(p):
			continue
		var value := absf(gap - float(stats.distance)) if is_finite(gap) else p.length()
		if value >= cost or not m.court.safe_return(p):
			continue
		var centre := p + Vector3.UP * _lift
		if not _fits(centre):
			continue
		var slot := nearest(centre)
		if slot >= 0 and not _visible(centre, m.wizard(slot).f.torso.global_position):
			value += float(stats.distance)
		if value < cost:
			cost = value
			best = p
	if not best.is_finite() and cid == "living_bell" and not high:
		# The bell can hang above the reading racks instead of intersecting them.
		return _entry(cid, serial, true)
	return best


func _fits(centre: Vector3) -> bool:
	_gate.transform = Transform3D(Basis.IDENTITY, centre)
	return get_world_3d().direct_space_state.intersect_shape(_gate, 1).is_empty()


func _schedule() -> void:
	if m.clock < _retry:
		return
	var every := Tuning.f("open.creature_every_s")
	var serial := maxi(_last + 1, floori((m.clock + 1e-6) / every))
	var due := serial * every - m.clock
	if due > Tuning.f("open.creature_warning_s") or serial * every >= m.round_s():
		arrival = {}
		return
	var cid: String = SPECIES[(serial - 1) % SPECIES.size()]
	if arrival.is_empty() or arrival.cid != cid:
		arrival = {}
		var point := _entry(cid, serial)
		if not point.is_finite():
			_retry = m.clock + Tuning.f("open.creature_grace_s") * 0.25
			return
		arrival = {"cid": cid, "due": due, "at": point}
	arrival.due = maxf(0.0, due)
	if due > 1e-6:
		return
	var pad: Vector3 = arrival.at
	arrival = {}
	# Check the entire model again, including anyone who ran onto the mark.
	# If obstructed, select another gate before activating a body.
	if not m.court.safe_return(pad) or not _fits(pad + Vector3.UP * _lift):
		return
	_last = serial
	var origin := pad + Vector3.UP * _lift
	var slot := nearest(origin)
	var face := m.wizard(slot).f.torso.global_position - origin if slot >= 0 else -origin
	_spawn(serial, cid, origin, atan2(face.x, face.z), false)
	m._log("creature", {"serial": serial, "cid": cid, "at": origin})


func _prepare(serial: int, cid: String) -> Creature:
	var a := Creature.new()
	a.name = "Visitor%d" % serial
	add_child(a)
	a.setup(self, cid, serial, CreatureDirector._profiles[cid], Vector3.ZERO, cid)
	# Neutral slots cannot collect points or inherit a player's team or Ward.
	a.slot = -serial
	a.team = -1
	a.hide()
	a.set_physics_process(false)
	for part: VoxelPart in a.parts:
		part.freeze = true
		part.collision_layer = 0
		part.collision_mask = 0
	return a


func _radius(cid: String) -> float:
	return Tuning.f(RADII[cid])


func _spawn(serial: int, cid: String, at: Vector3, yaw: float, replica: bool) -> Creature:
	var a: Creature = _reserve.get(serial)
	_reserve.erase(serial)
	if a == null:
		a = _prepare(serial, cid)
	a.home = at
	a.set_pose(Transform3D(Basis(Vector3.UP, yaw), at))
	a.show()
	a.memory = {"target_slot": -1, "warn_until": 0.0, "started": 0.0, "aim": at,
		"radius": _radius(cid), "launched": false, "impact_at": at,
		"impact_time": -100.0, "born": m.clock}
	a.next_attack = m.clock + Tuning.f("open.creature_grace_s")
	if not replica:
		a.set_physics_process(true)
		for part: VoxelPart in a.parts:
			part.collision_layer = VoxelPart.LAYER_BODY
			part.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON
			part.freeze = false
		if is_instance_valid(Combat.current):
			Combat.current.fighters.append(a)
	active.append(a)
	_sound(a, "weakness")
	return a


func _retire(a: Creature, fell := false) -> void:
	active.erase(a)
	_pages.erase(a.serial)
	if is_instance_valid(Combat.current):
		Combat.current.fighters.erase(a)
	_sound(a, "death")
	if fell:
		a.collapse()
		get_tree().create_timer(Creature.PIECE_SECONDS, false, true).timeout.connect(a.queue_free)
	else:
		a.queue_free()


func advance(dt: float) -> void:
	if m.opts.get("replica", false) or m.phase != "fight" or m.decided:
		return
	for a: Creature in active.duplicate():
		var fell := not a.alive or a.torso.alive_count == 0 or a.lost_fraction() >= Tuning.f("open.creature_loss")
		if fell or a.pos().y < -Tuning.f("duel.ring_out_below_m") or m.clock - float(a.memory.born) >= Tuning.f("open.creature_life_s"):
			m._log("creature_out", {"serial": a.serial, "fell": fell})
			_retire(a, fell)
			continue
		a.age += dt
		a.stagger = maxf(0.0, a.stagger - dt)
		_drive(a, dt)
		a.visual.animate(a, dt)
	_schedule()


func _target_slot(a: Creature, _dt: float) -> int:
	# Prefer a live, visible scent when planning. Keep the original
	# target, point and wind-up once the warning begins.
	var prey := -1
	var best := INF
	for i in m.score.size():
		if not _live(i):
			continue
		var f: Fighter = m.wizard(i).f
		if not preload("res://scripts/duel/pairs/scent_hunt.gd").marked(f) or not _visible(a.pos(), f.torso.global_position):
			continue
		var gap := a.pos().distance_squared_to(f.torso.global_position)
		if gap < best:
			best = gap
			prey = i
	return prey if prey >= 0 else nearest(a.pos())


## Choose the closest living rival, then commit to a position, never to a
## moving hitbox. A sidestep, fresh cover or a timed Ward can beat the tell.
func _drive(a: Creature, dt: float) -> void:
	var s := a.memory
	var cid := a.cid
	if a.stagger > 0.0 or (a.rx != null and a.rx.busy()):
		s.warn_until = 0.0
		s.target_slot = -1
		a.telegraph = 0.0
		return
	if s.warn_until > 0.0:
		a.telegraph = maxf(0.0, s.warn_until - m.clock)
		if not s.launched:
			if cid == "living_bell":
				# The bell locks the floor directly under itself. Turning
				# toward that point would spin the support at full speed
				# after a tiny drift. Leave both swinging hinges free.
				a.torso.angular_velocity.y = 0.0
			else:
				a.face(s.aim, dt)
			if m.clock >= s.started + a.cfg.windup:
				s.launched = true
				_launch(a)
		if a.telegraph <= 0.0:
			_impact(a)
		return
	var slot := _target_slot(a, dt)
	s.target_slot = slot
	if slot < 0:
		return
	var target := m.wizard(slot).f.torso.global_position
	var goal := Vector3(target.x, a.cfg.lift, target.z)
	var offset := goal - a.pos()
	offset.y = 0.0
	var reach := float(a.cfg.reach)
	a.face(target, dt)
	if cid == "living_bell":
		a.seek(a.home, 0.0, dt)
	elif offset.length() > reach or m.clock < a.next_attack:
		if offset.length() < float(a.cfg.distance) and not offset.is_zero_approx():
			goal -= offset.normalized() * float(a.cfg.distance)
		a.seek(goal, a.cfg.speed, dt)
	if m.clock < a.next_attack or offset.length() > reach or not _visible(a.pos(), target):
		return
	var flight := _lock_attack(a, target)
	s.started = m.clock
	s.launched = false
	a.telegraph = float(a.cfg.windup) + flight
	s.warn_until = m.clock + a.telegraph
	_sound(a, "windup")
	m._log("creature_warn", {"serial": a.serial, "slot": slot, "at": s.aim})


func _lock_attack(a: Creature, target: Vector3) -> float:
	if a.cid == "alchemy_toad":
		a.memory.aim = Vector3(target.x, 0.05, target.z)
		return Tuning.f("open.toad_jump_s")
	if a.cid == "glyph_moth":
		a.memory.aim = target
		return Tuning.f("open.moth_dive_s")
	a.memory.aim = Vector3(a.pos().x, 0.05, a.pos().z)
	return 0.0


func _launch(a: Creature) -> void:
	if a.cid == "living_bell":
		return
	var v: Vector3 = a.memory.aim - a.pos()
	if a.cid == "alchemy_toad":
		var duration := Tuning.f("open.toad_jump_s")
		v /= duration
		v.y = float(ProjectSettings.get_setting("physics/3d/default_gravity")) * duration * 0.5
	else:
		v /= Tuning.f("open.moth_dive_s")
	a.kick((v - a.torso.linear_velocity) * a.total_mass())


func _impact(a: Creature) -> void:
	# Resolve where the body actually arrived, not through a wall it hit.
	var s := a.memory
	var origin := a.pos()
	s.warn_until = 0.0
	s.impact_time = m.clock
	s.impact_at = origin
	if a.cid != "glyph_moth":
		s.impact_at.y = 0.05
	a.next_attack = m.clock + float(a.cfg.interval)
	_sound(a, "hit")
	var victims := []
	for slot in m.score.size():
		if not _live(slot):
			continue
		var f := m.wizard(slot).f
		var pos := f.torso.global_position
		var d := pos - origin
		if a.cid != "glyph_moth":
			d.y = 0.0
		var gap := d.length()
		if gap >= float(s.radius) or DuelDodge.passing(f) or not _visible(origin, pos):
			continue
		var share := 1.0 - gap / float(s.radius)
		var school := "earth" if a.cid == "alchemy_toad" else "air"
		if DuelWard.area_take(f, Vector3(origin.x, pos.y, origin.z), share, 1.0, school):
			continue
		var axis := d.normalized() if gap > 1e-5 else Vector3.FORWARD
		match a.cid:
			"alchemy_toad":
				var ev := HitEvent.new()
				ev.caster_id = a.slot
				ev.school = school
				ev.kind = "blunt"
				ev.velocity = (axis + Vector3.UP).normalized() * Tuning.f("open.toad_impulse_ns") * share
				var contact := CreatureMoves.wave_contact(f, s.impact_at, ev.velocity)
				ev.point = contact.point
				ev.part = String(contact.part.part_name)
				ev.mass_kg = 1.0
				ev.normal = -ev.velocity.normalized()
				ev.time = m.clock
				m.court.hits.push(ev, f, contact.part)
			"living_bell":
				var wave := axis * Tuning.f("open.bell_mps") + Vector3.UP * Tuning.f("open.bell_lift_mps")
				Pulse._push(f, wave * sqrt(share))
			"glyph_moth":
				var pool: ManaPool = m.casters[slot].pool
				pool.mana = maxf(0.0, pool.mana - Tuning.f("open.moth_mana"))
		victims.append(slot)
	m._log("creature_attack", {"serial": a.serial, "cid": a.cid, "at": origin, "victims": victims})


## Encode a bounded rotating wound page, since an entire toad can have
## tens of thousands of cells. No anatomy scans on an unchanged body.
func _scars(a: Creature) -> PackedInt32Array:
	var record: Dictionary = _pages.get(a.serial, {})
	if record.get("version", -1) != a.body_ver:
		var keys := PackedInt32Array()
		if a.lost_fraction() > 0.0:
			for cell: Vector3i in a.missing_keys():
				keys.append((cell.x << 20) | (cell.y << 10) | cell.z)
		record = {"version": a.body_ver, "keys": keys, "offset": 0, "step": -1}
		_pages[a.serial] = record
	var page: PackedInt32Array = record.keys
	if page.size() <= SCARS:
		return page
	if record.step != m.step_n:
		record.step = m.step_n
		record.offset = record.offset + SCARS if record.offset + SCARS < page.size() else 0
	return page.slice(record.offset, record.offset + SCARS)


func capture() -> Array:
	var result := []
	for a in active:
		var s := a.memory
		result.append({"serial": a.serial, "cid": a.cid, "at": a.pos(), "rotation": a.torso.global_basis.get_rotation_quaternion(),
			"target_slot": s.target_slot, "warn_until": s.warn_until, "started": s.started, "aim": s.aim, "radius": s.radius,
			"impact_time": s.impact_time, "impact_at": s.impact_at, "age": a.age, "scars": _scars(a)})
	return result


func valid_arrival(v: Variant) -> bool:
	return v is Dictionary and (v.is_empty() or (v.get("cid") in SPECIES and v.get("at") is Vector3 and v.at.is_finite() \
		and v.get("due") is float and v.due >= 0.0 and v.due <= Tuning.f("open.creature_warning_s")))


func _max_active() -> int:
	return 2


func _valid_identity(serial: int, cid: Variant) -> bool:
	return serial * Tuning.f("open.creature_every_s") < m.round_s() and cid == SPECIES[(serial - 1) % SPECIES.size()]


func valid_snapshot(rows: Variant) -> bool:
	if not rows is Array or rows.size() > _max_active():
		return false
	var prev := 0
	for r: Variant in rows:
		if not r is Dictionary or not r.get("serial") is int or r.serial <= prev \
				or not _valid_identity(r.serial, r.get("cid")) \
				or not r.get("target_slot") is int or r.target_slot < -1 or r.target_slot >= m.score.size() \
				or not r.get("rotation") is Quaternion or not r.rotation.is_normalized() \
				or not r.get("scars") is PackedInt32Array or r.scars.size() > SCARS:
			return false
		for k in ["at", "aim", "impact_at"]:
			if not r.get(k) is Vector3 or not r[k].is_finite():
				return false
		for k in ["warn_until", "started", "impact_time", "radius", "age"]:
			if not r.get(k) is float or not is_finite(r[k]):
				return false
		if not is_equal_approx(r.radius, _radius(r.cid)) or r.age < 0.0:
			return false
		prev = r.serial
	return true


func restore(rows: Array) -> void:
	# Complete identities let the next frame recover a lost arrival or exit.
	var live := {}
	for row: Dictionary in rows:
		live[row.serial] = true
	var actors := {}
	for a: Creature in active.duplicate():
		if not live.has(a.serial):
			_retire(a)
		else:
			actors[a.serial] = a
	for r: Dictionary in rows:
		var a: Creature = actors.get(r.serial)
		if a == null:
			a = _spawn(r.serial, r.cid, r.at, 0.0, true)
		a.set_pose(Transform3D(Basis(r.rotation.normalized()), r.at))
		a.age = r.age
		a.telegraph = maxf(0.0, float(r.warn_until) - m.clock)
		if a.telegraph > 0.0 and a.memory.started != r.started:
			_sound(a, "windup")
		if r.impact_time > a.memory.impact_time and m.clock - r.impact_time < float(a.cfg.windup):
			_sound(a, "hit")
		for key in ["target_slot", "warn_until", "started", "aim", "radius", "impact_time", "impact_at"]:
			a.memory[key] = r[key]
		if not r.scars.is_empty():
			var cells := []
			for key: int in r.scars:
				cells.append(Vector3i(key >> 20, (key >> 10) & 1023, key & 1023))
			a.erase_cells(cells)
