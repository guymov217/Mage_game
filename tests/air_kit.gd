extends Node
## Throws and lifts for the body in the air (test_air_body, film_air): each is what a spell does to him and nothing else, impulses
## on all of him every step, with his feet let off as the spells let them off (jump_t). Not a suite.
const Kit := preload("res://tests/duel_c_kit.gd")
const AirBody := preload("res://scripts/fighter/air_body.gd")
const UP := Vector3.UP

var t
var m: DuelMatch
var who: Wizard
var f: Fighter
var trace: Array = []     ## every step of the last throw: {at, v, state, ground, up, arm, k}


func steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func open(o := {}) -> void:
	var opts := {"seed": 7, "foe": "dummy", "round_s": 600.0, "final_test_at_s": 590.0, "probe": true, "clear_lane": true}
	opts.merge(o, true)
	m = Kit.start(self, opts)
	await Kit.fight(self, m)
	for s in 2:
		m.inputs[s].human = false
	for b: Node in m.court.find_children("*", "", true, false):
		if b is Breakable and (str(b.name).begins_with("CourtBell") or b.has_meta(&"ord_lantern")):
			(b as Node3D).global_position.y -= 40.0     # (nothing small under his feet, or between him and the camera)
	who = m.wizard(1)
	f = who.f


func put(at: Vector3, yaw: float) -> void:
	f.teleport(at)
	who.face_yaw = yaw
	if m.inputs[1].cam != null:
		m.inputs[1].cam.yaw = yaw
	await steps(100)


func kick(dv: Vector3) -> void:
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing:
			p.apply_central_impulse(dv * p.mass)


func com() -> Vector3:
	return Knockback.com(f)


func note() -> void:
	trace.append({"at": f.torso.global_position, "com": com(), "v": f.torso.linear_velocity, "state": f.state, "ground": f.on_ground,
		"up": (PD.quat_of(f.torso) * UP).y, "arm": (f.arm.R.fore.global_position - f.torso.global_position), "k": f.air.k if f.air != null else 0.0,
		"kind": f.air.kind, "foot": minf(f.by_name.shinL.global_position.y, f.by_name.shinR.global_position.y)})


## One of the throws, for `n` steps from the push.
func throw(what: String, way: Vector3, n: int, each := Callable()) -> void:
	trace.clear()
	var y0 := com().y
	var top := y0 + 3.0
	var at_top := -1
	for i in n:
		match what:
			"push":      # a knockdown by the model: air's own great push
				if i == 0:
					Knockback.push_only(f, 340.0, way, f.torso.global_position, "air")
			"wall":      # the same, close before a wall
				if i == 0:
					Knockback.push_only(f, 420.0, way, f.torso.global_position, "air")
			"toss":      # thrown on his feet: up and along
				if i < 14:   # (held to it until his feet are off, so that both of a pair leave the floor alike)
					f.jump_t = maxf(f.jump_t, 0.5 - i / 120.0)
					kick(way - Knockback.com_velocity(f))
			"spring":    # the Springboard's: held to what still takes him three metres up, no weight for a moment, let go
				if at_top < 0:
					f.jump_t = maxf(f.jump_t, 0.1)
					var want := sqrt(2.0 * f.gravity * maxf(0.0, top - com().y))
					if want > 0.9:
						kick(UP * clampf(want - Knockback.com_velocity(f).y, 0.0, 0.75))
					else:
						at_top = i
				elif i - at_top < 24:
					kick(UP * clampf(-Knockback.com_velocity(f).y, -0.75, 0.75))
			"lift":      # a gentle one: a metre and a half a second, borne, let down
				var s := i / 120.0
				if s < 3.6 and not (s > 2.8 and f.on_ground):
					f.jump_t = maxf(f.jump_t, 0.03)
					var y := 1.4 * PD.smooth(0.0, 1.5, s) * (1.0 - PD.smooth(2.0, 3.1, s))
					kick(UP * (clampf((y0 + y - com().y) * 5.0, -1.5, 1.5) - Knockback.com_velocity(f).y) * 0.15 + UP * f.gravity / 120.0)
		await get_tree().physics_frame
		note()
		if each.is_valid():
			each.call(i)


## Where he came down: the first step on the floor after he left it.
func down_at() -> Dictionary:
	var off := 0
	for i in trace.size():
		if not trace[i].ground:
			off += 1
		elif off >= 25:     # (a hop as he is taken off the floor is not a landing)
			return {"i": i, "at": trace[i].at, "com": trace[i].com}
		else:
			off = 0
	return {}
