extends "res://scripts/duel/pairs/pair_forms.gd"
## Air then Fire: FIRESTORM. The wind stands the fire up into a breaker: a wave of flame as wide as a lane, its crest curled over, that
## runs over the floor, breaks on whom it meets and takes him along with it. It grows on whatever burns: wood, cloth, another's fire,
## each makes it taller and carries it on. Behind it the floor is black. Water kills it, wind from the front turns it round.
const HOT := [Color("ffdc86"), Color("ffb52e"), Color("ff7a1a"), Color("e0400e"), Color("9c260c")]
var waves: Array = []                # {at, dir, wide, left, tall, mps, k, t, n, met, feet}
var stand := {}                      # the Wall: a breaker that never falls
var draught := {}                    # the raised fire that breathes in
var _tick := 0.0
var _fed := {}


func release_look() -> Dictionary:
	return {"chunks": [HOT[1], HOT[2], HOT[3]], "sparks": [HOT[0], HOT[1]], "light": HOT[1], "n": 16}


func busy() -> bool:
	return age < 0.4 or not waves.is_empty() or not stand.is_empty() or not draught.is_empty()


func glows() -> Array:
	var out := []
	for w: Dictionary in waves.slice(0, 2):
		out.append({"at": (w.at as Vector3) + UP * 0.9, "c": HOT[2], "e": 2.2, "r": 4.5})
	if not stand.is_empty():
		out.append({"at": (stand.at as Vector3) + UP * 0.9, "c": HOT[2], "e": 2.0, "r": 4.5})
	if not draught.is_empty():
		out.append({"at": (draught.at as Vector3) + UP * 0.9, "c": HOT[1], "e": 2.0, "r": 4.0})
	return out


# ------------------------------------------------------------------------------------------------ forms

func _wave(at: Vector3, dir: Vector3, wide: float, far: float, tall: float, k: float) -> Dictionary:
	var d := dir.slide(UP).normalized()
	var w := {"at": at, "dir": d if d.length() > 0.5 else flat_aim(), "wide": wide, "left": far, "tall": tall, "mps": float(cfg.wave_mps), "k": k, "t": 0.0, "n": waves.size() + cast_id, "met": {}, "laid": 0.0}
	waves.append(w)
	return w


func bolt() -> void:
	_wave(feet_point() + flat_aim() * 1.5, flat_aim(), float(cfg.wide_m) * 0.5, float(cfg.far_m), by_size("tall_m"), 1.0)
	cue("fire_wave", ev.tip)


func burst() -> void:
	_wave(feet_point() + flat_aim() * 1.0, flat_aim(), float(cfg.wide_m) * 1.1, spec.radius_m * float(cfg.burst_far_k), by_size("tall_m") * 0.85, 1.0)
	cue("fire_wave", ev.tip)


## Breaker after breaker, each where he looks now.
func beam() -> void:
	super()
	cue("fire_wave", ev.tip)


func nova() -> void:
	var n := int(cfg.nova_n)
	for i in n:
		var d := flat_aim().rotated(UP, TAU * i / n)
		var w := _wave(feet_point() + d * 0.8, d, 0.45, spec.radius_m, by_size("tall_m") * 0.8, 0.8)
		w["grow"] = TAU / n * 0.62      # (they stay shoulder to shoulder as the ring opens)
	cue("fire_wave", feet_point())


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		cue("brand_rack", spot)


## It stands and curls and does not fall: it burns whoever comes close and pushes him off, back the way he came.
func wall() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		stand = {"at": spot, "dir": flat_aim(), "wide": spec.radius_m * float(cfg.wall_k), "tall": float(cfg.wall_tall_m), "met": {}, "n": cast_id}
		cue("fire_wave", spot)


## A fire that breathes in: the wind runs to it over the floor from every side, and draws whoever is near into it.
func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		draught = {"at": spot, "met": {}, "fed": 0.0}
		cue("fire_wave", spot)


var _rolled_reply := {}


func _excluded(f: Fighter) -> bool:
	if get_meta(&"rolled_receipt", "") != "air+chaos":
		return false
	if not _rolled_reply.is_empty() and not coat_from(f, _rolled_reply):
		return true
	return int(f.memory.get("summoner", -1)) == source.slot if f is Creature else friend(f)


