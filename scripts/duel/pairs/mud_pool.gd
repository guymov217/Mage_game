extends "res://scripts/duel/pairs/pair_forms.gd"
## Water then Earth: MUD. The ball churns the floor where it lands into deep mud. The first foot in it is swallowed to the
## shin and held, once; torn free, that man is only dragged at. A dash or a hard blow pulls him out at once. Fire bakes the mud
## to a pale crust: whoever is in it then stands fast until it is broken, and the baked floor bears anyone and breaks up
## underfoot. Shallow or deep, it never hurts by itself: what it takes is the floor.
const WET := [Color("4a3320"), Color("5a3f27"), Color("3a2818"), Color("6b4c30")]
const POND := [Color("7f9aa8"), Color("6a8391")]
const BAKED := [Color("b08a5e"), Color("c29a6b"), Color("9a7650")]
var bog: Zone
var ball: SolidPieces.Piece
var waves: Array = []                # {at, t}: rings running out from what fell in
var bank: Array = []                 # the Wall: {at, tall, body, fell, way, t}
var heap := {}                       # the Raise
var mat: VoxelShape
var _held := {}                      # body -> true: it was swallowed once already
var _grips := {}
var _tick := 0.0
var _draw := 0


func start() -> void:
	bog = Zone.new(self, float(cfg.run_mps))
	if DisplayServer.get_name() != "headless":
		mat = VoxelShape.new()
		mat.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(mat)
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks": WET, "sparks": [Color("8fc6de"), WET[3]], "light": Color("7f9fae"), "n": 18}


func busy() -> bool: return age < 0.4 or not bog.cells.is_empty() or not bank.is_empty() or not heap.is_empty() or (ball != null and ball.in_flight())


# ------------------------------------------------------------------------------------------------ forms

func bolt() -> void:
	ball = throw_body("water", budget * float(cfg.ball_k), _land, _glob)
	cue("mud_out", ev.tip)


func burst() -> void:
	var c := feet_point()
	for s in 3:
		var foot := ground(c + flat_aim().rotated(UP, 0.6 * (s - 1)) * spec.radius_m * 0.7 + UP * 0.3)
		if foot.is_finite() and sees(c + UP * 0.6, foot + UP * 0.6):
			_churn(foot, by_size("pool_m") * 0.7)
	_heave(ev.tip, spec.radius_m, flat_aim(), 0.5)


## A bank of wet earth. It stops what flies at it; struck hard, or leaned on, that piece of it slumps on whoever is before it.
func wall() -> void:
	var way := flat_aim()
	var feet := row(int(cfg.wall_n), spec.radius_m * float(cfg.wall_k))
	for foot: Vector3 in feet:
		var tall := float(cfg.wall_tall_m) * (0.85 + 0.15 * sin(bank.size() * 1.7))
		bank.append({"at": foot, "tall": tall, "body": _slab(foot, way, tall, 2.0 * spec.radius_m * float(cfg.wall_k) / maxi(1, feet.size() - 1)), "fell": -1.0, "way": way, "n": bank.size()})
	cue("mud_out", spot_ahead())


func nova() -> void:
	var c := feet_point()
	for k in 2:
		for foot: Vector3 in ring(6 + 4 * k, spec.radius_m * (0.55 + 0.4 * k)):
			_churn(foot, float(cfg.nova_pool_m), k == 0)
	_heave(c + UP * 0.4, spec.radius_m, Vector3.ZERO, 0.5)


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		cue("mud_out", spot)


## A heap that stands and sweats. Whoever comes near it, or strikes it, brings it down over himself.
func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		heap = {"at": spot, "body": _slab(spot, flat_aim(), float(cfg.heap_m), float(cfg.heap_m) * 0.8)}
		cue("mud_out", spot)


## Plaster of mud over his robe. The first blow on it is half swallowed: it falls off in a splash that stops whoever stands near.
func imbue() -> void:
	set_coat(func(_h: HitEvent, part: VoxelPart) -> void:
		coat = 0.0
		note("shed")
		splash(part.global_position, UP, 26, 3.2, 0.13, WET, 0.0, 0.8)
		Matter.douse_part(part)
		_churn(feet_point(), by_size("pool_m") * 0.9))
	cue("mud_out", source.torso.global_position)


