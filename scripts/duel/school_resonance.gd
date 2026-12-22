extends Node
## Local Sound/Time Bolts. Reserve the second glyph's share BEFORE
## launch. Wall returns, brittle surfaces and rings never mint momentum.
const Look := preload("res://scripts/duel/school_resonance_art.gd")
const U := Vector3.UP
const WALL := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
var lab
var duel: DuelMatch
var cfg: Dictionary
var source: Fighter
var foe: Fighter
var shot: SolidPieces.Piece
var fx: Look
var fired := {}
var last := {}
var stage := ""
var shell := false
var age := 0.0
var axis := Vector3.FORWARD
var origin := Vector3.ZERO
var wall := {}
var reach := 0.0
var reserve := 0.0
var strength := 0.0
var radius := 0.0
var fast := false
var slowed := false
var tried := false
var touched := false
var glass := {}
var limits := PackedFloat32Array()


static func matches(ev: CastEvent) -> bool:
	var s := ev.spec
	return s.subject in ["sound", "time"] and s.payload in ["sound", "time"] and s.subject != s.payload \
		and s.form == "bolt" and s.quality == RecognitionResult.Quality.CLEAN and s.polarity == RecognitionResult.Polarity.NORMAL \
		and s.copies == 1 and s.bounces == 0 and not s.homing and not s.backfire and s.power > 0.0 \
		and ev.result != null and not ev.result.echo and not Grammar.extras(s).get("echo", false)


func _ready() -> void:
	lab = get_parent()
	duel = lab.duel
	cfg = Tuning.value("lab.resonance")
	duel.court.solid.contacted.connect(_counter)
	set_physics_process(false)


func _live() -> bool:
	return lab._active() and is_instance_valid(source) and is_instance_valid(foe) and lab._live(source) and lab._live(foe)


func release(ev: CastEvent, plan: Dictionary, serial: int) -> void:
	if ev.has_meta(&"resonance"):
		return
	ev.set_meta(&"resonance", serial)
	_end()
	source = ev.caster.f
	foe = duel.wizard(1).f
	if not _live():
		return
	shell = ev.spec.subject == "time"
	strength = clampf(ev.spec.power, 0.0, 1.0)
	fired = {"cast":serial, "school":ev.spec.subject, "size":ev.spec.size_class, "charge":ev.spec.charge,
		"caster":source, "draw":false, "on_contact":_impact, "effects":plan.effects}
	var budget := float(plan.momentum)
	reserve = budget * (1.0 - float(lab.cfg.share))
	last = {"budget":budget, "lead":budget - reserve, "reply":0.0, "result":"", "fast":false, "slow":false}
	stage = "out"
	set_physics_process(true)
	_launch(ev.tip, ev.aim_dir, float(plan.speed), budget - reserve)


func _launch(at: Vector3, dir: Vector3, speed: float, amount: float) -> void:
	age = 0.0
	fired["from"] = at
	fired["to"] = at + dir
	fired["speed"] = speed
	fired["J"] = amount
	shot = SpellPhysics.bolt(fired)
	if shot == null:
		_end("lost")
		return
	if stage == "back":
		# The sweep follows the voxel box, which can project past the
		# nominal radius. Start outside the same wall even on an oblique hit.
		var normal: Vector3 = wall.normal
		var extent := SolidPieces.reach(shot, normal)
		var gap := (extent + 0.005) / maxf(normal.dot(dir), 0.01)
		var extra := maxf(0.0, gap - float(cfg.clear_m))
		if extra >= at.distance_to(origin):
			_end("close")
			return
		shot.pos += dir * extra
		shot.prev = shot.pos
		reach -= extra
	# SpellPhysics sets a material-dependent ceiling on each spawn.
	# Tighten each of the two sweeps independently to its paid share.
	duel.court.solid.set_cast_cap(fired.cast, amount)
	shot.set_meta(&"school_trial", true)
	lab.last_body = shot
	_paint()


