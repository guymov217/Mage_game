extends RefCounted
## A wizard whose feet have left the ground against his will knows it (Guy, 31 Dec, on Freefall: "he is just teleported from top to
## bottom"). One piece for every push, lift, pull and throw: no spell asks for it, Fighter.control finds it out by itself from the
## body (off the floor, moving, and not by his own jump or dash) and asks here how he holds himself: arms, legs, trunk, head; then
## how he comes down. Going up, at the top, coming down, borne gently and just before the floor each look different; the longer and
## the faster, the wilder.
## It only turns his joints (motors inside the body) and, on his feet, the lean his balance holds. It gives no push along any axis, so
## where he flies, how fast, the wound of a landing (Fighter._land_hard, Knockback._land), the time without control, the Ward, the
## dash and his casting stay as they were: whatever he does himself (a stroke begun, a step, a dash, a Ward) ends it, that limb or all
## of him, within answer_s.
## Physics on the host (a guest gets the parts: DuelPose); draw() is the picture alone, on both: robe, dust, the mark on the floor.
## Not for creatures, the dead, the petrified, one held by a limb (party.held_part) or a boxed-up body; and never for telekinesis:
## whom it holds or has thrown hangs loose, as it leaves him (air and telekinesis never look alike).
## Numbers: data/tuning.json "air.body". Variety is a hash of his seat and how many times he has flown: the same everywhere.

const UP := Vector3.UP
const X := Vector3(1, 0, 0)
const LAND := ["", "give", "crouch", "seat", "hands", "roll"]

static var on := true            ## (tests, films: the body as it was)

## > 0 (seconds, held up step by step): a spell has him falling with no floor under him, through a hole and out over it again. All of it
## is one flight, wild from the first moment, and he reaches for no landing until this has run out.
var through := 0.0

var f: Fighter
var w: Wizard
var c: Dictionary

var k := 0.0                     ## how much of him is in the air pose, 0..1
var calm := 0.0                  ## 1: borne gently (a balloon, a slow lift), 0: thrown
var wild := 0.0
var t := 0.0                     ## how long this flight has lasted
var own := false                 ## his own jump: he knows what he is doing
var flights := 0                 ## (tests)
var kind := ""                   ## how he comes down, "" until he is near the floor
var land_t := -1.0               ## since he touched down, < 0: not landing
var land_v := 0.0
var landings: Array = []         ## (tests) [{kind, v, h}]

var _vy := 0.0
var _acc := 0.0
var _fell := 0.0                 # the fastest he came down in this fall
var _hv := Vector3.ZERO          # his way across the ground
var _ttg := INF                  # to the floor, s
var _ph := 0.0
var _up := 0.0
var _down := 0.0
var _top := 0.0
var _seed := 0
var _r := PackedFloat32Array()   # this flight's own choices, 0..1
var _lean := Vector3.ZERO        # the tilt his trunk is held at (axis x rad, world)
var _goal := Vector3.ZERO
var _twist := 0.0
var _arm := {"L": 0.0, "R": 0.0} # each arm's own share (an arm he uses is his)
var _sink := 0.0
var _hold := 0.0
var _back := 0.0                 # 0..1: getting up again
var _legs := false
var _legs_mine := false
var _wide := 0.0
var _limp := 0.0                 # telekinesis has him, or has thrown him: he hangs loose, nothing here moves him
var _aim := 0.0                  # 0..1: he holds a spell: his trunk and his legs are quiet under the wand
var _rel := {}                   # each arm's pose on its way to the one it is sent to: [the upper arm on the trunk, the elbow's bend]
var _brace := false              # felled by the landing itself: he keeps himself on hands and knees where he lies
var _met := false                # off his feet, the floor has stopped his fall: what comes now is no flight
var _downed := false             # he was in the air, or came down, and is off his feet since
var _pairs: Array = []           # [arm, part of him] whose contact his getting up has put aside
var _up_t := 9.0                 # on his feet again for so long
var _loose := Vector3.ZERO        # held by something as he gets up: the way off it,
var _open := Vector3.ZERO         # (wedged: the way with the most room)
var _loose_t := 0.0              # for so long yet,
var _duck := 0.0                 # 0..1: and his head is in under it
var _stood := Vector3.INF        # his half size about his trunk as he left the floor


func _init(fighter: Fighter, wizard: Wizard) -> void:
	f = fighter
	w = wizard
	c = Tuning.value("air.body")
	_r.resize(8)


# ------------------------------------------------------------------------------------------------ each step (Fighter.control)

## His own feet took him off the floor.
func jumped() -> void:
	own = true


func step(dt: float, grounded: bool, inp: Dictionary, floor_y: float, has_floor: bool) -> void:
	var tor := f.torso
	var v := tor.linear_velocity
	_acc = lerpf(_acc, (v.y - _vy) / dt, minf(1.0, dt * 14.0))
	_vy = v.y
	_hv = Vector3(v.x, 0.0, v.z)
	var stand := f.state == "stand"
	_rise(dt)
	if on and (k > 0.0 or land_t >= 0.0 or _downed or _up_t < float(c.apart_s)):
		_calm_limbs()
	_limp = 1.0 if _tk() else 0.0
	if not on or not f.alive or f.limp or tor.severed or tor.freeze or not (stand or f.state == "down") or _limp > 0.0 or _held():
		_quit()
		return
	var S := f.S
	var above := tor.global_position.y - floor_y if has_floor else INF
	if not has_floor and v.y < 0.5 and k > 0.0:
		above = _below()     # (Fighter looks for the floor a stride under him; whoever falls sees it from higher up)
	var high := above - (f.torso_y if stand else 0.3 * S)
	if grounded and stand and f.jump_t <= 0.0:
		own = false
	through = maxf(0.0, through - dt)
	if through > 0.0:
		own = false
	if own and f.air_time > 0.1 and (v.y > float(c.own_vy) or _hv.length() > float(c.own_vh)):
		own = false     # (no jump of his own is that fast: something threw him)
	var dash := w != null and w.dash_v != Vector3.ZERO
	var free := not grounded if stand else above > float(c.down_m) * S
	var speed := v.length()
	# (A bounce off the floor he has just met is still that landing.)
	if land_t >= 0.0 and land_t < 0.35 and free and v.y < float(c.min_vy) * 1.5:
		free = false
	if through > 0.0:
		free = true
	elif _brace and speed < 2.5:
		free = false
	# (Knocked down, the floor has him from the moment it stops his fall: legs still kicking there walked him half a metre off.)
	if stand or v.y > float(c.hit_mps):
		_met = false
	elif t > 0.0 and above < f.torso_y and _fell > float(c.hit_mps) and -v.y < float(c.hit_k) * _fell:
		_met = true
	if _met:
		free = false
	if free and not own and not dash:
		if through <= 0.0 and k <= 0.0 and t <= 0.0 and not _taken(stand, speed, high):
			return
		if t <= 0.0:
			_start(v)
		t += dt
		_fly(dt, v, speed, high, stand)
		return
	if t > 0.0:
		if stand and grounded and k > 0.25 and not own and not dash:
			_touch(inp)
		t = 0.0
		if land_t < 0.0:
			kind = ""
	k = move_toward(k, 0.0, dt / float(c.off_s))
	if land_t >= 0.0:
		_landing(dt, inp, stand, grounded)
	else:
		_fell = 0.0