# ------------------------------------------------------------------------------------------------ the mud

func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	var f: Fighter = hit.get("fighter")
	splash(hit.at, hit.get("normal", UP), 34, 4.0, 0.13, WET, 0.0, 0.8)
	if p.ward_hit:
		note("ward")
		blocked[f.get_instance_id() if f != null else 0] = true
	elif f != null and home.can_hit(f):
		blow(f, hit.part, hit.at, ev.aim_dir, budget * float(cfg.lump_k), "earth", "blunt")
		pay_off(f, ev.aim_dir.slide(UP) + UP * 0.05, float(cfg.recoil_mps), _plaster(0.6, 0.95), "earth")
	var foot := ground(hit.at)
	if foot.is_finite():
		_churn(foot, by_size("pool_m"))


func _churn(foot: Vector3, r: float, loud := true) -> void:
	bog.pour(foot, r)
	waves.append({"at": foot, "t": 0.0})
	home.scar.mark(foot, r * 0.9, "soil")
	splash(foot, UP, 10, 3.2, 0.12, WET, 0.0, 0.8)
	if loud:
		note("mud", foot)
		cue("mud_splat", foot)


func _plaster(fill: float, top: float) -> Dictionary:
	return {"wash": "plaster", "frame": Engine.get_physics_frames(), "kind": "plaster", "colors": WET, "fill": fill, "size": 0.12, "sheen": 0.8, "run_m": 0.1, "climb_s": 0.08, "burn_s": 0.4, "linger_s": 5.0, "top": top}


## A wave of mud thrown at whoever is within `r` (`way` ZERO: all round).
func _heave(at: Vector3, r: float, way: Vector3, k: float) -> void:
	for q: Array in near(at, r):
		var f: Fighter = q[0]
		var to := (f.torso.global_position - at).slide(UP).normalized()
		if (way != Vector3.ZERO and to.dot(way) < 0.35) or warded(f, to, q[2].global_position, "earth"):
			continue
		blow(f, q[2], q[2].global_position, to, budget * k, "earth", "blunt")
		splash(q[2].global_position - to * 0.2, -to, 16, 3.0, 0.13, WET, 0.0, 0.8)
		pay_off(f, to, float(cfg.recoil_mps) * sqrt(k), _plaster(0.55, 0.8), "earth")
		note("plastered", f)


func work(dt: float) -> void:
	bog.grow(dt)
	for w: Dictionary in waves:
		w.t = float(w.t) + dt
	waves = waves.filter(func(w): return float(w.t) < 1.4)
	_tick -= dt
	var jet := stream(dt)
	if not jet.is_empty() and _tick <= 0.0:
		_tick = float(cfg.beam_every_s)
		_plough(jet)
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at
		trap = {}
		_churn(at, spec.radius_m * 1.1)
	_walls(dt)
	if not heap.is_empty():
		_wait_heap()
	_feet()
	if retired or age > spec.duration_s + float(cfg.pool_s):
		for k: Vector2i in bog.cells.keys():
			if hash(k) % 60 == int(age * 60.0) % 60 or retired:
				bog.cells.erase(k)


