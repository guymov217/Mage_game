extends Node
## One physical barb on one part. The cut is allowed to damage the part,
## but the blade's own damage never earns it a return trip on this cast.
const Art := preload("res://scripts/duel/pairs/hook_art.gd")
const UP := Vector3.UP
var cast: Node3D
var f: Fighter
var part: VoxelPart
var local: Vector3
var entry: Vector3
var time := 0.0
var held := false
var done := false
var may_tear := false
var pulled := false
var torn := false
var cfg: Dictionary
var duration: float
var speed: float


static func prepared(body: Fighter, limb: VoxelPart, at: Vector3) -> bool:
	if body is Creature or body.sever_rules.is_empty() or limb == body.torso or limb.parent_part == null:
		return false
	if limb.severed or limb.missing or limb.prosthetic != "" or limb.freeze:
		return false
	return body._stage_one(limb, limb.to_local(at).clamp(-limb.half_ext, limb.half_ext))


func _init(pair_owner: Node3D, victim: Fighter, limb: VoxelPart, at: Vector3, way: Vector3, qualified: bool) -> void:
	cast = pair_owner
	f = victim
	part = limb
	entry = way
	local = part.to_local(at).clamp(-part.half_ext, part.half_ext)
	cfg = cast.cfg
	duration = cast.by_size("haul_s")
	speed = minf(cast.by_size("haul_mps"), float(cast.home.room.limits().dv_mps))
	may_tear = qualified


func valid() -> bool:
	return is_instance_valid(f) and is_instance_valid(part) and not part.severed and not part.missing and cast.home.can_hit(f)


func point() -> Vector3:
	return part.to_global(local)


func claim() -> void:
	if not valid() or Knockback.guarded(f) or float(cast.home.room.yields(f)) <= 0.0:
		return
	held = RuneTrap.claim_control(f, float(cfg.catch_s) + duration)
	if held:
		# Lifeline and an Undertow coat release the hand through this
		# group. The physical barb remains in the original wound.
		add_to_group("pair_grips")
		cast.note("gripped", part)
		cast.cue("hand_close", point())


func release(reason := "") -> void:
	if done:
		return
	done = true
	if is_in_group("pair_grips"):
		remove_from_group("pair_grips")
	if held:
		cast.note("released")
		if reason in ["rescued","slipped"]:
			cast.note(reason)
	held = false
	may_tear = false


func shove(way: Vector3) -> void:
	var d := way.slide(UP).normalized()
	cast.pay_off(f, cast.flat_aim() if d.is_zero_approx() else d, float(cfg.recoil_mps),
		{"kind":"plaster", "colors":[Art.DARK, Art.RIM, Art.GOLD], "fill":0.12,
		"size":0.069, "climb_s":0.13, "burn_s":0.30, "linger_s":0.61}, "telekinesis")


func _still_clear() -> bool:
	if not is_instance_valid(cast.source) or not cast.source.alive or not is_instance_valid(cast.source.torso):
		return false
	var to: Vector3 = cast.source.torso.global_position
	return point().distance_to(to) <= float(cfg.lash_m) and cast.sees(point(), to) and not DuelDodge.passing(f)


func step(dt: float) -> bool:
	time += dt
	if torn:
		return is_instance_valid(part) and time < float(cfg.mark_s)
	if not valid():
		return false
	if held and (cast.retired or not _still_clear()):
		release()
		cast.note("slipped")
	if held and time >= float(cfg.catch_s):
		var dst: Vector3 = cast.source.torso.global_position
		var delta := (dst - f.torso.global_position).slide(UP)
		var way := delta.normalized()
		if not pulled:
			pulled = true
			# The only place the barb can detach anything. Recheck the
			# wound in case it was healed in the wind-up.
			if may_tear and prepared(f, part, point()) and not Knockback.guarded(f):
				_return_piece(dst)
				return true
			cast.note("reeled", part)
			shove(way)
		if time > float(cfg.catch_s) + duration or delta.length() < float(cfg.stop_m):
			release()
		elif cast.spec.form == "wall" and not f is Creature:
			f.slow(3.0 * dt, 0.0)
			cast.carry(f, Vector3.ZERO, float(cfg.pull_mps2), dt)
		elif not cast.carry(f, way * speed, float(cfg.pull_mps2), dt):
			release()
			cast.note("stopped")
		elif not f is Creature and not part.freeze:
			# The caught shoulder or boot leads the rest of the body by
			# a fraction. No velocity writes, joint changes or teleports.
			var room := maxf(0.0, speed - part.linear_velocity.dot(way))
			var j := part.mass * minf(room, dt * float(cfg.pull_mps2))
			part.apply_impulse(way * j, point() - part.global_position)
		if held and cast.spec.form == "rune" and not f is Creature:
			f.slow(3.0 * dt, 0.32)
	return held or time < float(cfg.mark_s) or cast.held >= 0.0


## Keep all remaining material at the joint, then use the fighter's
## ordinary detachment and ragdoll. The body itself stays behind.
func _return_piece(dst: Vector3) -> void:
	var remaining := PackedInt32Array()
	for i in part.alive.size():
		if part.alive[i]:
			remaining.append(i)
	var res := {"removed":[], "severed":[]}
	f.sever(part, res, remaining)
	torn = part.severed
	release()
	if not torn:
		return
	var flat := (dst - part.global_position).slide(UP)
	var range_m := maxf(0.0, flat.length() - 0.52)
	var seconds := clampf(range_m / float(cfg.arc_mps), 0.33, 1.20)
	var y := f.ground_level + 0.1 - part.global_position.y
	var launch := flat.normalized() * minf(float(cfg.arc_mps), range_m / seconds)
	launch.y = clampf(y / seconds + 0.5 * 9.8 * seconds, 0.0, 5.6)
	# A severed upper arm still carries the forearm. Give the attached
	# pieces the same change of speed so the joint is not left behind.
	var group := [part]
	var i := 0
	while i < group.size():
		var p: VoxelPart = group[i]
		i += 1
		if not is_instance_valid(p) or p.freeze or not p.severed:
			continue
		p.sleeping = false
		p.apply_central_impulse((launch - p.linear_velocity).limit_length(float(cfg.arc_mps) + 4.0) * p.mass)
		group.append_array(p.child_parts)
	cast.note("returned", part)
	cast.cue("hand_out", point())


func paint(out: Array) -> void:
	if not is_instance_valid(part):
		return
	var at := point()
	var way := entry
	if is_instance_valid(cast.ev.caster):
		var tip: Vector3 = cast.ev.caster.tip()
		if tip.distance_to(at) > 0.01:
			way = tip.direction_to(at)
		if held:
			Art.catch_at(out, tip, at, part.global_basis.y, smoothstep(0.0, float(cfg.catch_s), time), time)
	Art.blade(out, at - way * 0.19, way, 0.61, 0.52)
