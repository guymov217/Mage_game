class_name Hazards
extends Node3D
## Arena traps (hazards.js): spike plates that come up through the sand, a spinning blade, a
## chariot with scythes on its wheels. Each is a weapon nobody holds, moved by hand, so the
## ordinary combat code deals the damage when it meets a body.

const RADIUS := 15.0
var list: Array = []
var time := 0.0

static func random_specs(types: Array, rng: RandomNumberGenerator) -> Array:
	var specs := []
	if types.has("spikes"):
		for i in 6:
			var a := float(i) / 6.0 * TAU + rng.randf() * 0.6
			var r := 2.5 + rng.randf() * (RADIUS - 4.5)
			specs.append({"type": "spikes", "x": sin(a) * r, "z": cos(a) * r, "phase": rng.randf() * 5.0})
	if types.has("blade"):
		specs.append({"type": "blade", "x": 0.0, "z": 0.0, "speed": 1.5})
	if types.has("chariot"):
		specs.append({"type": "chariot", "r": 7.0, "speed": 5.0, "phase": 0.0})
	return specs

static func _vox(out: Array, x0: int, x1: int, y0: int, y1: int, z0: int, z1: int, mat: String, type: String) -> void:
	# (Either way round: a block mirrored to the other side, sgn * 9 to sgn * 24, was none at all, and the race's left scythe, the blade's
	# second arm and the chariot's left scythe were not there to hurt anyone, user.)
	for x in range(mini(x0, x1), maxi(x0, x1) + 1):
		for y in range(mini(y0, y1), maxi(y0, y1) + 1):
			for z in range(mini(z0, z1), maxi(z0, z1) + 1):
				out.append([x, y, z, mat, type])

func _hazard(name_: String, voxels: Array, scale_ := 1.0) -> Weapon:
	var w := Weapon.new()
	w.setup({"name": name_, "voxels": voxels, "sharpness": 1.0}, scale_)
	w.is_hazard = true
	w.freeze = true
	w.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	add_child(w)
	return w

func build(specs: Array) -> void:
	clear()
	for s in specs:
		match s.type:
			"spikes": _spikes(s)
			"blade": _blade(s)
			"chariot": _chariot(s)
			"race": _race(s)
			"wrath": _wrath(s)

func clear() -> void:
	for h in list:
		if is_instance_valid(h.get("w")):
			h.w.queue_free()
		if h.get("plate") and is_instance_valid(h.plate):
			h.plate.queue_free()
		for k in ["node", "vis"]:
			if h.get(k) and is_instance_valid(h[k]):
				h[k].queue_free()
		for d in h.get("doors", []):
			if is_instance_valid(d.node):
				d.node.queue_free()
	list.clear()

func _spikes(s: Dictionary) -> void:
	# A 3 x 3 bed of steel spikes, 10 voxels (0.4 m) tall, points up.
	var vox := []
	for i in [-1, 0, 1]:
		for j in [-1, 0, 1]:
			_vox(vox, i * 8, i * 8, 0, 7, j * 8, j * 8, "steel", "blunt")
			_vox(vox, i * 8, i * 8, 8, 9, j * 8, j * 8, "steel", "point")
	var w := _hazard(Loc.t("Spike trap"), vox)
	var plate := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.1, 0.04, 1.1)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.23, 0.21, 0.19)
	bm.material = mat
	plate.mesh = bm
	add_child(plate)
	plate.global_position = Vector3(s.x, 0.02, s.z)
	# The voxel plate sits on it; the old plate shows as a rim round it, red when the spikes come.
	if VoxelArt.place(plate, "spike_plate", Vector3(0, -0.015, 0)) != null:
		bm.size = Vector3(1.3, 0.03, 1.3)
	w.global_position = Vector3(s.x, -0.42, s.z)
	list.append({"type": "spikes", "w": w, "plate": plate, "x": s.x, "z": s.z, "phase": s.phase, "y": -0.42})

func _blade(s: Dictionary) -> void:
	var vox := []
	_vox(vox, -5, 5, 0, 21, -5, 5, "wood", "blunt")
	for sgn in [-1, 1]:
		_vox(vox, -1, 1, 7, 8, sgn * 6, sgn * 55, "iron", "blunt")
		_vox(vox, sgn * 2, sgn * 11, 8, 8, sgn * 15, sgn * 105, "steel", "edge")
	var w := _hazard(Loc.t("Spinning blade"), vox)
	w.global_position = Vector3(s.x, 0.0, s.z)
	list.append({"type": "blade", "w": w, "speed": float(s.speed), "angle": 0.0})

