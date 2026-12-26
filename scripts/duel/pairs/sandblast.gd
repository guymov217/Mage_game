extends "res://scripts/duel/pairs/pair_forms.gd"
## Air then Earth: GRIT. Sand driven low over the floor. It eats at the side of him that faces it: cloth first, then what is under it, a
## little at every breath, and it takes off whatever he wears over his robe: frost, mud, a coat of magic. Whoever looks into it sees
## nothing; whoever turns his back on it keeps his eyes. When it is over the floor lies in ripples of sand, with his own clean shadow in it.
const Gale := preload("res://scripts/duel/pairs/gale.gd")
const SAND := [Color("e0b266"), Color("cf9a4c"), Color("b98036"), Color("9a6829"), Color("edca8c")]
const CELL := 0.24
var wind: Gale
var grains: Array = []               # {at, vel, t, life, s, n}
var floor_: Dictionary = {}          # cell -> {at, t, s}: the sand that stays
var dune := {}                       # the raised heap that smokes
var curtain := {}                    # the Wall
var _in := {}                        # id -> seconds in it
var _next := {}
var _paid := {}
var _jet := {}


func start() -> void:
	wind = Gale.new(self, float(cfg.wind_mps))
	wind.shot_mps2 = float(cfg.shot_mps2)
	wind.shot_kg = float(cfg.shot_kg)
	wind.on_body = _grind
	wind.on_front = _lay
	super()


func release_look() -> Dictionary:
	return {"chunks": [SAND[0], SAND[1], SAND[2]], "sparks": [SAND[4]], "light": SAND[4], "n": 16}


func busy() -> bool:
	return age < 0.4 or not wind.gusts.is_empty() or not floor_.is_empty() or not dune.is_empty() or not curtain.is_empty()


# ------------------------------------------------------------------------------------------------ forms

func _blow(from: Vector3, dir: Vector3, half: float, far: float, secs: float, k: float) -> Dictionary:
	cue("sand_blown", from)
	return wind.blow(from, dir, half, far, secs, k)


## It leaves his hand and drops to the floor at once: it is a sheet no higher than a man's chest.
func bolt() -> void:
	_blow(_low(), _along(ev.lock_point), float(cfg.cone_deg), float(cfg.far_m), float(cfg.blow_s), 1.0)


func _low() -> Vector3:
	return feet_point() + flat_aim() * 0.6 + UP * float(cfg.low_m)


func _along(to: Vector3) -> Vector3:
	var d := to - _low()
	return Vector3(d.x, clampf(d.y, -0.1, maxf(0.1, d.y - 0.5)), d.z).normalized() if d.slide(UP).length() > 0.5 else flat_aim()


func burst() -> void:
	_blow(_low(), flat_aim(), float(cfg.burst_deg), spec.radius_m * float(cfg.burst_far_k), float(cfg.blow_s), 1.0)


func beam() -> void:
	super()


func nova() -> void:
	_blow(feet_point() + UP * float(cfg.low_m), flat_aim(), 180.0, spec.radius_m, float(cfg.blow_s) * 0.8, 1.0)


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		cue("sand_blown", spot)


## A curtain of falling sand. It strips whoever comes through, and shots come out of it slow.
func wall() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		curtain = {"at": spot, "dir": flat_aim(), "wide": spec.radius_m * float(cfg.wall_k), "met": {}}
		cue("sand_blown", spot)


## A dune. The wind takes the sand off its crest and drives it at him, breath after breath.
func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		dune = {"at": spot, "next": 0.8}
		cue("chunk_rise", spot)


func imbue() -> void:
	set_coat(func(h: HitEvent, _part: VoxelPart) -> void:
		if age - float(told.get("shed", -1.0)) < 0.5:
			return
		coat = maxf(0.01, coat - spec.duration_s * 0.5)
		note("shed", age)
		_blow(feet_point() + UP * float(cfg.low_m), -h.velocity.slide(UP), float(cfg.cone_deg) * 1.4, float(cfg.far_m) * 0.6, 0.5, 0.9))
	cue("sand_blown", source.torso.global_position)


# ------------------------------------------------------------------------------------------------ the grinding