static var stuck_s := 0.12       ## (tests: INF, the rise as it was) a rise that has been over for so long and has not brought him up is held by something

## Getting up with his head or a shoulder against a wall or a column, or in under a ledge, his own drive pressed him into it, half risen, for
## seconds, and he sank down and began again. He takes himself off it at a step's pace (from under it, ducking), and his trunk comes upright.
func work_loose(dt: float) -> void:
	var tor := f.torso
	var off := Vector3.ZERO
	var under := false
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var st := PhysicsServer3D.body_get_direct_state(p.get_rid())
		for i in st.get_contact_count():
			if st.get_contact_collider_object(i) is VoxelPart:
				continue
			var n := st.get_contact_local_normal(i)
			if n.y > 0.75:
				continue     # (the floor)
			off += n.slide(UP)
			if n.y < -0.4:     # (out again the way the rest of him lies)
				under = true
				off += (Knockback.com(f) - st.get_contact_local_position(i)).slide(UP).normalized()
	_loose_t -= dt
	# (Wedged in a niche, what holds him on one side pushes him into the other: he makes for the open.)
	var wedged := f.rise_stall > 0.5
	if wedged and off != Vector3.ZERO:
		if _loose_t <= 0.0 or _open == Vector3.ZERO:
			_open = _way_out()
		off = _open
	if off.length() > 0.2:
		_loose = off.normalized() if _loose_t <= 0.0 else (_loose * 3.0 + off.normalized()).normalized()
		_loose_t = 0.35
	_duck = 1.0 if under else maxf(0.0, _duck - dt * 2.5)
	if _duck > 0.0:
		f.land_sag = maxf(f.land_sag, 0.4 * f.S * minf(1.0, _duck * 1.6))
	if _loose_t > 0.0:
		var pace := 2.0 if wedged else 1.3
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed and not p.missing:
				p.apply_central_impulse(_loose * clampf(pace - p.linear_velocity.dot(_loose), 0.0, pace) * 0.25 * p.mass)
	tor.angular_velocity += (PD.quat_of(tor) * UP).cross(UP) * 0.9 * (1.0 - 0.7 * _duck) - tor.angular_velocity * 0.15


## Across the floor, the way with the most room about him.
func _way_out() -> Vector3:
	var from := Knockback.com(f)
	var space := Match.dss(f.torso)
	var room := PackedFloat32Array()
	for i in 16:
		var d := Vector3.BACK.rotated(UP, TAU * i / 16.0)
		var least := 2.0
		for h: float in [-0.35, 0.0, 0.35]:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from + UP * h, from + UP * h + d * 2.0, VoxelPart.LAYER_WORLD))
			if not hit.is_empty():
				least = minf(least, from.distance_to((hit.position as Vector3) - UP * h))
		room.append(least)
	var best := 0
	var most := -1.0
	for i in 16:
		var w3 := room[i] + 0.6 * (room[(i + 1) % 16] + room[(i + 15) % 16])
		if w3 > most:
			most = w3
			best = i
	return Vector3.BACK.rotated(UP, TAU * best / 16.0)


func _below() -> float:
	var from := f.torso.global_position
	var hit := Match.dss(f.torso).intersect_ray(PhysicsRayQueryParameters3D.create(from, from - UP * float(c.look_m), VoxelPart.LAYER_WORLD))
	return from.y - (hit.position as Vector3).y if not hit.is_empty() else INF


## Whether this is a flight: a stumble off a step and a small hop of the floor are not.
func _taken(stand: bool, speed: float, high: float) -> bool:
	if not stand:
		return speed > float(c.min_mps)
	return f.air_time > float(c.after_s) and (high > float(c.min_m) * f.S or _vy > float(c.min_vy) or _vy < -float(c.min_fall) or _hv.length() > float(c.min_vh))


func _start(v: Vector3) -> void:
	flights += 1
	_stood = _size() if k < 0.05 else _stood
	_brace = false
	_aim = 0.0
	_rel.clear()
	_seed = hash([f.slot, flights, int(v.length() * 4.0)])
	for i in _r.size():
		_r[i] = float(hash([_seed, i]) & 0xffff) / 65535.0
	_ph = TAU * _r[0]
	_fell = 0.0
	_lean = Vector3.ZERO
	_goal = Vector3.ZERO
	_twist = 0.0
	kind = ""
	land_t = -1.0
	_sink = 0.0
	calm = 0.0
	wild = float(c.wild0)
	for side: String in _arm:
		_arm[side] = 0.0 if _his(side) else 1.0


## How much room he takes about his trunk (x, z: half; y: up from it), arms and wand and all.
func _size() -> Vector3:
	var out := Vector3.ZERO
	var at := f.torso.global_position
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing:
			out = out.max(_room(p, p.half_ext, at))
	for hand in f.weapons:
		var held: Variant = f.weapons[hand]
		if is_instance_valid(held) and held.holder == f:
			out = out.max(_room(held, Vector3.ONE * 0.12, at))
	return out