func imbue() -> void:
	set_coat(func(h: HitEvent, _part: VoxelPart) -> void:
		if age - float(told.get("shed", -1.0)) < 0.5:
			return
		if get_meta(&"rolled_receipt", "") == "air+chaos":
			_rolled_reply = coat_hit(h, feet_point())
			coat = 0.0
		else:
			coat = maxf(0.01, coat - spec.duration_s * 0.5)
		note("shed", age)
		cue("fire_wave", feet_point())
		var way := (-h.velocity).slide(UP).normalized()
		_wave(feet_point() + way * 0.7, way, 0.6, float(cfg.far_m) * 0.6, by_size("tall_m") * 0.8, 0.8))
	cue("fire_wave", source.torso.global_position)


# ------------------------------------------------------------------------------------------------ the breaker

func work(dt: float) -> void:
	var jet := stream(dt)
	_tick -= dt
	if not jet.is_empty() and _tick <= 0.0:
		_tick = float(cfg.beam_every_s)
		var d := (jet.dir as Vector3).slide(UP).normalized()
		_wave(feet_point() + d * 1.4, d, 0.5, float(cfg.far_m), by_size("tall_m") * 0.7, float(cfg.beam_k))
		home.play("fire_wave", feet_point(), int(age * 9.0))
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at
		trap = {}
		cue("fire_wave", at)
		for i in 4:
			var d := flat_aim().rotated(UP, TAU * i / 4.0)
			var w := _wave(at + d * 0.15, d, 0.6, spec.radius_m * 1.5, by_size("tall_m") * 1.1, 0.8)
			w.met = {f.get_instance_id(): true}
		_sear(f, UP + flat_aim() * 0.4, 1.0, at)
	for w: Dictionary in waves:
		_run(w, dt)
	waves = waves.filter(func(w): return float(w.left) > 0.0)
	if not stand.is_empty():
		_hold_line()
	if not draught.is_empty():
		_breathe_in(dt)


func _run(w: Dictionary, dt: float) -> void:
	w.t = float(w.t) + dt
	var go := float(w.mps) * dt
	w.left = float(w.left) - go
	if retired:
		w.left = minf(float(w.left), float(w.mps) * 0.2)
	w.wide = minf(float(cfg.wide_max_m), float(w.wide) + go * float(w.get("grow", cfg.widen_k)))
	var dir: Vector3 = w.dir
	var next: Vector3 = (w.at as Vector3) + dir * go
	var foot := ground(next + UP * 0.4, 1.2)
	if not foot.is_finite() or not sees((w.at as Vector3) + UP * 0.5, foot + dir * 0.35 + UP * 0.5):
		# (cover stops it: it climbs the stone and falls back in sparks)
		w.left = 0.0
		note("stopped", w.at)
		splash((w.at as Vector3) + UP * 0.8, -dir, 14, 3.0, 0.13, HOT, 1.5)
		home.scar.mark((w.at as Vector3) + dir * 0.2, 0.6, "char")
		return
	w.at = foot
	w.laid = float(w.laid) + go
	if float(w.laid) > 0.55:
		w.laid = 0.0
		var side := dir.cross(UP)
		for s in [-0.6, 0.0, 0.6]:
			home.scar.mark(foot + side * s * float(w.wide), 0.5, "char")
		home.touch("fire", "burn", foot + UP * 0.5, 6.0, foot - dir, self)
		_feed(w, foot)
	for f: Fighter in others():
		var d := f.torso.global_position - foot
		if f is Creature:
			var limb := brushes(f, foot + UP * 0.6, float(w.wide))
			if limb == null or absf((limb.global_position - foot).dot(dir)) > 0.5 + limb.half_ext.length():
				continue
		elif absf(d.dot(dir)) > 0.55 or absf(d.dot(dir.cross(UP))) > float(w.wide) + 0.2 or d.y > float(w.tall) + 0.4:
			continue
		_break_on(w, f, dt)
	for p: SolidPieces.Piece in court.solid.live():
		if p.in_flight() and p.caster != source and p.pos.y < foot.y + float(w.tall) and absf((p.pos - foot).dot(dir)) < 0.4 and absf((p.pos - foot).dot(dir.cross(UP))) < float(w.wide) and not p.has_meta(&"tossed"):
			p.set_meta(&"tossed", true)
			p.vel = p.vel * 0.5 + (dir * 0.5 + UP) * float(cfg.toss_mps)
			note("tossed_shot", p.pos)


