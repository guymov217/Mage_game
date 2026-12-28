extends "res://scripts/duel/pairs/pair_forms.gd"
## Water then Ice: FREEZING, by the water. It is still water when it reaches him, and it is ice a breath later: the splash on him, the
## puddle under him and the lane behind him set together. He stands in it like a figure in glass, and the shove that came with the water
## sends the whole figure gliding down the lane until something stops it. The ice keeps its floor: nobody can start or stop on it.
const WET := [Color("3f9fd0"), Color("5fc0e6"), Color("9fdcf2"), Color("d9f3fb")]
const GLASS := [Color("eafcff"), Color("b6f2ff"), Color("7fe3ff"), Color("4cc7f0")]
var set_in: Array = []               # {f, at, way, wait}: wet, and about to be ice
var gliders := {}                    # id -> {f, v, t}
var sheet: Array = []                # the wall: {at, n, body}
var falls := {}                      # the raised pillar
var _tick := 0.0
var _laid := Vector3.INF
var _ball: SolidPieces.Piece


func start() -> void:
	make_ice(float(cfg.ice_s), float(cfg.run_mps))
	super()


func release_look() -> Dictionary:
	return {"chunks": [WET[0], WET[1], WET[2]], "sparks": [GLASS[0], WET[3]], "light": GLASS[2], "n": 16}


func busy() -> bool:
	return not set_in.is_empty() or not gliders.is_empty() or not sheet.is_empty() or not falls.is_empty() or (_ball != null and _ball.in_flight())


# ------------------------------------------------------------------------------------------------ forms

func bolt() -> void:
	_ball = throw_body("water", budget * float(cfg.ball_k), _met.bind(1.0), _slug.bind(1.0))
	cue("mud_out", ev.tip)


func burst() -> void:
	for s in 3:
		throw_body("water", budget * float(cfg.ball_k) / 2.0, _met.bind(0.6), _slug.bind(0.6), ev.tip, ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.fan_deg)) * (s - 1)))
	cue("mud_out", ev.tip)


## A ring of water runs out over the floor and sets as it goes: a rink, with everybody on it who stood too near.
func nova() -> void:
	var c := feet_point()
	ice.pour(c, spec.radius_m * float(cfg.rink_k))
	cue("mud_splat", c)
	for i in 26:
		var d := Vector3(cos(TAU * i / 26.0), 0, sin(TAU * i / 26.0))
		fling(c + d * 0.4 + UP * 0.15, d * 6.5 + UP * 1.6, 0.17, WET[i % 4], 0.0, 0.8, 1.0)
	for q: Array in near(c + UP * 0.5, spec.radius_m):
		var way: Vector3 = (q[0].torso.global_position - c).slide(UP).normalized()
		if not warded(q[0], way, q[2].global_position, "water"):
			blow(q[0], leg(q[0]), leg(q[0]).global_position - way * 0.1, way, budget * 0.5, "water")
			_wet(q[0], way, 0.1 + 0.06 * float(q[1]), 0.8)


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		cue("mud_out", spot)


## A curtain of water comes up and sets from one side to the other. Whoever is in it when it sets stays in it.
func wall() -> void:
	lasting = true
	var way := flat_aim()
	for foot: Vector3 in row(int(cfg.wall_n), spec.radius_m * float(cfg.wall_k)):
		sheet.append({"at": foot, "n": sheet.size(), "set": float(cfg.wet_s) + 0.09 * sheet.size(), "body": null, "way": way, "hurt": 0.0})
	cue("mud_out", spot_ahead())


## A column of water that sets as it stands, and then is too heavy for its foot: it falls the way he aimed.
func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		var f := foe()
		var way := (f.torso.global_position - spot).slide(UP) if f != null else flat_aim()
		falls = {"at": spot, "way": way.normalized() if way.length() > 0.1 else flat_aim(), "t": 0.0, "lean": 0.0, "speed": 0.0, "down": -1.0}
		cue("mud_out", spot)


