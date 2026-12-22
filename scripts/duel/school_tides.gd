extends Node
## Local Water/Gravity pair. One field per player, one real water body,
## one shared control claim. The wave never creates a secondary HitEvent.
const Art := preload("res://scripts/duel/school_fx.gd")
const TideArt := preload("res://scripts/duel/school_tide_art.gd")
const UP := Vector3.UP
var lab
var duel: DuelMatch
var cfg: Dictionary
var stage := ""
var last := {}
var jet: SolidPieces.Piece
var fx: TideArt
var source: Fighter
var foe: Fighter
var at := Vector3.ZERO
var axis := Vector3.FORWARD
var drop := false
var strength := 0.0
var age := 0.0
var radius := 0.0
var step := 0.0
var spent := false
var soaked := false
var turning := 0.0
var grip := 1.0
var fired := {}
var quenched := {}


static func matches(ev: CastEvent) -> bool:
	var s := ev.spec
	return s.subject in ["water", "gravity"] and s.payload in ["water", "gravity"] and s.subject != s.payload \
		and s.form == "bolt" and s.quality == RecognitionResult.Quality.CLEAN and s.polarity == RecognitionResult.Polarity.NORMAL \
		and s.copies == 1 and not s.homing and s.bounces == 0 and not s.backfire and s.power > 0.0 \
		and ev.result != null and not ev.result.echo and not Grammar.extras(s).get("echo", false)


func _ready() -> void:
	lab = get_parent()
	duel = lab.duel
	cfg = Tuning.value("lab.tides")
	step = Tuning.f("rune.step_h_m")
	duel.court.solid.contacted.connect(_freeze)
	set_physics_process(false)


func _active() -> bool:
	return lab._active() and is_instance_valid(source) and is_instance_valid(foe) and lab._live(source) and lab._live(foe)


func release(ev: CastEvent, plan: Dictionary, serial: int) -> void:
	if ev.has_meta(&"tide_cast"):
		return
	ev.set_meta(&"tide_cast", serial)
	_end()
	source = ev.caster.f
	foe = duel.wizard(1).f
	if not _active():
		return
	drop = ev.spec.subject == "gravity"
	strength = clampf(ev.spec.power, 0.0, 1.0)
	axis = ev.aim_dir.slide(UP).normalized()
	if axis.is_zero_approx():
		axis = Vector3.FORWARD
	last = {"via":"", "budget":float(lab.cfg.dv_mps) * strength, "spent":0.0,
		"first":Vector3.ZERO, "turn":Vector3.ZERO, "result":"", "quenched":0}
	age = 0.0
	spent = false
	soaked = false
	turning = 0.0
	quenched.clear()
	fired = {"cast":serial, "school":"water", "size":ev.spec.size_class, "charge":ev.spec.charge,
		"caster":source, "J":plan.momentum, "draw":false, "speed":plan.speed, "on_contact":_impact, "effects":plan.effects}
	set_physics_process(true)
	if not drop:
		_launch(ev.tip, ev.aim_dir)
		return
	# Pick actual floor, not the victim. A blocked pointer or ceiling
	# cannot be used to put a bomb on the far side of a wall.
	if not _floor(ev.lock_point) or not lab._clear(ev.tip, at + UP * step) or not _open():
		_end("covered")
		return
	stage = "mark"
	fired.speed = float(lab.cfg.speed_max)
	_paint()


func _open() -> bool:
	return lab._clear(at + UP * step, at + UP * float(cfg.height_m))


func _floor(point: Vector3) -> bool:
	if not point.is_finite() or not duel.court._return_bounds().has_point(Vector2(point.x, point.z)):
		return false
	var hit: Dictionary = lab.get_parent().slide._ray(point + UP * step, Vector3(point.x, -step, point.z))
	if hit.is_empty() or hit.normal.y < 0.90 or absf(hit.position.y) > step:
		return false
	at = hit.position
	return true


