extends "res://scripts/duel/pairs/pair_forms.gd"
## Air then Ice: BLIZZARD, driven. A wind full of snow comes from the wand and goes one way. It pushes, it cannot be seen through, and
## what it cannot push it buries: snow packs on the side of a man that faces it, thicker with every moment he stands in it, till his
## legs are done. Whatever flies against it is blown back. Behind it the floor is glass, and where it ends there is a drift.
const WHITE := [Color("fcfeff"), Color("e6f1f8"), Color("cfe2ee"), Color("b3cfe0")]
var gusts: Array = []                # {from, dir, half, far, t, blow, k, ring}
var drifts: Array = []               # {at, tall, t, r}
var bank := {}                       # the wall: {at, dir, tall, wide}
var slide := {}                      # the raised cornice: {at, dir, t, gone}
var _in := {}                        # id -> seconds in the wind
var _took := {}
var _tick := 0.0
var _iced := 0.0


func start() -> void:
	make_ice(float(cfg.ice_s), 12.0)
	make_snow(_air)
	super()


func release_look() -> Dictionary:
	return {"chunks": [WHITE[0], WHITE[1], WHITE[2]], "sparks": [WHITE[0]], "light": Color("dff2fc"), "n": 12}


func busy() -> bool:
	return age < 0.4 or not gusts.is_empty() or not drifts.is_empty() or not bank.is_empty() or not slide.is_empty()


# ------------------------------------------------------------------------------------------------ forms

func _blow_out(from: Vector3, dir: Vector3, half_deg: float, far: float, secs: float, k: float) -> Dictionary:
	var g := {"from": from, "dir": dir.normalized(), "half": deg_to_rad(half_deg), "far": far, "t": 0.0, "blow": secs, "k": k, "ring": half_deg >= 180.0, "iced": 0.6}
	gusts.append(g)
	return g


func bolt() -> void:
	_blow_out(ev.tip, ev.aim_dir, float(cfg.cone_deg), float(cfg.far_m), float(cfg.blow_s), 1.0)
	cue("snow_wind", ev.tip)


func burst() -> void:
	_blow_out(ev.tip, ev.aim_dir, float(cfg.burst_deg), spec.radius_m * float(cfg.burst_far_k), float(cfg.blow_s) * 0.8, 1.0)
	cue("snow_wind", ev.tip)


func beam() -> void:
	super()
	cue("snow_wind", ev.tip)


func nova() -> void:
	_blow_out(feet_point() + UP * 0.9, flat_aim(), 180.0, spec.radius_m, float(cfg.blow_s) * 0.6, 1.0)
	cue("snow_wind", feet_point())


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		drifts.append({"at": spot, "tall": 0.12, "t": 0.0, "r": spec.radius_m, "life": spec.duration_s})
		cue("snow_wind", spot)


## A bank of snow as wide as a lane and as high as a man's chest, and the wind is behind it: it walks. Shots sink into it.
func wall() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		bank = {"at": spot, "dir": flat_aim(), "tall": float(cfg.bank_tall_m), "wide": spec.radius_m * float(cfg.bank_k)}
		cue("snow_wind", spot)


## A cornice: it stands over him a moment, and then the whole of it comes down and runs.
func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		var f := foe()
		var way := (f.torso.global_position - spot).slide(UP) if f != null else flat_aim()
		slide = {"at": spot, "dir": way.normalized() if way.length() > 0.1 else flat_aim(), "t": 0.0, "gone": 0.0, "seen": {}}
		cue("snow_wind", spot)


func imbue() -> void:
	set_coat(func(h: HitEvent, part: VoxelPart) -> void:
		if age - float(told.get("shed", -1.0)) < 0.5:
			return
		coat = maxf(0.01, coat - spec.duration_s * 0.5)
		note("shed", age)
		_blow_out(part.global_position, -h.velocity, float(cfg.cone_deg) * 1.3, float(cfg.far_m) * 0.7, 0.35, 0.5)
		cue("snow_wind", part.global_position))
	cue("snow_wind", source.torso.global_position)


# ------------------------------------------------------------------------------------------------ the wind