static func _room(b: Node3D, half: Vector3, at: Vector3) -> Vector3:
	var m := b.global_basis
	var off := b.global_position - at
	return Vector3(absf(off.x), off.y, absf(off.z)) + m.x.abs() * half.x + m.y.abs() * half.y + m.z.abs() * half.z


## The room a spell asks for him in the air: flung arms and legs are a picture, they take him no more of it than he stood in.
func room(ext: Vector3, over: float) -> Vector3:
	return ext.min(Vector3(_stood.x, over + _stood.y, _stood.z)) if k > 0.0 and _stood.is_finite() else ext


func _fly(dt: float, v: Vector3, speed: float, high: float, stand: bool) -> void:
	# Something bears his weight (a balloon, a slow lift): his fall is not a fall, and he is moved gently.
	var borne := _acc > -0.7 * f.gravity and speed < float(c.calm_mps) and t > 0.12
	calm = move_toward(calm, 1.0 if borne else 0.0, dt / (float(c.calm_in_s) if borne else (0.12 if speed > float(c.calm_mps) else 0.4)))
	# (Knocked off his feet, the blow has him first: he folds and is loose as Knockback leaves him, then his arms and legs wake.)
	if stand or through > 0.0 or t > float(c.down_after_s):
		k = move_toward(k, 1.0, dt / lerpf(float(c.on_s), float(c.calm_in_s), calm))
	_fell = maxf(_fell, -v.y)
	_up = PD.smooth(0.7, 2.6, v.y)
	_down = PD.smooth(0.7, 3.0, -v.y)
	_top = 1.0 - _up - _down
	var want := clampf(float(c.wild0) + speed * float(c.wild_v) + t * float(c.wild_t), 0.0, 1.0)
	wild = move_toward(wild, lerpf(want, float(c.calm_wild), calm), dt * 3.0)
	var g := f.gravity * (1.9 if stand else 1.0)
	_ttg = INF if through > 0.0 else (v.y + sqrt(maxf(0.0, v.y * v.y + 2.0 * g * maxf(0.0, high)))) / g if v.y < 0.5 or high < 0.4 else INF
	var hz := lerpf(lerpf(float(c.hz[0]), float(c.hz[1]), _top), float(c.hz[2]), _down) * lerpf(0.75, 1.2, wild)
	_ph += TAU * dt * lerpf(hz, float(c.calm_hz), calm)
	if _ttg < float(c.reach_s) and kind == "" and calm < 0.6:
		kind = _choose(sqrt(maxf(0.0, v.y * v.y + 2.0 * g * maxf(0.0, high)))) if stand else "fall"
	elif _ttg > 2.0 * float(c.reach_s):
		kind = ""
	_answers(dt)
	_aim = move_toward(_aim, 1.0 if w != null and w.aim_point != null else 0.0, dt / float(c.aim_s))
	_wide = move_toward(_wide, 1.0 if _top > 0.6 and calm < 0.4 or _ttg < 0.4 else 0.0, dt * 8.0)
	if stand:
		_pitch(dt)
	else:
		_downed = true
		_go_over(dt)


## Knocked off his feet he goes over the way he flies, and does not stand in the air: his trunk is turned about itself up to the speed
## of a man toppling, never held; one already turning faster (a rune's tumble) is let be.
func _go_over(dt: float) -> void:
	var vh := _hv.length()
	if vh < 0.8 or calm > 0.5 or t < float(c.down_after_s):
		return
	var way := _hv / vh
	var ax := UP.cross(way)
	var up := PD.quat_of(f.torso) * UP
	var over := atan2(up.dot(way), up.y)
	var want := clampf((float(c.over) - over) * 5.0, 0.0, float(c.over_rps) * lerpf(0.75, 1.15, _r[2]))
	var lack := want - f.torso.angular_velocity.dot(ax)
	if lack > 0.0:
		var tq := PD.torque_for(f.torso, ax * lack * 20.0)
		f.torso.apply_torque_impulse(PD.clamp_len(tq, float(c.over_nm) * f.MS * f.S) * dt)


## An arm he uses himself is his: the wand arm the moment a stroke is begun or a spell waits at the tip, a hauled arm.
func _answers(dt: float) -> void:
	var quick := dt / float(c.answer_s)
	for side: String in _arm:
		var his := _his(side)
		_arm[side] = move_toward(float(_arm[side]), 0.0 if his else 1.0, quick if his else dt * 4.0)


func _his(side: String) -> bool:
	return w != null and (w.hauled.has(side) or (w.aim_point != null and w.wand_side() == side))


## Which way he goes over, and how far: the way he flies; straight up, a way of this flight's own.
func _pitch(dt: float) -> void:
	var fwd := Vector3(sin(f.yaw), 0.0, cos(f.yaw))
	var side := UP.cross(fwd)
	var a := TAU * _r[1]
	var way := fwd * cos(a) + side * sin(a) * 0.7
	var vh := _hv.length()
	if vh > 0.6:
		way = way.normalized().lerp(_hv / vh, PD.smooth(0.6, 1.6, vh))
	way = way.normalized() if way.length() > 0.05 else -fwd
	# At first his middle goes and his head stays behind; then he goes over.
	var early := 1.0 - PD.smooth(0.05, 0.3, t)
	var top := float(c.tilt) * lerpf(0.6, 1.0, wild) * PD.smooth(0.02, 0.45, t)
	var tilt := lerpf(top, -0.35, early * PD.smooth(0.8, 3.0, vh))
	var roll := sin(_ph * 0.5) * 0.22 * wild
	var tw := (_r[2] * 2.0 - 1.0)
	tw = signf(tw) * lerpf(0.45, 1.0, absf(tw)) * float(c.twist) * wild * sin(minf(t * 1.7, PI))
	if calm > 0.0:
		tilt = lerpf(tilt, float(c.calm_tilt) * (0.55 + 0.45 * sin(_ph * 0.5)), calm)
		roll = lerpf(roll, 0.16 * sin(_ph * 0.37 + 1.0), calm)
		tw = lerpf(tw, 0.6 * sin(_ph * 0.21) * (1.0 if _r[2] > 0.5 else -1.0), calm)
	if kind != "" and _ttg < float(c.leg_s):
		var near := 1.0 - clampf(_ttg / float(c.leg_s), 0.0, 1.0)
		var to: Array = _land_lean(way)
		tilt = lerpf(tilt, to[1], 0.4 + 0.6 * near)
		way = way.slerp(to[0], near) if way.dot(to[0]) > -0.98 else to[0]
		roll *= 1.0 - near
		tw *= 1.0 - near
	# (A spell in his hand: he holds his trunk as he would standing, and the wand on its mark.)
	tilt *= 1.0 - _aim
	roll *= 1.0 - _aim
	tw *= 1.0 - _aim
	var ax := UP.cross(way.normalized())
	# (His balance follows a tenth of a second and more behind, his legs' swing against it: it is told where he will be.)
	var to_lean := ax * tilt + way.normalized() * roll
	var was := _goal
	_goal = _goal.lerp(to_lean, minf(1.0, dt * 14.0))
	_lean = (_goal * float(c.trunk_k) + (_goal - was) / dt * float(c.trunk_lead)).limit_length(1.5)
	_twist = lerpf(_twist, tw, minf(1.0, dt * 7.0))