func _feet() -> void:
	for f: Fighter in others():
		var id := f.get_instance_id()
		if DuelDodge.passing(f):
			continue
		if f.has_meta(&"ord_brace_gap"):
			continue
		var under := bog.under(f)
		if under.is_empty():
			continue
		var wet := under.filter(func(k): return float(bog.cells[k].s) > 0.0)
		for k: Vector2i in under:
			if float(bog.cells[k].s) <= 0.0:
				_crumble(k)
		if wet.is_empty():
			continue
		if not _held.has(id):
			_held[id] = true
			var foot := bog.place(wet[0])
			var g := hold(f, foot, float(cfg.hold_s) * (1.35 if spec.form == "rune" else 1.0), {"colors": WET, "mound_m": float(cfg.shin_m)})
			waves.append({"at": foot, "t": 0.0})
			cue("mud_suck", foot)
			note("held" if g != null else "slowed", f)
			if g != null:
				_grips[id] = g
			if left_for(f) >= budget - 0.05:      # (nobody was struck yet: the jerk at his boots is the blow)
				var limb := leg(f)
				blow(f, limb, limb.global_position, -f.torso.linear_velocity.slide(UP).normalized() if f.torso.linear_velocity.slide(UP).length() > 0.4 else flat_aim(), budget * float(cfg.jerk_k), "earth", "blunt")
				pay_off(f, flat_aim(), float(cfg.recoil_mps) * 0.5, _plaster(0.6, 0.4), "earth")
		elif not f.has_meta(&"even_sole") and (not is_instance_valid(_grips.get(id)) or _grips[id].done):
			f.slow(0.15, float(cfg.drag_k))
			if fposmod(age + id % 7 * 0.05, 0.5) < 0.0084 and f.torso.linear_velocity.slide(UP).length() > 0.6:
				waves.append({"at": bog.place(wet[0]), "t": 0.4})
				home.play("mud_suck", bog.place(wet[0]), int(age * 10.0))


## The baked crust breaks up under a foot.
func _crumble(k: Vector2i) -> void:
	var at := bog.place(k)
	bog.cells.erase(k)
	fling(at + UP * 0.05, Vector3(rnd(k.x, 1) - 0.5, 1.4, rnd(k.y, 2) - 0.5) * 1.4, 0.15, BAKED[hash(k) % 3], 0.0, 0.9)
	if not told.has("crumbled"):
		note("crumbled", at)
		cue("chunk_rise", at)


## The Beam ploughs a lane from his own feet to where it points.
func _plough(jet: Dictionary) -> void:
	var foot := ground((jet.to as Vector3) - jet.dir * 0.12)
	var from := feet_point()
	if foot.is_finite():
		var way := (foot - from).slide(UP)
		var n := int(way.length() / 0.45)
		for i in range(2, n + 1):
			var p := ground(from + way * (float(i) / n) + UP * 0.3)
			if p.is_finite() and not bog.has(p):
				bog.pour(p, float(cfg.lane_m))
				if i % 3 == 0:
					splash(p, UP, 5, 2.8, 0.12, WET, 0.0, 0.8)
				break         # (furrow by furrow, outward)
	if fposmod(held, 0.45) < _tick:
		cue("mud_suck", jet.to)
	var f: Fighter = jet.hit.get("fighter")
	if f != null and home.can_hit(f) and not jet.hit.get("ward", false):
		blow(f, jet.hit.part, jet.to, jet.dir, budget * 0.7 * _tick / spec.duration_s, "water")
		splash(jet.to, -jet.dir, 4, 2.4, 0.1, WET, 0.0, 0.8)
		if not told.has("plastered"):
			note("plastered", f)
			pay_off(f, jet.dir.slide(UP), float(cfg.recoil_mps) * 0.6, _plaster(0.6, 0.9), "earth")


func _slab(at: Vector3, way: Vector3, tall: float, wide: float) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = VoxelPart.LAYER_WORLD
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(wide, tall, float(cfg.wall_thick_m))
	cs.shape = box
	b.add_child(cs)
	add_child(b)
	b.global_transform = Transform3D(Basis(way.cross(UP).normalized(), UP, -way).orthonormalized(), at + UP * tall * 0.5)
	return b


func _walls(dt: float) -> void:
	for s: Dictionary in bank.duplicate():
		if float(s.fell) >= 0.0:
			s.fell = float(s.fell) + dt
			if float(s.fell) > 0.45:
				bank.erase(s)
				_churn((s.at as Vector3) + (s.way as Vector3) * 0.7, float(cfg.slump_m), int(s.n) % 2 == 0)
				_heave((s.at as Vector3) + UP * 0.4, float(cfg.slump_m) + 0.5, s.way, 0.45)
			continue
		if retired or age > spec.duration_s:
			_slump(s, s.way)
			continue
		if age < 0.4:
			continue
		for f: Fighter in others():
			if flat_gap(f, s.at) < float(cfg.wall_near_m) and not f.in_air():
				_slump(s, (f.torso.global_position - (s.at as Vector3)).slide(UP).normalized())
				break


