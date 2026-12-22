extends RefCounted
## A Levitation/Gravity pair owns ONE contact. In a Rune it replaces
## the outgoing push after the ordinary foot check, leg hits and CC claim.
## A Raise owns a telegraphed floor strike instead of stand-in TK cover.
## Neither form creates a second HitEvent, changes a transform or binds input.
const Rising := preload("res://scripts/spells/duel_raise.gd")
const Art := preload("res://scripts/duel/ordered_ground_art.gd")
const TURN := "carousel"
const PRESS := "counterweight"
const UP := Vector3.UP

var kind := ""
var lab
var caster: Fighter
var target: Fighter
var trap: RuneTrap
var rise: Rising
var cfg: Dictionary
var at := Vector3.ZERO
var axis := Vector3.FORWARD
var radius := 0.0
var strength := 0.0
var ready_f := 0
var spent := false
var first_dv := Vector3.ZERO
var turn_dv := Vector3.ZERO
var turn_t := 0.0
var spent_mps := 0.0
var spin := 0.0
var art: Art


static func pattern(a: String, b: String) -> String:
	if a == "levitation" and b == "gravity":
		return TURN
	if a == "gravity" and b == "levitation":
		return PRESS
	return ""


static func bind_cast(local, ev: CastEvent, effects: Array) -> void:
	var s := ev.spec
	var k := pattern(s.subject, s.payload)
	if k.is_empty() or s.form not in ["raise", "rune"] or s.backfire \
			or s.quality != RecognitionResult.Quality.CLEAN or s.polarity != RecognitionResult.Polarity.NORMAL \
			or s.power <= 0.0 or not is_finite(s.power) or effects.size() != 1 or not is_instance_valid(effects[0]):
		return
	var duel: DuelMatch = local.duel
	if not is_instance_valid(duel) or not duel.opts.get("school_lab", false) or duel.networked \
			or not local._active() or ev.slot != 0 or not is_instance_valid(ev.caster) or not local._live(ev.caster.f):
		return
	# Use the surviving gameplay object that actually owns this visual.
	# No scanning on idle frames, previews, crumbled gestures or misses.
	for node in duel.court.get_children():
		if node.is_queued_for_deletion():
			continue
		if s.form == "rune" and node is RuneTrap:
			if node.fx != effects[0] or node.caster != ev.caster.f or node.state != "wait" or node.ordered != null:
				continue
		elif s.form == "raise" and node is Rising:
			if node.fx != effects[0] or node.caster != ev.caster.f or node.spec != s or node.trial or node.ordered != null:
				continue
		else:
			continue
		node.ordered = new()
		node.ordered._arm(local, node, ev, k)
		return


func _arm(local, node: Node3D, ev: CastEvent, k: String) -> void:
	lab = local
	kind = k
	cfg = Tuning.value("lab.ordered_ground")
	caster = ev.caster.f
	at = node.global_position
	axis = ev.aim_dir.slide(UP).normalized()
	if axis.is_zero_approx():
		axis = Vector3.FORWARD
	strength = float(lab.cfg.dv_mps) * clampf(ev.spec.power, 0.0, 1.0)
	trap = node as RuneTrap
	if trap != null:
		radius = trap.R
	else:
		rise = node as Rising
		var fx := rise.fx
		var wait := float(cfg.turn_wait_s if kind == TURN else cfg.press_wait_s)
		ready_f = maxi(fx.rise_f, fx.fire_f + ceili(wait * fx.FPS))
		# The ordered relief, impact and foot test share one radius.
		fx.radius *= float(cfg.mark_k)
		radius = fx.radius
		fx.hold_end_f = maxi(ready_f, fx.top_f) + ceili(control_s() * fx.FPS)
		fx.end_done_f = fx.hold_end_f + int(RaiseData.dict("raise.frames").end)
	if DisplayServer.get_name() != "headless":
		var hud = lab.duel.court.hud
		art = Art.new()
		node.add_child(art)
		art.setup(kind == TURN, radius, axis, is_instance_valid(hud) and hud.reduce_motion)


func control_s() -> float:
	return float(cfg.turn_s)


func _active() -> bool:
	return is_instance_valid(lab) and is_instance_valid(lab.duel) and lab._active() and lab._live(caster)


func can_catch(f: Fighter) -> bool:
	if not _active() or f == caster or not lab._live(f) or f.state != "stand" or Knockback.guarded(f) \
			or Knockback.rune_ward_k(f) < 1.0 or lab.duel.clock < float(lab.ready_at.get(f.slot, -1.0)):
		return false
	var chest := f.torso.global_position
	var above := Vector3(chest.x, at.y + float(cfg.ceiling_m), chest.z)
	return lab._clear(at + UP * float(cfg.boundary_m), chest) and lab._clear(chest, above)


func _on_mark(f: Fighter) -> bool:
	var step := Tuning.f("rune.step_h_m")
	for foot: Vector3 in RuneTrap.feet_of(f):
		var delta := foot - at
		if absf(delta.y) <= step and delta.slide(UP).length_squared() <= radius * radius:
			return true
	return false