## How he comes down at `v` m/s: by the speed first, then by the way he goes over.
func _choose(v: float) -> String:
	if v < float(c.land_mps[0]):
		return "give"
	var fwd := Vector3(sin(f.yaw), 0.0, cos(f.yaw))
	var over := _hv if _hv.length() > 1.0 else UP.cross(_lean) * -1.0
	var ahead := over.normalized().dot(fwd) if over.length() > 0.05 else 0.0
	if v < float(c.land_mps[1]):
		return "crouch"
	if _hv.length() > float(c.roll_vh) and v > float(c.land_mps[1]):
		return "roll"
	if absf(ahead) < 0.35:
		ahead = _r[3] - 0.5
	return "hands" if ahead > 0.0 else "seat"


## [the way he leans, how far] as he meets the floor in `kind`.
func _land_lean(way: Vector3) -> Array:
	var fwd := Vector3(sin(f.yaw), 0.0, cos(f.yaw))
	match kind:
		"hands":
			return [fwd, 0.55]
		"seat":
			return [-fwd, 0.3]
		"roll":
			return [way, 0.6]
		"crouch":
			return [fwd, 0.35]
	return [way, 0.1]


## Down. `inp` moves him already: he stumbles on; nothing takes his legs from him.
func _touch(inp: Dictionary) -> void:
	land_v = _fell
	if calm > 0.6 and land_v < float(c.land_mps[1]):
		kind = "give"
	else:
		var was := kind
		kind = _choose(land_v)
		if was in ["hands", "seat"] and kind in ["hands", "seat"]:
			kind = was     # (as he has reached for it)
	landings.append({"kind": kind, "v": snappedf(land_v, 0.01), "h": snappedf(_hv.length(), 0.01)})
	land_t = 0.0
	_back = 0.0
	_hold = float(c.hold_s[LAND.find(kind)])
	_legs = not _asks(inp) and kind in ["crouch", "seat", "hands"]
	_wide = 1.0


func _asks(inp: Dictionary) -> bool:
	return Vector2(float(inp.get("mx", 0.0)), float(inp.get("mz", 0.0))).length_squared() > 0.05 or inp.get("jump", false)


func _landing(dt: float, inp: Dictionary, stand: bool, grounded: bool) -> void:
	land_t += dt
	var busy := _asks(inp) or (w != null and (w.dash_v != Vector3.ZERO or w.aim_point != null)) or f.reel_t > 0.0 or f.stagger > 0.3
	if _asks(inp) or (w != null and w.dash_v != Vector3.ZERO):
		_give_legs()
	if not stand:
		_downed = true
	if not stand and kind == "hands" and not busy_down(inp):
		_brace = true
		_legs = false
		_sink = 0.0
		_back = 0.0
		_answers(dt)
		_kneel(dt)
		return
	if not stand or (not grounded and f.air_time > 0.12 and land_t > 0.35):
		_quit()
		return
	if land_t > _hold or (busy and land_t > float(c.answer_s)):
		_back = minf(1.0, _back + dt / (float(c.answer_s) * 1.6 if busy else float(c.rise_s[LAND.find(kind)])))
	var e := 1.0 - PD.smooth(0.0, 1.0, _back)
	var deep := float(c.sink_m[LAND.find(kind)]) * f.S * (1.0 if _legs else 0.35)
	# His weight goes on down into it at the speed he came with.
	_sink = minf(move_toward(_sink, deep, dt * maxf(1.6, land_v * 0.8)), deep * e if _back > 0.0 else deep)
	var fwd := Vector3(sin(f.yaw), 0.0, cos(f.yaw))
	var way: Vector3 = fwd
	var tilt := 0.0
	var gone := PD.smooth(0.0, 0.16, land_t)
	match kind:
		"hands":
			tilt = lerpf(0.55, 1.2, gone) if _legs else 0.55
		"seat":
			way = -fwd
			tilt = lerpf(0.3, 0.42, gone) if _legs else -0.35
		"crouch", "roll":
			tilt = lerpf(0.35, 0.62, gone)
		_:
			tilt = 0.14
	_lean = _lean.lerp(UP.cross(way) * tilt * e, minf(1.0, dt * 14.0))
	_twist = lerpf(_twist, 0.0, minf(1.0, dt * 10.0))
	_answers(dt)
	_wide = move_toward(_wide, 0.0, dt * 2.0)
	k = maxf(k, 0.0)
	# (Up, or as good as up: let go while he still lay over, his balance would call it a fall.)
	if _back >= 1.0 and ((PD.quat_of(f.torso) * UP).y > 0.85 or land_t > _hold + float(c.rise_s[LAND.find(kind)]) + 1.0):
		_give_legs()
		land_t = -1.0
		kind = ""
		_sink = 0.0
		_fell = 0.0


## On hands and knees his back holds him up from the hips, as his balance does when he stands: a turn of the trunk, no more.
func _kneel(dt: float) -> void:
	var b := PD.smooth(float(c.brace_s[0]), float(c.brace_s[1]), land_t)
	var want := Quaternion(UP, f.yaw) * Quaternion(X, float(c.brace_rad))
	var tq := (PD.rot_error(want, PD.quat_of(f.torso)) * 100.0 - f.torso.angular_velocity * 20.0) * 4.0 * f.MS * f.S * f.S
	f.torso.apply_torque_impulse(PD.clamp_len(tq, float(c.brace_nm) * b * f.MS * f.S) * dt)