func work(dt: float) -> void:
	for id in _air_windows.keys():
		if age >= _air_windows[id].until_at:
			_air_windows.erase(id)
	var jet := stream(dt)
	if not jet.is_empty():
		if _jet.is_empty():
			_jet = _blow(_low(), _along(jet.to), float(cfg.beam_deg), float(cfg.far_m) * 1.2, spec.duration_s, float(cfg.beam_k))
		_jet.from = _low()
		_jet.dir = (_jet.dir as Vector3).slerp(_along(jet.to), minf(1.0, 6.0 * dt)).normalized()
		if fposmod(held, 0.7) < dt:
			home.play("sand_blown", jet.from, int(held * 10.0))
	elif not _jet.is_empty():
		wind.still(_jet)
		_jet = {}
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at
		trap = {}
		_blow(at + UP * 0.3, UP, 180.0, spec.radius_m * 1.4, 0.8, 1.0)
		_in[f.get_instance_id()] = float(cfg.blind_at_s)
		_grind(f, UP * 0.5 + flat_aim(), 1.0, dt, {})
	if not dune.is_empty():
		if retired or age > spec.duration_s:
			dune = {}
		elif age > float(dune.next):
			dune.next = age + float(cfg.dune_every_s)
			var foe_ := foe()
			if foe_ != null:
				var crest := (dune.at as Vector3) + UP * float(cfg.dune_m)
				_blow(crest, foe_.torso.global_position - crest, float(cfg.cone_deg) * 1.1, float(cfg.far_m) * 0.75, 0.5, 0.8)
	if not curtain.is_empty():
		_fall_through(dt)
	wind.step(dt)
	_fly(dt)
	for k: Vector2i in floor_.keys():
		floor_[k].t = float(floor_[k].t) + dt
		if float(floor_[k].t) > float(cfg.sand_s) * (0.8 + 0.4 * rnd(k.x * 7 + k.y, 2)) or (retired and float(floor_[k].t) > 0.5):
			floor_.erase(k)


## A body in it: a bite every `bite_s` out of whatever of his faces the wind, his coats off, and his eyes if he looks into it.
func _grind(f: Fighter, way: Vector3, k: float, dt: float, _g: Dictionary) -> void:
	if f.torso.global_position.y > feet_point().y + 2.6 and not f is Creature:
		return
	var id := f.get_instance_id()
	_in[id] = float(_in.get(id, 0.0)) + dt * k
	carry(f, way * float(cfg.push_mps) * k, float(cfg.push_mps2) * k, dt)
	if not _paid.has(id):
		_paid[id] = true
		note("struck", f)
		_strip(f)
		pay_off(f, way.slide(UP) + UP * 0.08, float(cfg.recoil_mps) * k, {"kind": "plaster", "colors": SAND, "fill": 0.16, "size": 0.05, "climb_s": 0.3, "burn_s": 0.2, "linger_s": 3.0, "top": 0.8}, "air")
	if age >= float(_next.get(id, 0.0)):
		_next[id] = age + float(cfg.bite_s)
		var parts: Array = [f.torso] if f is Creature else f.parts.filter(func(p): return is_instance_valid(p) and not p.severed and not p.missing and p != f.head)
		var n := int(age / float(cfg.bite_s))
		for i in int(cfg.bites):
			var part: VoxelPart = brushes(f, f.torso.global_position - way * 3.0 + UP * (rnd(n * 3 + i, 1) - 0.7) * 1.2, 99.0) if f is Creature else parts[(n * 5 + i * 3) % parts.size()]
			if part == null:
				continue
			var side := way.cross(UP).normalized()
			var at := part.global_position - way * (part.half_ext.z + 0.05) + side * (rnd(n * 3 + i, 2) - 0.5) * 1.6 * part.half_ext.x + UP * (rnd(n * 3 + i, 3) - 0.5) * 1.6 * part.half_ext.y
			eats(blow(f, part, at, way, budget * float(cfg.bite_k) * k, "earth", "blunt"), float(cfg.bite_m))
	if float(_in[id]) >= float(cfg.blind_at_s) and not told.has("blinded"):
		if _faces(f, way):
			_blind(f)
		elif not told.has("kept_his_eyes"):
			note("kept_his_eyes", f)