## How hard gust `g` blows at `at`, 0..1, and which way: [k, way]. Its head runs out at wind_mps and its tail follows.
func _at(g: Dictionary, at: Vector3) -> Array:
	var d := at - (g.from as Vector3)
	if g.ring:
		if absf(d.y) > 1.5:
			return [0.0, UP]
		d = d.slide(UP)
	var far := d.length()
	var way := d / maxf(0.01, far)
	var head := float(g.t) * float(cfg.wind_mps)
	var tail := (float(g.t) - float(g.blow)) * float(cfg.wind_mps)
	if far > float(g.far) or far > head or far < tail or (not g.ring and far > 0.6 and way.angle_to(g.dir) > float(g.half)):
		return [0.0, way]
	return [float(g.k) * lerpf(1.0, 0.55, far / float(g.far)), way if g.ring else (way + (g.dir as Vector3)).normalized()]


func _air(p: Dictionary) -> Vector3:
	var v := Vector3(sin(int(p.n) * 1.7 + float(p.t) * 5.0), -0.7, cos(int(p.n) * 2.3 + float(p.t) * 4.0)) * 0.8
	for g: Dictionary in gusts:
		var w := _at(g, p.at)
		if float(w[0]) > 0.0:
			v = (w[1] as Vector3) * float(cfg.wind_mps) * 0.95 + Vector3(0, 0.9 * sin(int(p.n) + float(p.t) * 9.0), 0)
	return v


func work(dt: float) -> void:
	var jet := stream(dt)
	if not jet.is_empty():
		_tick -= dt
		if gusts.is_empty():
			_blow_out(jet.from, jet.dir, float(cfg.beam_deg), float(cfg.far_m) * 1.25, spec.duration_s, float(cfg.beam_k))
		gusts[0].from = jet.from
		gusts[0].dir = (gusts[0].dir as Vector3).slerp(jet.dir, minf(1.0, 7.0 * dt)).normalized()
		if fposmod(held, 0.7) < dt:
			cue("snow_wind", jet.from)
	elif spec.form == "beam" and not gusts.is_empty():
		gusts[0].blow = minf(float(gusts[0].blow), float(gusts[0].t))
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at
		trap = {}
		cue("snow_wind", at)
		_blow_out(at + UP * 0.5, flat_aim(), 180.0, spec.radius_m * 1.6, 0.6, 1.1)
		blow(f, leg(f), leg(f).global_position - UP * 0.1, UP + flat_aim(), budget * 0.4, "ice", "blunt")
	for g: Dictionary in gusts:
		g.t = float(g.t) + dt
		_drive(g, dt)
	gusts = gusts.filter(func(g): return (float(g.t) - float(g.blow)) * float(cfg.wind_mps) < float(g.far))
	for d: Dictionary in drifts:
		d.t = float(d.t) + dt
	drifts = drifts.filter(func(d): return float(d.t) < float(d.life) and not (retired and float(d.t) > 1.0))
	if not bank.is_empty():
		_walk(dt)
	if not slide.is_empty():
		_come_down(dt)
	_wade()


