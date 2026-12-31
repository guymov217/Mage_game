extends RefCounted
## Shared by test_grip_part, the grip measurements and the films: an aimed telekinetic bolt at one named part of the man
## in seat 1, in a social room, and what became of him.
const Kit := preload("res://tests/duel_c_kit.gd")
const Rules := preload("res://scripts/duel/party_rules.gd")
const OPTS := {"mode": "net", "party": true, "dedicated": true, "probe": true, "clear_lane": true, "round_s": 60.0, "final_test_at_s": 59.0}
## Clear of the fountain and of the furniture, a wall 8 m behind him.
const ME := Vector3(-2.6, 0, -4.75)
const HIM := Vector3(1.4, 0, -4.75)
## From the first move to rise to his feet: a whole assisted rise is 0.8 s; never caught half risen (PartyRise).
const UP_S := 1.8
const PARTS := ["head", "torso", "forearmL", "forearmR", "shinL", "shinR"]


static func gag(id: String, on: bool) -> void:
	Tuning.value("party.fun")[id] = on


static func open(holder: Node, o := {}) -> DuelMatch:
	Tuning.entry("party.first_s").value = 80.0   # (none of the room's own events while we look)
	var m := Kit.start(holder, OPTS.merged(o, true))
	await Kit.fight(holder, m)
	await Kit.steps(holder, 54)
	return m


## Where on that part the bolt is meant to go: the wrist, the boot, else its middle.
static func spot(p: VoxelPart) -> Vector3:
	var n := String(p.part_name)
	return p.global_transform * Vector3(0.0, -p.half_ext.y * 0.7, 0.0) if n.begins_with("shin") or n.begins_with("forearm") else p.global_position


## Where a bolt is sent at it: the same, no lower than a big one clears the floor on its way.
static func aim(p: VoxelPart) -> Vector3:
	var at := spot(p)
	at.y = maxf(at.y, p.fighter.ground_level + 0.27)
	return at