## It breaks on him, and he goes with it as long as he keeps his feet in it: a dash or a jump takes him over the crest.
func _break_on(w: Dictionary, f: Fighter, dt: float) -> void:
	if _excluded(f):
		return
	var id := f.get_instance_id()
	var dir: Vector3 = w.dir
	if not w.met.has(id):
		w.met[id] = float(w.t)
		if DuelDodge.passing(f) or f.jump_t > 0.0:
			note("jumped", f)
			w.met[id] = -99.0
			return
		if warded(f, dir, f.torso.global_position, "fire"):
			w.left = 0.0
			return
		if _alight(f):
			_grow(w, "fed_on_him")
		_sear(f, dir + UP * 0.12, float(w.k), w.at)
	if not blocked.has(id) and float(w.met[id]) >= 0.0 and float(w.t) - float(w.met[id]) < float(cfg.carry_s):
		if carry(f, dir * float(w.mps) * float(cfg.carry_k), float(cfg.carry_mps2), dt):
			note("carried", f)


func _alight(f: Fighter) -> bool:
	return ClothLayer.on() and ClothLayer.burning(f)


func _sear(f: Fighter, way: Vector3, k: float, at: Vector3) -> void:
	if _excluded(f):
		return
	var part := f.torso if not f is Creature else brushes(f, at + UP * 0.7, 99.0)
	if part == null:
		return
	var skin := part.global_position - way.normalized() * 0.2
	if spec.form == "beam" and not f is Creature:
		# A single heated pressure front. Separate events on this same part
		# merge in HitQueue, losing the second event's heat. The leading crest
		# takes a double share from the same budget to scuff an intact robe.
		var share_k := k * (2.0 if not struck.has(f.get_instance_id()) else 1.0)
		blow(f, part, skin, way, budget * (float(cfg.blow_k) + float(cfg.burn_k)) * share_k, "air", "blunt", float(cfg.heat) * k)
	else:
		blow(f, part, skin, way, budget * float(cfg.blow_k) * k, "air", "blunt")
		blow(f, part, skin, way, budget * float(cfg.burn_k) * k, "fire", "burn", float(cfg.heat) * k)
	note("struck", f)
	pay_off(f, way, float(cfg.recoil_mps) * sqrt(k), {"kind": "flame", "climb_s": 0.2, "burn_s": 1.0, "linger_s": 3.0, "top": 0.9}, "fire")
	splash(at + UP * 0.6, -way.slide(UP).normalized() * 0.3 + UP, 16, 3.8, 0.12, HOT, 1.5)
	if f is Creature:
		f.stagger = maxf(f.stagger, float(cfg.daze_s) * home.room.dazes(f))


## Wood in its way takes fire, and what burns already lifts it.
func _feed(w: Dictionary, foot: Vector3) -> void:
	for b: Breakable in Breakable.all:
		if is_instance_valid(b) and not b.broken and is_instance_valid(Matter.current) and Growth.fuel_of(b) != null and not _fed.has(b.get_instance_id()):
			var box := Growth.box_of(b)
			if box.grow(float(w.wide)).has_point(foot + UP * 0.4) and (box.get_center() - foot).slide(UP).length() < float(w.wide) + 0.5:
				_fed[b.get_instance_id()] = true
				Matter.current.contact_prop(b, foot + UP * 0.4, "fire")
				_grow(w, "fed")


func _grow(w: Dictionary, how: String) -> void:
	note(how, w.at)
	w.tall = minf(float(cfg.tall_max_m), float(w.tall) * float(cfg.feed_k))
	w.k = minf(1.3, float(w.k) * float(cfg.feed_k))
	w.left = float(w.left) + float(cfg.leap_m)
	home.play("fire_wave", w.at, int(w.n) + int(age * 7.0))
	splash((w.at as Vector3) + UP * float(w.tall) * 0.7, (w.dir as Vector3) + UP, 14, 4.0, 0.14, HOT, 1.5)


func _hold_line() -> void:
	if retired or age > spec.duration_s:
		stand = {}
		return
	var at: Vector3 = stand.at
	var dir: Vector3 = stand.dir
	for f: Fighter in others():
		var d := skin_at(f, at + UP * 0.8) - at
		var id := f.get_instance_id()
		if absf(d.dot(dir)) < 0.75 and absf(d.dot(dir.cross(UP))) < float(stand.wide) and d.y < float(stand.tall) + 0.3 and age - float(stand.met.get(id, -9.0)) > float(cfg.again_s) and not DuelDodge.passing(f):
			stand.met[id] = age
			var off := dir * (1.0 if d.dot(dir) >= 0.0 else -1.0)
			if not warded(f, off, f.torso.global_position, "fire"):
				_sear(f, off + UP * 0.1, 0.7, at + dir.cross(UP) * d.dot(dir.cross(UP)))
	for p: SolidPieces.Piece in court.solid.live():
		if p.in_flight() and p.caster != source and p.pos.y < at.y + float(stand.tall) and absf((p.pos - at).dot(dir)) < 0.4 and absf((p.pos - at).dot(dir.cross(UP))) < float(stand.wide) and not p.has_meta(&"tossed"):
			p.set_meta(&"tossed", true)
			p.vel = p.vel * 0.4 + UP * float(cfg.toss_mps) * 1.3
			note("tossed_shot", p.pos)