## Wet glass on him, and ice under his own soles. A blow breaks a plate off it, and the floor sets under whoever struck.
func imbue() -> void:
	set_coat(func(h: HitEvent, part: VoxelPart) -> void:
		if age - float(told.get("shed", -1.0)) < 0.5:
			return
		coat = maxf(0.01, coat - spec.duration_s * 0.5)
		note("shed", age)
		cue("ice_crack", part.global_position)
		splash(part.global_position, -h.velocity.normalized(), 16, 3.0, 0.13, GLASS, 0.0, 1.0)
		for f: Fighter in others():
			if home.can_hit(f) and f.torso.global_position.distance_to(source.torso.global_position) < float(cfg.coat_m):
				ice.pour(ground(f.torso.global_position), float(cfg.puddle_m))
				freeze(f, RuneTrap.shins_of(f), float(cfg.case_s) * 0.6, f.torso.global_position))
	cue("ice_grow", source.torso.global_position)


# ------------------------------------------------------------------------------------------------ water, then ice

func _met(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	var at: Vector3 = hit.at
	var way := p.vel.slide(UP).normalized() if p.vel.slide(UP).length() > 0.1 else flat_aim()
	splash(at, hit.get("normal", -way), roundi(26 * k), 3.6, 0.13, WET, 0.0, 1.0)
	cue("mud_splat", at)
	if p.ward_hit:
		note("ward")
		return
	var foot := ground(at)
	var f: Fighter = hit.get("fighter")
	if f != null and home.can_hit(f):
		_wet(f, way, float(cfg.wet_s), k)
	elif foot.is_finite():
		_pour_lane(foot, way, float(cfg.lane_m) * k, 0.0)
		note("puddle", foot)


## He is soaked now. In `wait` seconds that water is ice.
func _wet(f: Fighter, way: Vector3, wait: float, k: float) -> void:
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and is_instance_valid(Matter.current):
			Matter.current.wet_part(p, 0.5)
	set_in.append({"f": f, "way": way, "wait": wait, "k": k})
	note("soaked", f)


func _pour_lane(foot: Vector3, way: Vector3, far: float, r: float) -> void:
	r = r if r > 0.0 else float(cfg.puddle_m)
	ice.pour(foot, r)
	var n := int(far / (r * 0.8))
	for i in range(1, n + 1):
		var next := ground(foot + way * r * 0.8 * i)
		if not next.is_finite() or not sees(foot + UP * 0.4, next + UP * 0.4):
			return
		ice.pour(next, r * lerpf(1.0, 0.75, float(i) / n))


func _harden(s: Dictionary) -> void:
	var f: Fighter = s.f
	if not is_instance_valid(f) or not home.can_hit(f):
		return
	var foot := ground(f.torso.global_position)
	if foot.is_finite():
		_pour_lane(foot, s.way, float(cfg.lane_m) * float(s.k), 0.0)
	cue("ice_grow", f.torso.global_position)
	var secs := float(cfg.case_s) * lerpf(0.6, 1.0, float(s.k))
	if DuelDodge.passing(f) or Knockback.guarded(f) or not RuneTrap.claim_control(f, secs):
		note("slipped_out", f)
		return
	var limbs := f.parts.filter(func(p): return is_instance_valid(p) and not p.severed and p != f.head and p != f.torso)
	freeze(f, limbs, secs, f.torso.global_position, 1.15)
	f.slow(secs, 0.0)
	_stiff(f)
	f.stagger = maxf(f.stagger, secs * float(home.room.dazes(f)) if f is Creature else f.stagger)
	blow(f, f.torso, f.torso.global_position - (s.way as Vector3) * 0.2, s.way, budget * float(cfg.bite_k), "ice", "stab")
	pay_off(f, s.way, float(cfg.recoil_mps), {"kind": "frost", "climb_s": 0.12, "burn_s": secs, "linger_s": 2.5, "top": 1.0}, "ice")
	gliders[f.get_instance_id()] = {"f": f, "v": (s.way as Vector3) * float(cfg.glide_mps) * float(s.k), "t": 0.0, "from": f.torso.global_position}


## The figure slides on the lane it stands on. What stops it breaks it.
func _glide(dt: float) -> void:
	for id: int in gliders.keys():
		var g: Dictionary = gliders[id]
		g.t = float(g.t) + dt
		if not is_instance_valid(g.f) or not g.f.alive or frozen(g.f) == null or (g.v as Vector3).length() < 0.3:
			gliders.erase(id)
			continue
		_stiff(g.f)
		var on: bool = not ice.under(g.f).is_empty()
		g.v = (g.v as Vector3).move_toward(Vector3.ZERO, (float(cfg.glide_mps2) if on else float(cfg.rough_mps2)) * dt)
		if not carry(g.f, g.v, float(cfg.carry_mps2), dt) and float(g.t) > 0.1:
			note("ran_into", g.f)
			var m := frozen(g.f)
			gliders.erase(id)
			_crack(m, -(g.v as Vector3).normalized())
			continue
		if (g.from as Vector3).distance_to(g.f.torso.global_position) > 1.0 and not told.has("glided"):
			note("glided", g.f)


## He stands in the ice as in a mould: he can slide, he cannot fall over till it breaks.
func _stiff(f: Fighter) -> void:
	if not f is Creature:
		f.keep_feet_t = maxf(f.keep_feet_t, 0.05)


func thawed(m: Rime) -> void:
	if is_instance_valid(m.f) and m.f.slow_timer > 0.0 and m.f.slow_factor <= 0.01:
		m.f.slow_timer = 0.0
	if is_instance_valid(m.f) and not told.has("cracked"):
		m.crack(UP * 0.3)


func work(dt: float) -> void:
	for s: Dictionary in set_in:
		s.wait = float(s.wait) - dt
		if float(s.wait) <= 0.0:
			_harden(s)
	set_in = set_in.filter(func(s): return float(s.wait) > 0.0)
	_glide(dt)
	_tick -= dt
	var jet := stream(dt)
	if not jet.is_empty() and _tick <= 0.0:
		_tick = float(cfg.beam_every_s)
		_jet(jet)
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at
		trap = {}
		splash(at, UP, 26, 4.4, 0.15, WET, 0.0, 1.0)
		cue("mud_splat", at)
		ice.pour(at, spec.radius_m * 1.4)
		blow(f, leg(f), leg(f).global_position - UP * 0.1, UP + flat_aim() * 0.4, budget * 0.5, "water")
		_wet(f, flat_aim(), 0.12, 1.0)
	_curtain(dt)
	if not falls.is_empty():
		_topple(dt)


## The jet is water at the wand and ice behind its foot: the lane grows with it, and he is glazed over by degrees.
func _jet(jet: Dictionary) -> void:
	var foot := ground(jet.to)
	var from := feet_point() + flat_aim() * 1.1
	if foot.is_finite():
		if not _laid.is_finite():
			_laid = from
		var way := foot - _laid
		if way.length() > 0.25:
			_laid += way.limit_length(0.5)
			var g := ground(_laid)
			if g.is_finite():
				ice.pour(g, float(cfg.puddle_m) * 0.6)
	var f: Fighter = jet.hit.get("fighter")
	if f != null and home.can_hit(f) and not jet.hit.get("ward", false):
		blow(f, jet.hit.part, jet.to, jet.dir, budget * float(cfg.beam_k) * float(cfg.beam_every_s) / spec.duration_s, "water")
		told["glaze"] = float(told.get("glaze", 0.0)) + float(cfg.beam_every_s)
		if float(told.glaze) > float(cfg.glaze_s) and frozen(f) == null and not told.has("glazed"):
			note("glazed", f)
			_wet(f, (jet.dir as Vector3).slide(UP).normalized(), 0.05, 0.9)
	splash(jet.to, -jet.dir, 3, 2.4, 0.1, WET, 0.0, 1.0)
	if fposmod(held, 0.5) < float(cfg.beam_every_s):
		cue("mud_out", jet.to)


func _curtain(dt: float) -> void:
	for s: Dictionary in sheet.duplicate():
		if preload("res://scripts/duel/pairs/salt_ground.gd").here(self, s.at):
			if is_instance_valid(s.body):
				s.body.queue_free()
			sheet.erase(s)
			note("melted", s.at)
			continue
		if s.body == null and age >= float(s.set):
			s.body = _slab(s)
			if int(s.n) % 2 == 0:
				cue("ice_grow", s.at)
			for f: Fighter in others():
				if flat_gap(f, s.at) < float(cfg.wall_near_m) and frozen(f) == null and not told.has("caught"):
					note("caught", f)
					blow(f, f.torso, f.torso.global_position, s.way, budget * 0.35, "water")
					_wet(f, s.way, 0.0, 0.7)
		elif s.body == null:
			# (still water: a shot goes through it and comes out slow and wet)
			for p: SolidPieces.Piece in court.solid.live():
				if p.in_flight() and p.caster != source and (p.pos - (s.at as Vector3)).slide(UP).length() < 0.35 and p.pos.y < s.at.y + float(cfg.wall_tall_m):
					p.vel *= maxf(0.0, 1.0 - 9.0 * dt)
	if not sheet.is_empty() and (retired or age > spec.duration_s):
		for s: Dictionary in sheet:
			_break_slab(s)
		sheet.clear()


func _slab(s: Dictionary) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = VoxelPart.LAYER_WORLD
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0 * spec.radius_m * float(cfg.wall_k) / maxi(1, sheet.size() - 1), float(cfg.wall_tall_m), 0.24)
	cs.shape = box
	b.add_child(cs)
	add_child(b)
	b.global_transform = Transform3D(Basis((s.way as Vector3).cross(UP).normalized(), UP, -(s.way as Vector3)).orthonormalized(), (s.at as Vector3) + UP * float(cfg.wall_tall_m) * 0.5)
	return b


