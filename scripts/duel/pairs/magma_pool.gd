extends "res://scripts/duel/pairs/pair_forms.gd"
## Fire then Earth: MAGMA that lies. The ball melts the floor where it lands, and a pool of it runs out, round a pillar, down a
## step. At once a black crust sets on it in plates. A plate carries one step: it tips and goes under with the foot that stood
## on it, and the next foot there is in the melt. So the pool can be crossed, once, quickly. Water or ice turns what it reaches
## into plain stone that anyone may walk on.
const MELT := [Color("fff0a8"), Color("ffb62e"), Color("ff7a14"), Color("e2430c")]
const CRUST := [Color("241d1c"), Color("322827"), Color("18120f"), Color("3f3331")]
const STONE := [Color("6d6a68"), Color("7e7a77"), Color("5a5755")]
var pool: Zone
var plates := {}                     # id -> {k: 1 whole .. 0 under, load, tip}
var spurts: Array = []               # the Wall's fountains: {at, n}
var cone := {}
var gobs: Array = []                 # flying melt of the vent
var ball: SolidPieces.Piece
var moat: VoxelShape
var _tick := 0.0
var _lump_at := 0.0
var _next := {}                      # body -> when the melt bites again
var _print := Vector3.INF
var _draw := 0


func start() -> void:
	pool = Zone.new(self, float(cfg.run_mps))
	if DisplayServer.get_name() != "headless":
		moat = VoxelShape.new()
		moat.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(moat)
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks": [CRUST[1], CRUST[3], MELT[2]], "sparks": [MELT[1], MELT[3]], "light": MELT[2], "n": 16}


func busy() -> bool:
	return age < 0.4 or (ball != null and ball.in_flight()) or not pool.cells.is_empty() or not cone.is_empty() or gobs.any(func(g): return g != null and g.in_flight())


func glows() -> Array:
	var out := []
	if not pool.cells.is_empty():
		out.append({"at": pool.middle() + UP * 0.5, "c": MELT[2], "e": 2.6 * _fade(), "r": 4.0})
	if not cone.is_empty():
		out.append({"at": cone.at + UP * 1.2, "c": MELT[1], "e": 2.2, "r": 3.0})
	return out


# ------------------------------------------------------------------------------------------------ forms

func bolt() -> void:
	ball = throw_body("fire", budget * float(cfg.ball_k), _land, _lump)
	cue("magma_out", ev.tip)


func burst() -> void:
	var c := feet_point()
	for s in 3:
		var d := flat_aim().rotated(UP, deg_to_rad(38.0) * (s - 1))
		var foot := ground(c + d * spec.radius_m * 0.7 + UP * 0.3)
		if foot.is_finite() and sees(c + UP * 0.6, foot + UP * 0.6):
			_pour(foot, by_size("pool_m") * 0.55, d)
	for q: Array in near(ev.tip, spec.radius_m):
		var way: Vector3 = (q[0].torso.global_position - source.torso.global_position).slide(UP).normalized()
		if way.dot(flat_aim()) > 0.3 and not warded(q[0], way, q[2].global_position, "fire"):
			_splashed(q[0], q[2], way, 0.8)


## A trench of melt across the way, and out of it stands a curtain of it, always running down: it eats what flies through.
func wall() -> void:
	for foot: Vector3 in row(int(cfg.wall_n), spec.radius_m * float(cfg.wall_k)):
		pool.pour(foot, float(cfg.trench_m))
		spurts.append({"at": foot, "n": spurts.size()})
	cue("magma_pour", spot_ahead())


func nova() -> void:
	var c := feet_point()
	for k in 2:
		for foot: Vector3 in ring(6 + 5 * k, spec.radius_m * (0.62 + 0.4 * k)):
			pool.pour(foot, float(cfg.nova_pool_m))
			splash(foot, UP, 4, 3.0, 0.1, MELT, 1.6)
	cue("magma_pour", c)
	for q: Array in near(c + UP * 0.4, spec.radius_m):
		_splashed(q[0], q[2], (q[0].torso.global_position - c).slide(UP).normalized(), 0.8)


## A crust that already bears nobody: it looks like dark stone with fire in its cracks, and all of it goes at once.
func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		pool.pour(spot, spec.radius_m)
		cue("chunk_rise", spot)