## No limb of his spins faster than a limb does, while this moves it and while he gets up after it.
func _calm_limbs() -> void:
	var top := float(c.spin_rps)
	for p: VoxelPart in f.parts:
		if p != f.torso and is_instance_valid(p) and not p.severed and p.angular_velocity.length_squared() > top * top:
			p.angular_velocity = p.angular_velocity.normalized() * top


## Down, he does something himself: crawls, or a blow has him.
func busy_down(inp: Dictionary) -> bool:
	return f.state != "down" or _asks(inp) or f.stagger > 0.6 or is_instance_valid(f.grabbed_by)


## Telekinesis holds him, or his flight is its throw.
func _tk() -> bool:
	var kb := Knockback.current
	if kb == null or not is_instance_valid(kb):
		return false
	return bool(kb.flights.get(f.get_instance_id(), {}).get("tk", false)) or kb.gripped(f)


## A man who went over in the air may come down with a forearm bent behind his back or under him. Rising, the arm drives forward and his
## own back is in its way: neither gives, and he hung half risen for seconds. So while he gets up his arms pass the rest of him.
func _rise(dt: float) -> void:
	if f.state == "rising" and _downed and on and f.alive:
		_up_t = 0.0
		if _pairs.is_empty():
			_open = Vector3.ZERO
			f.slack_arms(0.0, float(c.give_arm[1]), float(c.give_arm[0]))
			f._legs_apart(false)     # (each leg past the other, as standing: Fighter.fall sets them against each other again)
			for a: VoxelPart in f.parts:
				if not is_instance_valid(a) or a.severed or not (String(a.part_name).begins_with("forearm") or String(a.part_name).begins_with("upperArm")):
					continue
				for b: VoxelPart in f.parts:
					if b == a or not is_instance_valid(b) or b.severed or b in a.get_collision_exceptions():
						continue
					a.add_collision_exception_with(b)
					_pairs.append([a, b])
		return
	if land_t >= 0.0:
		_up_t = 0.0
	if f.state == "stand":
		_up_t += dt
		if _downed or not _pairs.is_empty():
			if _up_t < float(c.apart_s):
				return
		_downed = false
	if _pairs.is_empty():
		return
	for pr: Array in _pairs:
		if is_instance_valid(pr[0]) and is_instance_valid(pr[1]):
			pr[0].remove_collision_exception_with(pr[1])
	_pairs.clear()


func _quit() -> void:
	_met = false
	_brace = false
	_give_legs()
	k = 0.0
	t = 0.0
	kind = ""
	land_t = -1.0
	_sink = 0.0
	_fell = 0.0
	_wide = 0.0
	_legs = false
	calm = 0.0


## His legs are the planter's again, each foot where it stands now.
func _give_legs() -> void:
	if not _legs_mine:
		_legs = false
		return
	_legs = false
	_legs_mine = false
	for side in ["L", "R"]:
		var ft: Variant = f.feet[side]
		var sh: VoxelPart = f.by_name["shin" + side]
		if ft == null or sh == null or sh.severed:
			continue
		var sole := sh.global_transform * Vector3(0, -4.0 * Fighter.V * f.Sb, 0)
		ft.anchor = Vector3(sole.x, f.ground_level, sole.z)
		ft.from = ft.anchor
		ft.land = ft.anchor
		ft.swing = false


## Held by one limb (the boot grip) he hangs as the grip has him.
func _held() -> bool:
	var kb := Knockback.current
	if kb == null or not is_instance_valid(kb) or kb.grips.is_empty():
		return false
	for g: Dictionary in kb.grips:
		if is_same(g.f, f) and g.has("part"):
			return true
	return false


# ------------------------------------------------------------------------------------------------ what Fighter.control asks

## How fast he falls: his weight, not his trunk swinging under him (a landing's wound is by how fast he came: Fighter._land_hard).
func fall_vy(trunk_vy: float) -> float:
	if k <= 0.02:
		return trunk_vy
	var sum := 0.0
	var mass := 0.0
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing:
			sum += p.linear_velocity.y * p.mass
			mass += p.mass
	return sum / mass if mass > 0.0 else trunk_vy


## Where a hard landing hurts that shin, [where, which way], or []. Fighter takes it straight below it in the world, and the shin under
## the man who came down without this piece lay folded, its front to the floor: that same place on it here, however he holds the leg now.
func sole(q: VoxelPart) -> Array:
	if k <= 0.02 and land_t < 0.0:
		return []
	var o := 1.0 if q.part_name == "shinL" else -1.0
	var down := PD.quat_of(q) * Vector3(float(c.sole_at[0]) * o, float(c.sole_at[1]), float(c.sole_at[2])).normalized()
	return [q.global_position + down * q.half_ext.y * f.grown * 0.9, down]


## How far down his hips go into the landing (Fighter.land_sag's own line).
func sink() -> float:
	return _sink


## Over so far on purpose: his balance has him, he is not falling over (Fighter's tipped).
func holds() -> bool:
	return k > 0.02 or land_t >= 0.0


## His feet brake him as planted feet do while the landing has them.
func footing() -> int:
	return 1 if _legs_mine else 0


## The lean his balance holds him at: `q` upright, as control made it.
func trunk(q: Quaternion) -> Quaternion:
	var e := maxf(k, 1.0 if land_t >= 0.0 else 0.0)
	if e <= 0.0:
		return q
	var a := _lean.length()
	var tilt := Quaternion(_lean / a, a) if a > 0.001 else Quaternion.IDENTITY
	return q.slerp(tilt * Quaternion(UP, _twist) * q, e)


## Far over as it is, is it farther from where he holds himself than a man on his feet may be from upright? Then he falls, as he did.
func lost_it(t_rot: Quaternion) -> bool:
	return (t_rot * UP).angle_to(trunk(Quaternion.IDENTITY) * UP) > float(c.lost_rad)


