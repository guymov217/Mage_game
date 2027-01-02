extends Node3D
## The referee owns collisions and deadlines. Clients receive a complete
## small table in each pose, so missing a frame cannot lose a hedge or trap.
enum { READY, ACTIVE, SPENT, GROWN }
const WORLD := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const SIZES := {"bell": Vector3(1.45, 1.85, 1.45), "seed": Vector3(2.6, 0.7, 0.85), "hedge": Vector3(2.6, 2.4, 0.85),
	"glass": Vector3(3, 0.18, 3), "tomb": Vector3(1.5, 1.9, 0.65),
	"oil": Vector3(1.26, 1.3, 1.26), "acid": Vector3(1.26, 1.3, 1.26), "flask": Vector3(0.96, 1.3, 0.96)}
const PULSE = preload("res://scripts/duel/party_rules.gd")
const Things := preload("res://scripts/ordan/maps/map_things.gd")
var fog := 0.0
var layout := []
var props := []
const Sign := preload("res://scripts/ordan/maps/hanging_sign.gd")
var signs: Array[Sign] = []
var _court: Courtyard
var _match: DuelMatch
var _replica := false
var _waves := []
var _after := 0.0             # seconds since the round was decided: the match's own clock stands from then on
## The fastest slam PartyThrow.contact reports; no packet may claim more.
const BLOW_MAX := 12.0
const BELL_ROW := 3           # a bell's own numbers in the packet: the blow (x, z) and the height of the face that met it
const FACE_LEADS_M := 0.12    # his head is this much nearer to the bell than his trunk: it is the head that hits
const FACE_LOOKS := 0.6      # or it looks at the bronze so squarely (1: straight at it)
const FACE_MAX := 3.0
const FACE_WAIT_S := 0.16     # a hand or a shoulder may ring it first: this long after, his head may still meet the bronze


func setup(court: Courtyard, theme: String) -> void:
	_court = court
	if theme == "graveyard":
		fog = Tuning.f("relics.fog_m")
	set_process(not court.headless)


func bind(m: DuelMatch) -> void:
	_match = m
	_replica = m.opts.get("replica", false)
	if not _replica:
		_court.solid.contacted.connect(_piece)
		var spells := _court.get_node("DuelSpells") as DuelSpells
		spells.released.connect(_cast)
		if PULSE._authority(m):
			_court.knock.slammed.connect(_slammed)


func _duration(kind: String) -> float:
	match kind:
		"flask": return Tuning.f("relics.fuse_s")
		"glass": return sqrt(2.0 * Tuning.f("relics.roof_m") / float(ProjectSettings.get_setting("physics/3d/default_gravity")))
		"tomb", "bell": return Tuning.f("relics.guard_s")
		"seed": return Tuning.f("relics.grow_s")
	return Tuning.f("relics.spill_s")