func _faces(f: Fighter, way: Vector3) -> bool:
	if f is Creature:
		return true
	for w: Wizard in court.wizards:
		if is_instance_valid(w) and w.f == f:
			return Vector3(sin(w.face_yaw), 0, cos(w.face_yaw)).dot(-way.slide(UP).normalized()) > float(cfg.face_dot)
	return true


func _blind(f: Fighter) -> void:
	var secs := float(cfg.blind_s)
	if not RuneTrap.claim_control(f, secs):
		return
	note("blinded", {"secs": secs})
	home.blind(f, secs)
	if f is Creature:
		f.stagger = maxf(f.stagger, secs * home.room.dazes(f))


## Whatever other casts have put on him goes: his own coats, and the frost, mud and snow that ride on him.
func _strip(f: Fighter) -> void:
	for c: Node in home._alive():
		if c == self:
			continue
		if c.source == f and c.get("coat") != null and float(c.coat) > 0.0:
			c.coat = 0.0
			note("stripped", f)
	home.touch("earth", "sand", f.torso.global_position, 0.0, Vector3.INF, self)


# ------------------------------------------------------------------------------------------------ the sand that stays

## Where its head passes, sand is left, but not behind a body: his shadow stays clean.
func _lay(p: Vector3, g: Dictionary) -> void:
	if not sees(g.from, p):
		return
	var foot := ground(p, 2.0)
	if not foot.is_finite():
		return
	var men := others()
	for x in range(-1, 2):
		for z in range(-1, 2):
			var at := foot + Vector3(x, 0, z) * CELL
			if men.any(func(f): return not f is Creature and _behind(f, g.from, at)):
				note("shadow")
				continue
			_put(at)
	home.touch("earth", "sand", foot, 0.0, Vector3.INF, self)


func _behind(f: Fighter, from: Vector3, at: Vector3) -> bool:
	var a := from.slide(UP)
	var way := at.slide(UP) - a
	var d := f.torso.global_position.slide(UP) - a
	var u := d.dot(way.normalized())
	return u > 0.3 and u < way.length() and way.length() < u + float(cfg.shadow_m) and (d - way.normalized() * u).length() < 0.3


func _put(at: Vector3) -> void:
	if floor_.size() < int(cfg.cells_max):
		var k := Vector2i(roundi(at.x / CELL), roundi(at.z / CELL))
		if not floor_.has(k):
			floor_[k] = {"at": Vector3(k.x * CELL, at.y, k.y * CELL), "t": 0.0}


func _fall_through(dt: float) -> void:
	if retired or age > spec.duration_s:
		curtain = {}
		return
	var at: Vector3 = curtain.at
	var dir: Vector3 = curtain.dir
	var side := dir.cross(UP)
	if fposmod(age, 0.2) < dt:
		for i in 3:
			var foot := ground(at + side * (rng.randf() * 2.0 - 1.0) * float(curtain.wide) + UP * 0.3)
			if foot.is_finite():
				_put(foot)
	for f: Fighter in others():
		var d := skin_at(f, at + UP) - at
		if absf(d.dot(dir)) < 0.55 and absf(d.dot(side)) < float(curtain.wide) and not DuelDodge.passing(f):
			var off := dir * (1.0 if d.dot(dir) >= 0.0 else -1.0)
			if not warded(f, off, f.torso.global_position, "earth"):
				_grind(f, off + Vector3.DOWN * 0.3, 1.0, dt, {})
	for p: SolidPieces.Piece in court.solid.live():
		if p.in_flight() and p.caster != source and p.pos.y < at.y + float(cfg.wall_tall_m) and absf((p.pos - at).dot(dir)) < 0.35 and absf((p.pos - at).dot(side)) < float(curtain.wide):
			p.vel *= maxf(0.0, 1.0 - 9.0 * dt)
			p.g = 9.8
			if not p.has_meta(&"sanded"):
				p.set_meta(&"sanded", true)
				note("blown_shot", p.pos)
				splash(p.pos, -p.vel.normalized() if p.vel.length() > 0.1 else UP, 10, 2.4, 0.08, SAND)


