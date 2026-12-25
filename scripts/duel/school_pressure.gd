extends Node
## Two local Bolt bodies. Topple is a travelling cone with a fixed heading.
## Downburst is a single overhead clap at a fixed floor mark. No homing,
## extra missile, input binding, persistent gravity or pose override.
const Art := preload("res://scripts/duel/school_pressure_art.gd")
const Draft := preload("res://scripts/duel/air_draft.gd")
const U := Vector3.UP
const REACH_M := 8.0
const FLARE := 0.30
const FALL_S := 0.60
const WARNING_S := 0.60
const HEIGHT_M := 3.40
const RADIUS_M := 1.65
const FADE_S := 0.28

var lab
var duel: DuelMatch
var source: Fighter
var foe: Fighter
var stage := ""
var last := {}
var origin := Vector3.ZERO
var axis := Vector3.FORWARD
var heading := Vector3.FORWARD
var age := 0.0
var down := false
var speed := 0.0
var strength := 0.0
var charge := 0.0
var effects := {}
var motion := {}
var elapsed := 0.0
var props := {}
var art: Art
var limits := PackedFloat32Array()


static func matches(ev: CastEvent) -> bool:
	var s := ev.spec
	return s != null and s.subject in ["air","gravity"] and s.payload in ["air","gravity"] and s.subject != s.payload \
		and s.form == "bolt" and s.quality == RecognitionResult.Quality.CLEAN and s.polarity == RecognitionResult.Polarity.NORMAL \
		and s.copies == 1 and s.bounces == 0 and not s.homing and not s.backfire and is_finite(s.power) and s.power > 0.0 \
		and ev.result != null and ev.result.glyphs.size() == 2 and not ev.result.echo \
		and ev.result.glyphs[0].symbol == ("spiral" if s.subject == "air" else "anchor") \
		and ev.result.glyphs[1].symbol == ("spiral" if s.payload == "air" else "anchor") \
		and not Grammar.extras(s).get("echo", false) and not Grammar.extras(s).has("payload2")


func _ready() -> void:
	lab = get_parent()
	duel = lab.duel
	duel.court.hits.landed.connect(_landed)
	set_physics_process(false)


func _live() -> bool:
	return is_instance_valid(duel) and lab._active() and not duel.opts.get("ranked", false) and duel.opts.players == 2 \
		and not duel.opts.get("coop", false) and not duel.opts.get("cup", false) and is_instance_valid(source) \
		and is_instance_valid(foe) and lab._live(source) and lab._live(foe)


func release(ev: CastEvent, plan: Dictionary, serial: int) -> void:
	if ev.has_meta(&"pressure_cast"):
		return
	ev.set_meta(&"pressure_cast", serial)
	_end()
	source = ev.caster.f
	foe = duel.wizard(1).f
	if not _live():
		return
	down = ev.spec.subject == "gravity"
	strength = clampf(ev.spec.power, 0.0, 1.0)
	speed = float(plan.speed)
	charge = ev.spec.charge
	effects = plan.effects
	last = {"cast":serial, "result":"", "school":ev.spec.subject, "hits":0, "claims":0,
		"budget":strength * float(lab.cfg.dv_mps), "spent":0.0, "momentum":float(plan.momentum),
		"debris":0, "bolts":0, "contact_s":-1.0, "event":null}
	age = 0.0
	elapsed = 0.0
	axis = ev.aim_dir.normalized()
	heading = axis.slide(U).normalized()
	origin = ev.tip
	if not axis.is_finite() or not origin.is_finite() or (not down and heading.is_zero_approx()):
		_end("miss")
		return
	if down:
		var point := ev.lock_point
		if not point.is_finite() or not duel.court._return_bounds().has_point(Vector2(point.x, point.z)):
			_end("outside")
			return
		var step := Tuning.f("rune.step_h_m")
		var hit: Dictionary = lab.get_parent().slide._ray(point + U * step, Vector3(point.x, -step, point.z))
		if hit.is_empty() or hit.normal.y < 0.90 or absf(hit.position.y) > step:
			_end("surface")
			return
		origin = hit.position
		if not lab._clear(ev.tip, origin + U * step) or not _sky():
			_end("cover")
			return
	axis = -U if down else axis
	stage = "warning" if down else "gust"
	set_physics_process(true)
	_sound("cast.spark" if down else "spell.air.cast", 0.91 if down else 0.77)
	_prepare_art()
	_paint()