func _drive(g: Dictionary, dt: float) -> void:
	_emit(g)
	for f: Fighter in others():
		var id := f.get_instance_id()
		var at := f.torso.global_position
		var w := [0.0, UP]
		for p: Vector3 in meets_at(f, g.from, g.dir, float(g.far)):
			if float(w[0]) <= 0.0:
				at = p
				w = _at(g, p)
		if float(w[0]) <= 0.0 or not sees(g.from, at) or warded(f, w[1], at, "air"):
			continue
		_buffet(f, w[1], float(w[0]), dt)
		if not _took.has(id):
			_took[id] = true
			var part := f.torso if not f is Creature else brushes(f, g.from, 99.0)
			eats(blow(f, part, part.global_position - (w[1] as Vector3) * 0.2, w[1], budget * float(cfg.hit_k) * float(g.k), "ice", "blunt"), float(cfg.sting_m))
			pay_off(f, (w[1] as Vector3).slide(UP) + UP * 0.08, float(cfg.recoil_mps) * float(w[0]), {"kind": "smoulder", "climb_s": 0.02, "burn_s": 0.1, "linger_s": 0.3}, "air")
	for p: SolidPieces.Piece in court.solid.live():
		if p.in_flight() and p.caster != source:
			var w := _at(g, p.pos)
			if float(w[0]) > 0.0:
				p.vel += (w[1] as Vector3) * float(cfg.shot_mps2) * float(w[0]) * dt * minf(1.0, float(cfg.shot_kg) / maxf(0.2, p.mass_kg))
				if not p.has_meta(&"blown"):
					p.set_meta(&"blown", true)
					note("blown_shot", p.pos)
	# Behind its head the floor freezes, a lane down its middle.
	var head := minf(float(g.t) * float(cfg.wind_mps), float(g.far))
	while float(g.iced) < head:
		var spots := [(g.from as Vector3) + (g.dir as Vector3).slide(UP).normalized() * float(g.iced)]
		if g.ring:
			spots = range(8).map(func(i): return (g.from as Vector3) + Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0)) * float(g.iced))
		for s: Vector3 in spots:
			var foot := ground(s)
			if foot.is_finite() and sees(g.from, foot + UP * 0.5):
				ice.pour(foot, float(cfg.lane_m) * (0.6 + 0.5 * float(g.iced) / float(g.far)))
			else:
				_drift((g.from as Vector3) + (s - (g.from as Vector3)) * maxf(0.0, float(g.iced) - 0.5) / maxf(0.1, float(g.iced)))
				if not g.ring:
					g.iced = 99.0
		g.iced = float(g.iced) + float(cfg.lane_m)
		if float(g.iced) >= float(g.far) and float(g.iced) < 90.0 and not g.ring:
			_drift((g.from as Vector3) + (g.dir as Vector3) * float(g.far) * 0.92)


## What the wind does to a body: it goes with it a little, and it is packed with snow.
func _buffet(f: Fighter, way: Vector3, k: float, dt: float) -> void:
	var id := f.get_instance_id()
	_in[id] = float(_in.get(id, 0.0)) + dt * k
	carry(f, way * float(cfg.push_mps) * k, float(cfg.push_mps2) * k, dt)
	var deep := snow.pack(f, way.slide(UP).normalized(), dt * k / float(cfg.pack_s), float(cfg.keep_s))
	if deep >= float(cfg.stuck_at) and not told.has("snowed_in"):
		note("snowed_in", f)
		var secs := float(cfg.stuck_s)
		if not DuelDodge.passing(f) and RuneTrap.claim_control(f, secs):
			f.slow(secs, float(cfg.stuck_slow))
			if f is Creature:
				f.stagger = maxf(f.stagger, secs * home.room.dazes(f))
			cue("ice_grow", f.torso.global_position)


## A dash shakes it off. While it is on him he is slower by its weight.
func _wade() -> void:
	for id: int in snow.packs.keys():
		var f: Fighter = snow.packs[id].f
		if DuelDodge.passing(f) and float(snow.packs[id].k) > 0.2:
			note("shaken_off", f)
			snow.shed(f)
		elif f.slow_timer <= 0.0 and float(snow.packs[id].t) < float(cfg.keep_s) * 0.7:
			f.slow(0.1, lerpf(1.0, float(cfg.pack_slow), float(snow.packs[id].k)))
	for f: Fighter in others():
		for d: Dictionary in drifts:
			if f.slow_timer <= 0.0 and flat_gap(f, d.at) < float(d.r) * 0.7 and float(d.tall) > 0.2:
				f.slow(0.1, float(cfg.drift_slow))


func _drift(at: Vector3) -> void:
	var foot := ground(at)
	if foot.is_finite() and drifts.size() < 12:
		drifts.append({"at": foot, "tall": float(cfg.drift_m), "t": 0.0, "r": 0.8, "life": float(cfg.drift_s)})
		note("drift", foot)


