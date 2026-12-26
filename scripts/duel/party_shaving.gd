extends Node
## Casual Blades Bolt. A shaving curls off a wooden face, then uncoils
## across the floor once. All original projectile and prop damage is left
## to SolidPieces. A guest animates only the host's strip and direction.
const Rules := preload("res://scripts/duel/party_rules.gd")
const Spring := preload("res://scripts/duel/party_spring.gd")
const Art := preload("res://scripts/duel/party_shaving_art.gd")
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const REACH := 3.5
const HALF := 0.68
const TELL := 0.65
const EXIT := 0.26
const LIFT := 2.05
const SPEED := 3.25
const LIMIT := 4
const AGAIN := 2.0
const LANE_MIN := 0.9
const OUT := 0.12
signal peeled(serial: int, at: Vector3, line: Vector3, hand: int, born: float)
signal trimmed(serial: int, reach: float)
var duel: DuelMatch
var _host := false
var _serial := 0
var _shots := {}
var _strips: Array[Dictionary] = []
var _art: VoxelShape


static func enabled(opts: Dictionary) -> bool:
	return Spring.enabled(opts) and not opts.get("school_lab", false)


static func attach(m: DuelMatch, host: bool) -> Node:
	if not enabled(m.opts) or (host and not Rules._authority(m)):
		return null
	var section := "PartyShavings" if host else "ShavingView"
	if m.court.has_node(section):
		return m.court.get_node(section)
	var curl := new()
	curl.name = section
	curl.duel = m
	curl._host = host
	curl.process_physics_priority = 13 # after ordinary damage and the surf
	m.court.add_child(curl)
	curl.set_physics_process(false)
	curl.set_process(false)
	if host:
		(m.court.get_node("DuelSpells") as DuelSpells).released.connect(curl._track)
		m.court.solid.contacted.connect(curl._contact)
	return curl


func _live() -> bool:
	return is_instance_valid(duel) and duel.court == get_parent() and enabled(duel.opts) \
		and not duel.decided and duel.phase in ["fight", "final_test"] and not duel.court.rules.over


