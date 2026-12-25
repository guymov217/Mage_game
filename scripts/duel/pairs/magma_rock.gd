extends "res://scripts/duel/pairs/pair_forms.gd"
## Earth then Fire: MAGMA that rolls. A boulder of half-molten stone with a weight and a speed of its own: it falls, rolls,
## bounces off walls and off a Ward, knocks a man aside and goes on slower, and drips a burning lane behind it. Where it comes
## to rest it slumps into a pool. Anything can send it another way: wind, a blow, a kick from the next boulder. Water makes it
## a cold stone that only bruises and soon falls apart.
const MELT := [Color("ffe08a"), Color("ff9a22"), Color("f25c10"), Color("b8300a")]
const ROCK := [Color("5c4a3e"), Color("6f5a4a"), Color("463830"), Color("80685a")]
const ASH := [Color("77736f"), Color("8b8783"), Color("625f5c")]
var balls: Array = []                # {at, vel, r, turn: Basis, hot, k, t, laid, met, rest, sink, n}
var lane: Zone
var pillar := {}
var mat: VoxelShape
var _tick := 0.0
var _next := {}
var _draw := 0


func start() -> void:
	lane = Zone.new(self, 3.0)
	if DisplayServer.get_name() != "headless":
		mat = VoxelShape.new()
		mat.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(mat)
	super()


func release_look() -> Dictionary:
	return {"chunks": [ROCK[0], ROCK[1], MELT[2]], "sparks": [MELT[1], MELT[2]], "light": MELT[1], "n": 18}


func busy() -> bool: return age < 0.4 or not balls.is_empty() or not lane.cells.is_empty() or not pillar.is_empty()


func glows() -> Array:
	var out := []
	for b: Dictionary in balls:
		if b.hot and not b.rest:
			out.append({"at": b.at, "c": MELT[1], "e": 2.4, "r": 3.2})
	if out.is_empty() and not lane.cells.is_empty():
		out.append({"at": lane.middle() + UP * 0.4, "c": MELT[2], "e": 1.4, "r": 3.0})
	return out


# ------------------------------------------------------------------------------------------------ forms

func _launch(at: Vector3, vel: Vector3, r: float, k: float, rest := false) -> Dictionary:
	var b := {"at": at, "vel": vel, "r": r, "turn": Basis.IDENTITY, "hot": true, "k": k, "t": 0.0, "laid": at, "met": {}, "rest": rest, "sink": 0.0, "n": balls.size() + cast_id, "floor": false}
	balls.append(b)
	return b


func bolt() -> void:
	var d := flat_aim()
	var v := d * float(cfg.roll_mps) - UP * float(cfg.drop_mps)
	var up := ev.lock_point.y - feet_point().y
	if up > float(cfg.lob_from_m):       # (what hangs in the air, or stands on something: it is lobbed there)
		var t := maxf(0.25, (ev.lock_point - ev.tip).slide(UP).length() / float(cfg.roll_mps))
		v.y = minf(float(cfg.lob_mps), (ev.lock_point.y - ev.tip.y) / t + 4.9 * t)
	_launch(ev.tip + d * 0.2, v, by_size("rock_m"), 1.0)
	cue("rock_roll", ev.tip)


func burst() -> void:
	for s in 3:
		var d := flat_aim().rotated(UP, deg_to_rad(float(cfg.fan_deg)) * (s - 1))
		_launch(ev.tip + d * 0.2, d * float(cfg.roll_mps) * 0.9, by_size("rock_m") * 0.66, 0.42)
	cue("rock_roll", ev.tip)


func nova() -> void:
	var c := source.torso.global_position
	var n := int(cfg.nova_n)
	for i in n:
		var d := flat_aim().rotated(UP, TAU * i / n)
		if sees(c, c + d * 0.8):
			_launch(c + d * 0.75 - UP * 0.4, d * float(cfg.roll_mps) * 0.75, by_size("rock_m") * 0.6, 0.45)
	cue("rock_roll", c)


## Five boulders in a row, at rest. A shot is stopped by the one it meets, and that one starts to roll the way it was struck.
func wall() -> void:
	lasting = true
	for foot: Vector3 in row(int(cfg.wall_n), spec.radius_m * float(cfg.wall_k)):
		_launch(foot + UP * (float(cfg.wall_rock_m) + 0.02), Vector3.ZERO, float(cfg.wall_rock_m), 0.6, true)
	cue("chunk_rise", spot_ahead())


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		cue("chunk_rise", spot)