func _emit(g: Dictionary) -> void:
	if vox == null or float(g.t) > float(g.blow):
		return
	for i in int(cfg.flakes):
		var a := rng.randf() * TAU
		var d: Vector3 = g.dir
		if g.ring:
			d = Vector3(cos(a), 0.12 * rng.randf(), sin(a))
		else:
			var side := d.cross(UP).normalized()
			d = d.rotated(side, (rng.randf() - 0.5) * float(g.half) * 1.3).rotated(UP, (rng.randf() - 0.5) * float(g.half) * 2.0)
		snow.flake((g.from as Vector3) + d * 0.3, d * float(cfg.wind_mps), 0.07 + 0.12 * rng.randf() * rng.randf(), float(g.far) / float(cfg.wind_mps) * (0.9 + 0.8 * rng.randf()))


# ------------------------------------------------------------------------------------------------ the bank that walks, the slab that falls

func _walk(dt: float) -> void:
	var at: Vector3 = bank.at
	var dir: Vector3 = bank.dir
	if retired or age > spec.duration_s:
		_drift(at)
		_drift(at + dir.cross(UP) * 0.9)
		_drift(at - dir.cross(UP) * 0.9)
		bank = {}
		return
	var foot := ground(at + dir * float(cfg.bank_mps) * dt + UP * 0.3)
	if age > 0.4 and foot.is_finite() and absf(foot.y - at.y) < 0.3 and sees(at + UP * 0.5, foot + dir * 0.4 + UP * 0.5):
		bank.at = foot
		if fposmod(age, 0.4) < dt:
			ice.pour(foot - dir * 0.7, 0.7)
	for i in 2:
		snow.flake(at + dir.cross(UP) * (rng.randf() - 0.5) * 2.0 * float(bank.wide) + UP * float(bank.tall), dir * 5.0, 0.07 + 0.06 * rng.randf(), 0.6)
	for f: Fighter in others():
		var d := (f.torso.global_position - at)
		if absf(d.dot(dir.cross(UP))) < float(bank.wide) and absf(d.dot(dir)) < 0.55:
			if not _took.has(f.get_instance_id()):
				_took[f.get_instance_id()] = true
				note("buried", f)
				var part := f.torso if not f is Creature else brushes(f, at + UP * 0.6, 99.0)
				eats(blow(f, part, part.global_position - dir * 0.2, dir, budget * 0.5, "ice", "blunt"), float(cfg.sting_m))
				pay_off(f, dir, float(cfg.recoil_mps), {"kind": "smoulder", "climb_s": 0.02, "burn_s": 0.1, "linger_s": 0.3}, "air")
			_buffet(f, dir, 1.0, dt)
	for p: SolidPieces.Piece in court.solid.live():
		if p.in_flight() and p.caster != source and p.pos.y < at.y + float(bank.tall) and absf((p.pos - at).dot(dir)) < 0.45 and absf((p.pos - at).dot(dir.cross(UP))) < float(bank.wide):
			p.vel *= maxf(0.0, 1.0 - 22.0 * dt)
			p.g = 9.8
			if not p.has_meta(&"sunk"):
				p.set_meta(&"sunk", true)
				note("sunk", p.pos)
				splash(p.pos, -p.vel.normalized() if p.vel.length() > 0.1 else UP, 12, 2.6, 0.13, WHITE)


func _come_down(dt: float) -> void:
	slide.t = float(slide.t) + dt
	if float(slide.t) < float(cfg.cornice_s):
		return
	if float(slide.gone) == 0.0:
		cue("ice_crack", slide.at)
		cue("snow_wind", slide.at)
		note("came_down")
	slide.gone = float(slide.gone) + float(cfg.slab_mps) * dt
	var dir: Vector3 = slide.dir
	var head := (slide.at as Vector3) + dir * float(slide.gone)
	for i in 5:
		snow.flake(head + dir.cross(UP) * (rng.randf() - 0.5) * 2.2 + UP * rng.randf() * 1.1, dir * float(cfg.slab_mps) + UP * 2.5 * rng.randf(), 0.12 + 0.12 * rng.randf(), 0.7)
	for f: Fighter in others():
		var d := f.torso.global_position - head
		if absf(d.dot(dir)) < 0.7 and absf(d.dot(dir.cross(UP))) < 1.2:
			if not _took.has(f.get_instance_id()) and not warded(f, dir, head, "ice"):
				_took[f.get_instance_id()] = true
				note("buried", f)
				var low := leg(f)
				eats(blow(f, low, low.global_position - dir * 0.1, dir, budget * 0.8, "ice", "blunt"), float(cfg.sting_m))
				pay_off(f, dir, float(cfg.recoil_mps) * 1.3, {"kind": "smoulder", "climb_s": 0.02, "burn_s": 0.1, "linger_s": 0.3}, "air")
			if not blocked.has(f.get_instance_id()):
				_buffet(f, dir, 2.0, dt)
				carry(f, dir * float(cfg.slab_mps), 30.0, dt)
	var foot := ground(head)
	if float(slide.gone) >= float(cfg.slab_far_m) or not foot.is_finite() or not sees((slide.at as Vector3) + UP * 0.6, head + UP * 0.6):
		for i in 3:
			_drift(head + dir.cross(UP) * (i - 1) * 0.9 - dir * 0.4)
		slide = {}
	elif fposmod(float(slide.gone), 0.6) < float(cfg.slab_mps) * dt:
		ice.pour(foot, 0.7)


