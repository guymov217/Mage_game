extends "res://scripts/duel/pairs/pair_forms.gd"
## Air then Water: SPINDRIFT. Rain blown flat. It drums on whoever faces it, washes his feet out from under him and slides him back down
## the lane on his heels; it takes everything loose along, puts out every fire and washes the clouds out of the air. Where it has passed
## a RAINBOW stands over the lane for some seconds, and no fire gets through under it. The spray does not turn corners.
const Gale := preload("res://scripts/duel/pairs/gale.gd")
const RAIN := [Color("e9fbff"), Color("a9e4f7"), Color("62bfe6"), Color("3a93cf")]
const BOW := [Color("e8402e"), Color("f58a1f"), Color("f7d330"), Color("49b84a"), Color("2f86dd"), Color("6a4bc4")]
var wind: Gale
var drops: Array = []                # {at, vel, t, life, n}
var bows: Array = []                 # {at, dir, half, tall, t, life, tick}
var cloud := {}                      # the raised rain cloud
var _wet := {}                       # id -> seconds in the spray
var _took := {}
var _jet := {}
var _tick := 0.0


func start() -> void:
	wind = Gale.new(self, float(cfg.wind_mps))
	wind.shot_mps2 = float(cfg.shot_mps2)
	wind.shot_kg = float(cfg.shot_kg)
	wind.on_body = _drum
	wind.on_front = _wash
	super()


func release_look() -> Dictionary:
	return {"chunks": [RAIN[0], RAIN[1], RAIN[2]], "sparks": [RAIN[0]], "light": RAIN[1], "n": 14}


func busy() -> bool:
	return age < 0.4 or not wind.gusts.is_empty() or not bows.is_empty() or not cloud.is_empty() or not drops.is_empty()


# ------------------------------------------------------------------------------------------------ forms

func _blow(from: Vector3, dir: Vector3, half: float, far: float, secs: float, k: float, bow := true) -> Dictionary:
	var g := wind.blow(from, dir, half, far, secs, k)
	g["bow"] = bow
	cue("rain_blown", from)
	return g


func bolt() -> void:
	_blow(ev.tip, ev.aim_dir, float(cfg.cone_deg), float(cfg.far_m), float(cfg.blow_s), 1.0)


func burst() -> void:
	_blow(ev.tip, ev.aim_dir, float(cfg.burst_deg), spec.radius_m * float(cfg.burst_far_k), float(cfg.blow_s), 1.0)


func beam() -> void:
	super()


func nova() -> void:
	_blow(feet_point() + UP * 0.9, flat_aim(), 180.0, spec.radius_m, float(cfg.blow_s) * 0.7, 1.0, false)
	for i in 3:
		_arch(feet_point(), flat_aim().rotated(UP, TAU * i / 6.0), spec.radius_m * 0.62)


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		cue("rain_fall", spot)


## Rainbow after rainbow over one line, and the spray blowing out from under them: nothing that burns gets in.
func wall() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		var b := _arch(spot, flat_aim(), spec.radius_m * float(cfg.wall_k))
		b.life = spec.duration_s
		b["blows"] = true
		cue("rain_blown", spot)


## A small dark cloud that rains on one man and goes where he goes, a little slower than he runs.
func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		cloud = {"at": spot + UP * float(cfg.cloud_up_m), "t": 0.0, "tick": 0.0}
		cue("rain_fall", spot)


func imbue() -> void:
	set_coat(func(h: HitEvent, part: VoxelPart) -> void:
		if age - float(told.get("shed", -1.0)) < 0.5:
			return
		coat = maxf(0.01, coat - spec.duration_s * 0.5)
		note("shed", age)
		_blow(part.global_position, -h.velocity, float(cfg.cone_deg) * 1.4, float(cfg.far_m) * 0.6, 0.35, 0.8))
	cue("rain_fall", source.torso.global_position)


# ------------------------------------------------------------------------------------------------ the spray