func _chariot(s: Dictionary) -> void:
	var vox := []
	_vox(vox, -13, 13, 11, 25, -30, 0, "wood", "blunt")
	for sx in [-9, 9]:
		_vox(vox, sx - 4, sx + 4, 18, 35, 16, 50, "wood", "blunt")
	for sgn in [-1, 1]:
		_vox(vox, sgn * 16, sgn * 16, 0, 22, -26, -4, "wood", "blunt")
		_vox(vox, sgn * 17, sgn * 38, 11, 12, -17, -13, "steel", "edge")
	var w := _hazard(Loc.t("Chariot scythe"), vox)
	if s.has("track"):
		# A race track of a stadium's shape (a map's: ArenaMap): `a` the half length of its straights, `r` the radius of its ends, the chariot `start` metres along it.
		var tr: Dictionary = s.track
		var run := float(s.get("start", 0.0))
		w.global_transform = track_pose(float(tr.a), float(tr.r), run)
		list.append({"type": "chariot", "w": w, "r": float(tr.r), "track": tr, "run": run, "speed": float(s.get("speed", 5.0)), "angle": 0.0})
		return
	var a := float(s.get("phase", 0.0))
	var r := float(s.get("r", 7.0))
	w.global_position = Vector3(sin(a) * r, 0, cos(a) * r)
	list.append({"type": "chariot", "w": w, "r": r, "speed": float(s.get("speed", 5.0)), "angle": a})

## Where a chariot is `run` metres along a stadium track (two straights of half-length `a` and an end of radius `r` at each, long along x; the way is north along z = +r to the west, round the west end,
## east along z = -r, round the east end), and the way it faces: the pose at the track's centreline.
static func track_pose(a: float, r: float, run: float) -> Transform3D:
	var total := 4.0 * a + TAU * r
	var s := fposmod(run, total)
	var arc := PI * r
	var p := Vector3.ZERO
	var d := Vector3.ZERO
	if s < 2.0 * a:
		p = Vector3(a - s, 0, r)
		d = Vector3(-1, 0, 0)
	elif s < 2.0 * a + arc:
		var t := (s - 2.0 * a) / r
		p = Vector3(-a - r * sin(t), 0, r * cos(t))
		d = Vector3(-cos(t), 0, -sin(t))
	elif s < 4.0 * a + arc:
		p = Vector3(-a + (s - 2.0 * a - arc), 0, -r)
		d = Vector3(1, 0, 0)
	else:
		var t := (s - 4.0 * a - arc) / r
		p = Vector3(a + r * sin(t), 0, -r * cos(t))
		d = Vector3(cos(t), 0, sin(t))
	return Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), p)

## The way out of a chariot's path for a man at `pos`: ZERO when none is coming at him (the scythes reach 4.6 m to each side of its middle, a few metres ahead of it and 2 behind), else the way across its
## line, to the side the court's middle lies on.
func chariot_flee(pos: Vector3, lead := 7.0) -> Vector3:
	for h in list:
		if (h.type != "chariot" and h.type != "race") or not is_instance_valid(h.w):
			continue
		if h.w.global_position.y < -10.0 or h.get("state", "") == "down":
			continue   # (the race's team is waiting behind its gate, or brought down)
		var t: Transform3D = h.w.global_transform
		var rel := Vector3(pos.x - t.origin.x, 0.0, pos.z - t.origin.z)
		var ahead := rel.dot(t.basis.z)
		var side := rel.dot(t.basis.x)
		if ahead > -2.2 and ahead < lead and absf(side) < 4.6:
			var towards := signf((Vector3(-pos.x, 0.0, -pos.z)).dot(t.basis.x))
			if towards == 0.0:
				towards = signf(side) if side != 0.0 else 1.0
			return (t.basis.x * towards).normalized()
	return Vector3.ZERO

## True when a spinning blade arm is about to sweep through `pos` (bots jump it).
func blade_incoming(pos: Vector3, lead := 0.45) -> bool:
	for h in list:
		if h.type != "blade":
			continue
		var w: Weapon = h.w
		var dx := pos.x - w.global_position.x
		var dz := pos.z - w.global_position.z
		var r := Vector2(dx, dz).length()
		if r < 0.5 or r > 4.8:
			continue
		var me := atan2(dx, dz)
		for arm in [0.0, PI]:
			var ahead := wrapf(me - (h.angle + arm), -PI, PI)
			if ahead > 0.0 and ahead < lead:
				return true
	return false