# ------------------------------------------------------------------------------------------------ counters

func flame(at: Vector3, r: float) -> void:
	melt(at, r)
	var n := drifts.size()
	drifts = drifts.filter(func(d): return (d.at as Vector3).distance_to(at) > r + 0.5)
	if drifts.size() < n:
		note("melted", at)
	for id: int in snow.packs.keys():
		if (snow.packs[id].f as Fighter).torso.global_position.distance_to(at) < r + 0.4:
			snow.packs.erase(id)
			note("thawed", at)
	if not bank.is_empty() and (bank.at as Vector3).slide(UP).distance_to(at.slide(UP)) < r + 0.6:
		bank.tall = float(bank.tall) - 0.5
		splash(at, UP, 14, 2.0, 0.14, [Color("5fc0e6"), Color("9fdcf2")], 0.0, 1.0)
		note("melted", at)
		if float(bank.tall) < 0.4:
			bank = {}


func gust(at: Vector3, r: float) -> void:
	for g: Dictionary in gusts:
		if float(_at(g, at)[0]) > 0.0:
			g.blow = minf(float(g.blow), float(g.t))
			note("scattered", at)
	drifts = drifts.filter(func(d): return (d.at as Vector3).distance_to(at) > r + 0.3)


## Thinned, not shut: from far off nobody sees through it, close by a shape is still a shape.
func obscures(a: Vector3, b: Vector3) -> bool:
	if a.distance_to(b) < float(cfg.see_m):
		return false
	for g: Dictionary in gusts:
		var n := 0
		for i in 7:
			n += int(float(_at(g, a.lerp(b, (i + 1) / 8.0))[0]) > 0.0)
		if n >= 4:
			return true
	return not bank.is_empty() and a.y < bank.at.y + float(bank.tall) * 0.8 and _crosses(a, b)


func _crosses(a: Vector3, b: Vector3) -> bool:
	var d: Vector3 = bank.dir
	var u := (a - (bank.at as Vector3)).dot(d)
	var v := (b - (bank.at as Vector3)).dot(d)
	return u * v < 0.0 and absf((a.lerp(b, u / (u - v)) - (bank.at as Vector3)).dot(d.cross(UP))) < float(bank.wide)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for g: Dictionary in gusts:
		if float(_at(g, at)[0]) > 0.0:
			return at + (g.dir as Vector3).cross(UP) * 0.3
	if not slide.is_empty() and near_flat((slide.at as Vector3) + (slide.dir as Vector3) * 1.5, at, 1.6):
		return (slide.at as Vector3) + (slide.dir as Vector3) * 1.5
	return bank.at if not bank.is_empty() and near_flat(bank.at, at, 1.0) else Vector3.INF


# ------------------------------------------------------------------------------------------------ the look

func _mound(out: Array, at: Vector3, r: float, tall: float, id: int, lean := Vector3.ZERO) -> void:
	var n := maxi(8, int(r * r * 34.0))
	for i in n:
		var a := i * 2.39996
		var d := sqrt((i + 0.5) / n)
		var high := tall * (1.0 - d * d)
		out.append(VoxelShape.cube(at + Vector3(cos(a), 0, sin(a)) * d * r + UP * (high - 0.09) + lean * high, 0.21 + 0.08 * rnd(i, id), WHITE[clampi(int(d * 2.6 + rnd(i, id + 1)), 0, 3)], 0.0))