func work(dt: float) -> void:
	var jet := stream(dt)
	if not jet.is_empty():
		if _jet.is_empty():
			_jet = _blow(jet.from, jet.dir, float(cfg.beam_deg), float(cfg.far_m) * 1.25, spec.duration_s, float(cfg.beam_k))
		_jet.from = jet.from
		_jet.dir = (_jet.dir as Vector3).slerp(jet.dir, minf(1.0, 7.0 * dt)).normalized()
		if fposmod(held, 0.7) < dt:
			home.play("rain_blown", jet.from, int(held * 10.0))
	elif not _jet.is_empty():
		wind.still(_jet)
		_jet = {}
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at
		trap = {}
		_blow(at + UP * 0.3, UP, 180.0, spec.radius_m * 1.5, 0.6, 1.0, false)
		_hit(f, UP + flat_aim() * 0.6, 0.6)
		_arch(at, flat_aim(), spec.radius_m)
	for g: Dictionary in wind.gusts:
		if g.bow and float(g.t) > float(g.blow) * 0.8:
			g.bow = false
			var foot := ground((g.from as Vector3) + (g.dir as Vector3).slide(UP).normalized() * wind.head(g) * float(cfg.bow_at))
			if foot.is_finite():
				_arch(foot, g.dir, float(cfg.bow_m))
	wind.step(dt)
	_rain_on(dt)
	for b: Dictionary in bows:
		_gate(b, dt)
	bows = bows.filter(func(b): return float(b.t) < float(b.life))
	_fly(dt)


func _drum(f: Fighter, way: Vector3, k: float, dt: float, _g: Dictionary) -> void:
	var id := f.get_instance_id()
	# ClothLayer keeps the strongest splash at each point. Count spray time
	# here, darkening the robe in stages instead of resending a drop per tick.
	var before := float(_wet.get(id, 0.0))
	var wet := before + dt * k
	_wet[id] = wet
	var half := float(cfg.sweep_at_s) * 0.5
	if before == 0.0 or floori(wet / half) > floori(before / half):
		_soak(f, 2.0 if wet >= half * 2.0 else (1.0 if wet >= half else 0.5))
	if not _took.has(id):
		_took[id] = true
		_hit(f, way, float(cfg.hit_k))
	var swept: bool = told.has("swept") and f.slow_timer > 0.0
	carry(f, way * float(cfg.slide_mps if swept else cfg.push_mps) * k, float(cfg.push_mps2) * k, dt)
	if float(_wet[id]) > float(cfg.sweep_at_s) and not told.has("swept") and not DuelDodge.passing(f) and f.state == "stand" and RuneTrap.claim_control(f, float(cfg.sweep_s)):
		note("swept", f)
		f.slow(float(cfg.sweep_s), float(cfg.sweep_slow))
		if f is Creature:
			f.stagger = maxf(f.stagger, float(cfg.sweep_s) * home.room.dazes(f))
		var foot := ground(f.torso.global_position)
		if foot.is_finite():
			splash(foot, -way.slide(UP).normalized() + UP, 16, 3.2, 0.11, RAIN, 0.0, 1.0)


func _hit(f: Fighter, way: Vector3, k: float) -> void:
	var part := f.torso if not f is Creature else brushes(f, f.torso.global_position - way * 3.0, 99.0)
	eats(blow(f, part, part.global_position - way * 0.2, way, budget * k, "water", "blunt"), float(cfg.sting_m))
	note("struck", f)
	pay_off(f, way.slide(UP) + UP * 0.1, float(cfg.recoil_mps) * sqrt(k), {"kind": "plaster", "colors": RAIN, "fill": 0.2, "size": 0.05, "climb_s": 0.05, "burn_s": 0.2, "linger_s": 1.6, "top": 1.0}, "water")


func _soak(f: Fighter, amount: float) -> void:
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.severed and not part.missing:
			ClothLayer.soak(f, part, part.global_position, amount)
			Matter.douse_part(part)
	for n: Node in get_tree().get_nodes_in_group("pair_payoffs"):
		if n.f == f and n.kind == "flame":
			n.douse()