# ------------------------------------------------------------------------------------------------ counters

func gust(at: Vector3, r: float) -> void:
	for g: Dictionary in wind.gusts:
		if float(wind.at(g, at)[0]) > 0.0:
			wind.still(g)
			note("scattered", at)
	for k: Vector2i in floor_.keys():
		if (floor_[k].at as Vector3).distance_to(at) < r + 0.5:
			floor_.erase(k)
			fling(Vector3(k.x * CELL, at.y, k.y * CELL), UP * 1.5, 0.1, SAND[(k.x + k.y) & 3], 0.0, 0.8)


## Wet sand does not fly.
func water(at: Vector3, r: float) -> void:
	for g: Dictionary in wind.gusts:
		if float(wind.at(g, at)[0]) > 0.0:
			wind.still(g)
			note("wetted", at)
	if not curtain.is_empty() and (curtain.at as Vector3).distance_to(at) < r + float(curtain.wide):
		curtain = {}
		note("wetted", at)


# The air window masks exactly the same patch for the falling grains and
# the eyes on either side. The rest of the curtain and its weight remain.
var _air_windows := {}


func clear_air_window(id: String, at: Vector3, radius: float, seconds: float) -> bool:
	if curtain.is_empty():
		return false
	var n: Vector3 = curtain.dir
	var d: Vector3 = at - curtain.at
	if absf(d.dot(n)) >= radius or absf(d.dot(n.cross(UP))) >= float(curtain.wide) + radius:
		return false
	if d.y < -radius or d.y > float(cfg.wall_tall_m) + radius:
		return false
	_air_windows[id] = {"at":at, "r2":radius * radius, "until_at":age + seconds}
	return true


func _open_air(at: Vector3) -> bool:
	for id in _air_windows:
		var q: Dictionary = _air_windows[id]
		if at.distance_squared_to(q.at) < q.r2:
			return true
	return false


func obscures(a: Vector3, b: Vector3) -> bool:
	if not _air_windows.is_empty() and not curtain.is_empty():
		var along := (b - a).dot(curtain.dir)
		if absf(along) > 0.00001:
			var u: float = (curtain.at - a).dot(curtain.dir) / along
			if u >= 0.0 and u <= 1.0 and _open_air(a.lerp(b, u)):
				return false
	return not curtain.is_empty() and a.y < curtain.at.y + float(cfg.wall_tall_m) and (a - (curtain.at as Vector3)).dot(curtain.dir) * (b - (curtain.at as Vector3)).dot(curtain.dir) < 0.0 \
		and absf((a.lerp(b, 0.5) - (curtain.at as Vector3)).dot((curtain.dir as Vector3).cross(UP))) < float(curtain.wide)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for g: Dictionary in wind.gusts:
		if float(wind.at(g, at)[0]) > 0.0:
			return at + (g.dir as Vector3).cross(UP) * 0.3
	return dune.at if not dune.is_empty() and near_flat(dune.at, at, 1.2) else Vector3.INF


# ------------------------------------------------------------------------------------------------ the look

func _grain(at: Vector3, vel: Vector3, s: float, life: float) -> void:
	if vox != null and grains.size() < 420:
		grains.append({"at": at, "vel": vel, "t": 0.0, "life": life, "s": s, "n": grains.size() + int(age * 60.0)})