func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		cone = {"at": spot, "next": age + 0.8, "left": int(cfg.gobs)}
		pool.pour(spot, by_size("pool_m") * 0.6)
		cue("chunk_rise", spot)


## Boots of melt: every step he takes stays behind him, burning.
func imbue() -> void:
	set_coat(func(_h: HitEvent, part: VoxelPart) -> void:
		if not told.has("shed"):
			note("shed")
			splash(part.global_position, UP, 14, 3.0, 0.1, MELT, 1.6)
			_pour(feet_point(), by_size("pool_m") * 0.6, flat_aim()))
	cue("magma_pour", source.torso.global_position)


# ------------------------------------------------------------------------------------------------ the pool

func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	var way := p.vel.normalized() if p.vel.length() > 0.1 else ev.aim_dir
	var f: Fighter = hit.get("fighter")
	splash(hit.at, hit.get("normal", UP), 26, 4.2, 0.12, MELT, 1.9)
	if p.ward_hit:
		note("ward")
		blocked[f.get_instance_id() if f != null else 0] = true
	elif f != null and home.can_hit(f):
		_splashed(f, hit.get("part") as VoxelPart, ev.aim_dir, 1.0, true)
	# (what hangs in the air lets it fall to the floor beneath)
	var foot := ground((hit.at as Vector3) - way.slide(UP).normalized() * 0.1, 3.0)
	if foot.is_finite():
		_pour(foot, by_size("pool_m"), ev.aim_dir)


func _pour(foot: Vector3, r: float, _way: Vector3) -> void:
	pool.pour(foot, r)
	home.scar.mark(foot, r, "char")
	note("pool", foot)
	cue("magma_pour", foot)


## Melt on a body: it sticks, eats, and cools to black.
func _splashed(f: Fighter, part: VoxelPart, way: Vector3, k: float, struck_ := false) -> void:
	if not is_instance_valid(part):
		part = f.torso
	if not struck_:
		blow(f, part, part.global_position, way, budget * float(cfg.ball_k) * 0.5 * k, "earth", "blunt")
	blow(f, part, part.global_position, way, budget * float(cfg.burn_k) * k, "fire", "burn", float(cfg.heat))
	pay_off(f, way.slide(UP) + UP * 0.1, float(cfg.recoil_mps) * sqrt(k), _stuck(0.42 * k, 0.85), "earth")
	_next[f.get_instance_id()] = age + float(cfg.bite_s)


func _stuck(fill: float, top: float) -> Dictionary:
	return {"kind": "plaster", "colors": MELT, "cold": CRUST, "emit": 1.7, "fill": fill, "size": 0.11, "run_m": 0.12, "climb_s": 0.1, "burn_s": 1.6, "linger_s": 3.0, "top": top, "steam": 0}


## Which plate a cell belongs to: the nearest of a lattice of shaken points.
func _plate(k: Vector2i) -> Vector2i:
	var c := pool.cells[k] as Dictionary
	if c.has("p"):
		return c.p
	var step_ := int(cfg.plate_cells)
	var home_ := Vector2i(floori(float(k.x) / step_), floori(float(k.y) / step_))
	var best := INF
	var id := home_
	var next := INF
	for x in range(-1, 2):
		for z in range(-1, 2):
			var g := home_ + Vector2i(x, z)
			var h := hash(g)
			var d := Vector2(k).distance_to(Vector2(g * step_) + Vector2(h % 7, (h >> 8) % 7) / 7.0 * step_)
			if d < best:
				next = best
				best = d
				id = g
			elif d < next:
				next = d
	c["p"] = id
	c["rim"] = next - best < 1.05        # (between two plates the melt shows)
	if not plates.has(id):
		plates[id] = {"k": 1.0, "load": false, "tip": Vector3(sin(h2(id)), 0, cos(h2(id)))}
	return id


static func h2(g: Vector2i) -> float:
	return float(hash(g) % 628) / 100.0


func _fade() -> float:
	return clampf((spec.duration_s + float(cfg.pool_s) - age) / 1.5, 0.0, 1.0)