func _break_slab(s: Dictionary) -> void:
	if s.body != null:
		s.body.queue_free()
		for i in 12:
			fling((s.at as Vector3) + UP * (0.15 + 0.13 * i), ((s.way as Vector3) * (rnd(i, 3) - 0.3) + UP * 0.6) * 1.8, 0.2, GLASS[i % 4], 0.0, 1.4, 1.0)


func _topple(dt: float) -> void:
	falls.t = float(falls.t) + dt
	var tall := float(cfg.pillar_m)
	if float(falls.t) < float(cfg.stand_s):
		return
	if float(falls.down) >= 0.0:
		falls.down = float(falls.down) + dt
		if float(falls.down) > 0.25:
			falls = {}
		return
	if float(falls.speed) == 0.0:
		cue("ice_crack", falls.at)
		falls.speed = 0.5
	falls.speed = float(falls.speed) + 9.8 * 1.5 / tall * sin(maxf(0.12, float(falls.lean))) * dt
	falls.lean = float(falls.lean) + float(falls.speed) * dt
	var way: Vector3 = falls.way
	var axis := UP.rotated(way.cross(UP).normalized(), -float(falls.lean))
	for f: Fighter in others():
		if struck.has(f.get_instance_id()):
			continue
		for i in range(2, 6):
			var at: Vector3 = (falls.at as Vector3) + axis * tall * i / 5.0
			var part := brushes(f, at, 0.32)
			if part != null and not warded(f, way - UP * 0.4, at, "ice"):
				note("felled", f)
				blow(f, part, at, way - UP * 0.5, budget * 0.8, "ice")
				_wet(f, way, 0.02, 0.8)
				falls.lean = PI
				break
	if float(falls.lean) >= PI * 0.48:
		var c: Vector3 = falls.at
		for i in 40:
			var at: Vector3 = c + way * tall * i / 40.0 + UP * 0.25
			fling(at, Vector3(rnd(i, 1) - 0.5, 0.5 + rnd(i, 2), rnd(i, 3) - 0.5) * 3.0 + way, 0.22, GLASS[i % 4], 0.0, 1.8, 1.0)
		cue("ice_crack", c + way * tall * 0.5)
		home.play("chunk_rise", c + way * tall * 0.5, cast_id)
		_pour_lane(c, way, tall, 0.45)
		falls.down = 0.0
		note("fell")