func _caster(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.untouchable \
			or f.slot < 0 or f.slot >= duel.score.size() or duel.is_out(f.slot) or Rules.shielded(duel, f.slot):
		return false
	var wizard := duel.wizard(f.slot)
	return is_instance_valid(wizard) and wizard.f == f


func _track(ev: CastEvent, copies: Array) -> void:
	if ev == null or ev.spec == null or ev.spec.subject != "blades" or not _live() or not Rules._authority(duel):
		return
	var s := ev.spec
	if s.form != "bolt" or s.copies != 1 or s.backfire or not s.payload.is_empty() \
			or s.polarity != RecognitionResult.Polarity.NORMAL or s.quality != RecognitionResult.Quality.CLEAN \
			or ev.result == null or ev.result.echo or ev.result.glyphs.size() != 1 or ev.fired_at < 0.0 \
			or ev.mana_before <= ev.mana_after or ev.blood_debt > 0.0 or ev.slot < 0 or ev.slot >= duel.score.size() \
			or not is_instance_valid(ev.caster) or ev.caster != duel.wizard(ev.slot) \
			or duel.casters[ev.slot].last_event != ev or not _caster(ev.caster.f) \
			or copies.size() != 1 or not copies[0] is SpellFx:
		return
	var fx := copies[0] as SpellFx
	if fx.school != "blades" or fx.form != "bolt" or fx.has_meta("mixed_cast") or not fx.school2.is_empty():
		return
	if _shots.size() >= int(Tuning.value("party.lab").max_tracked):
		_shots.erase(_shots.keys()[0])
	_shots[fx.id] = weakref(fx)


func _contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not _shots.has(p.cast):
		return
	var fx := (_shots[p.cast] as WeakRef).get_ref() as SpellFx
	if fx != null and fx.piece != p:
		return
	_shots.erase(p.cast)
	# The physical Blade transfers momentum to a static Breakable via
	# SolidPieces.add_breakable. The body's impulse field is zero there.
	var speed := float(hit.get("speed", 0.0))
	if fx == null or not _live() or not Rules._authority(duel) or _strips.size() >= LIMIT \
			or p.form != "bolt" or p.school != "blades" or p.ward_hit or not _caster(p.caster) \
			or fx.get_meta(&"caster_fighter", null) != p.caster or not hit.get("first", false) or hit.get("body", false) \
			or hit.get("ward", false) or hit.get("curtain", false) or not is_finite(speed) or speed <= 0.0:
		return
	var wood := SolidPieces.breakable_of(hit.get("collider"))
	if not is_instance_valid(wood) or wood.kind != "wood" or wood.broken or wood.hp <= 0.0 \
			or not duel.court.is_ancestor_of(wood) or float(wood.get_meta(&"shaving_ready", -1.0)) > duel.clock:
		return
	var at: Vector3 = hit.at
	var normal: Vector3 = hit.normal
	var direction: Vector3 = hit.dir
	if not at.is_finite() or at.y < 0.16 or at.y > 1.9 or not normal.is_normalized() or not direction.is_finite() \
			or absf(normal.y) > 0.30 or normal.dot(direction) > -0.2:
		return
	# Use the exposed face. Slicing it across the grain from the other
	# side reverses the kick. Centre hits use the right-handed turn.
	var axis := normal.slide(Vector3.UP).normalized()
	var line := _clear(at, axis * REACH)
	if line.length() < LANE_MIN:
		return
	var hand := -1 if direction.dot(Vector3.UP.cross(axis)) < -0.04 else 1
	wood.set_meta(&"shaving_ready", duel.clock + AGAIN)
	_serial += 1
	var lane := _open(at, line, hand, duel.clock)
	lane.source = weakref(p.caster)
	peeled.emit(_serial, at, line, hand, duel.clock)


func _clear(at: Vector3, line: Vector3) -> Vector3:
	var axis := line.normalized()
	var foot := at.slide(Vector3.UP) + axis * OUT
	var length := line.length()
	var space := duel.court.get_world_3d().direct_space_state
	for h: float in [0.18, 1.0]:
		var from := foot + Vector3.UP * h
		var q := PhysicsRayQueryParameters3D.create(from, from + axis * length, MASK)
		q.hit_from_inside = true
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			length = maxf(0.0, from.distance_to(hit.position) - 0.10)
			if length < LANE_MIN:
				return Vector3.ZERO
	return axis * length


func _open(at: Vector3, line: Vector3, hand: int, born: float) -> Dictionary:
	var lane := {"at":at, "line":line, "side":Vector3.UP.cross(line.normalized()) * hand,
		"born":born, "spent":false, "serial":_serial}
	_strips.append(lane)
	set_physics_process(true)
	if not duel.headless():
		if not is_instance_valid(_art):
			_art = VoxelShape.new()
			_art.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(_art)
		set_process(true)
	return lane


## Reliable cosmetic replay, using the same round clock as party pulses.
func receive(row: Array) -> void:
	if _host:
		return
	if row[0] == "wood_trim":
		# A guest's cosmetic rubble can differ from the host's colliders.
		# Never lengthen a warning or revive one that has already ended.
		for lane: Dictionary in _strips:
			if lane.serial == row[1]:
				lane.line = (lane.line as Vector3).limit_length(float(row[2]))
				if lane.line.is_zero_approx():
					_strips.erase(lane)
				return
		return
	if row[1] <= _serial:
		return
	_serial = row[1]
	# A pose packet can advance the clock just before this reliable batch.
	# Free expired slots even when the physics tick hasn't run yet.
	for i in range(_strips.size() - 1, -1, -1):
		if duel.clock >= float(_strips[i].born) + TELL + EXIT:
			_strips.remove_at(i)
	if _strips.size() < LIMIT and duel.clock < float(row[5]) + TELL + EXIT:
		_open(row[2], row[3], row[4], row[5])


func _pop(lane: Dictionary) -> void:
	var sender := (lane.source as WeakRef).get_ref() as Fighter
	if not _caster(sender):
		return
	var line: Vector3 = lane.line
	var axis := line.normalized()
	var start := (lane.at as Vector3).slide(Vector3.UP) + axis * OUT
	var closest := INF
	var rider: Fighter
	for w: Wizard in duel.court.wizards:
		var f := w.f
		if not _caster(f) or f.state != "stand" or not f.on_ground or w.airborne() or DuelDodge.passing(f):
			continue
		var delta := f.torso.global_position - start
		var d := delta.dot(axis)
		if d < 0.0 or d > line.length() or d >= closest or absf(delta.dot(lane.side)) > HALF or absf(f.ground_level) > 0.24:
			continue
		var planted := false
		for sole: Array in f.soles():
			var foot: Vector3 = sole[1] - start
			if absf(foot.y) <= 0.24 and absf(foot.dot(lane.side)) <= HALF and foot.dot(axis) >= 0.0 and foot.dot(axis) <= line.length():
				planted = true
				break
		if not planted:
			continue
		var ray := PhysicsRayQueryParameters3D.create(lane.at + axis * OUT, f.torso.global_position, MASK)
		ray.hit_from_inside = true
		if not duel.court.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		closest = d
		rider = f
	# A Ward or immunity absorbs this curl even for the wizard behind.
	if rider == null or not Spring.ready(duel, rider) or rider.reel_t > 0.0:
		return
	var flight := 2.0 * LIFT / rider.gravity
	var travel := SPEED * maxf(Tuning.f("knockback.reel_s") * 0.5, flight)
	var base := rider.torso.global_position.slide(Vector3.UP)
	var step: Vector3 = lane.side * travel
	if not duel.court.safe_return(base + step * 0.5) or not duel.court.safe_return(base + step):
		return
	var rules := duel.court.get_node_or_null("PartyRules") as Rules
	if rules == null or not RuneTrap.claim_control(rider, flight):
		return
	var k := duel.court.knock
	k.guard[rider.get_instance_id()] = k.clock + flight + Tuning.f("defense.cc_immunity_s")
	rules._slide(rider, lane.side, SPEED, INF, LIFT)
	duel._log("wood_curl", {"slot":rider.slot, "caster":sender.slot})


func _physics_process(_dt: float) -> void:
	if not _live() or (_host and not Rules._authority(duel)):
		_strips.clear()
	for i in range(_strips.size() - 1, -1, -1):
		var lane := _strips[i]
		var age := duel.clock - float(lane.born)
		if age >= TELL + EXIT:
			_strips.remove_at(i)
		elif _host and not lane.spent:
			# Only the host clips the forecast, including when new cover
			# lands mid-warning. Only this host can spend a control claim.
			var source := (lane.source as WeakRef).get_ref() as Fighter
			var line := _clear(lane.at, lane.line) if _caster(source) else Vector3.ZERO
			if line.is_zero_approx():
				trimmed.emit(lane.serial, 0.0)
				_strips.remove_at(i)
				continue
			if line.length() < (lane.line as Vector3).length() - 0.001:
				lane.line = line
				trimmed.emit(lane.serial, line.length())
			if age >= TELL:
				lane.spent = true
				_pop(lane)
	if _strips.is_empty():
		set_physics_process(false)
		set_process(false)
		if is_instance_valid(_art):
			_art.hide()


func _process(_dt: float) -> void:
	var cubes := []
	var reduced := is_instance_valid(duel.court.hud) and duel.court.hud.reduce_motion
	for lane: Dictionary in _strips:
		var age := duel.clock - float(lane.born)
		if age >= 0.0 and age < TELL + EXIT:
			Art.draw(cubes, lane, clampf(age / TELL, 0.0, 1.0), clampf((age - TELL) / EXIT, 0.0, 1.0), reduced, HALF, OUT)
	_art.visible = not cubes.is_empty()
	if _art.visible:
		_art.set_cubes(cubes)