func _slump(s: Dictionary, way: Vector3) -> void:
	if float(s.fell) >= 0.0:
		return
	s.fell = 0.0
	s.way = way
	if is_instance_valid(s.body):
		s.body.queue_free()
	note("slumped", s.at)
	home.play("mud_splat", s.at, int(s.n))


func _wait_heap() -> void:
	var go: bool = retired or age > spec.duration_s
	for f: Fighter in others():
		go = go or (age > 0.6 and flat_gap(f, heap.at) < float(cfg.heap_near_m))
	if go:
		_fall_heap()


func _fall_heap() -> void:
	var at: Vector3 = heap.at
	if is_instance_valid(heap.body):
		heap.body.queue_free()
	heap = {}
	note("collapsed", at)
	splash(at + UP * 0.8, UP, 50, 3.6, 0.17, WET, 0.0, 0.8)
	_churn(at, by_size("pool_m") * 1.2)
	_heave(at + UP * 0.6, float(cfg.heap_near_m) + 0.8, Vector3.ZERO, 0.7)


# ------------------------------------------------------------------------------------------------ counters

## Fire bakes it. Who is in it at that moment is walled in by the shins until something breaks it, or it cracks by itself.
func flame(at: Vector3, r: float) -> void:
	var n := 0
	for k: Vector2i in bog.around(at, r + float(cfg.bake_m)):
		if float(bog.cells[k].s) > 0.0:
			bog.cells[k].s = 0.0
			n += 1
	if n > 0:
		note("baked", at)
		cue("steam_hiss", at)
		for g: Variant in _grips.values():
			if is_instance_valid(g) and not g.done and g.anchor.distance_to(at) < r + float(cfg.bake_m):
				g.look["colors"] = BAKED
				g.left = maxf(float(g.left), float(cfg.baked_hold_s))
				note("walled_in", g.f)


func cold(at: Vector3, r: float) -> void: flame(at, r * 0.5)      # (frozen mud is a floor again too)
func water(_at: Vector3, _r: float) -> void: pass


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	if energy > 4.0 or school in ["air", "earth"]:
		for s: Dictionary in bank:
			if (s.at as Vector3).slide(UP).distance_to(at.slide(UP)) < r * 0.6 and at.y < s.at.y + float(s.tall) + 0.4:
				var way := (at - from).slide(UP) if from.is_finite() else s.way as Vector3
				_slump(s, way.normalized() if way.length() > 0.02 else s.way as Vector3)
		if not heap.is_empty() and age > 0.2 and at.distance_to(heap.at + UP * 0.6) < r + 0.5:
			_fall_heap()
	if school in ["earth", "metal", "sound"]:
		for k: Vector2i in bog.around(at, r * 0.7):
			if float(bog.cells[k].s) <= 0.0:
				_crumble(k)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	if not heap.is_empty() and near_flat(heap.at, at, float(cfg.heap_near_m)):
		return heap.at
	var wet := bog.near(at, float(cfg.shy_m))
	return wet if wet.is_finite() and float(bog.cells[bog.key_of(wet)].s) > 0.0 else Vector3.INF


# ------------------------------------------------------------------------------------------------ the look

## A slopping lump: it changes its shape as it flies and strings of water and mud trail from it.
func _glob(t: float, _v: float) -> Array:
	var out := []
	var size := by_size("ball_m")
	for i in 30:
		var a := i * 2.4
		var y := 1.0 - 2.0 * (i + 0.5) / 30.0
		var f := sqrt(1.0 - y * y)
		var slop := 1.0 + 0.3 * sin(t * 17.0 + a * 1.3) * f
		out.append(VoxelShape.cube(Vector3(cos(a) * f, y, sin(a) * f * 1.3) * size * 0.75 * slop, size * 0.5, WET[i % 4] if i % 6 else Color("7fb6cf"), 0.0, 1.0, 0.9))
	for i in 14:
		var u := fposmod(t * 2.0 + i * 0.171, 1.0)
		out.append(VoxelShape.cube(Vector3((rnd(i, 1) - 0.5) * size * 1.4, (rnd(i, 2) - 0.5) * size - 1.3 * u * u, 0.25 + 1.6 * u), size * 0.34 * (1.0 - 0.8 * u), WET[i % 4] if i % 4 else Color("8fc6de"), 0.0, 1.0, 0.9))
	return out


