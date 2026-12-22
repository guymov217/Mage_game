extends Node
## One paid, clean Metal/Air Bolt. Either the thrown device makes contact
## with a body, or paving arms a stationary device. Neither follows a foe.
const Look := preload("res://scripts/duel/wind_machine_art.gd")
const U := Vector3.UP
const WALL := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
var lab
var duel: DuelMatch
var cfg: Dictionary
var source: Fighter
var foe: Fighter
var last := {}
var fired := {}
var shot: SolidPieces.Piece
var fx: Look
var stage := ""
var age := 0.0
var glove := false
var strength := 0.0
var axis := Vector3.ZERO
var anchor := Vector3.ZERO
var floor_id := RID()
var reach := 0.0
var wait := 0.0
var reserve := 0.0


static func matches(ev: CastEvent) -> bool:
	var s := ev.spec
	return s.subject in ["metal","air"] and s.payload in ["metal","air"] and s.subject != s.payload \
		and s.form == "bolt" and s.quality == RecognitionResult.Quality.CLEAN and s.polarity == RecognitionResult.Polarity.NORMAL \
		and s.copies == 1 and s.bounces == 0 and not s.homing and not s.backfire and s.power > 0.0 \
		and ev.result != null and not ev.result.echo and not Grammar.extras(s).get("echo", false)


func _ready() -> void:
	lab = get_parent()
	duel = lab.duel
	cfg = Tuning.value("lab.machine")
	set_physics_process(false)


func _live() -> bool:
	return lab._active() and is_instance_valid(source) and is_instance_valid(foe) and lab._live(source) and lab._live(foe)


func release(ev: CastEvent, plan: Dictionary, serial: int) -> void:
	if ev.has_meta(&"wind_machine"):
		return
	ev.set_meta(&"wind_machine", serial)
	_clear()
	source = ev.caster.f
	foe = duel.wizard(1).f
	if not _live():
		return
	glove = ev.spec.subject == "metal"
	wait = float(cfg.spring_s if glove else cfg.fan_s)
	strength = clampf(ev.spec.power, 0.0, 1.0)
	var budget := float(plan.momentum)
	# Spend at most one direct share on the casing. The spring is
	# the ONLY way to spend the other share. Fans never deal area damage.
	reserve = budget * float(lab.cfg.share) if glove else 0.0
	axis = ev.aim_dir.slide(U).normalized()
	reach = 0.0
	last = {"glove":glove, "serial":serial, "result":"flight", "hits":0, "budget":budget,
		"applied":0.0, "at":Vector3.ZERO, "axis":axis, "dv":Vector3.ZERO, "reserve":reserve}
	fired = {"cast":serial, "school":ev.spec.subject, "size":ev.spec.size_class, "charge":ev.spec.charge,
		"caster":source, "draw":false, "on_contact":_impact, "effects":plan.effects}
	stage = "flight"
	set_physics_process(true)
	_launch(ev.tip, ev.aim_dir, float(plan.speed), budget - reserve)


func _launch(at: Vector3, direction: Vector3, speed: float, amount: float) -> void:
	age = 0.0
	fired["from"] = at
	fired["to"] = at + direction
	fired["speed"] = speed
	fired["J"] = amount
	shot = SpellPhysics.bolt(fired)
	if shot == null:
		_finish("blocked")
		return
	duel.court.solid.set_cast_cap(fired.cast, amount)
	shot.set_meta(&"school_trial", true)
	shot.heat = 0.0
	shot.wet = 0.0
	shot.charge = 0.0
	lab.last_body = shot
	_paint()


func _floor(point: Vector3) -> Dictionary:
	var step := Tuning.f("rune.step_h_m")
	if absf(point.y) > step or not duel.court._return_bounds().has_point(Vector2(point.x,point.z)):
		return {}
	var ray := PhysicsRayQueryParameters3D.create(point + U * step, point - U * step, WALL)
	ray.hit_from_inside = true
	var base := duel.court.get_world_3d().direct_space_state.intersect_ray(ray)
	if base.is_empty() or base.normal.y < 0.90 or absf(base.position.y) > step:
		return {}
	return base


func _impact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if p != shot or not hit.first or p.cast != fired.cast:
		return
	var striking := stage == "strike"
	if striking:
		reach = clampf((hit.at - anchor).dot(axis), 0.0, float(cfg.reach_m))
	_retire()
	if not _live() or hit.get("curtain",false) or p.has_meta(&"space_crossed"):
		_finish("blocked")
		return
	if p.ward_hit:
		_finish("ward")
		return
	if not striking:
		for id: String in fired.effects:
			lab.reacted.emit(id, hit.at, fired.effects[id])
	if hit.body:
		if hit.fighter != foe or hit.part.severed:
			_finish("blocked")
			return
		# SolidPieces already queued the one capped contact. Never add
		# another damage event from the artwork or from the wind effect.
		last.hits = 1
		last.applied = minf(float(hit.J), float(fired.J))
		if striking and _allowed():
			var kick := (axis + U * float(cfg.lift_k)).normalized() * float(lab.cfg.dv_mps) * strength * float(lab.cfg.share)
			if lab._move(foe,kick):
				last.dv = kick
		_finish("punch" if striking else "direct")
		return
	if striking or hit.normal.y < 0.70 or (glove and axis.is_zero_approx()):
		_finish("blocked")
		return
	var base := _floor(hit.at)
	if base.is_empty() or base.collider != hit.collider:
		_finish("blocked")
		return
	anchor = base.position
	last.at = anchor
	floor_id = base.rid
	if not _headroom():
		_finish("blocked")
		return
	stage = "windup"
	last.result = stage
	age = 0.0
	_sound("cast.spark", 0.82 if glove else 1.24)
	_scan()
	_paint()