## His head looks for the floor where he is going; at the top all round him.
func head(q: Quaternion, t_rot: Quaternion) -> Quaternion:
	var e := maxf(k * lerpf(1.0, 0.55, calm), 0.0)
	if land_t >= 0.0:
		e = maxf(e, 0.7 * (1.0 - _back))
	if e <= 0.01 or (w != null and w.aim_point != null):
		return q
	var see := _hv * 0.35 + Vector3.DOWN
	var d := (t_rot.inverse() * see).normalized()
	var yaw := clampf(atan2(d.x, maxf(0.15, d.z)), -0.9, 0.9)
	var nod := clampf(atan2(-d.y, Vector2(d.x, d.z).length()), -0.35, 0.6)
	nod = lerpf(nod, -0.3, _up * (1.0 - PD.smooth(0.0, 0.35, t)))
	if calm > 0.0:
		yaw = lerpf(yaw, 0.7 * sin(_ph * 0.45), calm)
	yaw += 0.35 * _top * sin(_ph)
	if land_t >= 0.0:
		yaw = 0.0
		nod = 0.35 if kind != "seat" else 0.1
		if kind == "hands":
			nod = -0.4    # (he looks up from the floor)
	return q.slerp(Quaternion(UP, yaw) * Quaternion(X, nod), e)


## [thigh against the trunk, the knee's bend, how strong] of that leg now, or [] when it is not this piece's.
func leg(side: String, hip: Vector3, t_rot: Quaternion, l1: float, l2: float) -> Array:
	var i := 0.0 if side == "L" else 1.0
	var out := 1.0 if side == "L" else -1.0
	if _brace:
		# (His knees come under him as he goes down: he meets the floor on them and on his hands, and stays so.)
		var b := PD.smooth(float(c.brace_s[0]), float(c.brace_s[1]), land_t)
		return [Quaternion(Vector3(0, 0, 1), out * 0.14) * Quaternion(Vector3(-1, 0, 0), 1.45 * b), 1.5 * b, float(c.brace_f) * b]
	if land_t >= 0.0:
		if not _legs:
			return []
		_legs_mine = true
		var yq := Quaternion(UP, f.yaw)
		var under := f.torso.global_position
		var to := Vector3(out * 0.12, 0.0, 0.0)
		match kind:
			"seat":
				to = Vector3(out * 0.2, 0.0, 0.72 + 0.1 * (_r[4] if i > 0.5 else _r[5]))
			"hands":
				to = Vector3(out * 0.13, 0.0, -0.62 + 0.12 * (_r[4] if i > 0.5 else _r[5]))
			"crouch":
				var ahead := 1.0 if (i > 0.5) == (_r[4] > 0.5) else -1.0
				to = Vector3(out * 0.2, 0.0, 0.18 * ahead)
		var e := PD.smooth(0.0, 0.32 if kind == "seat" else 0.2, land_t) * (1.0 - PD.smooth(0.15, 0.9, _back))
		to = Vector3(out * 0.12, 0.0, 0.0).lerp(to, e) * f.S
		var p := Vector3(under.x, f.ground_level + (0.07 if kind == "seat" else 0.02) * f.S, under.z) + yq * to
		var ik := Fighter._leg_aim(t_rot.inverse() * (p - hip), l1, l2)
		return [ik[0], ik[1], 0.6 if kind == "seat" else 1.0]
	if k <= 0.01:
		return []
	var s := sin(_ph * float(c.leg_k) + PI * i + _r[6])
	var s2 := cos(_ph * float(c.leg_k) + PI * i + _r[6])
	var amp := lerpf(0.45, 0.95, wild) * (1.0 - 0.7 * _aim)
	var fore := 0.35 + amp * s
	var bend := 0.75 + 0.75 * wild * (0.5 - 0.5 * s2)
	var wide := 0.12
	# At the top they hang still and apart; borne gently they paddle.
	fore = lerpf(fore, 0.5 + 0.25 * s, _top)
	bend = lerpf(bend, 0.7, _top * 0.6)
	wide = lerpf(wide, 0.42, _top)
	if calm > 0.0:
		fore = lerpf(fore, 0.3 + 0.4 * s, calm)
		bend = lerpf(bend, 0.7 + 0.35 * s2, calm)
	if kind != "":
		# On his feet they are under him when he comes down, however his trunk leans: they take it, as they did, and what he does
		# with the rest of his weight comes after (Fighter._ground_ride: with both soles up his hips fall on to the floor).
		var near := 1.0 - clampf((_ttg - 0.08) / (float(c.leg_s) - 0.08), 0.0, 1.0)
		var to: Array = {"hands": [0.05, 0.3], "seat": [0.3, 0.3], "roll": [0.2, 0.3], "crouch": [0.2, 0.35], "give": [0.08, 0.2], "fall": [0.6, 0.8]}[kind]
		var ahead := _lean.dot(Quaternion(UP, f.yaw) * X) if kind != "fall" else 0.0
		fore = lerpf(fore, float(to[0]) + ahead + 0.12 * s, near)
		bend = lerpf(bend, to[1], near)
	var q := Quaternion(Vector3(0, 0, 1), out * wide * k) * Quaternion(Vector3(-1, 0, 0), fore)
	return [q, bend, float(c.leg_f[0 if f.state == "stand" or through > 0.0 else 1]) * k]