func _launch(tip: Vector3, direction: Vector3) -> void:
	stage = "flight"
	fired["from"] = tip
	fired["to"] = tip + direction
	jet = SpellPhysics.bolt(fired)
	if jet == null:
		_end("lost")
		return
	jet.heat = 0.0
	jet.wet = 0.0
	jet.charge = 0.0
	jet.set_meta(&"school_trial", true)
	lab.last_body = jet
	if not drop:
		Art.Missile.missile(duel.court, jet, "gravity")


func _impact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if stage != "flight" or p != jet or p.cast != fired.cast or not hit.first:
		return
	jet = null
	if p.ward_hit or hit.get("curtain", false) or p.has_meta(&"space_crossed") or not _active() \
			or (hit.body and (hit.fighter != foe or hit.part.severed)):
		_end("protected")
		return
	for id: String in fired.effects:
		lab.reacted.emit(id, hit.at, fired.effects[id])
	if hit.body:
		soaked = true
		duel.court.matter.wet_part(hit.part, strength)
		ClothLayer.soak(foe, hit.part, hit.at, strength)
	if drop:
		# The vertical sweep has the whole direct hit. Hitting a lintel,
		# shield or new cover in flight must not also hit the floor.
		if not hit.body and (not hit.floor or absf(hit.at.y - at.y) > step):
			_end("covered")
			return
		if hit.body:
			spent = true
			if _allowed() and lab._move(foe, -UP * float(last.budget) * float(cfg.slam_k)):
				last.via = "slam"
				last.spent = float(last.budget) * float(cfg.slam_k)
	elif not (hit.floor or hit.body) or not _floor(hit.at):
		_end("surface")
		return
	stage = "field"
	age = 0.0
	radius = 0.0 if drop else float(cfg.well_m)
	last["centre"] = at
	_paint()
	if fx != null:
		fx.trim(lab.get_parent().slide, float(cfg.wave_m if drop else cfg.well_m), step)


func _physics_process(dt: float) -> void:
	if not _active():
		_end("lost")
		return
	age += dt
	if stage == "mark" and age >= float(cfg.drop_s) - float(cfg.height_m) / float(fired.speed):
		if not _open():
			_end("covered")
			return
		_launch(at + UP * float(cfg.height_m), -UP)
	elif stage == "flight" and (jet == null or not jet.in_flight() or jet.ward_hit or age >= float(cfg.life_s) * 2.0):
		_end("lost")
		return
	elif stage == "field":
		if age >= float(cfg.life_s):
			_end("drained")
			return
		_field(dt)
	_paint()


func _allowed() -> bool:
	return lab.contact._allowed(foe) and lab.contact.pending.is_empty() and not DuelDodge.passing(foe)


func _feet() -> float:
	if duel.wizard(1).airborne() or not foe.on_ground:
		return INF
	var reach := INF
	for foot: Vector3 in RuneTrap.feet_of(foe):
		if absf(foot.y - at.y) <= step and lab._clear(at + UP * step, foot + UP * step):
			reach = minf(reach, (foot - at).slide(UP).length())
	return reach