# ------------------------------------------------------------------------------------------------ counters

func flame(at: Vector3, r: float) -> void:
	melt(at, r)
	for s: Dictionary in sheet.duplicate():
		if (s.at as Vector3).slide(UP).distance_to(at.slide(UP)) < r * 0.7:
			if s.body != null:
				s.body.queue_free()
			sheet.erase(s)
			note("melted", at)
			splash((s.at as Vector3) + UP * 0.8, UP, 12, 2.0, 0.14, WET, 0.0, 1.0)


func felt(school: String, at: Vector3, r: float, energy: float, _from: Vector3) -> void:
	if school in ["fire", "water", "ice"]:
		return
	for s: Dictionary in sheet.duplicate():
		if s.body != null and (s.at as Vector3).slide(UP).distance_to(at.slide(UP)) < r * 0.4:
			s.hurt = float(s.hurt) + energy
			if float(s.hurt) > float(cfg.slab_J):
				_break_slab(s)
				sheet.erase(s)
				cue("ice_crack", at)
			return


func ice_points() -> Array:
	return sheet.filter(func(s): return s.body != null).map(func(s): return (s.at as Vector3) + UP * 0.8) + ice.cells.keys().filter(func(k): return posmod(k.x, 5) == 0 and posmod(k.y, 5) == 0).map(func(k): return ice.place(k))


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	return ice.near(at, float(cfg.shy_m)) if ice.cells.size() > 0 else Vector3.INF