func _sky() -> bool:
	return lab._clear(origin + U * 0.04, origin + U * HEIGHT_M)


func _physics_process(dt: float) -> void:
	if not _live():
		_end("lost")
		return
	var before := age
	age += dt
	if down:
		if stage == "warning" and age + 0.000001 >= WARNING_S:
			if not _sky():
				_end("cover")
				return
			stage = "blast"
			_slam()
		if age >= WARNING_S + FADE_S:
			_end()
			return
	else:
		if not motion.is_empty():
			_accelerate(dt)
		if stage == "gust":
			var front := minf(REACH_M, speed * age)
			_cross(before * speed, front)
			if front >= REACH_M:
				stage = "wake"
				if last.result == "":
					last.result = "miss"
		elif motion.is_empty() and age >= REACH_M / speed + FADE_S:
			_end()
			return
	_paint()


# A miss, dash, pane or wall spends the crossing. Turning the camera
# never steers a released cone. Only loose pieces ahead of it are swept.
func _cross(previous: float, front: float) -> void:
	if last.result == "":
		var chest := foe.torso.global_position
		var d := (chest - origin).dot(axis)
		if d <= front:
			if d < maxf(0.0, previous - 0.10) or not _in_cone(chest, d):
				last.result = "miss"
			else:
				_strike(origin)
	if props.size() >= int(lab.cfg.max_props):
		return
	for p: SolidPieces.Piece in duel.court.solid.pieces:
		if p.state not in [SolidPieces.REST, SolidPieces.LOOSE] or p.energy or p.ward_hit or p.fade_s > 0.0 \
				or p.cast == last.cast or props.has(p.id):
			continue
		var d := (p.pos - origin).dot(axis)
		if d < previous or d > front or not _in_cone(p.pos, d) or not lab._clear(origin, p.pos):
			continue
		props[p.id] = true
		p.hits = maxi(p.hits, 1)
		p.bounces = 0
		p.ground = false
		p.rest_t = 0.0
		p.state = SolidPieces.LOOSE
		p.vel = heading * float(last.budget)
		last.debris += 1
		if props.size() >= int(lab.cfg.max_props):
			break


func _in_cone(at: Vector3, d: float) -> bool:
	return (at - origin - axis * d).length() <= FLARE * d + 0.12


func _inside(at: Vector3) -> bool:
	var offset := at - origin
	return offset.y > 0.0 and offset.y < HEIGHT_M and offset.slide(U).length() <= RADIUS_M \
		and lab._clear(origin + U * 0.18, at) and lab._clear(at, at + U * (HEIGHT_M - offset.y))


func _slam() -> void:
	_sound("spell.air.impact", 0.65)
	Draft.clear(duel.court, origin, origin + U * HEIGHT_M, RADIUS_M)
	# Only the first unspent flight. Don't manufacture another cast,
	# accelerate, refresh or reassign the projectile. Beams have no piece.
	for p: SolidPieces.Piece in duel.court.solid.pieces:
		if p.state != SolidPieces.FLY or p.form != "bolt" or p.hits != 0 or p.contacts != 0 or p.ward_hit \
				or p.vel.is_zero_approx() or p.has_meta(&"space_crossed") or not _inside(p.pos):
			continue
		p.vel = -U * p.vel.length()
		p.basis = SolidPieces.basis_fwd(-U)
		last.bolts += 1
	var chest := foe.torso.global_position
	if not _inside(chest):
		last.result = "outside"
		return
	_strike(Vector3(chest.x, origin.y + HEIGHT_M, chest.z))