## The head of the spray over the floor: fires go out, clouds come down, and what other casts have laid gets wet.
func _wash(p: Vector3, g: Dictionary) -> void:
	if not sees(g.from, p):
		return
	home.touch("water", "spray", p, 0.0, Vector3.INF, self)
	var foot := ground(p)
	if foot.is_finite():
		home.touch("water", "spray", foot + UP * 0.1, 0.0, Vector3.INF, self)
		if not told.has("washed"):
			note("washed", foot)
	for b: Breakable in Breakable.all:
		if is_instance_valid(b) and not b.broken and is_instance_valid(Matter.current) and Growth.fuel_of(b) != null and Growth.box_of(b).get_center().distance_to(p) <= 0.9:
			Matter.current.contact_prop(b, p, "water")
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.6
	q.shape = ball
	q.transform.origin = p
	q.collision_mask = MASK
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 4):
		var b := hit.collider as RigidBody3D
		if b != null and not b is VoxelPart and not b.freeze:
			b.sleeping = false
			b.apply_central_impulse((b.global_position - (g.from as Vector3)).slide(UP).normalized() * b.mass * float(cfg.prop_mps))


# ------------------------------------------------------------------------------------------------ the rainbow

func _arch(at: Vector3, dir: Vector3, half: float) -> Dictionary:
	var b := {"at": at, "dir": dir.slide(UP).normalized(), "half": half, "tall": minf(float(cfg.bow_tall_m), half * 1.25), "t": 0.0, "life": float(cfg.bow_s), "tick": 0.0, "n": bows.size()}
	bows.append(b)
	note("rainbow", at)
	return b


## Whatever crosses under it is wet: a fire goes out, a shot gives up its heat and a part of its way.
func _gate(b: Dictionary, dt: float) -> void:
	b.t = float(b.t) + dt
	if retired:
		b.life = minf(float(b.life), float(b.t) + 0.4)
	var dir: Vector3 = b.dir
	var side := dir.cross(UP)
	for p: SolidPieces.Piece in court.solid.live():
		if not p.in_flight() or p.caster == source or p.has_meta(&"under_bow"):
			continue
		var d := p.pos - (b.at as Vector3)
		var ahead := p.vel * dt * 2.0
		if d.dot(dir) * (d + ahead).dot(dir) <= 0.0 and absf(d.dot(side)) < float(b.half) and d.y < float(b.tall):
			p.set_meta(&"under_bow", true)
			p.heat = 0.0
			p.wet = 1.0
			p.vel *= float(cfg.gate_fire_k) if p.school == "fire" else float(cfg.gate_k)
			splash(p.pos, -p.vel.normalized(), 14, 2.6, 0.1, RAIN, 0.0, 1.0)
			home.play("mud_splat", p.pos, int(p.id))
			note("doused_shot", p.pos)
	b.tick = float(b.tick) - dt
	if float(b.tick) > 0.0:
		return
	b.tick = 0.25
	for i in 5:
		home.touch("water", "spray", (b.at as Vector3) + side * lerpf(-0.8, 0.8, i / 4.0) * float(b.half) + UP * 0.5, 0.0, Vector3.INF, self)
	for f: Fighter in others():
		var d := skin_at(f, (b.at as Vector3) + UP) - (b.at as Vector3)
		if absf(d.dot(dir)) < 0.8 and absf(d.dot(side)) < float(b.half):
			_soak(f, 0.25)
			if b.has("blows"):
				var off := dir * (1.0 if d.dot(dir) >= 0.0 else -1.0)
				if not _took.has(f.get_instance_id()) and not warded(f, off, f.torso.global_position, "water"):
					_took[f.get_instance_id()] = true
					_hit(f, off, 0.8)
	if b.has("blows"):
		for i in 5:
			for s in [-1.0, 1.0]:
				_drop((b.at as Vector3) + side * (rng.randf() * 2.0 - 1.0) * float(b.half) + UP * (0.2 + 1.2 * rng.randf()), dir * s * float(cfg.wind_mps) * 0.7, 0.22)