func paint(out: Array) -> void:
	_draw += 1
	if mat != null and _draw % 2 == 0:
		var flat := []
		_cells(flat)
		mat.set_cubes(flat)
	for s: Dictionary in bank:
		_bank(out, s)
	if not heap.is_empty():
		_heap(out)
	if not trap.is_empty():
		_soft(out)
	if coat > 0.0:
		var k := clampf(age * 4.0, 0.0, 1.0) * clampf(coat * 2.0, 0.0, 1.0)
		var n := 0
		for p: VoxelPart in source.parts:
			n += 1
			if not is_instance_valid(p) or p.severed or p.missing or p == source.head:
				continue
			var t := p.global_transform.orthonormalized()
			for i in 9:
				var a := TAU * rnd(n * 9 + i, 1)
				out.append(VoxelShape.cube(t * Vector3(cos(a) * p.half_ext.x, lerpf(-0.9, 0.9, i / 8.0) * p.half_ext.y, sin(a) * p.half_ext.z), 0.115 * k, WET[(n + i) % 4], 0.0, 1.0, 0.8))
	if held >= 0.0:
		var hand := ev.caster.tip()
		var to: Vector3 = ev.aim_fn.call() if ev.aim_fn.is_valid() else ev.lock_point
		var hit := SpellPhysics.beam_contact(hand, to, source)
		if not hit.is_empty():
			to = hit.at
		var n := mini(44, int(hand.distance_to(to) / 0.25))
		for i in n:
			var u := fposmod((i + age * 15.0) / n, 1.0)
			out.append(VoxelShape.cube(hand.lerp(to, u) + Vector3(sin(i * 2.1 + age * 9.0), cos(i * 1.7) - 1.5 * u * (1.0 - u), sin(i * 3.3)) * 0.09, 0.15 + 0.06 * rnd(i, 3), WET[i % 4] if i % 4 else Color("8fc6de"), 0.0, 1.0, 0.9))


## Churned ground: ridges that never lie still, rings that run out from every foot, slow bubbles.
func _cells(out: Array) -> void:
	for k: Vector2i in bog.cells:
		var c: Dictionary = bog.cells[k]
		var n := int(c.n)
		var at := bog.place(k)
		if float(c.s) <= 0.0:
			var seam := (k.x * 2 + k.y + (n % 3)) % 4 == 0
			out.append(VoxelShape.cube(at + UP * (-0.03 if seam else 0.02), Zone.CELL * (0.98 if not seam else 0.8), BAKED[n % 3] if not seam else Color("5f4a33"), 0.0))
			continue
		if n % 8 == 0:       # (standing water in the hollows: flat, pale, still)
			out.append(VoxelShape.cube(at + UP * -0.06, Zone.CELL * 1.1, POND[n % 2], 0.0, 1.0, 1.0))
			continue
		var rise := 0.05 * sin(k.x * 1.3 + k.y * 0.9 + age * 0.9) + 0.13 * rnd(n, 1) * rnd(n, 1)
		for w: Dictionary in waves:
			var d := at.distance_to(w.at)
			var off := d - float(w.t) * 1.7
			if absf(off) < 0.32:
				rise += 0.24 * (1.0 - absf(off) / 0.32) * maxf(0.0, 1.0 - float(w.t) / 1.4)
		var up := minf(1.0, float(c.t) * 5.0)
		var tone := clampi(int(0.7 + rise * 13.0 + rnd(n, 4)), 0, 3)
		out.append(VoxelShape.cube(at + UP * (rise - 0.05) * up, Zone.CELL * 1.06, [WET[2], WET[0], WET[1], WET[3]][tone], 0.0, 1.0, 0.9))
		if n % 13 == 0:
			var u := fposmod(age * 0.45 + n * 0.017, 1.0)
			if u < 0.8:
				out.append(VoxelShape.cube(at + UP * (0.02 + 0.09 * u), 0.2 * u, WET[3], 0.0, 1.0, 1.0))