func place(kind: String, foot: Vector3, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = 0
	body.position = foot
	if kind == "glass":
		body.position.y = Tuning.f("relics.roof_m")
	body.rotation.y = yaw
	body.set_meta("arena_id", props.size())
	if kind == "bell":
		body.set_meta("matter", "metal")     # (what it does to who is thrown into it: CrashWounds)
	add_child(body)
	layout.append([kind, body.transform])
	var shape := CollisionShape3D.new()
	body.add_child(shape)
	var box := BoxShape3D.new()
	box.size = SIZES[kind]
	shape.shape = box
	if kind != "glass":
		shape.position.y = box.size.y * 0.5
	var radius := 0.0
	match kind:
		"acid", "oil": radius = Tuning.f("relics.spill_m")
		"flask": radius = Tuning.f("relics.flask_m")
		"glass": radius = Tuning.f("relics.shards_m")
		"tomb", "bell": radius = Tuning.f("relics.guard_m")
	var p := {"kind": kind, "body": body, "shape": shape, "foot": foot, "radius": radius, "view": null,
		"state": READY, "due": 0.0, "tick": 0.0, "owner": -1, "blow": Vector3.ZERO, "face": 0.0, "diver": null, "duration": _duration(kind)}
	props.append(p)
	if not _court.headless:
		p.view = load("res://scripts/ordan/maps/relic_view.gd").new()
		body.add_child(p.view)
		p.view.setup(kind, radius)


func hang(at: Vector3, yaw: float, theme: String) -> void:
	var signboard := Sign.new()
	add_child(signboard)
	signboard.setup(at, yaw, theme, not _court.headless, signs.size())
	signs.append(signboard)
	layout.append(["sign", signboard.transform])


## Before anybody has counted them (map_things.gd, while the court is built): the sign that hangs where a special thing stands.
func take_down(at: Vector3, r: float) -> void:
	for board: Sign in signs.duplicate():
		if board.home.slide(Vector3.UP).distance_to(at) > r:
			continue
		for i in layout.size():
			if layout[i][0] is String and layout[i][0] == "sign" and layout[i][1].origin.distance_to(board.position) < 0.01:
				layout.remove_at(i)
				break
		signs.erase(board)
		remove_child(board)
		board.queue_free()
	for i in signs.size():
		signs[i].body.set_meta("hanging_sign", i)


## Before anybody has counted them, too: the signs within `reach`[1] of a special thing hang `up` higher, over the sight of it,
## and those within `reach`[0] edge-on to it besides.
func make_way(at: Vector3, reach: Array, up: float) -> void:
	for board: Sign in signs:
		var to := (at - board.home).slide(Vector3.UP)
		if to.length() > float(reach[1]) or to.length() < 0.1:
			continue
		for row: Array in layout:
			if row[0] is String and row[0] == "sign" and (row[1] as Transform3D).is_equal_approx(board.transform):
				board.rehang(atan2(to.x, to.z) + PI * 0.5 if to.length() <= float(reach[0]) else board.yaw, up)
				row[1] = board.transform
				row.append(up)      # (a build that hangs them elsewhere is refused)
				break


## Before anybody has counted them, as `take_down`: every prop of `kind` goes, and where they stood is told. Social rooms put
## their own breakable tombs in the place of the sentinel's (map_things.gd).
func take_props(kind: String) -> Array:
	var stood := []
	for i in range(props.size() - 1, -1, -1):
		var p: Dictionary = props[i]
		if p.kind != kind:
			continue
		stood.push_front(p.body.transform)
		for j in layout.size():
			if layout[j][0] is String and layout[j][0] == kind and layout[j][1] == p.body.transform:
				layout.remove_at(j)
				break
		props.remove_at(i)
		remove_child(p.body)
		p.body.queue_free()
	for i in props.size():
		props[i].body.set_meta("arena_id", i)
	return stood


func safe(at: Vector3) -> bool:
	for board in signs:
		if not board.safe(at):
			return false
	for p: Dictionary in props:
		if p.state == ACTIVE and at.distance_to(p.foot) < p.radius + Tuning.f("open.return_margin_m"):
			return false
	return true


## The round's clock; once the round is decided, or the match, it runs on by itself (as the special things' does, map_things.gd),
## so that a bell is not left in mid-swing under its gold, nor a glass roof in the air, for as long as the result stands.
func now() -> float:
	return _match.clock + _after if is_instance_valid(_match) else 0.0


func over() -> bool:
	return is_instance_valid(_match) and _match.phase in Things.ENDED


## The round is over: what was set off plays to its end on every machine by itself (the host sends no more once the match is
## over). It is seen and heard, and nobody is struck or thrown by it: the round is decided.
func _physics_process(dt: float) -> void:
	if not over():
		return
	_after += dt
	for p: Dictionary in props:
		if p.state == ACTIVE and now() >= p.due:
			_end(p)


func _process(_dt: float) -> void:
	if not is_instance_valid(_match):
		return
	for p: Dictionary in props:
		if p.state == ACTIVE or (p.state == SPENT and p.view.active):
			p.view.calm = _court.prefers_reduced_motion()
			p.view.update_effect(p.state, p.due - now(), p.duration)


func _stage(p: Dictionary, state: int, due: float, owner: int) -> void:
	p.due = due
	p.owner = owner
	if state != ACTIVE:
		p.blow = Vector3.ZERO
		p.face = 0.0
		p.diver = null
	if p.state == state:
		if p.face > 0.0 and p.view != null:
			p.view.print_face(p.face)     # (on a guest's screen: his head met it a moment after his hand rang it)
		return
	var old: int = p.state
	p.state = state
	var type: String = p.kind
	var broken := state == SPENT or (state == ACTIVE and type in ["glass", "oil", "acid"])
	p.body.collision_layer = 0 if broken else VoxelPart.LAYER_WORLD
	if type == "seed":
		var box := p.shape.shape as BoxShape3D
		box.size = SIZES["hedge" if state == GROWN else "seed"]
		p.shape.position.y = box.size.y * 0.5
	if p.view != null:
		p.view.sound = _court.sound
		p.view.change(state, old)
		if type == "bell":
			p.view.shove(p.blow, force(p.blow), p.face)
	if type == "bell":
		# Use our own voice budget. A local perfect-cast cue must still play.
		if is_instance_valid(_court.sound) and (state == ACTIVE or (state == SPENT and old == ACTIVE)):
			# The blow is the first toll. The second, which throws everybody, is always the same.
			_court.sound.play("world.great_bell" if state == ACTIVE else "world.great_bell_throw", p.body.position + Vector3.UP, "Market", toll_db(p.blow))
		return
	if state != READY and is_instance_valid(_court.sound):
		var cue := "ward.crack" if type in ["glass", "flask"] else "world.column_crack"
		_court.sound.play(cue, p.body.position, "ArenaRelic")


## Contact must belong to this round, not to a still-fading effect from
## another court. A beam can hit the same surface for many frames.
func contact(body: Object, school: String, slot: int, temperature := NAN) -> bool:
	if _replica or not is_instance_valid(_match) or _match.phase not in ["fight", "final_test"] \
			or _match.decided or not is_instance_valid(body):
		return false
	if body.has_meta("hanging_sign"):
		var j: int = body.get_meta("hanging_sign")
		if j < 0 or j >= signs.size() or signs[j].body != body:
			return false
		return signs[j].contact(_match, school, slot, temperature > 0 if is_finite(temperature) else school == "fire")
	if not body.has_meta("arena_id"):
		return false
	var i: int = body.get_meta("arena_id")
	if i < 0 or i >= props.size() or props[i].body != body:
		return false
	var p: Dictionary = props[i]
	var state: int = p.state
	var water := school in ["water", "ice"]
	var heat := temperature > 0.0 if is_finite(temperature) else school == "fire"
	if state == SPENT:
		return false
	if state != READY:
		if p.kind in ["flask", "bell"] and water:
			_stage(p, READY, 0, -1)
		elif p.kind == "seed" and heat:
			_spend(p)
		elif p.kind == "tomb" and slot != p.owner and school in ["blades", "earth", "light"]:
			_spend(p)
		else:
			return false
	else:
		match p.kind:
			"oil":
				if not heat: return false
			"acid":
				if water: return false
			"flask":
				if water: return false
			"bell":
				if water or school.is_empty(): return false
			"seed":
				if school not in ["water", "nature"]: return false
			"glass":
				if school not in ["earth", "sound", "blades"]: return false
			"tomb":
				if school.is_empty(): return false
		p.tick = _match.clock
		_stage(p, ACTIVE, _match.clock + p.duration, slot)
	_match._log("fixture", {"index": i, "kind": p.kind, "state": p.state, "slot": slot})
	return true


## Someone was thrown hard into a bell. It tolls for nobody (owner -1), so
## it does not spare the wizard who threw him. Only bells: the vessels do
## damage, and nobody could be credited with it.
func _slammed(f: Fighter, hit: Dictionary, thrower: int) -> void:
	var body: Object = hit.get("wall")
	if not PULSE.gag("body_bell") or not is_instance_valid(body) or not body.has_meta("arena_id"):
		return
	var i: int = body.get_meta("arena_id")
	if i < 0 or i >= props.size() or props[i].body != body or props[i].kind != "bell" or props[i].state != READY:
		return
	var p: Dictionary = props[i]
	# The bell is round, whichever corner of its box a hand met first: what counts is how fast the man came towards its middle.
	var into: Vector3 = ((p.foot as Vector3) - f.torso.global_position).slide(Vector3.UP).normalized()
	p.blow = into * clampf(maxf((hit.get("incoming", Vector3.ZERO) as Vector3).dot(into), hit.speed), 0.0, BLOW_MAX)
	p.face = _face_first(f, p)
	p.diver = f
	if not contact(body, "telekinesis", -1):
		p.blow = Vector3.ZERO
		p.face = 0.0
		p.diver = null
		return
	_match._log("body_bell", {"index": i, "slot": f.slot, "thrower": thrower, "speed": p.blow.length()})


## Metres over the floor of his head, when it truly is on the bronze and comes at it first (it leaves its print there, drawn
## only). 0: his head met nothing, he came with his back or his boots, or he has no head.
static func _face_first(f: Fighter, p: Dictionary) -> float:
	if not is_instance_valid(f) or f.head == null or not is_instance_valid(f.head) or f.head.severed or not _head_on(f, p.body):
		return 0.0
	var head: Vector3 = f.head.global_position - (p.foot as Vector3)
	# (Flat against it he leads with nothing: then it is his face if that is what looks at the bronze.)
	if (PD.quat_of(f.head) * Vector3.BACK).dot(-head.slide(Vector3.UP).normalized()) > FACE_LOOKS:
		return clampf(head.y, 0.01, FACE_MAX)
	if head.slide(Vector3.UP).length() > (f.torso.global_position - (p.foot as Vector3)).slide(Vector3.UP).length() - FACE_LEADS_M:
		return 0.0
	return clampf(head.y, 0.01, FACE_MAX)


## Whether the solver has his head on `body` in this step.
static func _head_on(f: Fighter, body: Object) -> bool:
	for part: VoxelPart in f.parts:
		if not is_instance_valid(part) or part.severed or part.missing or not part.is_inside_tree():
			continue
		var state := PhysicsServer3D.body_get_direct_state(part.get_rid())
		if state == null:
			continue
		for i in state.get_contact_count():
			var shape := state.get_contact_local_shape(i)
			if state.get_contact_collider_object(i) == body and shape < PhysicsServer3D.body_get_shape_count(part.get_rid()) and part.host_part(shape) == f.head:
				return true
	return false


## (The referee, every step.) His hand rang it; if his head comes after it into the bronze, its print is there too.
func _late_face(p: Dictionary) -> void:
	if p.diver == null:
		return
	if p.face > 0.0 or p.state != ACTIVE or p.due - _match.clock < p.duration - FACE_WAIT_S:
		p.diver = null
		return
	p.face = _face_first(p.diver, p)
	if p.face > 0.0 and p.view != null:
		p.view.print_face(p.face)


## How hard a body met the bell, 0 (it only just rings) to 1.
static func force(blow: Vector3) -> float:
	var mps := Tuning.arr("party.bell_mps")
	return clampf(inverse_lerp(float(mps[0]), float(mps[1]), blow.length()), 0.0, 1.0)


## The first toll against a spell's, dB. (The blow is forgotten by the second.)
static func toll_db(blow: Vector3) -> float:
	var db := Tuning.arr("party.bell_db")
	return 0.0 if blow == Vector3.ZERO else lerpf(float(db[0]), float(db[1]), force(blow))


## The push of a bell for one wizard. A bell rung by a body holds whoever
## the no-juggling guard protects (the man who rang it, first of all) to a
## stagger, or to a nudge while he lies or rises, as Knockback._push does.
func _toll_mps(p: Dictionary, f: Fighter, reach: float) -> float:
	var speed := Tuning.f("relics.guard_mps") * sqrt(reach)
	if p.blow == Vector3.ZERO or not Knockback.guarded(f):
		return speed
	return Things.gentle(f, speed)


func _piece(piece: SolidPieces.Piece, hit: Dictionary) -> void:
	if hit.first and piece.form in ["burst", "bolt"]:
		var slot := piece.caster.slot if is_instance_valid(piece.caster) else -1
		var mix: Variant = piece.get_meta("mix") if piece.has_meta("mix") else null
		_touch(hit.get("collider"), hit.at, piece.school, slot, float(mix.heat) if is_instance_valid(mix) else piece.heat)


func _touch(body: Object, at: Vector3, school: String, slot: int, heat := NAN) -> void:
	if body == _court.floor_body and school == "water":
		for p: Dictionary in props:
			if p.state == ACTIVE and p.kind in ["oil", "acid"] and p.foot.distance_to(at) <= p.radius:
				_spend(p)
	else:
		contact(body, school, slot, heat)


func _heat(fx: SpellFx) -> float:
	var mix: Variant = fx.get_meta("mixed_cast") if fx.has_meta("mixed_cast") else null
	return float(mix.heat) if is_instance_valid(mix) else fx.cast_heat


func _cast(ev: CastEvent, effects: Array) -> void:
	if ev.spec.backfire:
		return
	for fx: SpellFx in effects:
		if not is_instance_valid(fx) or fx.draw_only:
			continue
		if fx is BeamFx:
			fx.on_impact = _beam.bind(fx.on_impact, ev.slot)
		elif fx is NovaFx or (fx.form == "burst" and fx.burst != null and not fx.burst.solid):
			_waves.append({"fx": fx, "slot": ev.slot, "last": -1.0})


func _beam(fx: BeamFx, at: Vector3, n: Vector3, impulse: float, original: Callable, slot: int) -> void:
	if original.is_valid():
		original.call(fx, at, n, impulse)
	_touch(fx.contact.get("collider"), at, fx.school, slot, _heat(fx))


func _wave(wave: Dictionary) -> bool:
	if not is_instance_valid(wave.fx) or wave.fx.done:
		return true
	var fx: SpellFx = wave.fx
	var age := float(fx.f - fx.fire_f)
	if age < 0:
		return false
	var nova := fx is NovaFx
	if not nova and (fx.burst == null or fx.burst.solid):
		return true
	var origin: Vector3 = fx.origin + Vector3.UP * 0.35 if nova else fx.burst.tip
	var radius := NovaRing.radius_at(age, fx.r_max) if nova else BurstFx.front(age, fx.burst.P)
	for p: Dictionary in props:
		if nova and p.kind == "glass":
			continue
		var centre: Vector3 = p.body.position + p.shape.position
		var delta := centre - origin
		var d := delta.length()
		if d <= wave.last or d > radius:
			continue
		if not nova and delta.normalized().dot(-fx.burst.basis.z) < cos(float(fx.burst.P.half)):
			continue
		if _clear(p, origin, centre):
			contact(p.body, fx.school, wave.slot, _heat(fx))
	# Ground-level novas strike fallen cover. Elevated bursts can also
	# hit a hanging face or its bindings.
	for board in signs:
		if board.body.collision_layer == 0 or (nova and board.state != Sign.COVER):
			continue
		var centre := board.body.global_position
		var delta := centre - origin
		var d := delta.length()
		if d <= wave.last or d > radius:
			continue
		if not nova and delta.normalized().dot(-fx.burst.basis.z) < cos(float(fx.burst.P.half)):
			continue
		if _clear({"body": board.body}, origin, centre):
			contact(board.body, fx.school, wave.slot, _heat(fx))
	wave.last = radius
	return false


func _clear(p: Dictionary, a: Vector3, b: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(a, b, WORLD, [p.body.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _spend(p: Dictionary) -> void:
	_stage(p, SPENT, now() + Tuning.f("relics.rearm_s"), -1)


## What was set off has come to its end: the seed is a hedge where there is room for it, everything else is spent.
func _end(p: Dictionary) -> void:
	if p.kind != "seed":
		_spend(p)
	# Never raise a collider through a wizard standing on the pot.
	elif _room_for(p, SIZES.hedge):
		_stage(p, GROWN, 0, p.owner)
	else:
		_stage(p, READY, 0, -1)


func _room_for(p: Dictionary, size: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = size - Vector3.ONE * 0.025
	query.shape = shape
	query.transform = p.body.global_transform.translated(Vector3.UP * size.y * 0.5)
	query.collision_mask = WORLD | VoxelPart.LAYER_BODY
	query.exclude = [p.body.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func advance() -> void:
	if _replica or _court.rules.over:
		return
	for i in range(_waves.size() - 1, -1, -1):
		if _wave(_waves[i]):
			_waves.remove_at(i)
	for board in signs:
		board.advance(_match)
	var clock := _match.clock
	for p: Dictionary in props:
		if p.state == READY or p.state == GROWN:
			continue
		_late_face(p)
		if p.state == SPENT:
			if clock >= p.due and _match.opts.open_arena:
				if p.kind == "glass" or _room_for(p, SIZES[p.kind]):
					_stage(p, READY, 0, -1)
				else:
					p.due = clock + 1.0
			continue
		if p.kind in ["oil", "acid"]:
			if clock >= p.due:
				_end(p)
			elif clock >= p.tick:
				_strike(p)
				p.tick = clock + Tuning.f("relics.tick_s")
		elif clock >= p.due:
			if p.kind != "seed":
				_strike(p)
			_end(p)


func _strike(p: Dictionary) -> void:
	var glass: bool = p.kind == "glass"
	var liquid: bool = p.kind in ["oil", "acid"]
	var origin: Vector3 = p.body.global_position
	if not glass:
		origin.y = 0.18 if liquid else 1.05
	var school := "fire"
	match p.kind:
		"glass": school = "blades"
		"tomb", "bell": school = "air"
		"acid": school = "alchemy"
	var victims := []
	for slot in _match.score.size():
		if _match.is_out(slot) or PULSE.shielded(_match, slot):
			continue
		if p.kind in ["tomb", "bell"] and (slot == p.owner or _match.same_team(slot, p.owner)):
			continue
		var f := _match.wizard(slot).f
		if not f.alive or not is_instance_valid(f.torso) or DuelDodge.passing(f):
			continue
		if liquid and not f.on_ground:
			continue
		var pos := f.torso.global_position
		var delta := pos - origin
		if glass or liquid:
			delta.y = 0
		var reach := 1.0 - delta.length() / float(p.radius)
		if reach <= 0.0 or not _clear(p, origin, pos) or DuelWard.area_take(f, origin, reach, 1, school):
			continue
		var axis := delta.normalized() if not delta.is_zero_approx() else Vector3.UP
		if p.kind == "bell":
			# Launch above cover and drift away. No HitEvent or forced knockdown.
			var lift := (Vector3.UP + axis.slide(Vector3.UP) * 0.55).normalized()
			PULSE._push(f, lift * _toll_mps(p, f, reach))
		elif p.kind == "tomb":
			PULSE._push(f, (axis + Vector3.UP * 0.8) * Tuning.f("relics.guard_mps") * sqrt(reach))
		else:
			var ev := HitEvent.new()
			ev.caster_id = p.owner
			ev.school = school
			ev.kind = "stab" if glass or p.kind == "acid" else "burn"
			ev.heat = 1.0 if school == "fire" else 0.0
			ev.can_sever = false
			var target := f.torso
			if glass and is_instance_valid(f.head) and not f.head.severed:
				target = f.head
			elif liquid:
				var leg: VoxelPart = f.by_name.get("shinL")
				if is_instance_valid(leg) and not leg.severed:
					target = leg
			ev.point = target.global_position
			var momentum := Tuning.f("relics.shards_ns" if glass else ("relics.spill_ns" if liquid else "relics.flask_ns"))
			ev.velocity = (Vector3.DOWN if glass else (axis + Vector3.UP * 0.45).normalized()) * momentum * sqrt(reach)
			ev.normal = -ev.velocity.normalized()
			ev.mass_kg = 1
			ev.time = _match.clock
			_court.hits.push(ev, f, target)
		victims.append(slot)
	if not victims.is_empty() or not liquid:
		_match._log("hazard", {"kind": p.kind, "at": origin, "victims": victims})


func capture() -> PackedFloat32Array:
	var values := PackedFloat32Array()
	for p: Dictionary in props:
		values.append(p.state)
		values.append(p.due)
		values.append(p.owner)
	for board in signs:
		board.capture(values)
	# Last, so that every index before it stays: the body that rang each bell.
	for p: Dictionary in props:
		if p.kind == "bell":
			values.append(p.blow.x)
			values.append(p.blow.z)
			values.append(p.face)
	return values


func _bells() -> int:
	return props.filter(func(p): return p.kind == "bell").size()


func valid(values: Variant) -> bool:
	if not values is PackedFloat32Array or values.size() != props.size() * 3 + signs.size() * Sign.STRIDE + _bells() * BELL_ROW:
		return false
	for i in _bells():
		var at: int = values.size() - BELL_ROW * (i + 1)
		var blow := Vector2(values[at], values[at + 1])
		if not blow.is_finite() or blow.length() > BLOW_MAX + 0.01 \
				or not is_finite(values[at + 2]) or values[at + 2] < 0.0 or values[at + 2] > FACE_MAX + 0.01:
			return false
	for i in signs.size():
		if not Sign.valid(values, props.size() * 3 + i * Sign.STRIDE, _match.round_s() + 1.0):
			return false
	for i in props.size():
		var state: float = values[i * 3]
		var due: float = values[i * 3 + 1]
		var owner: float = values[i * 3 + 2]
		if not is_finite(state) or state != floorf(state) or state < READY or state > GROWN \
				or (state == GROWN and props[i].kind != "seed") or not is_finite(due) \
				or due < 0 or due > _match.round_s() + float(props[i].duration) + Tuning.f("relics.rearm_s") + 1.0 \
				or not is_finite(owner) or owner != floorf(owner) or owner < -1 or owner >= _match.score.size():
			return false
	return true


func restore(values: PackedFloat32Array) -> void:
	if not _replica or not valid(values):
		return
	for i in signs.size():
		signs[i].restore(values, props.size() * 3 + i * Sign.STRIDE, _match.clock)
	var at := props.size() * 3 + signs.size() * Sign.STRIDE
	for i in props.size():
		if props[i].kind == "bell":
			props[i].blow = Vector3(values[at], 0, values[at + 1])
			props[i].face = values[at + 2]
			at += BELL_ROW
		if over() and props[i].state == SPENT and int(values[3*i]) == ACTIVE:
			continue       # (it came to its end here a moment before the host's row says so)
		_stage(props[i], int(values[3*i]), values[3*i + 1], int(values[3*i + 2]))