## That arm is moved here (true), or it is his own (false: Fighter._drive_arm).
func drive_arm(side: String, dt: float) -> bool:
	var e := float(_arm[side])
	if e < 0.5 or (k < 0.2 and land_t < 0.0):
		_hand_back(side)
		return false
	var up: VoxelPart = f.arm[side].upper
	var fo: VoxelPart = f.arm[side].fore
	if up.severed or fo.severed or up.hanging or fo.hanging or up.stone or fo.stone or f.arm_broken(side) or f.two_handed or f.shove_t > 0.0 or f.held_item != null or f.throw_anim != null or f.fixed_hand[side]:
		return false
	f.elbow_prev[side] = null
	if fo.has_meta("elbow_set"):
		f._hold_elbow(side, 0.0, false, dt)
	var out := 1.0 if side == "L" else -1.0
	var q := PD.quat_of(f.torso)
	var line := Vector3.DOWN
	var front := Vector3(0, 0, 1)
	var bend := 0.4
	var hz := float(c.arm_wn)
	if land_t >= 0.0:
		if kind == "give" or _back > 0.95:
			_hand_back(side)
			return false
		var to := Vector3(out * 0.75, 0.15, 0.35)
		var reach := false
		match kind:
			"hands":
				reach = _legs or _brace
				to = Vector3(out * 0.24, 0.0, 0.5)
			"seat":
				reach = _legs
				to = Vector3(out * 0.34, 0.0, -0.36)
		if reach:
			var yq := Quaternion(UP, f.yaw)
			var s0: Vector3 = f.torso.global_position + q * f.shoulder[side]
			var p := Vector3(f.torso.global_position.x, f.ground_level + 0.05 * f.S, f.torso.global_position.z) + yq * (to * f.S)
			var got := _bones(q.inverse() * (p - s0), Vector3(out * 0.5, 0.2, -1.0 if kind == "hands" else -0.4))
			line = got[0]
			front = got[1]
			bend = got[2]
		else:
			line = to.normalized()
			front = Vector3(0, 0.6, 1).normalized()
		# (Up again: at his side before he has it back.)
		var rest := PD.smooth(0.0, 0.6, _back)
		line = line.lerp(Vector3(out * 0.12, -0.95, 0.25), rest)
		front = front.lerp(Vector3(0, 0.25, 1), rest)
		bend = lerpf(bend, 0.6, rest)
	else:
		var turn := -1.0 if _lean.dot(q * X) < 0.0 else 1.0
		var a := _ph * turn + (0.0 if side == "L" else (PI if _r[7] > 0.35 else 0.5))
		var spread := lerpf(0.55, 0.85, _top)
		# The circle of a man who loses his balance, over the shoulder and round; falling, both hands go up.
		line = Vector3(out * spread, -cos(a), sin(a) * 0.95)
		front = Vector3(0, sin(a) * turn, cos(a) * turn + 0.25)
		line.y += 0.75 * _down * wild
		if w != null and side == w.wand_side():
			# (His wand he keeps before him, however he waves it: a spell is never far from it.)
			var b := 1.15 + 0.7 * sin(_ph + PI * _r[7])
			line = Vector3(out * 0.5, -cos(b), sin(b))
			front = Vector3(0, sin(b), cos(b))
		bend = 0.35 + 0.35 * sin(a + 0.8)
		var still := Vector3(out * 1.0, 0.3 + 0.12 * sin(_ph), 0.25 if w == null or side != w.wand_side() else 0.8)
		line = line.lerp(still, _top * 0.8)
		front = front.lerp(Vector3(0, 0.7, 0.7), _top * 0.8)
		if calm > 0.0:
			var p := _ph + (0.0 if side == "L" else 0.6)
			line = line.lerp(Vector3(out * (0.85 + 0.25 * cos(p)), -0.1 + 0.3 * sin(p), 0.35 + 0.5 * cos(p)), calm)
			front = front.lerp(Vector3(-out * 0.6, 0.2, 0.8), calm)
			bend = lerpf(bend, 0.55 + 0.3 * sin(p), calm)
		if kind != "" and kind != "give":
			# (There before he is: an arm takes a third of a second round from over his head.)
			var near := 1.0 - PD.smooth(0.4, 1.0, _ttg / float(c.reach_s))
			var floor_ := q.inverse() * (Vector3.DOWN + (Vector3(sin(f.yaw), 0, cos(f.yaw)) if kind != "fall" else (_hv.normalized())) * (0.8 if kind != "seat" else -0.6))
			if kind == "crouch":
				floor_ = Vector3(out * 0.9, 0.35, 0.3)
			floor_ = (floor_.normalized() + Vector3(out * 0.25, 0, 0)).normalized()
			line = line.normalized().lerp(floor_, near)
			front = front.normalized().lerp(Vector3(0.0, floor_.z, -floor_.y), near)     # (over the shoulder and down, not wrung round)
			bend = lerpf(bend, 0.3, near)
			hz *= 1.3
		line.x = out * maxf(0.12, out * line.x)     # (never across his own chest)
	line = line.normalized()
	front -= line * front.dot(line)
	front = front.normalized() if front.length() > 0.05 else (Vector3(0, 0, 1) - line * line.z).normalized()
	var y := -line
	var rel := PD.quat_from_axes(y.cross(front), y, front)
	var af := f.arm_func(side) * (1.0 if f.state == "stand" or _brace or through > 0.0 else float(c.down_arm))
	# No arm is thrown from one place to another: it goes there, no faster than an arm goes.
	bend = clampf(bend, 0.0, 2.2)
	if not _rel.has(side):
		var y1 := (PD.quat_of(up).inverse() * PD.quat_of(fo)) * Vector3.DOWN
		_rel[side] = [q.inverse() * PD.quat_of(up), clampf(atan2(y1.z, -y1.y), 0.0, 2.2)]
	var was: Quaternion = _rel[side][0]
	var far := was.angle_to(rel)
	rel = was.slerp(rel, minf(1.0, float(c.arm_rps) * dt / far)) if far > 0.001 else rel
	bend = move_toward(float(_rel[side][1]), bend, float(c.bend_rps) * dt)
	_rel[side] = [rel, bend]
	f.motor_rel(up, f.torso, rel, hz * sqrt(af), float(c.arm_nm) * af * f.MS * f.S, dt, 0.6)
	f.motor_rel(fo, up, Quaternion(Vector3(-1, 0, 0), bend), hz * sqrt(af), float(c.fore_nm) * af * f.MS * f.S, dt, 0.6)
	var wand: Weapon = f.weapons[side]
	if wand != null and is_instance_valid(wand):
		var err := PD.dir_error(PD.quat_of(wand) * UP, PD.quat_of(fo) * Vector3(0, -0.55, 1.0).normalized())
		var tq := PD.torque_for(wand, err * 196.0 - (wand.angular_velocity - fo.angular_velocity) * 28.0)
		wand.apply_torque_impulse(PD.clamp_len(tq, 12.0 * f.MS) * dt)
	return true


## His own again: it comes into the place he wants it in with a weak hand at first, not with a snap (never under a wand he aims).
func _hand_back(side: String) -> void:
	if _rel.erase(side) and (w == null or w.aim_point == null):
		f.slack_arms(0.0, float(c.give_arm[1]), float(c.give_arm[0]))