func _impact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if p != shot or p.cast != fired.cast or not hit.first:
		return
	_retire()
	if not _live() or p.ward_hit or hit.get("curtain", false) or p.has_meta(&"space_crossed") \
			or (hit.body and (hit.fighter != foe or hit.part.severed)):
		_end("blocked")
		return
	if stage == "back":
		if hit.body and lab.contact._allowed(foe) and lab.contact.pending.is_empty():
			lab._move(foe, -axis * float(lab.cfg.dv_mps) * strength * (1.0 - float(lab.cfg.share)))
		_end("returned" if hit.body else "covered")
		return
	for id: String in fired.effects:
		lab.reacted.emit(id, hit.at, fired.effects[id])
	age = 0.0
	axis = (hit.dir as Vector3).slide(U).normalized()
	if shell:
		var footing: Vector3 = hit.at
		if hit.body:
			footing.y = foe.ground_level
		else:
			# Courtyard paving is Breakable, so the generic floor flag
			# excludes it. Verify an upward surface under this contact.
			var step := Tuning.f("rune.step_h_m")
			var ground := _ray(footing + U * step, footing - U * step)
			if hit.normal.y < 0.70 or ground.is_empty() or ground.normal.y < 0.90 \
					or absf(ground.position.y) > step or ground.collider != hit.collider:
				_end("surface")
				return
			footing = ground.position
		origin = footing + U * float(cfg.waist_m)
		if not lab._clear(origin, footing + U * 0.04):
			_end("covered")
			return
		stage = "shell"
		radius = 0.0
		tried = false
		fast = false
		touched = hit.body
		_scan()
		_cue("cast.release", origin, 0.61)
	elif hit.body and not axis.is_zero_approx():
		origin = foe.torso.global_position
		wall = _reflector()
		if wall.is_empty():
			_end("open")
			return
		stage = "wall"
		_cue("cast.spark", wall.position, 0.76)
	else:
		_end("open")
		return
	_paint()


func _ray(a: Vector3, b: Vector3, mask := WALL) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(a, b, mask)
	ray.hit_from_inside = true
	return duel.court.get_world_3d().direct_space_state.intersect_ray(ray)


func _reflector() -> Dictionary:
	var h := _ray(origin, origin + axis * float(cfg.far_m))
	if h.is_empty() or origin.distance_to(h.position) < float(cfg.near_m) \
			or (h.normal as Vector3).dot(axis) > -float(cfg.normal_k):
		return {}
	return h


func _return() -> void:
	var now := _reflector()
	if now.is_empty() or now.rid != wall.rid or now.position.distance_to(wall.position) > float(cfg.clear_m):
		_end("changed")
		return
	# The return follows the original lane. Neither the second shot
	# nor the visible tuning fork tracks a dodging wizard.
	var start: Vector3 = wall.position - axis * float(cfg.clear_m)
	var finish := origin - axis * float(cfg.overrun_m)
	var here := source.torso.global_position
	if Geometry3D.get_closest_point_to_segment(here, start, finish).distance_to(here) < float(cfg.near_m):
		_end("close")
		return
	reach = start.distance_to(finish)
	stage = "back"
	last.reply = reserve
	_cue("spell.placeholder.impact", start, 1.33)
	_launch(start, -axis, float(cfg.back_mps), reserve)
	reserve = 0.0


func _physics_process(dt: float) -> void:
	if not _live():
		_end("lost")
		return
	age += dt
	match stage:
		"out", "back":
			if shot == null or not shot.in_flight() or shot.ward_hit or age > float(cfg.cast_s):
				_end("lost")
				return
			if stage == "back" and age * float(cfg.back_mps) >= reach:
				_end("miss")
				return
		"wall":
			if age >= float(cfg.delay_s):
				_return()
		"shell":
			_wave(dt)
	_paint()


# Cache visible shell sectors and the first reachable brittle surface.
# Cover and the target are tested again when the front reaches them.
func _scan() -> void:
	glass = {}
	limits = PackedFloat32Array()
	var depth := float(cfg.outer_m)
	for i in Look.N:
		var dir := Vector3.RIGHT.rotated(U, float(i) * TAU / Look.N)
		var h := _ray(origin, origin + dir * float(cfg.outer_m))
		limits.append(float(cfg.outer_m) if h.is_empty() else origin.distance_to(h.position))
		if not h.is_empty() and limits[-1] < depth:
			var b := SolidPieces.breakable_of(h.collider)
			if b != null and not b.broken and b.kind in ["ice", "glass"]:
				depth = limits[-1]
				glass = {"b":b, "point":h.position, "direction":dir, "distance":depth}