func work(dt: float) -> void:
	pool.grow(dt)
	if _fade() <= 0.0 or retired:
		for k: Vector2i in pool.cells.keys():
			if hash(k) % 24 == int(age * HZ_CLEAR) % 24:
				pool.cells.erase(k)
		spurts.clear()
	var jet := stream(dt)
	_tick -= dt
	if not jet.is_empty() and _tick <= 0.0:
		_tick = float(cfg.beam_every_s)
		_drip(jet)
	if coat > 0.0 and source.on_ground:
		var foot := feet_point()
		if not _print.is_finite() or _print.distance_to(foot) > float(cfg.stride_m):
			if _print.is_finite():
				pool.pour(_print, float(cfg.print_m))
			_print = foot
	var f := sprung()
	if f != null:
		trap = {}
		for id: Vector2i in plates:
			plates[id].load = true
		splash(pool.first, UP, 24, 4.0, 0.12, MELT, 1.8)
		cue("magma_pour", pool.first)
	if not cone.is_empty():
		_spit()
	_eat_shots()
	if trap.is_empty():
		_feet(dt)


const HZ_CLEAR := 48.0


## A plate under a foot goes down with it; a foot with no plate under it is in the melt.
func _feet(dt: float) -> void:
	var loads := {}
	for f: Fighter in others() + ([source] if source.alive else []):
		if DuelDodge.passing(f):
			continue
		var bare := 0
		for k: Vector2i in pool.under(f):
			if pool.cells[k].s <= 0.0:
				continue
			var id := _plate(k)
			if float(pool.cells[k].t) < float(cfg.set_s) or float(plates[id].k) < 0.35:
				bare += 1
			else:
				loads[id] = true
		if bare > 0 and f != source and float(_next.get(f.get_instance_id(), 0.0)) <= age:
			_bite(f)
	for id: Vector2i in loads:
		if not plates[id].load:
			plates[id].load = true
			home.play("magma_crack", pool.middle(), id.x * 7 + id.y)
			note("plate", id)
	for id: Vector2i in plates:
		var p: Dictionary = plates[id]
		if p.load:
			p.k = maxf(0.0, float(p.k) - dt / float(cfg.sink_s))


func _bite(f: Fighter) -> void:
	var first_ := not _next.has(f.get_instance_id())
	_next[f.get_instance_id()] = age + float(cfg.bite_s)
	var limb := leg(f)
	var sole := limb.global_position - UP * limb.half_ext.y * 0.7
	if first_:      # (the first time the stone itself takes a piece of him; after that he only burns)
		var out_ := (f.torso.global_position - pool.middle()).slide(UP)
		eats(blow(f, limb, limb.global_position - UP * limb.half_ext.y * 0.9, (out_.normalized() if out_.length() > 0.1 else -flat_aim()), budget * float(cfg.bite_k), "earth", "blunt"), float(cfg.eat_m))
	else:
		blow(f, limb, sole, UP, budget * float(cfg.bite_k) * 0.5, "fire", "burn", float(cfg.heat))
	note("in_melt", f)
	cue("steam_hiss", limb.global_position)
	var out := (f.torso.global_position - pool.middle()).slide(UP)
	var way := out.normalized() if out.length() > 0.1 else -flat_aim()
	# He springs back from it. A second bite only hurts.
	if first_ or not told.has("sprang"):
		note("sprang", f)
		pay_off(f, way + UP * 0.2, float(cfg.recoil_mps) * 0.8, _stuck(0.5, 0.35), "fire")


func _drip(jet: Dictionary) -> void:
	var foot := ground((jet.to as Vector3) - jet.dir * 0.12)
	if foot.is_finite():
		if pool.cells.is_empty() or pool.near(foot, 0.3) == Vector3.INF:
			pool.pour(foot, float(cfg.line_m))
			home.scar.mark(foot, float(cfg.line_m), "char")
	splash(jet.to, UP, 3, 2.4, 0.09, MELT, 1.7)
	if fposmod(held, 0.5) < _tick:
		cue("magma_pour", jet.to)
	var f: Fighter = jet.hit.get("fighter")
	if f != null and home.can_hit(f) and not jet.hit.get("ward", false):
		if age >= _lump_at:       # (it comes in lumps, not as a mist: each of them is felt)
			_lump_at = age + float(cfg.beam_bite_s)
			var k := float(cfg.beam_bite_s) / spec.duration_s
			eats(blow(f, jet.hit.part, jet.to, jet.dir, budget * float(cfg.beam_stone_k) * k, "earth", "blunt"), float(cfg.eat_m))
			blow(f, jet.hit.part, jet.to, jet.dir, budget * 0.5 * k, "fire", "burn", float(cfg.heat) * 0.4)
		if not told.has("poured_on"):
			note("poured_on", f)
			pay_off(f, jet.dir.slide(UP), float(cfg.recoil_mps) * 0.7, _stuck(0.5, 0.9), "earth")