## The two bones of an arm to `p` (from the shoulder, in the trunk's frame), the elbow toward `pole`: [the upper arm's line, its front,
## the elbow's bend].
func _bones(p: Vector3, pole: Vector3) -> Array:
	var l1 := Fighter.UPPER_LEN * f.S
	var l2 := (Fighter.FORE_LEN + 0.04) * f.S
	var d := clampf(p.length(), 0.12, (l1 + l2) * 0.985)
	var n := p.normalized()
	var a := acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	var side := pole - n * pole.dot(n)
	side = side.normalized() if side.length() > 0.05 else X
	var line := (n * cos(a) + side * sin(a)).normalized()
	return [line, n - line * n.dot(line), PI - acos(clampf((l1 * l1 + l2 * l2 - d * d) / (2.0 * l1 * l2), -1.0, 1.0))]


# ------------------------------------------------------------------------------------------------ the picture (host and guest)

var _seen := Vector3.INF         # where he was drawn last
var _go := Vector3.ZERO          # how fast he goes, as drawn
var _drop := 0.0                 # the fastest he came down lately
var _wind := Vector3.ZERO
var _windy := false
var _ripple := 0.0
var marks := 0                   ## (tests)


## His robe and beard streaming in the air he goes through; dust and a mark where he comes down.
func draw(dt: float) -> void:
	var tor := f.torso
	if dt <= 0.0 or tor == null or not is_instance_valid(tor) or tor.missing:
		return
	var at := tor.get_global_transform_interpolated().origin
	var v := (at - _seen) / dt if _seen.is_finite() else Vector3.ZERO
	_seen = at
	if v.length() > 40.0:     # (put elsewhere: a round, a door; out of a hole over the one he fell in, he falls on as he fell)
		if through <= 0.0:
			_go = Vector3.ZERO
			_drop = 0.0
		v = _go
	_go = _go.lerp(v, minf(1.0, dt * 25.0))
	var aloft := on and not f.on_ground and (f.air_time > 0.08 or f.state == "down" or _go.y < -1.5 or _go.y > 1.5)
	if _go.y < -1.0:
		_drop = maxf(_drop, -_go.y)
	elif _drop > 0.0:
		if on and _drop > float(c.dust_mps) and v.y > -0.45 * _drop:
			_struck(at, _drop)
		_drop = 0.0
	var want := (-_go * float(c.wind_k)).limit_length(float(c.wind_m)) if aloft and _go.length() > 0.8 else Vector3.ZERO
	_wind = _wind.lerp(want, minf(1.0, dt * (9.0 if aloft else 7.0)))
	_ripple = fmod(_ripple + dt * (8.0 + 3.0 * _go.length()), TAU * 8.0)
	if _wind.length() < 0.012:
		if _windy:
			_windy = false
			_blow(Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO)
		return
	_windy = true
	var b := tor.get_global_transform_interpolated().basis
	var down := -b.y.normalized()
	var hips := at + down * 0.24 * f.S
	var hb := f.head.get_global_transform_interpolated()
	var hd := -hb.basis.y.normalized()
	var eyes := hb * Vector3(0, 0.01, f.head.half_ext.z)
	var now := Vector4(_wind.x, _wind.y, _wind.z, 1.0 + _ripple)
	_blow(Vector4(down.x, down.y, down.z, 0.0), now, Vector4(hips.x, hips.y, hips.z, f.S), Vector4(hd.x, hd.y, hd.z, 0.0), Vector4(eyes.x, eyes.y, eyes.z, -1.0))


func _blow(way: Vector4, wind: Vector4, hips: Vector4, face: Vector4, eyes: Vector4) -> void:
	for n: String in ["torso", "thighL", "thighR", "shinL", "shinR", "head"]:
		var p: VoxelPart = f.by_name.get(n)
		if p == null or not is_instance_valid(p) or p.fighter != f:
			continue
		var off := p.severed or p.missing
		var top := n == "head"
		for d: Variant in p.draw_with:
			if is_instance_valid(d) and d is GeometryInstance3D:
				var g: GeometryInstance3D = d
				g.set_instance_shader_parameter(&"joint_at", Vector4.ZERO if off else (face if top else way))
				g.set_instance_shader_parameter(&"joint_turn", Vector4.ZERO if off else wind)
				g.set_instance_shader_parameter(&"joint_dir", Vector4.ZERO if off else (eyes if top else hips))


## He met the floor at `v` m/s: the dust goes out from under him, and from a real fall the floor keeps the mark.
func _struck(at: Vector3, v: float) -> void:
	var from := at + UP * 0.1
	var hit := Match.dss(f.torso).intersect_ray(PhysicsRayQueryParameters3D.create(from, from - UP * 1.5 * f.S, VoxelPart.LAYER_WORLD))
	if hit.is_empty() or (hit.normal as Vector3).y < 0.5:
		return
	marks += 1
	var p: Vector3 = hit.position
	var hard := clampf((v - float(c.dust_mps)) / 5.0, 0.0, 1.0)
	var fx := Fx.current
	if fx != null and not fx.headless:
		var col: Array = Tuning.arr("knockback.dust_rgba")
		var tint := Color(float(col[0]), float(col[1]), float(col[2]), float(col[3]))
		var n := int(lerpf(5.0, 14.0, hard))
		var slide := Vector3(_go.x, 0, _go.z) * 0.25
		for i in n:
			var a := TAU * (float(i) + 0.5 * float(marks % 2)) / float(n)
			var out := Vector3(cos(a), 0.0, sin(a))
			fx.burst("dust", p + out * 0.22 * f.S + UP * 0.04, 2, (out + slide + UP * 0.25).normalized(), lerpf(0.7, 1.7, hard), tint)
	var d := VfxDirector.current
	if d != null and is_instance_valid(d) and d.decals != null and v > float(c.mark_mps[0]):
		var deep := v > float(c.mark_mps[1])
		d.decals.place("cracks" if deep else "swept", p, hit.normal, lerpf(0.5, 1.0, hard) * f.S, hash([f.slot, marks]) & 0xff)