## Host: move the traps (their speed is kept for the combat code, a frozen body has none).
func update(dt: float) -> void:
	time += dt
	for h in list:
		if h.type == "wrath":
			h.node.advance(dt)
			continue
		var w: Weapon = h.w
		if not is_instance_valid(w):
			continue
		var before := w.global_position
		match h.type:
			"spikes":
				var cycle := fmod(time + h.phase, 6.0)
				var target := 0.0 if cycle > 4.8 and cycle < 5.6 else -0.42
				var warn := cycle > 4.0 and cycle < 4.8
				h.plate.mesh.material.albedo_color = Color(0.61, 0.16, 0.1) if warn else Color(0.23, 0.21, 0.19)
				h.y = move_toward(h.y, target, dt * (5.0 if target > h.y else 2.0))
				w.global_position = Vector3(h.x, h.y, h.z)
			"blade":
				h.angle += h.speed * dt
				w.global_transform = Transform3D(Basis(Vector3.UP, h.angle), w.global_position)
			"chariot":
				if h.has("track"):
					h.run += h.speed * dt
					w.global_transform = track_pose(float(h.track.a), float(h.track.r), h.run)
				else:
					h.angle += h.speed / h.r * dt
					var p := Vector3(sin(h.angle) * h.r, 0, cos(h.angle) * h.r)
					w.global_transform = Transform3D(Basis(Vector3.UP, h.angle + PI / 2.0 * signf(h.speed)), p)
			"race":
				_race_step(h, dt)
		w.hazard_vel = (w.global_position - before) / dt
		if w.hazard_vel.length() > 60.0:
			w.hazard_vel = Vector3.ZERO   # (a team put away behind its gate, or brought out: not a speed)
		if h.type == "blade":
			w.hazard_spin = Vector3(0, h.speed, 0)

func snapshot() -> Array:
	var out := []
	for h in list:
		if h.type == "wrath":
			out.append([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, snappedf(h.node.t, 0.01)])   # (no body: the trap's clock)
			continue
		var t: Transform3D = h.w.global_transform
		var q := t.basis.get_rotation_quaternion()
		var row := [snappedf(t.origin.x, 0.001), snappedf(t.origin.y, 0.001), snappedf(t.origin.z, 0.001), snappedf(q.x, 0.001), snappedf(q.y, 0.001), snappedf(q.z, 0.001), snappedf(q.w, 0.001)]
		if h.type == "race":
			row.append(snappedf(h.t, 0.01))   # (the race's clock: the horn, the gate and the team are a function of it on every peer)
			row.append(int(h.stop_k))         # (and the team the host's men brought down, and where)
			row.append(snappedf(float(h.stop_u), 0.001))
		out.append(row)
	return out

func apply_snapshot(rows: Array) -> void:
	for i in mini(rows.size(), list.size()):
		var r = rows[i]
		if r is Array and r.size() >= 8 and list[i].type == "wrath":
			list[i].node.set_clock(float(r[7]))
			continue
		if r is Array and r.size() >= 8 and list[i].type == "race":
			# (A guest's race runs by its own clock between the host's words: set right by them, so one who came late, or whose start was a second after the host's, hears the horn when the host does.)
			var tr := float(r[7])
			if is_finite(tr) and absf(tr - float(list[i].t)) > RACE_CLOCK_SLACK:
				list[i].t = clampf(tr, 0.0, 86400.0)
			if r.size() >= 10:
				var sk := int(r[8]) if (r[8] is int or r[8] is float) and is_finite(float(r[8])) else -1
				var su := float(r[9]) if (r[9] is int or r[9] is float) else NAN
				list[i].stop_k = sk if sk >= 0 and sk < 100000 and is_finite(su) else -1
				list[i].stop_u = clampf(su, 0.0, 1000.0) if is_finite(su) else 0.0
		if r is Array and r.size() >= 7 and list[i].type != "wrath":
			list[i].w.global_transform = Transform3D(Basis(Quaternion(r[3], r[4], r[5], r[6]).normalized()), Vector3(r[0], r[1], r[2]))
			if list[i].type == "spikes":
				list[i].plate.mesh.material.albedo_color = Color(0.61, 0.16, 0.1) if float(r[1]) > -0.3 else Color(0.23, 0.21, 0.19)