# ------------------------------------------------------------------------------------------------ the look

## A long glassy slug of water, ringed with frost at its tail.
func _slug(t: float, _v: float, k: float) -> Array:
	var out := []
	var s := by_size("ball_m") * lerpf(0.7, 1.0, k)
	for i in 34:
		var u := i / 33.0
		var a := i * 2.4 + t * 9.0
		var w := s * (0.35 + 0.65 * sin(PI * pow(u, 0.65)))
		out.append(VoxelShape.cube(Vector3(cos(a) * w * 0.7, sin(a) * w * 0.7, lerpf(-1.3, 2.6, u) * s), s * lerpf(0.72, 0.34, u), WET[i % 3] if u < 0.72 else GLASS[i % 2], 0.0, 1.0, 1.0))
	return out


func paint(out: Array) -> void:
	if not trap.is_empty():
		for i in 34:
			var a := i * 2.4
			var d := sqrt(i / 34.0) * float(trap.r)
			out.append(VoxelShape.cube(trap.at + Vector3(cos(a) * d, -0.05 + 0.012 * sin(age * 2.2 + i), sin(a) * d), 0.24, WET[i % 3], 0.0, 1.0, 1.0))
	for s: Dictionary in set_in:       # (the water that hangs on him, before it sets)
		if is_instance_valid(s.f) and is_instance_valid(s.f.torso):
			for i in 22:
				var u := fposmod(i * 0.137 + age * 0.8, 1.0)
				var a := i * 2.4
				out.append(VoxelShape.cube(s.f.torso.global_position + Vector3(cos(a) * 0.27, 0.55 - 1.5 * u, sin(a) * 0.27), 0.12, WET[i % 4], 0.0, 1.0, 1.0))
	for s: Dictionary in sheet:
		_pane(out, s)
	if not falls.is_empty() and float(falls.down) < 0.0:
		var axis := UP.rotated((falls.way as Vector3).cross(UP).normalized(), -float(falls.lean))
		var side := (falls.way as Vector3).cross(UP).normalized()
		var fore := side.cross(axis)
		var tall := float(cfg.pillar_m) * clampf(float(falls.t) * 3.0, 0.0, 1.0)
		var hard := float(falls.t) > float(cfg.stand_s) * 0.55
		for j in 17:
			for i in 6:
				var a := TAU * i / 6.0 + (0.0 if hard else age * 5.0 + j)
				var w := lerpf(0.3, 0.2, j / 16.0)
				out.append(VoxelShape.cube((falls.at as Vector3) + axis * tall * j / 16.0 + (side * cos(a) + fore * sin(a)) * w, 0.21, GLASS[(i + j) % 4] if hard else WET[(i + j) % 4], 0.0, 1.0, 1.0))
	if coat > 0.0:
		var n := 0
		for p: VoxelPart in source.parts:
			n += 1
			if is_instance_valid(p) and not p.severed and not p.missing and p != source.head:
				var tr := p.global_transform.orthonormalized()
				for i in 6:
					var a := TAU * rnd(n * 6 + i, 1)
					out.append(VoxelShape.cube(tr * Vector3(cos(a) * p.half_ext.x * 1.1, lerpf(-0.8, 0.8, i / 5.0) * p.half_ext.y, sin(a) * p.half_ext.z * 1.1), 0.12, GLASS[(n + i) % 4], 0.0, 1.0, 1.0))
	if held >= 0.0:
		var hand := ev.caster.tip()
		var to: Vector3 = ev.aim_fn.call() if ev.aim_fn.is_valid() else ev.lock_point
		var hit := SpellPhysics.beam_contact(hand, to, source)
		if not hit.is_empty():
			to = hit.at
		var n := mini(56, int(hand.distance_to(to) / 0.16))
		for i in n:
			var u := fposmod((i + age * 20.0) / n, 1.0)
			var a := i * 2.0
			out.append(VoxelShape.cube(hand.lerp(to, u) + Vector3(cos(a), sin(a) - 1.2 * u * (1.0 - u) * 2.0, sin(a * 0.7)) * 0.06, 0.13 + 0.03 * rnd(i, 2), WET[i % 3] if u < 0.8 else GLASS[i % 2], 0.0, 1.0, 1.0))