func _breathe_in(dt: float) -> void:
	var at: Vector3 = draught.at
	if retired or age > spec.duration_s:
		draught = {}
		return
	var reach := spec.radius_m * float(cfg.draw_k)
	for f: Fighter in others():
		if _excluded(f):
			continue
		var skin := skin_at(f, at + UP * 0.6)
		var d := (at - skin).slide(UP)
		var id := f.get_instance_id()
		if d.length() > reach or DuelDodge.passing(f) or f.in_air() or not sees(at + UP * 0.6, skin):
			continue
		if d.length() > 0.7:
			note("drawn", f)
			carry(f, d.normalized() * float(cfg.draw_mps), float(cfg.draw_mps2) * (1.0 - 0.5 * d.length() / reach), dt)
		if (d.length() <= 0.95 or (f is Creature and flat_gap(f, at) < 0.6)) and age - float(draught.met.get(id, -9.0)) > float(cfg.again_s):
			draught.met[id] = age
			_sear(f, -d.normalized() + UP * 0.4, 0.7, at)


# ------------------------------------------------------------------------------------------------ counters

func water(at: Vector3, r: float) -> void:
	for w: Dictionary in waves:
		if absf((at - (w.at as Vector3)).dot(w.dir)) < r + 0.4 and (at - (w.at as Vector3)).slide(UP).length() < float(w.wide) + r:
			w.left = 0.0
			_hiss(w.at)
	if not stand.is_empty() and absf((at - (stand.at as Vector3)).dot(stand.dir)) < r + 0.4 and (at - (stand.at as Vector3)).slide(UP).length() < float(stand.wide) + r:
		_hiss(at)
		stand.wide = float(stand.wide) - 0.8
		if float(stand.wide) < 0.6:
			stand = {}
	if not draught.is_empty() and (draught.at as Vector3).distance_to(at) < r + 0.8:
		_hiss(draught.at)
		draught = {}


func _hiss(at: Vector3) -> void:
	note("doused", at)
	cue("steam_hiss", at)
	home.scar.smoke(at, 0.7, 1.4)


## Wind from the front turns it round: it runs back at him who made it.
func gust(at: Vector3, r: float) -> void:
	for w: Dictionary in waves:
		if (w.at as Vector3).distance_to(at) < r + float(w.wide) and not w.has("turned"):
			w["turned"] = true
			w.dir = -(w.dir as Vector3)
			w.met.clear()
			w.left = maxf(float(w.left), 3.0)
			note("turned", w.at)


## Fire that lies in its way lifts it.
func flame(at: Vector3, r: float) -> void:
	for w: Dictionary in waves:
		if (w.at as Vector3).distance_to(at) < r + float(w.wide) and not w.has("lifted"):
			w["lifted"] = true
			_grow(w, "fed")


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	if not stand.is_empty() and absf((at - (stand.at as Vector3)).dot(stand.dir)) < 0.9 and near_flat(stand.at, at, float(stand.wide)):
		return at - (stand.dir as Vector3) * signf((at - (stand.at as Vector3)).dot(stand.dir)) * 0.4
	if not draught.is_empty() and near_flat(draught.at, at, spec.radius_m):
		return draught.at
	for w: Dictionary in waves:
		var d := (at - (w.at as Vector3)).slide(UP)
		if d.dot(w.dir) > 0.0 and d.dot(w.dir) < minf(3.5, float(w.left)) and absf(d.dot((w.dir as Vector3).cross(UP))) < float(w.wide) + 0.3:
			return at - (w.dir as Vector3).cross(UP) * 0.3 * (signf(d.dot((w.dir as Vector3).cross(UP))) if d.dot((w.dir as Vector3).cross(UP)) != 0.0 else 1.0)
	return Vector3.INF


# ------------------------------------------------------------------------------------------------ the look