# ---------------------------------------------------------------------------------------------------------
# The Race (the Hippodrome's own trap) and the Wrath of Mars (the Temple Court's). Both are functions of the trap's own clock, kept by `update` on every peer and set right by the host's snapshots,
# so the horn, the gate, the team and the fire are seen alike by all, and the host alone says who is hurt.

const RACE_CLOCK_SLACK := 0.08            # s: a guest's race clock is set to the host's when it is further off than this (a snapshot's own delay is no more)
const RACE_SCALE := 3.0                    # the race chariot's voxel is 3 x 4 cm = 12 cm
const RACE_PARK := Vector3(0, -60, 0)      # where the team is while it is behind its gate (out of the world: nothing it touches is there)
# The team can be brought down (user: the horses and the driver can be struck, and the chariot stopped from running round): the blows of men's weapons on the horses add up, one on the
# driver counts RACE_DRIVER_K times, and at RACE_TEAM_HP the team stops where it is and stands there, harmless but for its still blades, till the next team comes out of the gate.
const RACE_BLOW_J := 6.0                   # a lighter touch is no blow
const RACE_TEAM_HP := 60.0                 # (five or six spears thrown at the horses, two at the driver)
const RACE_DRIVER_K := 3.0
const RACE_BLOW_EVERY := 0.25              # s: one weapon's touches of the team that make one blow

## The scythed chariot with its four horses, in voxels of RACE_SCALE: the car, the wheels, a scythe at each hub (2.9 m out from the car's side), the pole, four horses abreast ahead.
static func race_voxels() -> Array:
	var vox := []
	_vox(vox, -5, 5, 4, 8, -11, 0, "wood", "blunt")
	_vox(vox, -5, 5, 8, 12, -1, 0, "wood", "blunt")
	for sgn in [-1, 1]:
		_vox(vox, sgn * 8, sgn * 8, 0, 9, -10, -3, "wood", "blunt")
		_vox(vox, sgn * 9, sgn * 24, 4, 5, -8, -6, "steel", "edge")
		_vox(vox, sgn * 22, sgn * 26, 4, 5, -6, -4, "steel", "point")
	_vox(vox, -1, 1, 6, 7, 0, 20, "wood", "blunt")
	for hx in [-8, -3, 3, 8]:
		_vox(vox, hx - 2, hx + 2, 3, 11, 20, 36, "wood", "blunt")
	_vox(vox, -2, 2, 9, 16, -6, -3, "leather", "blunt")   # the driver standing in the car (race_mark)
	return vox

## What a blow on the team at `l` (the race body's own frame, metres) counts for: RACE_DRIVER_K on the driver, 1 on a horse, 0 on the car, the wheels, the scythes or the pole.
static func race_mark(l: Vector3) -> float:
	var v := 0.04 * RACE_SCALE
	if absf(l.x) <= 2.5 * v and l.y >= 8.5 * v and l.z >= -6.5 * v and l.z <= -2.5 * v:
		return RACE_DRIVER_K
	if l.z >= 19.5 * v and l.y >= 2.5 * v and absf(l.x) <= 10.5 * v:
		return 1.0
	return 0.0

## How long the path of a lap is, from the gate to the far gate: in along the south straight to the track, once round, out along it.
static func race_length(sp: Dictionary) -> float:
	var a := float(sp.track.a)
	var r := float(sp.track.r)
	return (-a - float(sp.gate_x)) + 4.0 * a + TAU * r + (float(sp.exit_x) + a)

## The car `u` metres along the path.
static func race_pose(sp: Dictionary, u: float) -> Transform3D:
	var a := float(sp.track.a)
	var r := float(sp.track.r)
	var entry := -a - float(sp.gate_x)
	var loop := 4.0 * a + TAU * r
	if u < entry:
		return Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(float(sp.gate_x) + u, 0, -r))
	if u < entry + loop:
		return track_pose(a, r, 2.0 * a + PI * r + (u - entry))
	return Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-a + (u - entry - loop), 0, -r))

## How fast the team of the k-th cycle runs.
static func race_speed(sp: Dictionary, k: int) -> float:
	return float(sp.speed) * minf(1.0 + float(sp.grow) * float(k), 1.35)

static func race_interval(sp: Dictionary, i: int) -> float:
	return maxf(float(sp.min), float(sp.period) * pow(float(sp.shrink), float(i)))