## An embankment, not a wall: broad at its foot, round on top, sweating down its own slope. It leans over before it goes.
func _bank(out: Array, s: Dictionary) -> void:
	var up := clampf(age * 3.0 - int(s.n) * 0.08, 0.0, 1.0)
	var way := flat_aim()
	var side := way.cross(UP).normalized()
	var fall := clampf(float(s.fell) / 0.45, 0.0, 1.0)
	var seg := 2.0 * spec.radius_m * float(cfg.wall_k) / (int(cfg.wall_n) - 1)
	for x in 5:
		for z in range(-4, 5):
			var u := z / 4.6
			var id := int(s.n) * 97 + x * 13 + z
			# (heaps that ran into each other: high in their middles, low where two meet, and lower still as they slump)
			var hump := 0.66 + 0.34 * cos((x - 2) * 1.15) + 0.05 * sin(age * 1.3 + int(s.n) * 2.0 + x)
			var top := float(s.tall) * (1.0 - u * u) * up * hump * (0.94 + 0.12 * rnd(id, 1))
			for j in 2:
				var y := top - 0.2 * j
				if y < 0.0:
					break
				var lean: Vector3 = (s.way as Vector3) * fall * fall * y * 1.1
				out.append(VoxelShape.cube((s.at as Vector3) + side * ((x - 2) * seg / 5.0) + way * (z * 0.145) + lean + UP * (y * (1.0 - fall * fall * 0.8) - 0.05 * fposmod(age * 0.3 + rnd(id, 2), 1.0)), 0.25, WET[absi(id + j) % 4], 0.0, 1.0, 0.9))
	# Water runs down both its slopes and stands at its foot.
	for i in 14:
		var run := fposmod(age * 0.45 + rnd(int(s.n) * 17 + i, 3), 1.0)
		var z := run * (1.0 if i % 2 else -1.0)
		var x := floorf(rnd(int(s.n) * 17 + i, 4) * 5.0) - 2.0
		var h := float(s.tall) * (1.0 - z * z) * up * (0.66 + 0.34 * cos(x * 1.15)) + 0.1
		out.append(VoxelShape.cube((s.at as Vector3) + side * (x * seg / 5.0) + way * (z * 0.72) + UP * h * (1.0 - fall), 0.11, POND[i % 2], 0.0, 1.0, 1.0))


func _heap(out: Array) -> void:
	var tall := float(cfg.heap_m) * clampf(age * 2.4, 0.0, 1.0)
	for j in 10:
		var u := j / 9.0
		var r := 0.72 * sqrt(1.0 - u * 0.92) + 0.05 * sin(age * 2.0 + j)
		var m := maxi(3, int(r * 17.0))
		for i in m:
			var a := TAU * i / m + j * 0.4
			var id := j * 31 + i
			out.append(VoxelShape.cube(heap.at + Vector3(cos(a) * r, tall * u - 0.06 * fposmod(age * 0.35 + rnd(id, 2), 1.0), sin(a) * r), 0.24, WET[id % 4], 0.0, 1.0, 0.8))


## The trap: wet ground that quivers, a little too dark and too smooth.
func _soft(out: Array) -> void:
	var r := float(trap.r) * clampf(age * 2.5, 0.0, 1.0)
	var n := int(r / Zone.CELL)
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			var d := Vector2(x, z).length() * Zone.CELL
			if d <= r:
				out.append(VoxelShape.cube(trap.at + Vector3(x, 0, z) * Zone.CELL + UP * (-0.075 + 0.02 * sin(age * 3.0 - d * 6.0)), Zone.CELL, WET[2] if (x + z) % 2 else WET[0], 0.0, 1.0, 1.0))