## A chimney of stone that lets a boulder fall off its lip, again and again, toward whoever is there.
func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		pillar = {"at": spot, "next": age + 0.9, "left": int(cfg.pillar_n)}
		cue("chunk_rise", spot)


## Hot plates on his back and arms. A blow knocks them loose and they roll at whoever struck it.
func imbue() -> void:
	set_coat(func(h: HitEvent, part: VoxelPart) -> void:
		coat = 0.0
		note("shed")
		var way := (-h.velocity).slide(UP).normalized()
		for s in 2:
			var d := way.rotated(UP, 0.18 * (s * 2 - 1))
			_launch(part.global_position + d * 0.6, d * float(cfg.roll_mps) * 0.85, by_size("rock_m") * 0.6, 0.4)
		cue("rock_roll", part.global_position))
	cue("chunk_rise", source.torso.global_position)


func beam() -> void:
	super()
	cue("rock_roll", ev.tip)


# ------------------------------------------------------------------------------------------------ the boulder

func work(dt: float) -> void:
	lane.grow(dt)
	_tick -= dt
	var jet := stream(dt)
	if not jet.is_empty() and _tick <= 0.0:
		_tick = float(cfg.beam_every_s)
		var d: Vector3 = (jet.dir as Vector3).rotated(UP, 0.07 * sin(age * 17.0))
		_launch(jet.from + d * 0.25, d * float(cfg.roll_mps) * 1.15, by_size("rock_m") * 0.4, _tick / spec.duration_s * 1.1)
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at
		trap = {}
		cue("magma_crack", at)
		splash(at, UP, 20, 4.5, 0.15, ROCK)
		# The floor cracks open under him and the boulder comes up through it.
		var b := _launch(at + UP * 0.1, UP * float(cfg.up_mps) + flat_aim() * 1.5, by_size("rock_m") * 1.1, 1.0)
		b.t = 0.0
	if not pillar.is_empty():
		_ooze()
	for i in balls.size():
		var b: Dictionary = balls[i]
		b.t = float(b.t) + dt
		if b.rest:
			_rest(b, dt)
		else:
			_roll(b, dt)
		for j in range(i + 1, balls.size()):
			_knock(b, balls[j])
	balls = balls.filter(func(b): return float(b.sink) < 1.0)
	_burn(dt)
	var old := float(cfg.lane_s)
	for k: Vector2i in lane.cells.keys():
		if float(lane.cells[k].t) > old * (0.8 + 0.4 * rnd(int(lane.cells[k].n), 1)) or (retired and float(lane.cells[k].t) > 0.5):
			lane.cells.erase(k)


func _roll(b: Dictionary, dt: float) -> void:
	var r := float(b.r)
	var v: Vector3 = b.vel
	v += Vector3.DOWN * 9.8 * dt
	var space := get_world_3d().direct_space_state
	# What it runs into: walls, steps, furniture. It bounces with a part of its speed and keeps the rest along the wall.
	var flat := v.slide(UP)
	if flat.length() > 0.2:
		for h in [0.0, 0.55]:
			var from: Vector3 = (b.at as Vector3) + UP * r * h
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + flat * dt + flat.normalized() * r, MASK))
			if hit.is_empty() or (hit.normal as Vector3).y > 0.6:
				continue
			var n: Vector3 = (hit.normal as Vector3).slide(UP).normalized()
			if v.dot(n) < 0.0:
				var into := -v.dot(n)
				v += n * into * (1.0 + float(cfg.bounce_k))
				var thing := SolidPieces.breakable_of(hit.collider)
				if thing != null:
					thing.struck(hit.position, float(cfg.prop_J) * float(b.k) * into / float(cfg.roll_mps), -n)
				if into > 1.5:
					home.play("rock_knock", hit.position, int(b.n))
					splash(hit.position, n, 8, 2.5, 0.1, MELT if b.hot else ASH, 1.5 if b.hot else 0.0)
					note("bounced", hit.position)
			break
	var foot := space.intersect_ray(PhysicsRayQueryParameters3D.create(b.at + UP * 0.05, (b.at as Vector3) + UP * minf(0.0, v.y * dt) - UP * r, MASK))
	b.floor = not foot.is_empty() and v.y <= 0.5
	if b.floor:
		if v.y < -2.5:
			home.play("rock_knock", foot.position, int(b.n))
			home.scar.mark(foot.position, r, "char")
			v.y = -v.y * 0.22
		else:
			v.y = 0.0
		b.at.y = float(foot.position.y) + r
		v += (foot.normal as Vector3).slide(UP) * 9.8 * 0.7 * dt      # (it runs downhill)
		v -= v.slide(UP).normalized() * minf(v.slide(UP).length(), float(cfg.slow_mps2) * dt)
		if b.hot and (b.laid as Vector3).distance_to(foot.position) > float(cfg.drip_m):
			b.laid = foot.position
			lane.pour(foot.position, maxf(0.21, r * 0.6))
	b.at += v * dt
	b.vel = v
	var axis := UP.cross(v)
	if axis.length() > 0.1:
		b.turn = (Basis(axis.normalized(), v.slide(UP).length() * dt / r) * (b.turn as Basis)).orthonormalized()
	_strikes(b)
	if (b.floor and v.length() < float(cfg.rest_mps)) or float(b.t) > float(cfg.roll_s) or b.at.y < -20.0:
		_slump(b)