## The race at the time `t`: {k, state ("idle", "tele": the horn and the gate opening, the team still behind it, "run"), u (metres along the path), speed}.
static func race_state(sp: Dictionary, time_: float) -> Dictionary:
	var first := float(sp.first)
	if time_ < first:
		return {"k": -1, "state": "idle", "u": 0.0, "speed": 0.0}
	var k := 0
	var start := first
	while time_ >= start + race_interval(sp, k):
		start += race_interval(sp, k)
		k += 1
	var ut := time_ - start
	if ut < float(sp.tele):
		return {"k": k, "state": "tele", "u": 0.0, "speed": 0.0}
	var v := race_speed(sp, k)
	var d := v * (ut - float(sp.tele))
	if d >= race_length(sp):
		return {"k": k, "state": "idle", "u": 0.0, "speed": 0.0}
	return {"k": k, "state": "run", "u": d, "speed": v}

func _race(s: Dictionary) -> void:
	var sp := {"track": s.get("track", {"a": 6.0, "r": 6.2}), "first": float(s.get("first", 8.0)), "period": float(s.get("period", 28.0)), "shrink": float(s.get("shrink", 0.93)),
		"min": float(s.get("min", 16.5)), "speed": float(s.get("speed", 7.0)), "grow": float(s.get("grow", 0.05)), "tele": float(s.get("tele", 3.0)),
		"gate_x": float(s.get("gate_x", -26.0)), "exit_x": float(s.get("exit_x", 26.0))}
	var w := _hazard(Loc.t("Chariot scythe"), race_voxels(), RACE_SCALE)
	w.global_transform = Transform3D(Basis.IDENTITY, RACE_PARK)
	var h := {"type": "race", "w": w, "sp": sp, "t": 0.0, "state": "idle", "k": -1, "u": 0.0, "travel": 0.0, "doors": [], "open": [0.0, 0.0], "harm": 0.0, "stop_k": -1, "stop_u": 0.0}
	w.on_struck = _race_struck.bind(h)
	list.append(h)
	if Fx.current != null and not Fx.current.headless:
		_race_visual(h, s)

func _race_step(h: Dictionary, dt: float) -> void:
	h.t += dt
	var st := race_state(h.sp, h.t)
	var was: String = h.state
	if int(st.k) != int(h.k):
		h.harm = 0.0
		h.blows = {}
	if int(h.stop_k) >= 0 and int(h.stop_k) != int(st.k):
		h.stop_k = -1   # (the team brought down is gone with its cycle: the next one comes out of the gate)
	h.k = st.k
	var w: Weapon = h.w
	if int(h.stop_k) >= 0:
		h.state = "down"
		h.u = h.stop_u
		w.global_transform = race_pose(h.sp, float(h.stop_u))
		return
	h.state = st.state
	h.u = st.u
	if st.state == "run":
		w.global_transform = race_pose(h.sp, st.u)
	elif was == "run" or w.global_position.y > -10.0:
		w.global_transform = Transform3D(Basis.IDENTITY, RACE_PARK)

## Host: a man's weapon, held or thrown, touched the team (Combat._trap_struck: J as hard as its mass at the speed they met, at the world point `p`). A touch of a horse or
## of the driver is a blow, one a weapon each RACE_BLOW_EVERY; the car, the wheels, the scythes and the pole feel none.
func _race_struck(p: Vector3, J: float, by: Weapon, h: Dictionary) -> void:
	if h.state != "run" or J < RACE_BLOW_J or not is_instance_valid(h.w):
		return
	var k := race_mark((h.w as Weapon).global_transform.affine_inverse() * p)
	if k <= 0.0:
		return
	var id := (by as Object).get_instance_id()
	var blows: Dictionary = h.get("blows", {})
	if blows.has(id) and float(h.t) - float(blows[id]) < RACE_BLOW_EVERY:
		return
	blows[id] = float(h.t)
	h["blows"] = blows
	h.harm = float(h.harm) + J * k
	if float(h.harm) >= RACE_TEAM_HP:
		h.stop_k = int(h.k)
		h.stop_u = float(h.u)
		h.state = "down"

## The wrath (a node of its own: the clock and the fire).
func _wrath(s: Dictionary) -> void:
	var node := Wrath.new()
	add_child(node)
	node.setup(s)
	list.append({"type": "wrath", "w": null, "node": node})

## Whether the Wrath has fire up where `pos` stands (the host's: who is burnt).
func wrath_hot(pos: Vector3) -> bool:
	for h in list:
		if h.type == "wrath" and Wrath.hot(h.node.state(), pos.x, pos.z):
			return true
	return false