## The part in the middle of a bolt's way from `from` to `at` (null: something else stands before him there).
static func first(f: Fighter, from: Vector3, at: Vector3) -> VoxelPart:
	var q := PhysicsRayQueryParameters3D.create(from, at, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
	if not f.torso.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return null
	return Knockback.aimed_part(f, [from, at - from], null)


## The way out from `at` nearest to `back` with that part in the middle: his wand arm is before him.
static func clear(p: VoxelPart, at: Vector3, back: Vector3) -> Vector3:
	for turn: float in [0.0, 0.2, -0.2, 0.4, -0.4, 0.7, -0.7, 1.0, -1.0, 1.3, -1.3, 1.7, -1.7, 2.2, -2.2, 2.7, -2.7, 3.1]:
		var way := back.rotated(Vector3.UP, turn).normalized()
		way = Vector3(way.x, maxf(way.y, 0.05), way.z).normalized()
		var side := way.cross(Vector3.UP).normalized() * 0.05
		if [Vector3.ZERO, side, -side].all(func(o: Vector3) -> bool: return first(p.fighter, at + o + way * 1.6, at + o) == p):
			return way
	return Vector3.ZERO


static func joints(f: Fighter) -> int:
	return f.parts.filter(func(p: VoxelPart) -> bool: return is_instance_valid(p) and not p.severed and not p.missing).size()


## Seat 0 at `me`, seat 1 at `him`, both looking at each other; then the bolt at `part` and the whole flight.
## Seat 0 looks along `throw_yaw` (radians from the line between them) from the grip on.
static func toss(holder: Node, m: DuelMatch, part: String, me: Vector3, him: Vector3, turn := 0.0, watch := Callable()) -> Dictionary:
	var f := m.wizard(1).f
	m.wizard(0).f.teleport(me, true)
	f.teleport(him, true)
	var way := (him - me).normalized()
	var yaw := atan2(way.x, way.z)
	m.cams[0].yaw = yaw
	m.cams[0].pitch = 0.0
	var p: VoxelPart = f.by_name[part]
	var at := Vector3.ZERO
	var out_way := Vector3.ZERO
	for about: float in [0.0, 1.2, -1.2, 2.4]:   # (one leg stands before the other: he turns until that part shows)
		m.cams[1].yaw = yaw + PI + about
		await Kit.steps(holder, 45)
		at = aim(p)
		out_way = clear(p, at, (m.wizard(0).f.hand_world("R") - at).normalized())
		if out_way != Vector3.ZERO:
			break
	var from := at + out_way * 1.6
	SpellPhysics.bolt({"school": "telekinesis", "caster": m.wizard(0).f, "from": from, "to": at, "size": 2, "charge": 2.5, "J": 110.4, "speed": 18.0, "cast": 800007})
	var out := {"part": part, "struck": "", "hold": -1, "stand": -1, "slam": false, "max_up": -INF, "parts": joints(f), "peak_w": 0.0, "snap": false}
	var knock: Knockback = m.court.knock
	var t0 := -1
	for i in 900:
		await Kit.steps(holder, 1)
		if t0 < 0:
			if knock.grips.is_empty():
				continue
			t0 = i
			out.struck = _name(knock.grips[0].get("part"))
			out.thrower = knock.grips[0].get("thrower", -1)
			m.cams[0].yaw = yaw + turn
		if watch.is_valid():
			watch.call(f, i - t0, knock)
		if int(out.hold) < 0:
			if knock.grips.is_empty():
				out.hold = i - t0
				out.v = Knockback.com_velocity(f)
				out.pose = pose(f)
			continue
		if not out.has("down") and f.torso.global_position.y - f.ground_level < 0.45 * f.S:
			out.down = i - t0 - int(out.hold)
		if not out.has("rise") and f.state == "rising":
			out.rise = i - t0
		if knock.flights.has(f.get_instance_id()) and knock.flights[f.get_instance_id()].has("slammed"):
			out.slam = true
		if f.state == "stand" or not f.alive:
			out.stand = i - t0
			break
	out.lost = int(out.parts) - joints(f)
	out.alive = f.alive
	return out


static func _name(p: Variant) -> String:
	return String((p as VoxelPart).part_name) if is_instance_valid(p) else ""


## Heights over the floor of his parts, and how his trunk lies (1 upright, 0 flat, -1 head down).
static func pose(f: Fighter) -> Dictionary:
	var out := {"up": snappedf(f.torso.global_transform.basis.y.normalized().y, 0.01)}
	for n: String in ["head", "torso", "forearmL", "forearmR", "shinL", "shinR"]:
		var p: VoxelPart = f.by_name[n]
		if is_instance_valid(p):
			out[n] = snappedf(spot(p).y - f.ground_level, 0.01)
	return out


## One seeded throw and what his hat does: when he has come down and when the hat lies still (s from the release), how often it
## turned back on its way (its swing), how wide, where it lay.
static func hat_fall(holder: Node, sd: int, o := {}) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var m := await open(holder, {"seed": sd}.merged(o))
	var w := m.wizard(1)
	var hat := w.hat
	var me := ME + Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.6, 0.6))
	var him := HIM + Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-0.6, 0.6))
	var out := {"flown": -1, "body": -1, "hat": -1, "top": 0.0, "turns": 0, "path": []}
	var knock: Knockback = m.court.knock
	var state := {"rel": -1, "still": 0, "hat_still": 0, "way": Vector2.ZERO, "last": Vector3.ZERO, "n": 0}
	var look := func(f: Fighter, i: int) -> void:
		if int(state.rel) < 0:
			if not knock.grips.is_empty():
				return
			state.rel = i
		var t := i - int(state.rel)
		if OS.get_environment("RISE") == "1" and t % 60 == 0:
			print("      %d %s at %v up %.2f rise %.2f tilt %.2f feet %s can %s pushed %.2f" % [t, f.state, f.torso.global_position, f.torso.global_basis.y.y, f.rise_t, f.tilt_t, f.on_ground, f.can_stand(), f.push_t])
		if absf(f.torso.linear_velocity.y) < 0.8 and f.torso.global_position.y - f.ground_level < 0.5 * f.S:
			state.still = int(state.still) + 1
			if int(state.still) == 3 and int(out.body) < 0:
				out.body = t - 2   # (he has come down)
		else:
			state.still = 0
		if not hat.flown or hat.body_ == null:
			return
		if int(out.flown) < 0:
			out.flown = t
			out.from = hat.body_.global_position
		var p := hat.body_.global_transform * hat._middle
		out.top = maxf(float(out.top), p.y)
		if t % 6 == 0:
			out.path.append([t, snapped(p, Vector3.ONE * 0.01), snappedf(hat.body_.global_basis.y.y, 0.01)])
			var step := Vector2(p.x - state.last.x, p.z - state.last.z)
			if step.length() > 0.012 and state.last != Vector3.ZERO and int(out.hat) < 0:
				if state.way == Vector2.ZERO:
					state.way = step
				elif step.dot(state.way) < 0.0:
					out.turns += 1
					state.way = step
			state.last = p
		if hat.body_.linear_velocity.length() < 0.25:
			state.hat_still = int(state.hat_still) + 1
			if int(state.hat_still) == 12 and int(out.hat) < 0:
				out.hat = t - 11
				out.at = p
		else:
			state.hat_still = 0
	m.casters[0].pool.mana = 0.0
	var r := await toss(holder, m, "torso", me, him, rng.randf_range(-1.2, 1.2), func(f: Fighter, i: int, _k: Knockback) -> void: look.call(f, i))
	for i in 360:
		if int(out.hat) >= 0 or not hat.flown:
			break
		await Kit.steps(holder, 1)
		look.call(w.f, int(r.stand) + 1 + i)
	out.getting_up = (int(r.stand) - int(r.rise)) / 120.0 if int(r.stand) > 0 and r.has("rise") else -1.0
	out.stand = int(r.stand) - int(r.hold)
	if int(out.body) < 0:
		out.body = out.stand   # (up again before he ever lay still)
	var end := hat.body_.global_transform if hat.flown else Transform3D.IDENTITY
	out.row = "flown %d body %.2f hat %.2f last=%s top %.2f turns %d drift %.2f up %.2f stand %.2f slam %s alive %s %s getting up %.2f" % [out.flown, int(out.body) / 120.0, int(out.hat) / 120.0,
		int(out.hat) > int(out.body), out.top, out.turns, (out.at - out.from).length() if out.has("at") else -1.0, end.basis.y.y, out.stand / 120.0, r.slam, r.alive, w.f.state, out.getting_up]
	if int(r.stand) < 0:   # (never up again in seven seconds: why)
		out.row += "\n      LEFT LYING: can stand %s, blood %.0f, concussion %.2f, a leg off %s, limp %s, timer %.1f, at %v up %.2f, followed %s, flight %s, legs %s" % [w.f.can_stand(), w.f.blood, w.f.concussion, w.f.leg_off(), w.f.limp, w.f.down_timer, w.f.torso.global_position, w.f.torso.global_basis.y.y,
			knock.risers.has(w.f.get_instance_id()), knock.flights.get(w.f.get_instance_id(), {}).keys(), ["thighL", "shinL", "thighR", "shinR"].map(func(n): return snappedf(w.f.by_name[n].function(), 0.01) if is_instance_valid(w.f.by_name[n]) and not w.f.by_name[n].severed else -1.0)]
	out.end = end
	await Kit.close(holder, m)
	return out