## A body in its way. The stone gives it a share of its own momentum and goes on with what is left.
func _strikes(b: Dictionary) -> void:
	for f: Fighter in others() + ([source] if source.alive and float(b.t) > 0.4 else []):
		var v: Vector3 = b.vel
		if f == source or b.met.has(f.get_instance_id()):
			# (it goes round him, never through)
			var touch := brushes(f, b.at, float(b.r) * 0.95)
			if touch != null:
				var away := ((b.at as Vector3) - touch.global_position).slide(UP)
				away = away.normalized() if away.length() > 0.02 else flat_aim().cross(UP)
				b.at += away * 0.03
				b.vel = v - away * minf(0.0, v.dot(away))
			continue
		if v.length() < float(cfg.soft_mps):
			continue
		var part := brushes(f, b.at, float(b.r) + 0.03)
		if part == null or DuelDodge.passing(f):
			continue
		b.met[f.get_instance_id()] = true
		var way := v.normalized()
		if warded(f, way, b.at, "earth"):
			b.vel = v.bounce(-way) * 0.5
			b.met.clear()
			home.play("rock_knock", b.at, int(b.n))
			continue
		var hard := clampf(v.length() / float(cfg.roll_mps), 0.3, 1.2) * float(b.k)
		var out := (part.global_position - (b.at as Vector3)).normalized()
		var at := (b.at as Vector3) + out * float(b.r)
		blow(f, part, at, (way + out * 0.4).normalized(), budget * float(cfg.blow_k) * hard, "earth", "blunt")
		if b.hot:
			blow(f, part, at, way, budget * (1.0 - float(cfg.blow_k)) * hard, "fire", "burn", float(cfg.heat) * minf(1.0, hard))
		splash(at, -way, 16, 3.6, 0.12, MELT + ROCK if b.hot else ASH, 1.4 if b.hot else 0.0)
		note("struck", f)
		cue("rock_knock", at)
		pay_off(f, way.slide(UP) + UP * 0.12, float(cfg.recoil_mps) * sqrt(minf(1.0, hard)), {"kind": "plaster", "colors": MELT if b.hot else ASH, "cold": ROCK if b.hot else ASH, "emit": 1.5 if b.hot else 0.0,
			"fill": 0.3 * minf(1.0, hard + 0.3), "size": 0.1, "climb_s": 0.06, "burn_s": 1.1, "linger_s": 2.2, "top": 0.7}, "earth")
		var side := way.cross(UP) * (1.0 if way.cross(UP).dot(out) < 0.0 else -1.0)
		b.vel = v * float(cfg.keep_k) + side * v.length() * 0.35