## The way out of the fire that is coming or up, for a man at `pos` (the bots'): ZERO when he is clear of it by `margin`.
func wrath_flee(pos: Vector3, margin := 1.0) -> Vector3:
	for h in list:
		if h.type != "wrath":
			continue
		var st: Dictionary = h.node.state()
		if not Wrath.near_fire(st, pos.x, pos.z, margin):
			continue
		var r := Vector2(pos.x, pos.z).length()
		var best := Vector3.ZERO
		var best_d := 1.0e9
		if st.ring and absf(r - Wrath.RING_R) <= Wrath.RING_HALF + margin and r > 0.01:
			var out := Vector3(pos.x, 0, pos.z).normalized() * signf(r - Wrath.RING_R if absf(r - Wrath.RING_R) > 0.05 else 1.0)
			best = out
			best_d = absf(r - Wrath.RING_R)
		if st.cross and r >= Wrath.ARM_FROM - margin and r <= Wrath.ARM_TO + margin:
			if absf(pos.x) <= Wrath.ARM_HALF + margin and absf(pos.x) < best_d:
				best = Vector3(signf(pos.x) if pos.x != 0.0 else 1.0, 0, 0)
				best_d = absf(pos.x)
			if absf(pos.z) <= Wrath.ARM_HALF + margin and absf(pos.z) < best_d:
				best = Vector3(0, 0, signf(pos.z) if pos.z != 0.0 else 1.0)
				best_d = absf(pos.z)
		if best != Vector3.ZERO:
			return best
	return Vector3.ZERO

## The way a man at `pos` is to go to be out of the harm that is coming (the chariot's line, the god's fire), ZERO when none is.
func danger_flee(pos: Vector3) -> Vector3:
	var f := chariot_flee(pos)
	if f != Vector3.ZERO:
		return f
	return wrath_flee(pos)

# ---- the race's picture: the team and the car (the models), the gate's doors, the dust, the horn

const COATS := ["bay", "white", "black"]
# Each horse put together from its jointed pieces (tools/gen_circus_art.py horse(): its hips, the root of its neck and its legs' lengths are these) and
# galloping as the team goes (user: improve the horses' animation; four still frames shown in turn, a new one every 0.8 m, jerked from pose to pose).
# A transverse gallop: the hinds land one after the other and then the fores; each hoof stays on the sand a quarter of the stride, going back under the
# horse as fast as the team goes forward (still on the sand, not sliding), then is drawn up and swung forward, the leg straightening to reach, a
# foreleg's knee folding forward and a hind leg's hock back; the body rises and falls once a stride and rocks, the head nodding as the fores land; the four horses out of step.
const HORSE_HIPS := [Vector3(-0.17, 0.95, 0.38), Vector3(0.17, 0.95, 0.38), Vector3(-0.17, 0.95, -0.45), Vector3(0.17, 0.95, -0.45)]   # left fore, right fore, left hind, right hind
const HORSE_THIGH := 0.40
const HORSE_SHANK := 0.56
const HORSE_NECK := Vector3(0.0, 1.3, 0.55)
const HORSE_MIDDLE := Vector3(0.0, 1.1, 0.0)    # what the body rocks about
const GALLOP_STRIDE := 2.4                      # metres the team goes a stride
const GALLOP_ON := 0.25                         # of a stride, a hoof on the sand
const GALLOP_LEGS := [0.42, 0.53, 0.0, 0.11]    # where in the stride each leg (as HORSE_HIPS) lands
const GALLOP_FOLD := [0.6, 0.6, 0.7, 0.7]       # how near its hip each hoof is drawn up as it swings (the foreleg tucked up under the elbow)
const GALLOP_HOOF := 0.08                       # a hoof's middle over the sand, on it
const TEAM_STEP := [0.0, 0.31, 0.12, 0.47]      # each of the four horses' own place in the stride