func _field(dt: float) -> void:
	var previous := radius
	if drop:
		radius = float(cfg.wave_m) * minf(age / float(cfg.front_s), 1.0)
		if radius > previous:
			_quench(previous)
	else:
		radius = float(cfg.well_m) * minf(1.0, (1.0 - age / float(cfg.life_s)) / float(cfg.drain_k))
	if spent and turning <= 0.0 and soaked:
		return
	var feet := _feet()
	if feet > radius or not _allowed():
		_release_grip()
		return
	if not soaked:
		soaked = true
		for part in RuneTrap.shins_of(foe):
			duel.court.matter.wet_part(part, strength)
			ClothLayer.soak(foe, part, part.global_position, strength)
			if drop:
				Matter.douse_part(part)
	var arm := (foe.torso.global_position - at).slide(UP)
	var radial := axis if arm.length() < Tuning.f("rune.centre_m") else arm.normalized()
	if not spent:
		# Stepping into the puddle behind a wave only wets the boots.
		if drop and (radius <= previous or feet + step < previous):
			return
		if not drop and age < float(cfg.windup_s):
			return
		spent = true
		if duel.clock < float(lab.ready_at.get(1, -1.0)) or not RuneTrap.claim_control(foe, float(cfg.pull_s)):
			return
		lab.ready_at[1] = duel.clock + float(lab.cfg.cooldown_s)
		if drop:
			last.via = "wave"
			last.first = _give(radial * float(last.budget) * float(cfg.rim_k))
			return
		last.via = "swirl"
		turning = float(cfg.pull_s)
		# Let the planted feet slide. Forcing a new reel every frame
		# would repeatedly brake the last impulse and suppress steering.
		grip = float((Tuning.value("party.surf") as Dictionary).water_grip)
		foe.mods.accel *= grip
		last.first = _give(radial.cross(UP) * float(last.budget) * float(cfg.entry_k))
		return
	if turning > 0.0:
		# Recompute the local current as feet move. Divide the remainder
		# by time, not frames. Leaving the water releases the unused share.
		var slice := minf(turning, dt)
		var amount := (float(last.budget) - float(last.spent)) * slice / turning
		var current := (radial.cross(UP) * float(cfg.tangent_k) - radial).normalized()
		last.turn += _give(current * amount)
		turning -= slice
		if turning <= 0.0:
			_release_grip()


func _release_grip() -> void:
	if grip != 1.0 and is_instance_valid(foe):
		foe.mods.accel /= grip
	grip = 1.0
	turning = 0.0


func _exit_tree() -> void:
	_release_grip()


func _give(wish: Vector3) -> Vector3:
	var cap := maxf(0.0, float(last.budget) - float(last.spent))
	var dv: Vector3
	if drop:
		dv = lab.contact._apply(foe, "water", wish.limit_length(cap))
	else:
		dv = Knockback._cap(foe, wish.limit_length(cap))
		for part: VoxelPart in foe.parts:
			if is_instance_valid(part) and not part.severed and not part.missing and not part.freeze:
				part.apply_central_impulse(dv * part.mass)
	last.spent += dv.length()
	return dv


func _quench(previous: float) -> void:
	var matter := duel.court.matter
	var fires: Dictionary = matter.surface.fires
	for pid in fires.keys():
		if quenched.has(pid) or not fires.has(pid):
			continue
		var fire: Dictionary = fires[pid]
		var spot: Vector3 = fire.at
		var dist := (spot - at).slide(UP).length()
		if dist >= previous and dist <= radius and absf(spot.y - at.y) <= step * 2.0 \
				and lab._clear(at + UP * step, spot.move_toward(at + UP * step, step)):
			quenched[pid] = true
			matter.surface.contact(matter, fire.body, spot, 0.0, 1.0)
			last.quenched += 1


func _freeze(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if stage != "field" or p.school != "ice" or p.ward_hit or not hit.first or not hit.floor:
		return
	if at.distance_to(hit.at) <= radius and lab._clear(at + UP * step, hit.at + UP * step):
		Art.Impact.play(duel.court, at, "ice", "water")
		_end("frozen")


func _paint() -> void:
	if DisplayServer.get_name() == "headless" or stage.is_empty() or (not drop and stage == "flight"):
		return
	if fx == null:
		fx = TideArt.new()
		duel.court.add_child(fx)
		fx.global_position = at
	var height := jet.pos.y - at.y if jet != null else float(cfg.height_m)
	fx.paint(drop, stage, age, radius, height, cfg)


func _end(why := "") -> void:
	if not last.is_empty():
		last.result = why
	if is_instance_valid(fx):
		fx.queue_free()
	fx = null
	if jet != null and jet.in_flight():
		jet.state = SolidPieces.GONE
		jet.fade = 0.0
	jet = null
	_release_grip()
	stage = ""
	set_physics_process(false)