func _wave(dt: float) -> void:
	var previous := radius
	var rim := float(cfg.dome_m)
	if not fast and (age >= float(cfg.stretch_s) or last.fast):
		fast = true
		last.fast = true
		_restore()
		_cue("spell.placeholder.impact", origin, 1.20)
	if fast:
		radius = minf(float(cfg.outer_m), radius + float(cfg.fast_mps) * dt)
	else:
		radius = rim * age / float(cfg.stretch_s)
	var chest := foe.torso.global_position
	var dist := (chest - origin).slide(U).length()
	var exposed: bool = foe.state == "stand" and not duel.wizard(1).airborne() and chest.y >= origin.y \
		and not DuelDodge.passing(foe) and lab._clear(origin, chest)
	if not fast and exposed and dist < rim:
		if not tried and lab.contact._allowed(foe) and lab.contact.pending.is_empty():
			tried = true
			if duel.clock >= float(lab.ready_at.get(foe.slot, -1.0)) and not DuelWard.held(duel.wizard(1)) \
					and RuneTrap.claim_control(foe, float(cfg.stretch_s) - age):
				slowed = true
				last.slow = true
				foe.mods.speed *= float(cfg.pace_k)
				lab.ready_at[foe.slot] = duel.clock + float(lab.cfg.cooldown_s)
	else:
		_restore()
	if not touched and exposed and absf(dist - radius) <= float(cfg.near_m):
		_touch(previous, chest)
	if not glass.is_empty() and radius >= float(glass.distance):
		if reserve >= Breakable.J_MIN and is_instance_valid(glass.b) and not glass.b.broken:
			var h := _ray(origin, glass.point + glass.direction * float(cfg.clear_m))
			if not h.is_empty() and SolidPieces.breakable_of(h.collider) == glass.b:
				glass.b.struck(h.position, reserve, glass.direction)
				last.reply = reserve
				reserve = 0.0
		glass.clear()
	if radius >= float(cfg.outer_m):
		_end("clear")


# Require real contact between this frame's thin waist-high strip and
# the defender's body. A late arrival inside the ring is safe.
func _touch(previous: float, chest: Vector3) -> void:
	if reserve <= 0.0:
		return
	var dir := (chest - origin).slide(U).normalized()
	if dir.is_zero_approx():
		return
	var hit := _ray(origin + dir * previous, origin + dir * radius, VoxelPart.LAYER_BODY)
	if hit.is_empty() or not hit.collider is VoxelPart:
		return
	var part := hit.collider as VoxelPart
	if part.fighter != foe or part.severed or part.missing or not lab._clear(origin, hit.position):
		return
	touched = true
	var portion := reserve
	reserve = 0.0
	last.reply = portion
	if DuelWard.area_take(foe, origin, 1.0 - float(lab.cfg.share), fired.charge, "sound"):
		last["ward"] = true
		_restore()
		return
	var h := HitEvent.new()
	h.school = "sound"
	h.spell_name = "bolt"
	h.kind = "blunt"
	h.caster_id = source.slot
	h.point = hit.position
	h.velocity = dir * float(cfg.fast_mps)
	h.normal = -dir
	h.mass_kg = portion / float(cfg.fast_mps)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"no_auto_ignite", true)
	duel.court.hits.push(h, foe, part, portion, h.point, fired.cast, dir)
	last["radius"] = radius


func _counter(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if stage not in ["wall", "shell"] or p.school not in ["air", "chaos"] or not hit.first or p.ward_hit or not _live():
		return
	var spot: Vector3 = origin if shell else wall.position
	var at: Vector3 = hit.at + hit.normal * 0.05
	if spot.distance_to(at) > (float(cfg.dome_m) if shell else float(cfg.near_m)) or not lab._clear(at, spot.move_toward(at, 0.07)):
		return
	if shell and p.school == "chaos":
		last.fast = true
	else:
		_end("dispelled")


func _cue(id: String, at: Vector3, pitch: float) -> void:
	if not is_instance_valid(duel.court.sound):
		return
	var note := duel.court.sound.play(id, at, "resonance", -5.5)
	if is_instance_valid(note):
		note.set("pitch_scale", pitch)


func _paint() -> void:
	if stage.is_empty() or DisplayServer.get_name() == "headless":
		return
	if fx == null:
		fx = Look.new()
		duel.court.add_child(fx)
	if shot != null:
		fx.packet(shot.pos, shot.vel.normalized(), age, shell, stage == "back")
	elif stage == "wall":
		fx.fork(wall.position - axis * 0.06, -axis, age / float(cfg.delay_s))
	elif stage == "shell":
		fx.bubble(origin, radius, age, fast, limits, cfg)


func _retire() -> void:
	if shot != null and shot.in_flight():
		shot.state = SolidPieces.GONE
		shot.fade = 0.0
	shot = null


func _restore() -> void:
	if slowed and is_instance_valid(foe):
		foe.mods.speed /= float(cfg.pace_k)
	slowed = false


func _end(why := "") -> void:
	if not last.is_empty():
		last.result = why
	_retire()
	_restore()
	if is_instance_valid(fx):
		fx.queue_free()
	fx = null
	stage = ""
	set_physics_process(false)


func _exit_tree() -> void:
	_restore()