func _race_visual(h: Dictionary, s: Dictionary) -> void:
	var vis := Node3D.new()
	vis.name = "RaceTeam"
	add_child(vis)
	var car := VoxelArt.make("chariot_body")
	if car != null:
		vis.add_child(car)
		# (The hazard's own picture, its hit body drawn as crude voxels, red blocks for the horses and all, gives way to the models: what hurts is the same.)
		var body: Weapon = h.w
		if is_instance_valid(body) and body.vis != null:
			body.vis.visible = false
	h.horses = []
	for i in 4:
		var hx: float = [-1.05, -0.35, 0.35, 1.05][i]
		var hold := Node3D.new()
		hold.position = Vector3(hx, 0.0, 3.4)
		vis.add_child(hold)
		h.horses.append({"hold": hold, "rig": {}})
	h.vis = vis
	var dust = Fx.current.emitter("dust", vis, 36, 0.7)
	if dust != null:
		dust.position = Vector3(0, 0.15, -1.3)
		dust.emitting = false
	h.dust = dust
	# The gate's doors: the way out (west) and the way through (east); each two leaves hung on hinges at the gate's two sides.
	var rr := float(h.sp.track.r)
	for gate in [{"x": -18.575, "idx": 0}, {"x": 18.575, "idx": 1}]:
		for leaf in [-1.0, 1.0]:
			var d := VoxelArt.make("circus_door")
			if d == null:
				continue
			var hold := Node3D.new()
			hold.position = Vector3(gate.x, 0, -rr + leaf * 1.3)
			add_child(hold)
			hold.add_child(d)
			# Closed, a leaf lies along z toward the gate's middle; open it swings back into the stall (west) or out through the wall (east).
			hold.rotation.y = leaf * PI / 2.0
			h.doors.append({"node": hold, "gate": gate.idx, "closed": leaf * PI / 2.0, "open": leaf * PI if gate.idx == 0 else 0.0})
	set_process(true)

func _process(dt: float) -> void:
	for h in list:
		if h.type == "race" and h.has("vis"):
			_race_picture(h, dt)

## A horse of `coat` put together on `hold` from its pieces: {root, coat, body, head, legs: [[hip, knee] each]}; empty when its body's model is missing.
static func horse_rig(hold: Node3D, coat: String) -> Dictionary:
	var bm := VoxelArt.make("horse_body_" + coat)
	if bm == null:
		return {}
	var root := Node3D.new()
	hold.add_child(root)
	var body := Node3D.new()
	body.position = HORSE_MIDDLE
	root.add_child(body)
	bm.position = -HORSE_MIDDLE
	body.add_child(bm)
	var head := Node3D.new()
	head.position = HORSE_NECK - HORSE_MIDDLE
	body.add_child(head)
	var hm := VoxelArt.make("horse_head_" + coat)
	if hm != null:
		hm.position = -HORSE_NECK
		head.add_child(hm)
	var legs := []
	for hp: Vector3 in HORSE_HIPS:
		var hip := Node3D.new()
		hip.position = hp - HORSE_MIDDLE
		body.add_child(hip)
		var tm := VoxelArt.make("horse_thigh_" + coat)
		if tm != null:
			hip.add_child(tm)
		var knee := Node3D.new()
		knee.position = Vector3(0.0, -HORSE_THIGH, 0.0)
		hip.add_child(knee)
		var sm := VoxelArt.make("horse_shank_" + coat)
		if sm != null:
			knee.add_child(sm)
		legs.append([hip, knee])
	return {"root": root, "coat": coat, "body": body, "head": head, "legs": legs}

## Where in its stride a leg's hoof is, from its hip, as the horse stands (no rise or rock): on the sand a quarter of the stride and going back under
## him as fast as he goes forward; then drawn up (tucked under the elbow, a foreleg) as it starts forward, and the leg straightened again over the
## rest of the swing, reaching forward to land (lifted high on a straight path the foreleg pranced, the forearm level: a show horse's step, not a
## gallop). `q`: 0 as the hoof lands.
static func hoof_at(j: int, q: float) -> Vector3:
	var half := GALLOP_ON * GALLOP_STRIDE * 0.5
	var h: float = (HORSE_HIPS[j] as Vector3).y - GALLOP_HOOF
	if q < GALLOP_ON:
		return Vector3(0.0, -h, half - 2.0 * half * q / GALLOP_ON)
	var s := (q - GALLOP_ON) / (1.0 - GALLOP_ON)
	var back := atan2(-half, h)
	var land := Vector2(half, h).length()
	var a := lerpf(back, -back, smoothstep(0.0, 1.0, s))
	var r := land - (land - float(GALLOP_FOLD[j])) * sin(PI * minf(s / 0.6, 1.0))
	return Vector3(0.0, -r * cos(a), r * sin(a))

## The horse `r` at `p` (0..1) of its stride: the body's rise and rock, the head's nod, and each leg reaching its hoof (two joints: the thigh from the
## hip, the shank from the knee, the knee of a foreleg forward of the line from hip to hoof, the hock of a hind leg behind it).
static func gallop(r: Dictionary, p: float) -> void:
	var bob := 0.045 * cos(TAU * (p - 0.9))
	var rock := 0.06 * sin(TAU * (p - 0.3))   # (the nose down as the fores land)
	(r.head as Node3D).rotation.x = 0.1 * sin(TAU * (p - 0.38))
	var wants := []
	for j in 4:
		wants.append((HORSE_HIPS[j] as Vector3) + hoof_at(j, fposmod(p - float(GALLOP_LEGS[j]), 1.0)))
	_legs_to(r, wants, bob, rock)