## A breaker seen from the side is a hook: its back slopes up, its crest leans over and drips. Hot inside the hook, dark at the lip.
func _breaker(out: Array, at: Vector3, dir: Vector3, wide: float, tall: float, up: float, id: int) -> void:
	var side := dir.cross(UP)
	var cols := maxi(3, int(wide * 2.0 / 0.23))
	for x in cols:
		var u := (x + 0.5) / cols * 2.0 - 1.0
		var high := tall * up * (1.0 - 0.3 * u * u) * (0.86 + 0.14 * sin(x * 1.9 + age * 9.0 + id))
		var bow := -0.35 * u * u * minf(1.0, wide)       # (its middle runs ahead)
		for j in 9:
			var v := j / 8.0
			var fwd := -0.55 * (1.0 - v) + 0.75 * v * v * v
			var y := high * sin(minf(v * 1.25, 1.0) * PI * 0.5) - (0.38 * high * maxf(0.0, v - 0.72) / 0.28)
			var shade := clampi(int(v * 3.6 + rnd(x * 9 + j + int(age * 11.0), id) * 1.5 - 0.4), 0, 4)
			out.append(VoxelShape.cube(at + side * (u * wide) + dir * (fwd * high * 0.75 + bow) + UP * (y + 0.06), 0.25 - 0.07 * v, HOT[shade], 1.7 - 0.12 * shade))
		if x % 2 == 0:       # (tongues off the crest, blown ahead)
			var t := fposmod(age * 2.4 + rnd(x, id), 1.0)
			out.append(VoxelShape.cube(at + side * (u * wide) + dir * (0.55 * high + 0.9 * t + bow) + UP * (high * 0.9 + 0.25 * t), 0.15 * (1.0 - t), HOT[1 + int(t * 3.0)], 1.5))


func paint(out: Array) -> void:
	for w: Dictionary in waves:
		var up := minf(1.0, float(w.t) * 6.0) * clampf(float(w.left) / 1.1, 0.0, 1.0)
		_breaker(out, w.at, w.dir, float(w.wide), float(w.tall), up, int(w.n) % 97)
	if not stand.is_empty():
		_breaker(out, stand.at, stand.dir, float(stand.wide), float(stand.tall), minf(1.0, age * 4.0) * clampf((spec.duration_s - age) * 2.0, 0.0, 1.0), 5)
	if not draught.is_empty():
		var at: Vector3 = draught.at
		var up := minf(1.0, age * 3.0) * clampf((spec.duration_s - age) * 2.0, 0.0, 1.0)
		for i in 110:         # a tall narrow flame with a waist
			var v := fposmod(rnd(i, 1) + age * (0.8 + 0.5 * rnd(i, 2)), 1.0)
			var a := TAU * rnd(i, 3) + v * 3.0
			var r := lerpf(0.62, 0.12, sqrt(v)) * (1.0 + 0.3 * sin(age * 5.0 + v * 6.0))
			out.append(VoxelShape.cube(at + Vector3(cos(a) * r, v * 2.6 * up, sin(a) * r), 0.24 * (1.1 - v), HOT[clampi(int(v * 4.5), 0, 4)], 1.6 - v * 0.3))
		var reach := spec.radius_m * float(cfg.draw_k)
		for i in 36:          # the air that runs to it, with sparks and ash in it
			var v := fposmod(rnd(i, 4) + age * 0.9, 1.0)
			var a := TAU * i / 36.0 + v * 0.6
			out.append(VoxelShape.cube(at + Vector3(cos(a), 0, sin(a)) * lerpf(reach, 0.5, v * v) + UP * 0.12, 0.05 + 0.05 * v, HOT[2] if i % 3 == 0 else Color("4a3a34"), 1.4 if i % 3 == 0 else 0.0))
	if not trap.is_empty():
		for i in 26:
			var a := i * 2.39996
			var d := sqrt((i + 0.5) / 26.0) * float(trap.r)
			out.append(VoxelShape.cube((trap.at as Vector3) + Vector3(cos(a) * d, 0.02, sin(a) * d), 0.12, HOT[3] if i % 3 == 0 else Color("2a1c17"), 1.3 if i % 3 == 0 else 0.0))
	if coat > 0.0:
		var c := feet_point()
		for i in 44:
			var a := TAU * i / 44.0
			var v := fposmod(rnd(i, 1) + age * 1.6, 1.0)
			out.append(VoxelShape.cube(c + Vector3(cos(a + age * 1.5), 0, sin(a + age * 1.5)) * (0.62 + 0.1 * v) + UP * (0.1 + 0.55 * v), 0.15 * (1.1 - v), HOT[1 + int(v * 3.0)], 1.5))