func _knock(a: Dictionary, b: Dictionary) -> void:
	var d: Vector3 = (b.at as Vector3) - (a.at as Vector3)
	var gap := d.length() - float(a.r) - float(b.r)
	if gap >= 0.0 or d.length() < 0.01:
		return
	var n := d.normalized()
	var va := (a.vel as Vector3).dot(n)
	var vb := (b.vel as Vector3).dot(n)
	if va - vb > 0.4:
		var ma := pow(float(a.r), 3.0)
		var mb := pow(float(b.r), 3.0)
		var J := 1.5 * (va - vb) * ma * mb / (ma + mb)
		a.vel -= n * J / ma
		b.vel += n * J / mb
		b.rest = false
		a.rest = false
		home.play("rock_knock", (a.at as Vector3) + n * float(a.r), int(b.n))


## A boulder of the Wall waits: a shot, a shove or a foe's hand sends it off.
func _rest(b: Dictionary, _dt: float) -> void:
	if retired or age > spec.duration_s:
		_slump(b)
		return
	for p: SolidPieces.Piece in court.solid.live():
		if p.caster != source and p.in_flight() and Geometry3D.get_closest_point_to_segment(b.at, p.prev, p.pos).distance_to(b.at) < float(b.r) + p.radius + 0.05:
			var way := p.vel.slide(UP).normalized()
			b.vel = way * clampf(p.mass_kg * p.vel.length() * float(cfg.kick_k), 2.0, float(cfg.roll_mps) * 0.7)
			b.rest = false
			splash(p.pos, -way, 12, 3.0, 0.1, ROCK + MELT, 0.8)
			p.state = SolidPieces.GONE
			note("stopped", p.pos)
			cue("rock_knock", b.at)
			return
	for f: Fighter in others():
		if flat_gap(f, b.at) < float(b.r) + float(cfg.wall_near_m) and not f.in_air():
			var to := (f.torso.global_position - (b.at as Vector3)).slide(UP).normalized()
			b.vel = to * float(cfg.roll_mps) * 0.5
			b.rest = false
			note("rolled_at", f)
			cue("rock_roll", b.at)
			return


## It stops, and what held it together runs out on the floor.
func _slump(b: Dictionary) -> void:
	b.rest = false
	b.vel = Vector3.ZERO
	b.sink = 1.0
	var foot := ground(b.at)
	if not foot.is_finite():
		return
	if b.hot:
		lane.pour(foot, float(b.r) * float(cfg.slump_k))
		home.scar.mark(foot, float(b.r) * 1.6, "char")
		note("pool", foot)
		cue("magma_pour", foot)
	splash(foot + UP * float(b.r), UP, 14, 2.2, float(b.r) * 0.55, ROCK if b.hot else ASH)


func _burn(_dt: float) -> void:
	if lane.cells.is_empty():
		return
	for f: Fighter in others():
		if float(_next.get(f.get_instance_id(), 0.0)) > age or lane.under(f).is_empty() or DuelDodge.passing(f):
			continue
		_next[f.get_instance_id()] = age + float(cfg.bite_s)
		var limb := leg(f)
		blow(f, limb, limb.global_position - UP * limb.half_ext.y * 0.7, UP, budget * float(cfg.bite_k), "fire", "burn", float(cfg.heat) * 0.6)
		note("in_lane", f)
		cue("steam_hiss", limb.global_position)


func _ooze() -> void:
	if retired or int(pillar.left) <= 0 or age > spec.duration_s + 2.0:
		if age > float(pillar.next) - 0.4:
			splash(pillar.at + UP * 0.8, UP, 26, 2.6, 0.2, ROCK)
			pillar = {}
		return
	if age < float(pillar.next):
		return
	pillar.next = age + float(cfg.pillar_s)
	pillar.left = int(pillar.left) - 1
	var f := foe()
	var way := (f.torso.global_position - (pillar.at as Vector3)).slide(UP).normalized() if f != null else flat_aim()
	var lip: Vector3 = pillar.at + UP * float(cfg.pillar_m) + way * 0.35
	var mps := float(cfg.roll_mps) * 0.7
	if f != null:       # (whoever stands under the lip has it dropped on him, not rolled over his head)
		var fall := sqrt(2.0 * float(cfg.pillar_m) / 9.8)
		var to := (f.torso.global_position + f.torso.linear_velocity * fall - lip).slide(UP)
		way = to.normalized() if to.length() > 0.05 else way
		mps = clampf(to.length() / fall, 1.0, mps)
	_launch(lip, way * mps, by_size("rock_m") * 0.75, 0.5)
	cue("rock_roll", pillar.at)