## Running water while it is wet; big still plates with a ragged top once it has set.
func _pane(out: Array, s: Dictionary) -> void:
	var side := (s.way as Vector3).cross(UP).normalized()
	var wide := 2.0 * spec.radius_m * float(cfg.wall_k) / maxi(1, sheet.size() - 1)
	var tall := float(cfg.wall_tall_m) * (0.88 + 0.12 * sin(int(s.n) * 2.3)) * clampf(age * 5.0, 0.0, 1.0)
	var hard: bool = s.body != null
	var since := age - float(s.set)
	var cols := maxi(2, int(wide / 0.24))
	for x in cols:
		for y in int(tall / 0.24) + 1:
			var id := int(s.n) * 40 + x * 11 + y
			var at: Vector3 = (s.at as Vector3) + side * ((x + 0.5) / cols - 0.5) * wide
			if hard:
				out.append(VoxelShape.cube(at + UP * 0.24 * y + (s.way as Vector3) * 0.04 * (rnd(id, 1) - 0.5), 0.26, Color.WHITE if since < 0.1 else GLASS[int(rnd(int(s.n) * 3 + y / 3 + x / 2, 2) * 3.99)], 0.0, 1.0, 1.0))
			else:
				var u := fposmod(y * 0.24 - age * 3.0 + x * 0.3, tall)
				out.append(VoxelShape.cube(at + UP * u + (s.way as Vector3) * 0.08 * sin(age * 9.0 + id), 0.2, WET[id % 4], 0.0, 1.0, 1.0))