## The horse `r` standing still, his hooves under his hips and his head low (a team brought down).
static func stand(r: Dictionary) -> void:
	(r.head as Node3D).rotation.x = 0.35
	var wants := []
	for j in 4:
		var hip: Vector3 = HORSE_HIPS[j]
		wants.append(Vector3(hip.x, GALLOP_HOOF, hip.z))
	_legs_to(r, wants, 0.0, 0.0)

## The body risen `bob` and rocked `rock`, and each leg reaching its hoof to `wants[j]` (as he stands: no rise or rock).
static func _legs_to(r: Dictionary, wants: Array, bob: float, rock: float) -> void:
	var body: Node3D = r.body
	body.position = HORSE_MIDDLE + Vector3(0.0, bob, 0.0)
	body.rotation.x = rock
	var back := Basis(Vector3.RIGHT, -rock)
	for j in 4:
		var hip: Vector3 = HORSE_HIPS[j]
		# (The hoof's place as he stands, into the rocked body's frame, from the hip there.)
		var want: Vector3 = wants[j]
		var d := back * (want - HORSE_MIDDLE - Vector3(0.0, bob, 0.0)) - (hip - HORSE_MIDDLE)
		var reach := clampf(Vector2(d.z, d.y).length(), absf(HORSE_THIGH - HORSE_SHANK) + 0.01, HORSE_THIGH + HORSE_SHANK - 0.001)
		var line := atan2(d.z, -d.y)
		var bend := acos(clampf((HORSE_THIGH * HORSE_THIGH + reach * reach - HORSE_SHANK * HORSE_SHANK) / (2.0 * HORSE_THIGH * reach), -1.0, 1.0))
		var up := line + bend if j < 2 else line - bend
		var low := atan2(d.z - HORSE_THIGH * sin(up), -(d.y + HORSE_THIGH * cos(up)))
		var leg: Array = r.legs[j]
		(leg[0] as Node3D).rotation.x = -up
		(leg[1] as Node3D).rotation.x = -(low - up)

func _race_picture(h: Dictionary, dt: float) -> void:
	var w: Weapon = h.w
	if not is_instance_valid(w):
		return
	var p := w.global_position
	var parked := p.y < -10.0
	var vis: Node3D = h.vis
	vis.visible = not parked
	if not parked:
		vis.global_transform = w.global_transform
		if h.has("last_p"):
			h.travel += (p - h.last_p).length()
		h.last_p = p
	else:
		h.erase("last_p")
	var coat: String = COATS[maxi(int(h.k), 0) % COATS.size()]
	for i in h.horses.size():
		var hs: Dictionary = h.horses[i]
		if String((hs.rig as Dictionary).get("coat", "")) != coat:
			if (hs.rig as Dictionary).has("root"):
				(hs.rig.root as Node).queue_free()
			hs.rig = horse_rig(hs.hold, coat)
		if not parked and not (hs.rig as Dictionary).is_empty():
			if h.state == "down":
				stand(hs.rig)
			else:
				gallop(hs.rig, fposmod(h.travel / GALLOP_STRIDE + float(TEAM_STEP[i]), 1.0))
	if h.dust != null:
		h.dust.emitting = not parked and h.state != "down"
	# The doors open while the team is behind the gate or passing, and shut when it is gone.
	var west_open: bool = h.state == "tele" or (not parked and p.x < -9.5)
	var east_open: bool = not parked and p.x > 6.0
	for d in h.doors:
		var want := 1.0 if (west_open if d.gate == 0 else east_open) else 0.0
		var a: float = h.open[d.gate]
		a = move_toward(a, want, dt * 1.4)
		h.open[d.gate] = a
		var e := a * a * (3.0 - 2.0 * a)
		d.node.rotation.y = lerpf(d.closed, d.open, e)
	# The horn, when the gate begins to open.
	if h.state != h.get("seen", "idle"):
		if h.state == "tele" and Fx.current != null and Sfx != null:
			Sfx.play("horn", Vector3(-16.0, 2.0, -float(h.sp.track.r)), 1.0)
		h["seen"] = h.state
