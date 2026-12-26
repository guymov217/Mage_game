extends Node
## The arm leads, the feet follow. Losing the grip before reaching the
## mouth cancels passage. An arm already guided by another spell stays so.
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const UP := Vector3.UP
var cast: Node3D
var f: Fighter
var p: VoxelPart
var w: Wizard
var side := ""
var done := false
var last := Vector3.INF
var elapsed := 0.0
var passes := 0
var pulled := false


func bind(owner_cast: Node3D, victim: Fighter, part: VoxelPart, wizard: Wizard) -> void:
	cast = owner_cast
	f = victim
	p = part
	w = wizard
	if w != null and cast.spec.form != "rune":
		side = w.wand_side()
	add_to_group("pair_grips")


func release(why := "") -> void:
	if done:
		return
	done = true
	if is_in_group("pair_grips"):
		remove_from_group("pair_grips")
	if is_instance_valid(w) and side != "" and w.hauled.get(side) == last:
		w.hauled.erase(side)
	if why != "" and is_instance_valid(cast):
		cast.note(why)


func _exit_tree() -> void:
	release()


func _valid() -> bool:
	if not is_instance_valid(f) or not f.alive or not cast.home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing:
		return false
	if f is Creature:
		return not (f as Creature).boss and not (f as Creature).reactor().guarded()
	if f.state != "stand" or f.holding != null or is_instance_valid(f.grabbed_by) or DuelDodge.passing(f):
		return false
	if side == "":
		return true
	return is_instance_valid(w) and w.wand_side() == side and CastBody.hand_there(w, side) and w.hauled.get(side, last) == last


func tug(g: Dictionary, dt: float) -> void:
	if done:
		return
	if not _valid() or not cast.sees(g.exit, p.global_position):
		release("slipped")
		return
	elapsed += dt
	var cfg: Dictionary = cast.cfg
	var delta := ((g.exit as Vector3) - f.torso.global_position).slide(UP)
	var way := delta.normalized()
	if elapsed > float(cfg.pull_s) or delta.length() > float(cfg.hand_m) + 0.72:
		release("slipped")
		return
	if side != "":
		last = p.global_position + way * 0.36
		w.hauled[side] = last
	if elapsed < float(cfg.palm_s):
		return
	if delta.length() <= float(cfg.pull_end_m):
		_cross()
		return
	if not pulled:
		pulled = true
		cast.note("pull", p)
	var speed := minf(float(cfg.pull_mps), float(cast.home.room.limits().dv_mps))
	if not cast.carry(f, way * speed, float(cfg.pull_mps2), dt):
		release("blocked")
		return
	if not f is Creature:
		f.slow(3.0 * dt, 0.22)
		var ahead := maxf(0.0, speed - p.linear_velocity.dot(way))
		p.apply_central_impulse(way * p.mass * minf(ahead, dt * float(cfg.pull_mps2)))


func _cross() -> void:
	var at: Vector3 = cast.ground(f.torso.global_position)
	var to: Vector3 = cast.arrival
	if passes >= int(cast.cfg.pass_limit) or not at.is_finite() or not to.is_finite() or not Path.clear(cast, f, at, to, 0.12):
		release("blocked")
		return
	passes += 1
	var centre := f.torso.global_position
	var offset := Vector3(to.x - centre.x, to.y - at.y + 0.09, to.z - centre.z)
	var forward: Vector3 = cast.forward
	var incoming := Knockback.com_velocity(f)
	var speed := minf(float(cast.cfg.pull_mps), incoming.slide(UP).length())
	var exit_v := forward * maxf(0.62, speed * float(cast.cfg.arrival_k))
	var dv := exit_v - incoming
	for body: RigidBody3D in Path.limbs(f):
		var v := body.linear_velocity
		var spin := body.angular_velocity
		body.global_position += offset
		body.linear_velocity = v + dv
		body.angular_velocity = spin
		body.snap_drawing()
	var seconds := float(cast.cfg.stumble_s) * float(cast.home.room.dazes(f))
	if not f is Creature:
		for foot in f.feet.values():
			if foot != null:
				for k in ["from", "anchor", "land"]:
					foot[k] += offset
		f.reel(exit_v, seconds, -0.23, UP.cross(forward) * 0.32, seconds, 0.21)
	else:
		(f as Creature).reactor().reel_t = seconds
	f.stagger = maxf(f.stagger, seconds)
	cast.note("passes", passes)
	cast.note("arrived", to)
	cast.cue("hand_open", to)
	cast.splash(to + UP * 0.75, forward, 19, 3.1, 0.078, cast.Art.WAKE, 0.65)
	cast.home.scar.mark(to, 0.58, "soil")
	release()