func _rain_on(dt: float) -> void:
	if cloud.is_empty():
		return
	cloud.t = float(cloud.t) + dt
	if retired or age > spec.duration_s:
		cloud = {}
		return
	var f := foe()
	if f != null:
		var over := f.torso.global_position
		over.y = cloud.at.y
		cloud.at = (cloud.at as Vector3).move_toward(over, float(cfg.cloud_mps) * dt)
	for i in 3:
		var a := rng.randf() * TAU
		_drop((cloud.at as Vector3) + Vector3(cos(a), 0, sin(a)) * float(cfg.cloud_m) * sqrt(rng.randf()), Vector3.DOWN * 9.0, 0.32)
	cloud.tick = float(cloud.tick) - dt
	if float(cloud.tick) > 0.0:
		return
	cloud.tick = float(cfg.rain_every_s)
	home.play("rain_fall", cloud.at, int(float(cloud.t) * 5.0))
	var under := ground(cloud.at, float(cfg.cloud_up_m) + 1.0)
	if under.is_finite():
		home.touch("water", "rain", under + UP * 0.2, 0.0, Vector3.INF, self)
	for g: Fighter in others():
		if flat_gap(g, cloud.at) < float(cfg.cloud_m) and sees(cloud.at, skin_at(g, cloud.at)):
			note("rained_on", g)
			_soak(g, 0.5)
			var top := (g.head if is_instance_valid(g.head) and not g.head.severed else g.torso) as VoxelPart
			if not warded(g, Vector3.DOWN, top.global_position, "water"):
				eats(blow(g, top, top.global_position + UP * top.half_ext.y, Vector3.DOWN + flat_aim() * 0.2, budget * float(cfg.rain_k), "water", "blunt"), float(cfg.sting_m))
				if not _took.has(g.get_instance_id()):
					_took[g.get_instance_id()] = true
					pay_off(g, flat_aim() + UP * 0.1, float(cfg.recoil_mps) * 0.7, {"kind": "plaster", "colors": RAIN, "fill": 0.2, "size": 0.05, "climb_s": 0.05, "burn_s": 0.2, "linger_s": 1.6, "top": 1.0}, "water")
				if g.slow_timer <= 0.0:
					g.slow(float(cfg.rain_every_s), float(cfg.rain_slow))


# ------------------------------------------------------------------------------------------------ counters

## Frost: the drops in the air fall as hail and the spray is over.
func cold(at: Vector3, r: float) -> void:
	for g: Dictionary in wind.gusts:
		if float(wind.at(g, at)[0]) > 0.0:
			wind.still(g)
			note("froze_out", at)
	for b: Dictionary in bows:
		if (b.at as Vector3).distance_to(at) < r + float(b.half):
			b.life = minf(float(b.life), float(b.t) + 0.2)
			note("froze_out", at)


func water(_at: Vector3, _r: float) -> void: pass


func gust(at: Vector3, r: float) -> void:
	for g: Dictionary in wind.gusts:
		if float(wind.at(g, at)[0]) > 0.0:
			wind.still(g)
	if not cloud.is_empty() and (cloud.at as Vector3).slide(UP).distance_to(at.slide(UP)) < r + 1.0:
		cloud = {}
		note("scattered", at)


## Fire makes steam of a rainbow: both are gone.
func flame(at: Vector3, r: float) -> void:
	for b: Dictionary in bows:
		var d := at - (b.at as Vector3)
		if absf(d.dot(b.dir)) < r + 0.3 and absf(d.dot((b.dir as Vector3).cross(UP))) < float(b.half) and d.y < float(b.tall):
			note("doused", at)
			cue("steam_hiss", at)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for g: Dictionary in wind.gusts:
		if float(wind.at(g, at)[0]) > 0.0:
			return at + (g.dir as Vector3).cross(UP) * 0.3
	return cloud.at if not cloud.is_empty() and near_flat(cloud.at, at, float(cfg.cloud_m)) else Vector3.INF


# ------------------------------------------------------------------------------------------------ the look

func _drop(at: Vector3, vel: Vector3, life: float) -> void:
	if vox != null and drops.size() < 260:
		drops.append({"at": at, "vel": vel, "t": 0.0, "life": life, "n": drops.size() + int(age * 60.0)})