## The trench's tongues: a shot through them is burnt out of the air or, if it is stone, drops into the melt.
func _eat_shots() -> void:
	for s: Dictionary in spurts:
		var high := _spurt(s)
		if high < 0.35:
			continue
		for p: SolidPieces.Piece in court.solid.live():
			if p.in_flight() and p.caster != source and (p.pos - (s.at as Vector3)).slide(UP).length() < float(cfg.spurt_m) and p.pos.y < s.at.y + high:
				p.vel *= 0.15
				p.g = 9.8
				if not told.has("ate") or told.ate != p.id:
					note("ate", p.id)
					splash(p.pos, UP, 10, 2.6, 0.09, MELT, 1.7)
		for f: Fighter in others():
			if flat_gap(f, s.at) < float(cfg.spurt_m) and float(_next.get(f.get_instance_id(), 0.0)) <= age:
				_bite(f)


func _spurt(s: Dictionary) -> float:
	if float(age) < 0.25:
		return 0.0
	return float(cfg.spurt_tall_m) * (0.72 + 0.28 * sin(age * 5.0 + int(s.n) * 1.9)) * _fade() * minf(1.0, age * 2.0)


func _spit() -> void:
	if retired or int(cone.left) <= 0:
		if age > float(cone.next) + 1.5:
			splash(cone.at + UP * 0.6, UP, 20, 2.4, 0.17, CRUST)
			cone = {}
		return
	if age < float(cone.next):
		return
	cone.next = age + float(cfg.gob_s)
	cone.left = int(cone.left) - 1
	var mouth: Vector3 = cone.at + UP * float(cfg.cone_m)
	var f := foe()
	var aim: Vector3 = f.torso.global_position if f != null else mouth + flat_aim() * 5.0
	var far := (aim - mouth).slide(UP).length()
	var fly := clampf(far / float(cfg.gob_mps), 0.35, 1.3)
	var v := (aim - mouth) / fly + UP * 4.9 * fly
	var g := throw_body("fire", budget / float(cfg.gobs) * 0.6, _gob_lands, _lump_small, mouth, v.normalized(), v.length())
	if g != null:
		g.g = 9.8
		g.g_after = 0.0
	gobs.append(g)
	cue("magma_out", mouth)
	splash(mouth, UP, 10, 4.0, 0.1, MELT, 1.8)


