extends RefCounted
## A PUSH THAT KEEPS ITS PROMISE. An ordinary pair moves nobody faster than combo.max_push and the room's dv_mps (3.6 m/s): a
## shove. A few pairs exist to carry a man over a table, up past the lamps or through the bookcase, and their design names the
## speed. They come here instead of raising a cap that every other pair shares. The ceiling of combo.true_push.max_mps holds
## for all of them, the body's own share (room.yields) still counts, and every part of him takes the same change of speed, so
## nothing is torn or folded by the push itself. Whether he may be moved at all (Ward, guard, grip, claim_control) is the
## pair's to ask first: this only moves him.
const UP := Vector3.UP


## The speed `mps` this body may be given, m/s: the design's own, under the one ceiling, by the body's share.
static func speed(c: Node, f: Fighter, mps: float) -> float:
	return minf(mps, Tuning.f("combo.true_push.max_mps")) * clampf(float(c.home.room.yields(f)), 0.0, 1.0)


## Every live part of him changes speed by `dv`, whatever it weighs.
static func kick(f: Fighter, dv: Vector3) -> void:
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
			p.apply_central_impulse(p.mass * dv)


## One step of a drive: his middle goes toward the velocity `want` by no more than `mps2`, `weight` of his fall taken off
## him (1: he hangs, 0: he falls as he falls); `flat`: only over the floor. Returns what was given.
static func drive(f: Fighter, want: Vector3, mps2: float, dt: float, weight := 0.0, flat := false) -> Vector3:
	var dv := want - Knockback.com_velocity(f)
	if flat:
		dv = dv.slide(UP)
	dv = dv.limit_length(mps2 * dt)
	kick(f, dv + UP * f.gravity * weight * dt)
	return dv


## He leaves the ground at `v`, for good: from here he is an ordinary thrown man (Knockback.flights). What he meets breaks, is
## credited to the caster and hurts him where he met it; he comes down, lies `down_s` and gets up as from any throw. False
## when nobody follows thrown men here. `up_by` >= 0: whatever he meets on the way, this many seconds from now he begins to rise
## (the whole of it is helplessness: a pair that held him before it let him go counts that in, and so does a crash).
static func launch(c: Node, f: Fighter, v: Vector3, down_s := -1.0, up_by := -1.0) -> bool:
	var k := Knockback.current
	if f is Creature or not is_instance_valid(k) or not f.alive or not is_instance_valid(f.torso) or f.torso.freeze:
		return false
	var top := speed(c, f, v.length())
	v = v.limit_length(top)
	if down_s < 0.0:
		down_s = float(Tuning.arr("knockback.down_s")[1])
	if up_by >= 0.0:
		down_s = minf(down_s, up_by)
	if f.state != "down":
		f.fall(down_s, true)
	else:
		f.down_timer = down_s if up_by >= 0.0 else maxf(f.down_timer, down_s)
	kick(f, v - Knockback.com_velocity(f))
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing:
			p.continuous_cd = true     # (no part of him goes through a wall; the flight's end gives it back)
	f.push_t = maxf(f.push_t, Tuning.f("knockback.push_hold_s"))
	k._note(f, {"P": Knockback.body_mass(f) * v.length(), "dv": v.length(), "tier": Knockback.FLY, "dir": v.normalized(), "at": f.torso.global_position,
		"blast": false, "tk": false, "school": c.spec.subject, "v": v, "pair": c.spec.subject + "+" + c.spec.payload}, true)
	var fl: Dictionary = k.flights[f.get_instance_id()]
	fl.thrower = c.source.slot if is_instance_valid(c.source) else -1
	fl.v = v
	fl.launch = v
	fl.approach = float(fl.age)
	if up_by >= 0.0:
		fl.held = maxf(0.0, float(Tuning.arr("party.lie_there")[1]) - up_by - float(fl.age))     # (PartyThrow.recover counts from the grip)
	return true


## What this throw broke or struck so far, oldest first (Knockback.hits since `from`). A thing that broke is gone by the next
## step: ask is_instance_valid(h.what) before you touch it, and h.broken for whether it gave way.
static func struck(f: Fighter, from: int) -> Array:
	var k := Knockback.current
	return k.hits.slice(from).filter(func(h): return is_same(h.f, f) and (h.has("prop") or h.what != null)) if is_instance_valid(k) else []


## Which way he looks over the floor, or ZERO for a body with no hand of its own here. A thrown man's say in where he goes.
static func look(c: Node, f: Fighter) -> Vector3:
	for hand: Variant in c.home.room.hands():
		if is_instance_valid(hand) and hand is Caster and is_instance_valid((hand as Caster).wizard) and (hand as Caster).wizard.f == f:
			var yaw: float = (hand as Caster).wizard.face_yaw
			return Vector3(sin(yaw), 0.0, cos(yaw))
	return Vector3.ZERO