func tick_raise(dt: float) -> void:
	var fx := rise.fx
	# Keep the real dive, floor relief, lens and decay, but no false platform.
	if is_instance_valid(fx._col):
		fx._col.visible = false
	if fx.f < fx.strike_f:
		return
	if not spent and fx.f >= ready_f:
		spent = true # A sidestep is a miss. The tail cannot catch a late arrival.
		if _active():
			var other: Fighter = lab.duel.wizard(1).f
			if lab._live(other) and _on_mark(other) and can_catch(other) and RuneTrap.claim_control(other, control_s()):
				_start(other)
	_advance(dt)
	if art != null:
		var progress := float(fx.f - fx.strike_f) / maxf(1.0, ready_f - fx.strike_f)
		art.draw_beat(progress, float(fx.f - ready_f) / fx.FPS, control_s())


func catch_rune(f: Fighter) -> bool:
	if spent or not can_catch(f):
		return false
	spent = true
	_start(f)
	return not first_dv.is_zero_approx()


func tick_rune(dt: float) -> void:
	_advance(dt)
	if art == null:
		return
	match trap.state:
		"wait":
			art.show_wait(trap.age)
		"warn":
			art.draw_beat(trap.warn_t / Tuning.f("rune.warning_s"), -1.0, control_s())
		"after", "hold":
			art.draw_beat(1.0, trap.age - float(trap.record.burst_t), control_s())
		_:
			art.visible = false


func _start(f: Fighter) -> void:
	target = f
	lab.ready_at[f.slot] = lab.duel.clock + float(lab.cfg.cooldown_s)
	if kind == PRESS:
		_press(f)
		return
	# A fixed tangential launch, followed by a short gravity arc. The
	# velocity at release is its own exit tangent, with no second kick.
	var arm := (f.torso.global_position - at).slide(UP)
	if arm.length() < Tuning.f("rune.centre_m"):
		arm = axis
	var budget := strength * float(cfg.budget_k)
	var tangent := arm.normalized().cross(UP) * budget * float(cfg.tangent_k)
	var up := sqrt(maxf(0.0, budget * budget - tangent.length_squared()))
	up = minf(up, maxf(0.0, float(lab.cfg.lift_mps) - Knockback.com_velocity(f).y))
	first_dv = _give(f, tangent + UP * up)
	turn_dv = first_dv.slide(UP)
	if first_dv.y > 0.0:
		f.jump_t = maxf(f.jump_t, 2.0 * first_dv.y / f.gravity)
	if not turn_dv.is_zero_approx():
		f.reel(turn_dv, Tuning.f("knockback.reel_s"))


func _advance(dt: float) -> void:
	if not is_instance_valid(target) or kind != TURN or turn_dv.is_zero_approx() or dt <= 0.0:
		return
	var f := target
	if not _active() or not lab._live(f) or f.state != "stand" or Knockback.guarded(f) \
			or Knockback.rune_ward_k(f) < 1.0 or (f.torso.global_position - at).slide(UP).length() > radius * float(cfg.reach_k) \
			or not lab._clear(at + UP * float(cfg.boundary_m), f.torso.global_position):
		turn_dv = Vector3.ZERO
		return
	var until := minf(control_s(), turn_t + dt)
	var rate := -deg_to_rad(float(cfg.arc_deg)) / control_s()
	var before := turn_dv.rotated(UP, turn_t * rate)
	var after := turn_dv.rotated(UP, until * rate)
	_give(f, after - before)
	turn_t = until
	if turn_t >= control_s():
		turn_dv = Vector3.ZERO


func _give(f: Fighter, wish: Vector3) -> Vector3:
	var dv := Knockback._cap(f, wish.limit_length(maxf(0.0, strength - spent_mps)))
	spent_mps += dv.length()
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and not q.missing and not q.freeze:
			q.apply_central_impulse(dv * q.mass)
	return dv


func _press(f: Fighter) -> void:
	# Top-heavy counterweight. The two halves receive opposite momentum
	# around the true mass centre. Exclude missing or detached parts from
	# both the calculation and the push. No forced fall or head damage.
	first_dv = _give(f, Vector3.DOWN * strength * float(cfg.press_k))
	if first_dv.is_zero_approx():
		return
	var live: Array[VoxelPart] = []
	var mass := 0.0
	var moment := 0.0
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and not q.missing and not q.freeze:
			live.append(q)
			mass += q.mass
			moment += q.mass * q.global_position.y
	if mass <= 0.0:
		return
	var centre := moment / mass
	var lever := 0.0
	for q in live:
		lever = maxf(lever, absf(q.global_position.y - centre))
	if lever <= float(cfg.boundary_m):
		return
	var gain := first_dv.length() / (strength * float(cfg.press_k))
	var kick := minf(strength - spent_mps, strength * float(cfg.torque_k) * gain)
	var way := (axis - UP).normalized()
	var axle := UP.cross(axis)
	spin = TAU * float(cfg.spin_rps) * (kick / float(lab.cfg.dv_mps))
	for q in live:
		var dy := (q.global_position.y - centre) / lever
		q.apply_central_impulse(way * (dy * kick * q.mass))
		var dw := clampf(spin - q.angular_velocity.dot(axle), 0.0, spin)
		if dw > 0.0:
			Knockback._spin(q, axle * dw)
	spent_mps += kick