# ------------------------------------------------------------------------------------------------ counters

func water(at: Vector3, r: float) -> void:
	for b: Dictionary in balls:
		if b.hot and (b.at as Vector3).distance_to(at) < r + float(b.r) + 0.3:
			b.hot = false
			b.vel *= 0.55
			b.t = maxf(float(b.t), float(cfg.roll_s) - 1.5)
			note("cooled", b.at)
			cue("steam_hiss", b.at)
			for i in 8:
				fling(b.at + Vector3(rnd(i, 1) - 0.5, 0.3, rnd(i, 2) - 0.5) * 0.5, UP * 2.0, 0.17, Color("e6ecef"), 0.0, 0.8)
	for k: Vector2i in lane.around(at, r):
		lane.cells.erase(k)


func gust(at: Vector3, r: float) -> void:
	_shove(at, r + 0.6, float(cfg.roll_mps) * 0.8)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	if school in ["earth", "metal", "telekinesis", "sound", "ice"] and energy > 4.0:
		_shove(at, r, clampf(energy * 0.08, 2.0, float(cfg.roll_mps) * 0.8), from)


func _shove(at: Vector3, r: float, mps: float, from := Vector3.INF) -> void:
	for b: Dictionary in balls:
		var d := ((b.at as Vector3) - (from if from.is_finite() else at)).slide(UP)
		if (b.at as Vector3).distance_to(at) < r + float(b.r):
			b.vel = (b.vel as Vector3) * 0.3 + (d.normalized() if d.length() > 0.05 else flat_aim()) * mps
			b.rest = false
			b.met.clear()
			note("sent_off", b.at)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for b: Dictionary in balls:
		if b.rest:
			if near_flat(b.at, at, float(b.r) + float(cfg.wall_near_m)):
				return b.at
			continue
		# (the way it is about to take)
		var on := Geometry3D.get_closest_point_to_segment(at, b.at, (b.at as Vector3) + (b.vel as Vector3).slide(UP) * float(cfg.shy_s))
		if (on - at).slide(UP).length() < float(b.r) + 0.45:
			return on
	return lane.near(at, float(cfg.shy_m))


# ------------------------------------------------------------------------------------------------ the look

func paint(out: Array) -> void:
	_draw += 1
	if mat != null and _draw % 2 == 0:
		var flat := []
		_drips(flat)
		mat.set_cubes(flat)
	for b: Dictionary in balls:
		_boulder(out, b)
	if not trap.is_empty():
		_cracks(out)
	if not pillar.is_empty():
		_pillar(out)
	if coat > 0.0:
		_plates(out)


## A rough ball of stone lumps with fire in the joints, turning as it rolls. It sags wide while it rests.
func _boulder(out: Array, b: Dictionary) -> void:
	var r := float(b.r)
	var grain := minf(r * 0.5, float(cfg.grain_m))      # (a bigger boulder has more voxels, not bigger ones)
	var size := grain
	var grow := minf(1.0, float(b.t) * 6.0 + 0.3)
	var squat := 0.86 + 0.06 * sin(age * 4.0 + int(b.n)) if b.rest else 1.0
	for c: Vector3 in VoxelShape.shell_cells(Vector3.ONE * r * 0.92, grain * 0.92):
		var id := hash(Vector3i(c * 40.0)) & 0xfff
		var joint := id % 100 < 34
		var at := (b.turn as Basis) * (c * (1.0 + (0.0 if joint else 0.13 * rnd(id, 2)))) * grow
		at.y *= squat
		var pulse := 1.3 + 0.5 * sin(age * 6.0 + id)
		out.append(VoxelShape.cube((b.at as Vector3) + at, size * (0.92 if joint else 1.06) * grow, (MELT[id % 4] if b.hot else ASH[2]) if joint else ((ROCK[id % 4] if b.hot else ASH[id % 3])), pulse if joint and b.hot else 0.0))
	if b.hot:
		for i in 5:
			var u := fposmod(float(b.t) * 2.3 + i * 0.21, 1.0)
			var a := i * 2.4 + int(b.n)
			out.append(VoxelShape.cube((b.at as Vector3) + Vector3(cos(a) * r * 0.9, r * 0.2 - 1.6 * r * u * u, sin(a) * r * 0.9), 0.11 * (1.0 - 0.5 * u), MELT[i % 3], 1.7))