func _fly(dt: float) -> void:
	if vox == null:
		return
	for g: Dictionary in wind.gusts:
		if float(g.t) > float(g.blow):
			continue
		var flat := (g.dir as Vector3).slide(UP).normalized()
		for i in int(cfg.grains):
			var a := rng.randf() * TAU
			var d := Vector3(cos(a), 0, sin(a)) if g.ring else flat.rotated(UP, (rng.randf() - 0.5) * 2.0 * float(g.half))
			d.y = (g.dir as Vector3).y if not g.ring else 0.0
			var high := rng.randf() * rng.randf()        # (thick over the floor, thin above)
			_grain((g.from as Vector3) + d * 0.4 + UP * (high * 1.1 - float(cfg.low_m) * 0.8), d * float(cfg.wind_mps) * (0.7 + 0.45 * rng.randf()), 0.05 + 0.13 * (1.0 - high) * rng.randf(), float(g.far) / float(cfg.wind_mps) * 1.25)
	if not curtain.is_empty():
		for i in 14:
			_grain((curtain.at as Vector3) + (curtain.dir as Vector3).cross(UP) * (rng.randf() * 2.0 - 1.0) * float(curtain.wide) + (curtain.dir as Vector3) * (rng.randf() - 0.5) * 0.3 + UP * float(cfg.wall_tall_m), Vector3.DOWN * (3.5 + rng.randf()), 0.07 + 0.08 * rng.randf(), 0.55)
	var men := others()
	for p: Dictionary in grains:
		p.t = float(p.t) + dt
		p.vel = (p.vel as Vector3) + Vector3(0, 0.9 * sin(age * 9.0 + (p.at as Vector3).x * 2.0 + (p.at as Vector3).z * 1.4), 0) * dt * 3.0
		p.at += (p.vel as Vector3) * dt
		for f: Fighter in men:
			var d: Vector3 = (p.at as Vector3) - f.torso.global_position
			if absf(d.y) < 0.95 and d.slide(UP).length() < 0.27:
				if int(p.n) % 4 == 0:
					fling(p.at, Vector3(rng.randf() - 0.5, rng.randf() * 0.8, rng.randf() - 0.5) * 3.0, 0.06, SAND[int(p.n) % 5], 0.0, 0.5)
				p.t = p.life
	grains = grains.filter(func(p): return float(p.t) < float(p.life))


func paint(out: Array) -> void:
	for p: Dictionary in grains:
		if not _air_windows.is_empty() and _open_air(p.at):
			continue
		out.append(VoxelShape.cube(p.at, float(p.s) * minf(1.0, (1.0 - float(p.t) / float(p.life)) * 4.0), SAND[int(p.n) % 5], 0.0))
	for k: Vector2i in floor_:
		var c: Dictionary = floor_[k]
		var u := minf(1.0, float(c.t) * 4.0) * clampf((float(cfg.sand_s) * (0.8 + 0.4 * rnd(k.x * 7 + k.y, 2)) - float(c.t)) * 1.2, 0.0, 1.0)
		# (ripples across the wind)
		var h := 0.5 + 0.5 * sin((float(k.x) + float(k.y) * 0.35) * 1.9)
		out.append(VoxelShape.cube((c.at as Vector3) + UP * (-0.09 + 0.07 * h * u), CELL * 0.98 * u, SAND[clampi(int((1.0 - h) * 3.4), 0, 3)], 0.0))
	if not dune.is_empty():
		var u := clampf(age * 2.5, 0.0, 1.0) * clampf((spec.duration_s - age) * 2.0, 0.0, 1.0)
		for i in 120:
			var a := i * 2.39996
			var d := sqrt((i + 0.5) / 120.0)
			var r := float(cfg.dune_m) * 1.5
			out.append(VoxelShape.cube((dune.at as Vector3) + Vector3(cos(a) * d * r, float(cfg.dune_m) * (1.0 - d) * u - 0.1, sin(a) * d * r * 0.8), 0.27, SAND[clampi(int(d * 3.0 + rnd(i, 1)), 0, 3)], 0.0))
	if not trap.is_empty():
		for i in 34:
			var a := i * 2.39996
			var d := sqrt((i + 0.5) / 34.0) * float(trap.r)
			out.append(VoxelShape.cube((trap.at as Vector3) + Vector3(cos(a) * d, -0.05 + 0.05 * sin(d * 9.0), sin(a) * d), 0.16, SAND[i % 4], 0.0))
	if coat > 0.0:
		for i in 70:
			var a := TAU * rnd(i, 1) + age * 5.0
			var v := rnd(i, 2)
			out.append(VoxelShape.cube(feet_point() + Vector3(cos(a), 0, sin(a)) * (0.45 + 0.18 * rnd(i, 3)) + UP * (0.08 + 1.1 * v * v), 0.06 + 0.06 * (1.0 - v), SAND[i % 5], 0.0))