func _allowed() -> bool:
	return lab.contact._allowed(foe) and lab.contact.pending.is_empty() and not DuelDodge.passing(foe)


func _centre() -> Vector3:
	return anchor + U * float(cfg.centre_m)


func _headroom() -> bool:
	return lab._clear(anchor + U * 0.04, _centre() + U * 0.16)


func _activate() -> void:
	var base := _floor(anchor)
	if base.is_empty() or base.rid != floor_id or base.position.distance_to(anchor) > 0.05 or not _headroom():
		_finish("blocked")
		return
	stage = "strike"
	last.result = stage
	age = 0.0
	_sound("spell.air.cast", 1.48 if glove else 0.76)
	if not glove:
		_scan()
		_pull()
		return
	var start := _centre()
	var end := start + axis * float(cfg.reach_m)
	var here := source.torso.global_position
	if here.distance_to(Geometry3D.get_closest_point_to_segment(here,start,end)) < 0.55:
		_finish("blocked")
		return
	_launch(start, axis, float(cfg.punch_mps), reserve)


func _pull() -> void:
	var chest := foe.torso.global_position
	var offset := (anchor - chest).slide(U)
	var distance := offset.length()
	if distance > float(cfg.radius_m) or distance < 0.05 or duel.wizard(1).airborne() or not foe.on_ground:
		last.result = "out"
		return
	if not lab._clear(_centre(), chest):
		last.result = "blocked"
		return
	var share := lerpf(1.0, float(cfg.edge_k), distance / float(cfg.radius_m))
	if DuelWard.area_take(foe, _centre(), share, fired.charge, "air"):
		last.result = "ward"
		return
	# Pull once, horizontally, with normal control immunity and the
	# shared lockout. A dodge or jump through the blades is safe.
	var speed := minf(distance / float(lab.cfg.echo_s), float(lab.cfg.dv_mps) * strength * share)
	var dv := offset.normalized() * speed
	if _allowed() and lab._move(foe, dv):
		last.dv = dv
		last.hits = 1
		last.result = "pull"
	else:
		last.result = "miss"


func _physics_process(dt: float) -> void:
	if not _live():
		_clear()
		return
	age += dt
	if shot != null:
		if not shot.in_flight() or shot.ward_hit or shot.has_meta(&"space_crossed") or age > float(cfg.life_s):
			_finish("ward" if shot.ward_hit else "blocked")
			return
		if stage == "strike":
			reach = maxf(0.0, (shot.pos - _centre()).dot(axis))
			if reach >= float(cfg.reach_m) - 0.001:
				reach = float(cfg.reach_m)
				_finish("miss")
				return
	elif stage == "windup" and age + 0.00001 >= wait:
		_activate()
	elif stage == "strike" and age >= float(cfg.spin_s):
		_finish(last.result)
	elif stage == "fade" and age >= float(cfg.fade_s):
		_clear()
		return
	_paint()


func _retire() -> void:
	if shot != null and (shot.in_flight() or shot.state == SolidPieces.LOOSE):
		shot.state = SolidPieces.GONE
		shot.fade = 0.0
	shot = null


func _finish(why: String) -> void:
	last.result = why
	if stage == "flight" or not _live():
		_clear()
		return
	if why == "punch":
		_sound("spell.air.impact", 1.30)
	_retire()
	stage = "fade"
	age = 0.0
	_paint()


func _clear() -> void:
	_retire()
	if is_instance_valid(fx):
		fx.queue_free()
	fx = null
	stage = ""
	set_physics_process(false)


func _sound(id: String, pitch: float) -> void:
	if is_instance_valid(duel.court.sound):
		var note := duel.court.sound.play(id, _centre(), "machine", -6.0)
		if is_instance_valid(note):
			note.set("pitch_scale", pitch)


func _scan() -> void:
	if glove or not is_instance_valid(fx):
		return
	var lengths := PackedFloat32Array()
	for i in 24:
		var a := anchor + U * 0.24
		var end := a + Vector3.RIGHT.rotated(U, TAU * i / 24.0) * float(cfg.radius_m)
		var ray := PhysicsRayQueryParameters3D.create(a,end,WALL)
		ray.hit_from_inside = true
		var wall := duel.court.get_world_3d().direct_space_state.intersect_ray(ray)
		lengths.append(float(cfg.radius_m) if wall.is_empty() else a.distance_to(wall.position))
	fx.limits = lengths


func _paint() -> void:
	if stage == "" or DisplayServer.get_name() == "headless":
		return
	if fx == null:
		fx = Look.new()
		duel.court.add_child(fx)
		fx.build(glove, is_instance_valid(duel.court.hud) and duel.court.hud.reduce_motion)
	if stage == "flight":
		fx.pose(stage, shot.pos, shot.vel.normalized(), age / float(cfg.life_s), 0.0)
		return
	var duration := float(cfg.fade_s) if stage == "fade" else wait
	if stage == "strike":
		duration = float(cfg.reach_m) / float(cfg.punch_mps) if glove else float(cfg.spin_s)
	fx.pose(stage, _centre() if glove else anchor, axis if glove else U, clampf(age / duration,0.0,1.0),
		reach if glove else float(cfg.radius_m), last.hits > 0)
