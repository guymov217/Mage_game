extends RefCounted
## One flight attached to a paid School Lab Raise. The crane falls onto
## a fixed diamond. The gull sweeps a strip, with no later hit behind it.
const Art := preload("res://scripts/duel/paper_bird_art.gd")
const U := Vector3.UP
const CRUISE := 3.15
const DIVE := 1.74
const SKIM := 0.82

var crane := false
var at := Vector3.ZERO
var axis := Vector3.FORWARD
var span := 0.0
var width := 0.0
var budget := 0.0
var end_f := 0
var fade_f := 0
var previous := 0.0
var blocked := false
var applied := Vector3.ZERO
var loose: Array[RigidBody3D] = []
var exclusions: Array[RID] = []
var lifted_hat := false
var art: Art
var shown_f := -1


static func accepts(a: String, b: String, power: float) -> bool:
	return is_finite(power) and power > 0.0 and ((a == "beasts" and b == "air") or (a == "air" and b == "beasts"))


func arm(field) -> void:
	crane = field.a == "beasts"
	axis = field.axis
	at = field.rise.global_position
	var fx: RaiseFx = field.rise.fx
	var unit := clampf(fx.radius, float(field.cfg.field_min_m), float(field.cfg.field_max_m))
	span = unit * (1.7 if crane else 3.0)
	width = span if crane else unit * 0.83
	budget = float(field.lab.cfg.dv_mps) * minf(1.0, field.rise.spec.power)
	# Time the warning from the visible mark, even on a long cast.
	field.ready_f = fx.strike_f + ceili(float(field.cfg.field_warn_s) * fx.FPS)
	fade_f = ceili(float(field.cfg.field_fade_s) * fx.FPS)
	end_f = field.ready_f + (0 if crane else fade_f)
	fx.hold_end_f = maxi(end_f + fade_f, fx.top_f)
	fx.end_done_f = fx.hold_end_f + int(RaiseData.dict("raise.frames").end)
	if not crane:
		# Only loose hats that already exist at release. Never detach gear.
		for w: Wizard in field.lab.duel.court.wizards:
			if is_instance_valid(w.hat) and w.hat.flown and is_instance_valid(w.hat.body_):
				loose.append(w.hat.body_)
				exclusions.append(w.hat.body_.get_rid())
	if DisplayServer.get_name() != "headless":
		var hud = field.lab.duel.court.hud
		art = Art.new()
		field.rise.add_child(art)
		art.setup(crane, axis, span, width, is_instance_valid(hud) and hud.reduce_motion)


func inside(delta: Vector3, start: float, finish: float) -> bool:
	var side := absf(delta.dot(axis.cross(U)))
	var depth := delta.dot(axis)
	if crane:
		return side + absf(depth) <= span
	return side <= width and depth >= start and depth <= finish


func tick(field) -> void:
	var fx: RaiseFx = field.rise.fx
	if blocked:
		return
	if not is_instance_valid(field.lab) or not is_instance_valid(field.lab.duel) \
			or not field.lab._active() or not field.lab._live(field.rise.caster):
		_stop(field)
		return
	var warn := clampf(float(fx.f - fx.strike_f) / float(field.ready_f - fx.strike_f), 0.0, 1.0)
	var pass_t := clampf(float(fx.f - field.ready_f) / float(fade_f), 0.0, 1.0)
	var exit_t := clampf(float(fx.f - end_f) / float(fade_f), 0.0, 1.0)
	var start := lerpf(-span, span, previous)
	var finish := lerpf(-span, span, pass_t)
	var pos := U * lerpf(CRUISE, DIVE, warn * warn * warn) if crane else axis * finish + U * SKIM
	if previous < 1.0 and (not crane or not field.spent):
		# A roof intercepts the stoop. A cross-wall breaks the gust at
		# the leading edge rather than letting it reappear behind cover.
		var from := at + (U * CRUISE if crane else axis * start + U * SKIM)
		if not _clear(field, from, at + pos) or (not crane and not _clear(field, at + pos, at + axis * finish + U * float(field.cfg.trace_m))):
			_stop(field)
			return
		if fx.f >= field.ready_f:
			if not crane and not lifted_hat:
				_snatch(field, start, finish, at + pos)
			if not field.spent:
				_contact(field, start, finish, at + pos)
			if fx.f >= end_f:
				field.spent = true
			previous = pass_t
	if is_instance_valid(art) and shown_f != fx.f:
		shown_f = fx.f
		art.pose(pos, warn, pass_t, exit_t)


# A detached hat uses the same physics layer as the walls. Exclude only
# those eligible hats from the wind rays or the first brim blocks its gust.
func _clear(field, a: Vector3, b: Vector3) -> bool:
	if exclusions.is_empty() or a.is_equal_approx(b):
		return field.lab._clear(a, b)
	var ray := PhysicsRayQueryParameters3D.create(a, b, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE, exclusions)
	ray.hit_from_inside = true
	return field.rise.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _stop(field) -> void:
	blocked = true
	field.spent = true
	if is_instance_valid(art):
		art.visible = false


func _contact(field, start: float, finish: float, point: Vector3) -> void:
	var lab = field.lab
	var w: Wizard = lab.duel.wizard(1)
	var f := w.f
	if not field._live(f):
		return
	for foot: Vector3 in RuneTrap.feet_of(f):
		if absf(foot.y - at.y) > Tuning.f("rune.step_h_m") or not inside(foot - at, start, finish):
			continue
		# Ward/dash on the first intersected foot consumes the pass.
		# A second foot has no second chance to hit after the guard falls.
		field.spent = true
		var pane := DuelWard.of(w)
		if not lab.contact._allowed(f) or (is_instance_valid(pane) and pane.up) \
				or lab.duel.clock < float(lab.ready_at.get(f.slot, -1.0)) or not lab.contact.pending.is_empty():
			return
		var chest := f.torso.global_position
		if not _clear(field, point, chest) or (crane and not _clear(field, chest, Vector3(chest.x, at.y + CRUISE, chest.z))):
			return
		if not RuneTrap.claim_control(f, float(lab.cfg.echo_s)):
			return
		lab.ready_at[f.slot] = lab.duel.clock + float(lab.cfg.cooldown_s)
		var direction := (axis - U * 0.92) if crane else (axis * 0.57 + U)
		applied = lab.contact._apply(f, field.a, direction.normalized() * budget)
		return


func _snatch(field, start: float, finish: float, point: Vector3) -> void:
	for hat in loose:
		if not is_instance_valid(hat) or hat.freeze or hat.is_queued_for_deletion() or not hat.is_inside_tree():
			continue
		# The rigid origin is the old head pivot and can rest below the tile.
		var shape := hat.get_child(0) as CollisionShape3D
		if not is_instance_valid(shape):
			continue
		var delta := shape.global_position - at
		if absf(delta.y) > SKIM or not inside(delta, start, finish) or not _clear(field, point, shape.global_position):
			continue
		# One ballistic skip with existing collision and gravity. A hat
		# already travelling at speed cannot gain a second launch.
		if hat.linear_velocity.length() < budget:
			var wish := (axis + U * 1.35).normalized() * budget
			hat.apply_central_impulse((wish - hat.linear_velocity).limit_length(budget) * hat.mass)
			lifted_hat = true
			return