func _strike(from: Vector3) -> void:
	var chest := foe.torso.global_position
	if DuelDodge.passing(foe) or not duel.wizard(1).dash_v.is_zero_approx():
		last.result = "dodge"
		return
	if not lab._clear(from, chest):
		last.result = "cover"
		return
	if not down and DuelWard.area_take(foe, origin, strength, charge, "air"):
		last.result = "ward"
		return
	# A thin sample locates the first real surface reached by this
	# pressure front. It is never a second spell or a beam window.
	var hit := SpellPhysics.beam_contact(from, chest, source)
	var part := hit.get("part") as VoxelPart
	if hit.get("fighter") != foe or not is_instance_valid(part) or part.missing or part.severed:
		last.result = "cover"
		return
	last.contact_s = age
	last.result = "contact"
	var amount := minf(float(last.momentum) * float(lab.cfg.share), Tuning.f("rune.leg_J_max"))
	if part == foe.head:
		amount *= 0.35
	var blow := HitEvent.new()
	blow.caster_id = source.slot
	blow.school = last.school
	blow.spell_name = "bolt"
	blow.kind = "blunt"
	blow.velocity = axis * speed
	blow.mass_kg = amount / speed
	blow.normal = hit.n
	blow.point = hit.at
	blow.can_sever = false
	# As with SolidPieces lab hits, the pressure itself owns all
	# movement. SpellHits must not add an automatic point push.
	blow.set_meta(&"school_trial", true)
	blow.set_meta(&"pressure_cast", last.cast)
	last.event = blow
	duel.court.hits.push(blow, foe, part, amount, hit.at, last.cast, axis)
	for school: String in effects:
		lab.reacted.emit(school, hit.at, effects[school])
	if foe.state != "stand" or Knockback.guarded(foe) or not lab.contact.pending.is_empty() \
			or duel.clock < float(lab.ready_at.get(1, -1.0)) or not RuneTrap.claim_control(foe, FALL_S):
		return
	lab.ready_at[1] = duel.clock + float(lab.cfg.cooldown_s)
	last.claims = 1
	var wish := (-U if down else heading) * float(last.budget)
	var dv := Knockback._cap(foe, wish).limit_length(float(last.budget))
	var push := Knockback.rune_push(foe, Knockback.body_mass(foe) * dv.length(), dv,
		-1.0 if down else 0.0, [], 0.0, 0.0, last.school, 1.0 if down else 0.0)
	if push.is_empty():
		return
	if down:
		last.spent = (push.v as Vector3).length()
		last.result = "slam"
	else:
		motion = push
		last.result = "topple"


func _accelerate(dt: float) -> void:
	if duel.court.knock.gripped(foe) or DuelDodge.passing(foe) or foe.state == "rising":
		motion.clear()
		return
	var slice := minf(dt, FALL_S - elapsed)
	# The same native fall trajectory and collision watch as the single
	# impulse, but gravity adds speed only for the time actually elapsed.
	Knockback.rune_push_part(foe, motion, slice / FALL_S)
	last.spent += (motion.v as Vector3).length() * slice / FALL_S
	elapsed += slice
	if elapsed + 0.000001 >= FALL_S:
		motion.clear()


func _landed(ev: HitEvent, f: Fighter, _part: VoxelPart, _res: Dictionary) -> void:
	if ev == last.get("event") and f == foe:
		last.hits += 1


func _sound(id: String, pitch: float) -> void:
	if is_instance_valid(duel.court.sound):
		var note := duel.court.sound.play(id, origin, "pressure", -6.0)
		if is_instance_valid(note):
			note.set("pitch_scale", pitch)


func _prepare_art() -> void:
	if DisplayServer.get_name() == "headless":
		return
	art = Art.new()
	duel.court.add_child(art)
	art.global_position = origin
	art.quiet = is_instance_valid(duel.court.hud) and duel.court.hud.reduce_motion
	limits.clear()
	for i in Art.N:
		var dir := Art.ray(i, axis, down, FLARE)
		var start := origin + U * 0.08 if down else origin
		var target := start + dir * (RADIUS_M if down else REACH_M)
		var hit: Dictionary = lab.get_parent().slide._ray(start, target)
		limits.append(start.distance_to(hit.position) / dir.length() if not hit.is_empty() else (RADIUS_M if down else REACH_M))


func _paint() -> void:
	if is_instance_valid(art):
		art.paint(down, age, axis, limits, FLARE, REACH_M, speed, WARNING_S, HEIGHT_M, FADE_S)


func _end(why := "") -> void:
	if why != "":
		last.result = why
	stage = ""
	props.clear()
	motion.clear()
	if is_instance_valid(art):
		art.queue_free()
	art = null
	set_physics_process(false)