func _fly(dt: float) -> void:
	if vox == null:
		return
	for g: Dictionary in wind.gusts:
		if float(g.t) <= float(g.blow):
			for i in int(cfg.drops):
				var a := rng.randf() * TAU
				var d: Vector3 = g.dir
				if g.ring:
					d = Vector3(cos(a), 0.1 * rng.randf(), sin(a))
				else:
					var s := d.cross(UP).normalized()
					d = d.rotated(s, (rng.randf() - 0.5) * float(g.half) * 1.1).rotated(UP, (rng.randf() - 0.5) * float(g.half) * 1.9)
				_drop((g.from as Vector3) + d * (0.3 + rng.randf() * 0.5), d * float(cfg.wind_mps) * (0.95 + 0.3 * rng.randf()), float(g.far) / float(cfg.wind_mps))
	var men := others()
	for p: Dictionary in drops:
		p.t = float(p.t) + dt
		p.at += (p.vel as Vector3) * dt
		for f: Fighter in men:
			var d: Vector3 = (p.at as Vector3) - f.torso.global_position
			if absf(d.y) < 0.95 and d.slide(UP).length() < 0.3:       # (it breaks on him: behind him it is dry)
				if int(p.n) % 3 == 0:
					fling(p.at, -(p.vel as Vector3) * 0.12 + Vector3(rng.randf() - 0.5, rng.randf(), rng.randf() - 0.5) * 2.2, 0.07, RAIN[int(p.n) % 3], 0.0, 0.5, 1.0)
				p.t = p.life
	drops = drops.filter(func(p): return float(p.t) < float(p.life))


func paint(out: Array) -> void:
	for p: Dictionary in drops:           # long flat streaks, never flakes
		var d := (p.vel as Vector3).normalized()
		for j in 4:
			out.append(VoxelShape.cube((p.at as Vector3) - d * 0.075 * j, 0.062 - 0.008 * j, RAIN[(int(p.n) + j) % 4], 0.0, 1.0, 1.0))
	for b: Dictionary in bows:
		var up := clampf(float(b.t) * 2.2, 0.0, 1.0)
		var fade := clampf((float(b.life) - float(b.t)) * 1.5, 0.0, 1.0)
		var side := (b.dir as Vector3).cross(UP)
		var n := int(PI * float(b.half) / 0.13)
		for i in int(n * up) + 1:
			var a := PI * i / n
			for c in 6:
				var r := 1.0 - 0.055 * c
				out.append(VoxelShape.cube((b.at as Vector3) - side * cos(a) * float(b.half) * r + UP * sin(a) * (float(b.tall) - 0.13 * c), 0.125 * fade, BOW[c], 1.25))
	if not cloud.is_empty():
		var u := clampf(float(cloud.t) * 3.0, 0.0, 1.0) * clampf((spec.duration_s - age) * 2.0, 0.0, 1.0)
		for i in 70:
			var y := 1.0 - 2.0 * (i + 0.5) / 70.0
			var a := i * 2.39996 + age * 0.3
			var s := sqrt(1.0 - y * y)
			out.append(VoxelShape.cube((cloud.at as Vector3) + Vector3(cos(a) * s * float(cfg.cloud_m) * 1.1, y * 0.28 + 0.05 * sin(age * 2.0 + i), sin(a) * s * float(cfg.cloud_m) * 1.1), (0.26 + 0.14 * rnd(i, 1)) * u, [Color("5c6b7c"), Color("708092"), Color("4a5768"), Color("8a99a8")][int((y + 1.0) * 1.9 + rnd(i, 2) * 0.5) % 4], 0.0))
	if not trap.is_empty():
		for i in 24:
			var a := i * 2.39996
			var d := sqrt((i + 0.5) / 24.0) * float(trap.r) * 0.9
			out.append(VoxelShape.cube((trap.at as Vector3) + Vector3(cos(a) * d, 0.02 + 0.1 * absf(sin(age * 3.0 + i)), sin(a) * d), 0.075, BOW[i % 6] if i % 4 == 0 else RAIN[i % 4], 0.0, 1.0, 1.0))
	if coat > 0.0:
		for i in 60:
			var a := TAU * rnd(i, 1) + age * 1.8
			var v := fposmod(rnd(i, 2) + age * 0.35, 1.0)
			out.append(VoxelShape.cube(feet_point() + Vector3(cos(a), 0, sin(a)) * (0.5 + 0.12 * rnd(i, 3)) + UP * (0.15 + 1.6 * v), 0.07, RAIN[i % 4], 0.0, 1.0, 1.0))