func _gob_lands(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	var f: Fighter = hit.get("fighter")
	splash(hit.at, hit.get("normal", UP), 12, 3.0, 0.1, MELT, 1.8)
	if f != null and home.can_hit(f) and not p.ward_hit:
		_splashed(f, hit.get("part") as VoxelPart, p.vel.normalized() if p.vel.length() > 0.1 else ev.aim_dir, 0.35, true)
	var foot := ground(hit.at)
	if foot.is_finite():
		pool.pour(foot, 0.35)


# ------------------------------------------------------------------------------------------------ counters

func water(at: Vector3, r: float) -> void:
	var n := 0
	for k: Vector2i in pool.around(at, r + float(cfg.cool_m)):
		if pool.cells[k].s > 0.0:
			pool.cells[k].s = 0.0
			n += 1
			if n % 5 == 0:
				fling(pool.place(k) + UP * 0.1, UP * 1.6, 0.16, Color("e6ecef"), 0.0, 0.9)
	spurts = spurts.filter(func(s): return (s.at as Vector3).distance_to(at) > r + float(cfg.cool_m))
	if n > 0:
		note("set", at)
		cue("steam_hiss", at)


## A heavy blow on the crust breaks it there.
func felt(school: String, at: Vector3, r: float, energy: float, _from: Vector3) -> void:
	if school in ["earth", "metal", "telekinesis"] and energy > 8.0:
		for k: Vector2i in pool.around(at, r):
			plates[_plate(k)].load = true


func hazard(at: Vector3) -> Vector3:
	var hot := pool.near(at, float(cfg.shy_m))
	return hot if hot.is_finite() and pool.cells[pool.key_of(hot)].s > 0.0 else Vector3.INF


# ------------------------------------------------------------------------------------------------ the look

func _lump(t: float, _v: float) -> Array: return _glob(t, by_size("ball_m"))
func _lump_small(t: float, _v: float) -> Array: return _glob(t, by_size("ball_m") * 0.6)


## A sagging drop: black scabs over yellow melt, and heavy drips that fall away behind.
func _glob(t: float, size: float) -> Array:
	var out := []
	for i in 26:
		var a := i * 2.4
		var y := 1.0 - 2.0 * (i + 0.5) / 26.0
		var f := sqrt(1.0 - y * y)
		var sag := 1.0 + 0.18 * sin(t * 14.0 + i)
		var scab := rnd(i, 3) < 0.45
		out.append(VoxelShape.cube(Vector3(cos(a) * f, y * 0.85, sin(a) * f * 1.15) * size * (0.62 if scab else 0.52) * sag, size * (0.42 if scab else 0.5), CRUST[i % 4] if scab else MELT[i % 4], 0.0 if scab else 1.8))
	for i in 12:
		var u := fposmod(t * 2.2 + i * 0.21, 1.0)
		out.append(VoxelShape.cube(Vector3((rnd(i, 1) - 0.5) * size, -1.6 * u * u, 0.2 + 1.5 * u), size * 0.3 * (1.0 - u), MELT[clampi(int(u * 4.0), 0, 3)], 1.6 * (1.0 - u)))
	return out


func paint(out: Array) -> void:
	_draw += 1
	if moat != null and _draw % 2 == 0:
		var flat := []
		_cells(flat)
		moat.set_cubes(flat)
	_curtain(out)
	if not cone.is_empty():
		_cone(out)
	if coat > 0.0:
		for p: Vector3 in RuneTrap.feet_of(source):
			for i in 9:
				var a := i * 2.4
				out.append(VoxelShape.cube(p + Vector3(cos(a) * 0.11, 0.03 + 0.03 * (i % 4), sin(a) * 0.11), 0.09, MELT[i % 4] if i % 3 else CRUST[1], 1.6 if i % 3 else 0.0))
	if held >= 0.0:
		_pouring(out)


## One sheet from end to end: a crest that rolls, bright melt sliding down the face of it, black scabs riding along.
func _curtain(out: Array) -> void:
	for i in range(1, spurts.size()):
		var a: Dictionary = spurts[i - 1]
		var b: Dictionary = spurts[i]
		var wide := (b.at as Vector3).distance_to(a.at)
		if wide > 1.6:
			continue
		var n := maxi(2, int(wide / 0.19))
		for x in n:
			var u := float(x) / n
			var high := lerpf(_spurt(a), _spurt(b), u)
			var foot := (a.at as Vector3).lerp(b.at, u)
			var id := i * 31 + x
			var rows := int(high / 0.19)
			for j in rows:
				var slide := fposmod(age * (1.1 + 0.4 * rnd(id, 1)), 1.0)
				var y := (j + 1.0 - slide) * 0.19
				var top := float(j) / maxi(1, rows - 1)
				var mark := (j + int(age * (1.1 + 0.4 * rnd(id, 1)))) * 7 + id
				var scab := posmod(mark * 13, 11) < 5 or top > 0.92
				out.append(VoxelShape.cube(foot + UP * y + flat_aim() * (0.16 * sin(top * PI * 0.5) + 0.05 * sin(id + j)), 0.21, CRUST[posmod(mark, 4)] if scab else MELT[clampi(int(top * 2.6 + rnd(id, j) * 1.2), 0, 3)], 0.0 if scab else 1.25))


func _pouring(out: Array) -> void:
	var hand := ev.caster.tip()
	var to: Vector3 = ev.aim_fn.call() if ev.aim_fn.is_valid() else ev.lock_point
	var hit := SpellPhysics.beam_contact(hand, to, source)
	if not hit.is_empty():
		to = hit.at
	var n := mini(44, int(hand.distance_to(to) / 0.24))
	for i in n:
		var u := fposmod((i + age * 9.0) / n, 1.0)
		var arc := UP * 0.5 * sin(u * PI)     # (it is heavy: thrown in a bow, not shot)
		var scab := i % 4 == 0
		out.append(VoxelShape.cube(hand.lerp(to, u) + arc + Vector3(sin(i * 2.1), cos(i * 1.7), sin(i * 3.3)) * 0.05, 0.17 + 0.07 * sin(i * 1.3 + age * 9.0), CRUST[i % 4] if scab else MELT[i % 4], 0.0 if scab else 1.8))


func _cells(out: Array) -> void:
	var fade := _fade()
	var waits := not trap.is_empty()
	for k: Vector2i in pool.cells:
		var c: Dictionary = pool.cells[k]
		var at := pool.place(k)
		var n := int(c.n)
		if float(c.s) <= 0.0:
			out.append(VoxelShape.cube(at + UP * 0.02, Zone.CELL * 1.02, STONE[n % 3], 0.0))
			continue
		var id := _plate(k)
		var p: Dictionary = plates[id]
		var young := clampf(float(c.t) / float(cfg.set_s), 0.0, 1.0)
		var heave := 0.025 * sin(age * 2.3 + k.x * 0.9 + k.y * 0.7)
		var hot := (0.75 + 0.25 * sin(age * 3.1 + n)) * fade
		if not waits or c.rim:
			out.append(VoxelShape.cube(at + UP * (-0.045 + heave), Zone.CELL * 1.04, (MELT[n % 3 + (1 if waits else 0)] as Color).lerp(CRUST[0], 1.0 - fade), 1.7 * hot * (0.5 if waits else 1.0)))
		if not c.rim or waits:
			var k_ := float(p.k)
			if young > 0.5 and k_ > 0.02:
				var rise := lerpf(-0.16, 0.05, smoothstep(0.0, 1.0, k_)) + (heave if not waits else 0.0)
				var tilt := (at - _mid_of(id)).dot(p.tip) * (1.0 - k_) * 0.9
				out.append(VoxelShape.cube(at + UP * (rise + tilt), Zone.CELL * (0.98 if k_ > 0.5 else 0.9), (CRUST[(n + id.x) % 4] as Color).lerp(MELT[3], (1.0 - k_) * 0.7), (1.0 - k_) * 0.9))
			elif young <= 0.5 and n % 3 == 0:
				out.append(VoxelShape.cube(at + UP * 0.05, Zone.CELL * 0.7, MELT[0], 2.0))
		# Bubbles in the open melt: they swell, and are gone.
		if not waits and c.rim and n % 9 == 0:
			var u := fposmod(age * 0.8 + n * 0.01, 1.0)
			out.append(VoxelShape.cube(at + UP * (0.05 + 0.08 * u), 0.17 * u, MELT[1], 1.6 * hot))


func _mid_of(id: Vector2i) -> Vector3:
	var s := float(cfg.plate_cells) * Zone.CELL
	return Vector3((id.x + 0.5) * s, 0.0, (id.y + 0.5) * s)


func _cone(out: Array) -> void:
	var at: Vector3 = cone.at
	var tall := float(cfg.cone_m) * clampf(age * 2.6, 0.0, 1.0)
	var swell := clampf(1.0 - (float(cone.next) - age) / 0.5, 0.0, 1.0)
	for j in 9:
		var u := j / 8.0
		var r := lerpf(0.8, 0.24, sqrt(u))
		var m := int(r / 0.055)
		for i in m:
			var a := TAU * i / m + j * 0.35
			var vein := (i * 5 + j) % 11 == 0
			out.append(VoxelShape.cube(at + Vector3(cos(a) * r, tall * u, sin(a) * r), 0.21, MELT[2] if vein else CRUST[(i + j) % 4], (0.9 + swell) if vein else 0.0))
	for i in 7:
		out.append(VoxelShape.cube(at + Vector3(cos(i * 2.4) * 0.11, tall * 0.96 + 0.13 * swell * sin(i * 1.0), sin(i * 2.4) * 0.11), 0.18, MELT[i % 3], 1.7 + swell))