func _drips(out: Array) -> void:
	for k: Vector2i in lane.cells:
		var c: Dictionary = lane.cells[k]
		var n := int(c.n)
		var u := clampf(float(c.t) / float(cfg.lane_s), 0.0, 1.0)
		var at := lane.place(k)
		var hot := clampf(1.3 - u * 1.4 + 0.2 * sin(age * 5.0 + n), 0.0, 1.0)
		out.append(VoxelShape.cube(at + UP * -0.03, Zone.CELL, (ROCK[2] as Color).lerp(MELT[n % 4], hot), 1.6 * hot))
		if n % 4 == 0 and hot > 0.35:     # (it burns: short tongues over the lane)
			var w := fposmod(age * 1.7 + n * 0.013, 1.0)
			out.append(VoxelShape.cube(at + UP * (0.08 + 0.32 * w), 0.14 * (1.0 - w), MELT[clampi(int(w * 4.0), 0, 3)], 1.5))
		elif n % 7 == 0:
			out.append(VoxelShape.cube(at + UP * 0.05, 0.13, ROCK[n % 4], 0.0))


func _cracks(out: Array) -> void:
	var r := float(trap.r)
	var k := clampf(age * 3.0, 0.0, 1.0)
	for i in 7:
		var a := TAU * i / 7.0
		for j in 6:
			var u := (j + 0.5) / 6.0
			if u > k:
				break
			var at: Vector3 = trap.at + Vector3(cos(a + 0.35 * sin(j * 2.0 + i)), 0, sin(a + 0.35 * sin(j * 2.0 + i))) * r * u
			out.append(VoxelShape.cube(at + UP * 0.0, 0.13 * (1.1 - 0.6 * u), MELT[(i + j) % 4], 1.0 + 0.5 * sin(age * 3.0 + j)))
	for i in 16:       # (a crust that swells over something round)
		var a := i * 2.4
		var u := sqrt((i + 0.5) / 16.0)
		out.append(VoxelShape.cube(trap.at + Vector3(cos(a) * r * 0.5 * u, 0.12 * (1.0 - u) * (1.0 + 0.2 * sin(age * 3.0)), sin(a) * r * 0.5 * u), 0.2, ROCK[i % 4], 0.0))


func _pillar(out: Array) -> void:
	var tall := float(cfg.pillar_m) * clampf(age * 2.2, 0.0, 1.0)
	var swell := clampf(1.0 - (float(pillar.next) - age) / 0.6, 0.0, 1.0)
	for j in 10:
		var u := j / 9.0
		var r := 0.42 - 0.12 * sin(u * PI)
		for i in 9:
			var a := TAU * i / 9.0 + j * 0.3
			var vein := (i + j * 2) % 9 == 0
			out.append(VoxelShape.cube(pillar.at + Vector3(cos(a) * r, tall * u, sin(a) * r), 0.24, MELT[1] if vein else ROCK[(i * 2 + j) % 4], 1.0 + swell if vein else 0.0))
	if int(pillar.left) > 0:
		_boulder(out, {"at": pillar.at + UP * (tall + 0.1 + 0.2 * swell), "r": by_size("rock_m") * 0.75 * (0.4 + 0.6 * swell), "turn": Basis.IDENTITY, "hot": true, "t": 1.0, "rest": true, "n": 3})


func _plates(out: Array) -> void:
	var k := clampf(age * 4.0, 0.0, 1.0) * clampf(coat * 2.0, 0.0, 1.0)
	for nm in ["torso", "upperArmL", "upperArmR"]:
		var p: VoxelPart = source.by_name.get(nm, source.torso if nm == "torso" else null)
		if not is_instance_valid(p) or p.severed:
			continue
		var t := p.global_transform.orthonormalized()
		for i in 12:
			var a := TAU * rnd(i, 1)
			var y := lerpf(-0.8, 0.8, (i + 0.5) / 12.0)
			var hot := i % 4 == 0
			out.append(VoxelShape.cube(t * Vector3(cos(a) * (p.half_ext.x + 0.05), y * p.half_ext.y, sin(a) * (p.half_ext.z + 0.05)), 0.13 * k, MELT[i % 3] if hot else ROCK[i % 4], 1.3 if hot else 0.0))