func paint(out: Array) -> void:
	var n := 0
	for d: Dictionary in drifts:
		n += 1
		_mound(out, d.at, float(d.r), float(d.tall) * minf(1.0, float(d.t) * 3.0) * clampf((float(d.life) - float(d.t)) * 1.5, 0.0, 1.0), n)
	if not bank.is_empty():
		var dir: Vector3 = bank.dir
		var side := dir.cross(UP)
		var tall := float(bank.tall) * clampf(age * 4.0, 0.0, 1.0)
		var cols := int(float(bank.wide) * 2.0 / 0.24)
		for x in cols:
			var u := (x + 0.5) / cols * 2.0 - 1.0
			var high := tall * (1.0 - 0.35 * u * u) * (0.92 + 0.08 * sin(x * 1.3 + age * 1.1))
			for y in int(high / 0.22) + 1:
				# (steep and curled on the lee side, as snow lies behind a wind)
				var v := float(y) * 0.22 / maxf(0.2, high)
				for z in [-1, 0, 1]:
					if z == -1 and v > 0.55 or z == 0 and v < 0.35:
						continue
					var back := -0.32 + 0.4 * v * v if z == -1 else (0.0 if z == 0 else 0.2 + 0.24 * v)
					out.append(VoxelShape.cube((bank.at as Vector3) + side * u * float(bank.wide) + UP * 0.22 * y + dir * back, 0.26, WHITE[clampi(int((1.0 - v) * 3.0 + rnd(x * 7 + y, z + 3) * 1.2 - 0.3), 0, 3)], 0.0))
	if not slide.is_empty():
		var dir: Vector3 = slide.dir
		var side := dir.cross(UP)
		var up := clampf(float(slide.t) * 3.0, 0.0, 1.0)
		if float(slide.gone) == 0.0:
			for x in 9:
				for y in 8:
					var v := y / 7.0
					out.append(VoxelShape.cube((slide.at as Vector3) + side * (x - 4) * 0.25 + UP * 0.24 * y * up + dir * (0.55 * v * v + 0.03 * sin(age * 40.0) * clampf(float(slide.t) - float(cfg.cornice_s) + 0.4, 0.0, 1.0)), 0.28, WHITE[clampi(int((1.0 - v) * 3.2 + rnd(x * 9 + y, 2) - 0.4), 0, 3)], 0.0))
		else:
			var head := (slide.at as Vector3) + dir * float(slide.gone)
			for i in 90:
				var u := rnd(i, 1)
				var x := rnd(i, 2) * 2.0 - 1.0
				var high := 1.1 * sin(PI * (0.25 + 0.75 * u)) * (1.0 - 0.4 * x * x)
				out.append(VoxelShape.cube(head - dir * u * 1.5 + side * x * 1.15 + UP * high * fposmod(rnd(i, 3) + age * 2.0, 1.0), 0.22 + 0.12 * rnd(i, 4), WHITE[i % 4], 0.0))
	if not trap.is_empty() and fposmod(age, 0.1) < 0.02:
		var a := rng.randf() * TAU
		snow.flake((trap.at as Vector3) + Vector3(cos(a), 0.05, sin(a)) * float(trap.r) * 0.8, UP, 0.08, 0.8)
	if coat > 0.0:
		var i := 0
		for p: VoxelPart in source.parts:
			i += 1
			if is_instance_valid(p) and not p.severed and not p.missing and p != source.head:
				var tr := p.global_transform.orthonormalized()
				for j in 7:
					var a := TAU * rnd(i * 7 + j, 1)
					out.append(VoxelShape.cube(tr * Vector3(cos(a) * p.half_ext.x * 1.05, lerpf(-0.9, 0.9, j / 6.0) * p.half_ext.y, sin(a) * p.half_ext.z * 1.05), 0.13, WHITE[(i + j) % 3], 0.0))
