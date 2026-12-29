extends "res://scripts/duel/pairs/pair_cast.gd"
## Ice then Light: SNOWBLIND. A three-cornered shard flies and stabs, and light goes off inside it. Every piece of ice and
## glass near him throws that flash at his eyes, one after another, and each one makes the blindness longer. Turning away
## does not help: the light comes from the ice, not from the caster. On bare stone it is over almost at once.
## Each cast leaves a sheet of frost, so the second one is worse. Fire melts the ice, shadow dulls the flash, the Ward stops the shard.
const Ice := preload("res://scripts/duel/pairs/crystal.gd")
const Veil := preload("res://scripts/duel/pairs/veil.gd")
var shards: Array = []
var sheets: Array = []               # frost left on the floor: {at, r, t, life, melt}
var flashes: Array = []              # {at, to, t, wait, kind}
var masks: Array = []                # {f, until, t0}
var walls: Array = []                # standing ice: {at, tall, body, melt, t}
var pulses := {}                     # {at, r, next, left, every}
var trap := {}
var hold_t := -1.0
var _tick := 0.0
var armour := 0.0
const Sleeve := preload("res://scripts/duel/pairs/pair_forms.gd")
var _glare_reply := {}
var coat: float:
	get:
		return armour
var _dull := 0.0                     # shadow in the way: the flash carries no blindness until then
var vox: VoxelShape
var lamps: Array = []


func start() -> void:
	if DisplayServer.get_name() != "headless":
		vox = VoxelShape.new()
		vox.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(vox)
	super()


func release_look() -> Dictionary:
	return {"chunks": [Ice.ICE[2], Ice.CORE, Ice.ICE[0]], "sparks": [Ice.GOLD], "shape": "shard", "light": Ice.ICE[0], "n": 24}


func bolt() -> void:
	shards.append(throw_body("ice", budget, _stabbed, _shard_cubes))
	cue("shard_out", ev.tip)


func burst() -> void:
	for i in 3:
		shards.append(throw_body("ice", budget / 3.0, _stabbed, _shard_cubes, ev.tip, ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.burst_deg)) * (i - 1)).rotated(ev.aim_dir.cross(UP).normalized(), -0.12 * absf(i - 1))))
	cue("shard_out", ev.tip)


func beam() -> void:
	hold_t = 0.0
	cue("shard_out", ev.tip)


func wall() -> void:
	var spot := ground(ev.lock_point + UP * 0.2)
	if not spot.is_finite():
		return
	lasting = true
	var way := flat_aim()
	var side := way.cross(UP).normalized()
	var n := int(cfg.wall_slabs)
	for i in n:
		var foot := ground(spot + side * lerpf(-1.0, 1.0, float(i) / (n - 1)) * spec.radius_m * float(cfg.wall_k))
		if foot.is_finite():
			walls.append(_slab(foot, way, float(cfg.wall_tall_m) * (0.9 + 0.1 * sin(i * 2.2)), 0.05 * i))
	pulses = {"at": spot + UP * 0.9, "r": float(cfg.wall_near_m), "next": age + float(cfg.grow_s) + 0.35, "left": 99, "every": float(cfg.wall_every_s)}
	cue("ice_grow", spot)


func nova() -> void:
	var c := feet_point()
	var r := spec.radius_m * float(cfg.nova_k)
	for i in 10:
		var a := TAU * i / 10.0
		var foot := ground(c + Vector3(cos(a), 0, sin(a)) * r * 0.75)
		if foot.is_finite():
			sheets.append({"at": foot, "r": float(cfg.sheet_m) * 0.7, "t": -0.02 * i, "life": float(cfg.sheet_s), "melt": 0.0})
	_flash(c + UP * 1.1, r + float(cfg.radius_m) * 0.4, float(cfg.flash_s))
	for f: Fighter in others():
		if f.torso.global_position.distance_to(c) <= r + 0.3 and sees(c + UP * 0.9, f.torso.global_position):
			var way := (f.torso.global_position - c).slide(UP).normalized()
			if not warded(f, way, f.torso.global_position, "ice"):
				strike(f, f.torso, f.torso.global_position - way * 0.15, way, budget * 0.6, "ice", "stab")
	cue("ice_grow", c)


func rune() -> void:
	var spot := ground(ev.lock_point + UP * 0.2)
	if spot.is_finite():
		lasting = true
		sheets.append({"at": spot, "r": spec.radius_m, "t": 0.0, "life": spec.duration_s, "melt": 0.0})
		trap = {"at": spot, "r": spec.radius_m, "arm": age + float(cfg.arm_s)}
		cue("ice_grow", spot)


func raise() -> void:
	var spot := ground(ev.lock_point + UP * 0.2)
	if spot.is_finite():
		lasting = true
		walls.append(_slab(spot, flat_aim(), float(cfg.beacon_m), 0.0))
		walls[0].beacon = true
		pulses = {"at": spot + UP * float(cfg.beacon_m), "r": by_size("beacon_reach_m"), "next": age + float(cfg.grow_s) + 0.5, "left": int(cfg.beacon_shots), "every": float(cfg.beacon_every_s)}
		cue("ice_grow", spot)


func imbue() -> void:
	# Plates of shining ice on his own body: whoever strikes him from near gets the sun in the eyes.
	armour = spec.duration_s
	court.hits.landed.connect(_armour_struck)
	cue("ice_grow", source.torso.global_position)


func _armour_struck(h: HitEvent, f: Fighter, part: VoxelPart, _res: Dictionary) -> void:
	if get_meta(&"rolled_receipt","")=="ice+chaos":
		if armour<=0.0 or f!=source or f.untouchable or not Sleeve.robe_contact(_res):
			return
		if h.has_meta(&"attacking_creature"):
			var beast := instance_from_id(int(h.get_meta(&"attacking_creature"))) as Creature
			if not is_instance_valid(beast) or _allied_summon(beast):
				return
		elif h.caster_id==f.slot or SpellHits.teammate(h.caster_id,f):
			return
		armour = 0.0
		note("shed",age)
		_glare_reply = Sleeve.coat_hit(h,part.global_position)
		return
	if armour <= 0.0 or f != source or h.caster_id == source.slot or told.has("flash"):
		return
	_flash(part.global_position, float(cfg.armour_reach_m), float(cfg.flash_s))


# ------------------------------------------------------------------------------------------------ the flash

func _stabbed(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	if p.ward_hit:
		note("ward")
		return
	var at: Vector3 = hit.at
	var foot := ground(at, 3.0)
	var near: Array = Ice.mirrors(home, at, float(cfg.radius_m), int(cfg.mirrors_max))
	if foot.is_finite():
		sheets.append({"at": foot, "r": by_size("sheets_m"), "t": 0.0, "life": float(cfg.sheet_s), "melt": 0.0})
	if hit.body and is_instance_valid(hit.fighter):
		ClothLayer.frost(hit.fighter, hit.part, at, 0.8)
	_flash(at, float(cfg.radius_m), float(cfg.flash_s), near)


## The light goes off at `at`. What it does to each pair of eyes depends on how much ice stands round THEM.
func _flash(at: Vector3, r: float, base_s: float, known := [], sender: Dictionary = {}) -> void:
	note("flash", at)
	flashes.append({"at": at, "to": at, "t": 0.0, "wait": 0.0, "kind": "burst"})
	cue("snow_flash", at)
	if is_instance_valid(home.lab()) and home.lab().perception != null:
		home.lab().perception.reveal_at(at)
	if age < _dull:
		note("dulled", at)
		return
	for f: Fighter in others():
		if not sender.is_empty() and (not Sleeve.coat_from(f,sender) or friend(f) or _allied_summon(f)):
			continue
		var eyes := _eyes(f)
		if (flat_gap(f, at) if f is Creature else eyes.distance_to(at)) > r or not (eyes.distance_to(at) < 0.8 or sees(at.lerp(eyes, 0.1), eyes)):
			continue
		if blocked.has(f.get_instance_id()):
			continue
		var mirrors: Array = known if not known.is_empty() else Ice.mirrors(home, eyes, float(cfg.radius_m), int(cfg.mirrors_max))
		# A flash, not a ray: a fan of slivers from different facets, all together and gone at once.
		var fan: int = clampi(mirrors.size(), int(cfg.slivers_min), int(cfg.slivers_max)) if not mirrors.is_empty() else 0
		for i in fan:
			# (from one end of the ice to the other, high and low by turns, so that they meet at him from different sides)
			var facet: Vector3 = mirrors[roundi(lerpf(0.0, mirrors.size() - 1.0, float(i) / (fan - 1)))]
			var foot := ground(facet + UP * 0.2, 2.5)
			var low := foot.is_finite() and facet.y - foot.y < 0.4
			facet += UP * float(cfg.facet_m) * (0.25 * (i % 3) if low else [1.0, -1.4, 0.3, -0.6, 0.9, -1.1][i % 6])
			if i >= mirrors.size() or low:
				facet += Vector3(cos(i * 2.4), 0.0, sin(i * 2.4)) * float(cfg.facet_m)
			flashes.append({"at": facet, "to": eyes, "t": 0.0, "wait": 0.0, "kind": "sliver", "n": i})
		for i in mirrors.size():
			home.play("snow_glint", mirrors[i], cast_id + i)
		var secs := base_s * minf(float(cfg.max_mult), 1.0 + float(cfg.per_mirror) * mirrors.size())
		_blind(f, secs, mirrors.size())


func _eyes(f: Fighter) -> Vector3:
	return f.head.global_position if is_instance_valid(f.head) else f.torso.global_position + UP * 0.4


func _blind(f: Fighter, secs: float, count: int) -> void:
	for hood in home._alive():
		if hood.has_method(&"shelter_flash") and hood.shelter_flash(f):
			note("hood_guard", f)
			return
	if masks.any(func(m): return m.f == f) or not RuneTrap.claim_control(f, secs):
		note("immune")
		return
	home.blind(f, secs)
	if home.room.mine(f):
		Veil.over(home, home.room, f, cfg, secs, is_instance_valid(court.hud) and court.hud.reduce_motion)
	masks.append({"f": f, "until": age + secs, "t0": age, "span": secs})
	note("blinded", {"secs": secs, "mirrors": count})
	# He throws his head back and loses a step: a light shove, no wound.
	pay_off(f, (_eyes(f) - source.torso.global_position).slide(UP).normalized() + UP * 0.1, float(cfg.recoil_mps), {"kind": "frost", "climb_s": 0.15, "burn_s": 0.2, "linger_s": secs + 1.0, "top": 0.95}, "light")
	f.slow(minf(secs, 0.6), 0.45)
	if f is Creature:
		f.stagger = maxf(f.stagger, secs * 0.6 * home.room.dazes(f))


# ------------------------------------------------------------------------------------------------ each step

func _slab(at: Vector3, way: Vector3, tall: float, wait: float) -> Dictionary:
	var b := StaticBody3D.new()
	b.collision_layer = VoxelPart.LAYER_WORLD
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, tall, 0.26)
	cs.shape = box
	b.add_child(cs)
	add_child(b)
	b.global_transform = Transform3D(Basis(way.cross(UP).normalized(), UP, -way).orthonormalized(), at + UP * tall * 0.5)
	b.set_meta(&"pair_ice", true)
	return {"at": at, "tall": tall, "body": b, "melt": 0.0, "t": -wait, "way": way, "lit": 0.0}


func ice_points() -> Array:
	var out := []
	for s: Dictionary in sheets:
		if float(s.melt) <= 0.0 and float(s.t) > 0.1:
			# A sheet is as many mirrors as it is wide.
			for i in maxi(1, int(float(s.r) / 0.45)):
				out.append(s.at + Vector3(cos(i * 2.4), 0.05, sin(i * 2.4)) * float(s.r) * 0.6)
	for w: Dictionary in walls:
		if float(w.melt) <= 0.0:
			out.append(w.at + UP * float(w.tall) * 0.6)
	return out


func step(dt: float) -> void:
	if not _glare_reply.is_empty():
		var reply := _glare_reply
		_glare_reply = {}
		if not retired and is_instance_valid(source) and source.alive:
			_flash(reply.at,float(cfg.armour_reach_m),float(cfg.flash_s),[],reply)
	for x: Dictionary in flashes:
		x.wait = float(x.wait) - dt
		if float(x.wait) <= 0.0:
			x.t = float(x.t) + dt
	flashes = flashes.filter(func(x): return float(x.t) < (float(cfg.sliver_s) if x.kind == "sliver" else 0.36))
	for list in [sheets, walls]:
		for s: Dictionary in list:
			s.t = float(s.t) + dt
			if s.has("lit"):
				s.lit = maxf(0.0, float(s.lit) - dt * 2.0)
			if float(s.melt) > 0.0:
				s.melt = float(s.melt) + dt * 1.8
			elif float(s.t) > float(s.get("life", spec.duration_s)) or retired:
				_melt(s)
	sheets = sheets.filter(func(s): return float(s.melt) < 1.0)
	walls = walls.filter(func(s): return float(s.melt) < 1.0)
	masks = masks.filter(func(m): return age < float(m.until) and is_instance_valid(m.f) and m.f.alive)
	armour = maxf(0.0, armour - dt) if source.alive else 0.0
	if hold_t >= 0.0:
		_glare(dt)
	if not trap.is_empty() and age >= float(trap.arm):
		if age > spec.duration_s or retired:
			trap = {}
			return
		for f: Fighter in others():
			if not f.in_air() and flat_gap(f, trap.at) <= float(trap.r):
				var at: Vector3 = trap.at
				trap = {}
				note("sprung", f)
				var limb: VoxelPart = Growth.lowest(f)
				if Knockback.rune_ward_k(f) >= 1.0:
					strike(f, limb, limb.global_position, UP, budget * 0.6, "ice", "stab")
				_flash(at + UP * 0.5, float(cfg.radius_m), float(cfg.flash_s))
				return
	if not pulses.is_empty() and age >= float(pulses.next):
		if walls.is_empty() or int(pulses.left) <= 0 or age > spec.duration_s:
			pulses = {}
			return
		pulses.next = age + float(pulses.every)
		var near := others().any(func(f): return (flat_gap(f, pulses.at) if f is Creature else _eyes(f).distance_to(pulses.at)) <= float(pulses.r))
		if near or walls[0].has("beacon"):
			pulses.left = int(pulses.left) - 1
			for w: Dictionary in walls:
				w.lit = 1.0
			_flash(pulses.at, float(pulses.r), float(cfg.flash_s) * 0.8)


## Held: a cold bar of glare. Whatever it rests on freezes over and goes on flashing at whoever stands by it.
func _glare(dt: float) -> void:
	hold_t += dt
	if hold_t > spec.duration_s or (ev.held_fn.is_valid() and not bool(ev.held_fn.call())) or not source.alive:
		hold_t = -1.0
		return
	var hand := ev.caster.tip()
	var aim: Vector3 = ((ev.aim_fn.call() as Vector3) - hand).normalized() if ev.aim_fn.is_valid() else ev.aim_dir
	var hit := SpellPhysics.beam_contact(hand, hand + aim * by_size("reach_m"), source)
	var end: Vector3 = hit.at if not hit.is_empty() else hand + aim * by_size("reach_m")
	set_meta(&"glare", [hand, end])
	_tick -= dt
	if _tick > 0.0 or hit.is_empty():
		return
	_tick = float(cfg.beam_tick_s)
	var foot := ground(end, 2.5)
	if foot.is_finite():
		if sheets.is_empty() or (sheets[-1].at as Vector3).distance_to(foot) > 0.5:
			sheets.append({"at": foot, "r": 0.55, "t": 0.0, "life": float(cfg.sheet_s), "melt": 0.0})
			while sheets.size() > 14:
				sheets.pop_front()
		else:
			sheets[-1].r = minf(by_size("sheets_m"), float(sheets[-1].r) + 0.12)
	var part := hit.collider as VoxelPart
	if part != null and part.fighter != source and home.can_hit(part.fighter):
		if warded(part.fighter, aim, end, "ice"):
			hold_t = -1.0
			return
		strike(part.fighter, part, end, aim, budget * float(cfg.beam_tick_s) / spec.duration_s, "ice", "stab")
	if masks.is_empty() and hold_t > 0.25:
		_flash(end, float(cfg.radius_m) * 0.8, float(cfg.flash_s))


# ------------------------------------------------------------------------------------------------ counters

func _melt(s: Dictionary) -> void:
	if float(s.melt) > 0.0:
		return
	s.melt = 0.001
	if s.has("body") and is_instance_valid(s.body):
		s.body.queue_free()


func flame(at: Vector3, r: float) -> void:
	for list in [sheets, walls]:
		for s: Dictionary in list:
			if (s.at as Vector3).distance_to(at) <= r + float(s.get("r", 0.6)):
				_melt(s)
				note("melted", at)
				cue("steam_hiss", at)
	if not trap.is_empty() and (trap.at as Vector3).distance_to(at) <= r + float(trap.r):
		trap = {}


func shade(at: Vector3, _r: float) -> void:
	_dull = age + float(cfg.shade_s)
	note("dulled", at)


func over() -> bool:
	return age > 0.3 and flashes.is_empty() and sheets.is_empty() and walls.is_empty() and masks.is_empty() and trap.is_empty() and hold_t < 0.0 \
		and armour <= 0.0 and _glare_reply.is_empty() and not shards.any(func(p): return p != null and p.in_flight())


# ------------------------------------------------------------------------------------------------ the look

## A three-cornered splinter of ice, long and flat, with a caged spark in its heart.
func _shard_cubes(t: float, _v: float) -> Array:
	var out := []
	var long := by_size("shard_m")
	var spin := Basis(Vector3.FORWARD, t * 7.0)
	var rows := 13
	for z in rows:
		var u := float(z) / (rows - 1)
		var r := 0.15 * (1.0 - u) if u > 0.35 else 0.15 * (0.4 + 0.6 * u / 0.35)
		for k in 3:
			var a := TAU * k / 3.0
			for j in 2:
				var p := spin * (Vector3(cos(a), sin(a), 0) * r * (1.0 - 0.45 * j))
				out.append(VoxelShape.cube(p + Vector3(0, 0, (0.5 - u) * long), 0.095 - 0.045 * u, Ice.ICE[(k + z) % 4], 0.35, 1.0, 0.9))
		out.append(VoxelShape.cube(Vector3(0, 0, (0.5 - u) * long), 0.075 * (1.0 - 0.5 * u), Ice.GOLD, 2.2 + 0.8 * sin(t * 40.0 + z)))
	for i in 12:
		var u := fposmod(t * 2.4 + i * 0.21, 1.0)
		var a := i * 2.4
		out.append(VoxelShape.cube(Vector3(cos(a) * 0.16, sin(a) * 0.16, long * 0.5 + u * 0.8), 0.055 * (1.0 - u), Ice.CORE, 0.9))
	return out


func _process(_dt: float) -> void:
	if vox == null:
		return
	var out := []
	var eye := get_viewport().get_camera_3d()
	for s: Dictionary in sheets:
		_sheet_cubes(out, s)
	for w: Dictionary in walls:
		if float(w.t) > 0.0:
			_slab_cubes(out, w)
	for x: Dictionary in flashes:
		if float(x.wait) > 0.0:
			continue
		var t := float(x.t)
		if x.kind == "burst":
			# White goes off in a ball of straight shards, gone in a third of a second.
			var k := maxf(0.0, 1.0 - t / 0.36)
			Ice.star(out, x.at, 1.5, k, 0.3)
			for i in 26:
				var y := 1.0 - 2.0 * (i + 0.5) / 26.0
				var a := i * 2.39996
				var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
				for j in 3:
					out.append(VoxelShape.cube(x.at + d * (0.25 + t * 5.0 + 0.13 * j), (0.12 - 0.025 * j) * k, Ice.GOLD if j == 0 else Ice.ICE[2], 2.6 * k))
		else:
			_sliver_cubes(out, x, eye)
	for m: Dictionary in masks:
		_mask_cubes(out, m)
	if hold_t >= 0.0 and has_meta(&"glare"):
		var g: Array = get_meta(&"glare")
		var n := int((g[0] as Vector3).distance_to(g[1]) / 0.16)
		for i in n:
			var p := (g[0] as Vector3).lerp(g[1], float(i) / maxf(1, n))
			var a := i * 1.3 + age * 9.0
			out.append(VoxelShape.cube(p, 0.10, Ice.GOLD, 1.8))
			for q in 3:
				out.append(VoxelShape.cube(p + (Vector3(0, cos(a + TAU * q / 3.0), 0) + (g[1] - g[0]).normalized().cross(UP) * sin(a + TAU * q / 3.0)) * 0.12, 0.075, Ice.ICE[(i + q) % 4], 0.5, 1.0, 0.8))
	if armour > 0.0:
		_armour_cubes(out)
	if not trap.is_empty():
		Ice.star(out, trap.at + UP * 0.14, 0.34, 0.55 + 0.35 * sin(age * 3.0), age * 0.6)
	vox.set_cubes(Ice.clear_eye(out, eye))
	_lamps()


## Frost: a sheet frozen flat into the floor, white along its cracks, with a rim of small upright needles.
func _sheet_cubes(out: Array, s: Dictionary) -> void:
	var grow := clampf(float(s.t) / 0.28, 0.0, 1.0) * (1.0 - float(s.melt))
	if grow <= 0.02:
		return
	var full := float(s.r)
	var cell := maxf(0.13, full / 9.0)
	var n := ceili(full * 1.2 / cell)
	var at: Vector3 = s.at
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			var a := atan2(z, x)
			var edge := full * (0.84 + 0.13 * sin(a * 3.0 + at.x * 7.0) + 0.11 * sin(a * 7.0 + at.z * 5.0))
			var d := Vector2(x, z).length() * cell
			if d > edge * grow:
				continue
			var i := absi(x * 7 + z * 13 + int(at.x * 10.0))
			var vein := absf(sin(a * 3.0 + d * 1.6)) < 0.16 or absf(d - edge * 0.55) < cell * 0.4
			var glint := maxf(0.0, sin(age * 1.9 + float(i)) - 0.95) * 26.0
			var c: Color = Ice.CORE if vein else (Ice.ICE[2] as Color).lerp(Ice.ICE[i % 4], 0.45)
			out.append(VoxelShape.cube(at + Vector3(x * cell, 0.0 if not vein else 0.012, z * cell) - UP * cell * 0.36, cell * 1.0, c, 0.16 + glint + (0.3 if vein else 0.0), 1.0, 1.0))
			if d > edge * 0.86 and i % 3 == 0:
				for y in 2 + i % 2:
					out.append(VoxelShape.cube(at + Vector3(x * cell, cell * (0.3 + 0.55 * y), z * cell), cell * (0.62 - 0.17 * y), Ice.CORE if y else Ice.ICE[2], 0.35, 1.0, 1.0))


func _slab_cubes(out: Array, w: Dictionary) -> void:
	var grow := clampf(float(w.t) / float(cfg.grow_s), 0.0, 1.0) * (1.0 - float(w.melt))
	if w.has("beacon"):
		Ice.cluster(out, w.at, UP, float(w.tall), 0.35 + 0.65 * float(w.lit) + 0.15 * sin(age * 3.0), grow, 3)
		return
	# One glacier face made of leaning panes: jagged along the top, dark in the seams, and a bar of light that walks across it.
	var side: Vector3 = (w.way as Vector3).cross(UP).normalized()
	var place := (w.at as Vector3).dot(side)
	var rows := int(float(w.tall) / 0.15)
	for y in rows:
		if float(y) / rows > grow:
			break
		for x in 4:
			var peak := rows - absi(x - 1) * 2 - (1 if x == 3 else 0)
			if y > peak:
				continue
			var p: Vector3 = w.at + UP * (0.15 * y + 0.07) + side * 0.15 * (x - 1.5) + (w.way as Vector3) * 0.022 * (x - y * 0.35)
			var sweep := maxf(0.0, 1.0 - absf(fposmod((place + 0.15 * x + 0.10 * y) * 0.45 - age * 0.55, 1.0) - 0.5) * 9.0)
			var c: Color = (Ice.ICE[3] as Color).lerp(Ice.ICE[2], clampf(float(y) / rows + 0.15 * sin(x * 2.0 + y), 0.0, 1.0)) if x < 3 else Ice.ICE[3]
			var lit := float(w.lit)
			out.append(VoxelShape.cube(p, 0.156, c.lerp(Ice.GOLD, clampf(sweep * 0.8 + lit, 0.0, 1.0)), 0.15 + 0.9 * sweep + 2.0 * lit, 1.0, 1.0))
	out.append(VoxelShape.cube(w.at + UP * float(w.tall) * grow, 0.11, Ice.CORE, 0.5 + 2.0 * float(w.lit), 1.0, 1.0))


## One broken sliver of the flash: it leaps from its facet to the place his eyes were, and dies from the facet on.
func _sliver_cubes(out: Array, x: Dictionary, eye: Camera3D) -> void:
	var u := float(x.t) / float(cfg.sliver_s)
	var at: Vector3 = x.at
	var far := _far(eye, at)
	Ice.star(out, at, float(cfg.facet_star_m) * far, 1.0 - u, 0.8 + int(x.n))
	var run := at.distance_to(x.to)
	var size := float(cfg.sliver_m) * far
	var n := int(run / size)
	var head := clampf(u / 0.3, 0.0, 1.0)
	var tail := clampf((u - 0.35) / 0.65, 0.0, 1.0)
	for i in n:
		var w := float(i) / maxf(1.0, n)
		# (broken: three blocks of light, then a gap, another place in every sliver)
		if w > head or w < tail or (i + int(x.n) * 2) % 5 >= 3:
			continue
		out.append(VoxelShape.cube(at.lerp(x.to, w), size * lerpf(1.15, 0.6, w), Color.WHITE.lerp(Ice.ICE[2], w), lerpf(3.0, 1.2, w)))


## Small things are drawn a little larger far away, so that the player still reads them across the yard.
func _far(eye: Camera3D, at: Vector3) -> float:
	return clampf(eye.global_position.distance_to(at) / float(cfg.far_from_m), 1.0, float(cfg.far_k)) if eye != null else 1.0


## On him: at the moment it lands, a great star and one halo. Then a mask of rime over his eyes with a small still star in it, as long as
## he is blind. Nothing in it flickers.
func _mask_cubes(out: Array, m: Dictionary) -> void:
	var f: Fighter = m.f
	if not is_instance_valid(f.head) and not is_instance_valid(f.torso):
		return
	var head: VoxelPart = f.head if is_instance_valid(f.head) else f.torso
	var t := head.global_transform.orthonormalized()
	var h: Vector3 = head.half_ext
	var on := age - float(m.t0)
	var k := minf(1.0, on * 16.0) * clampf((float(m.until) - age) / 0.25, 0.0, 1.0)
	var far := _far(get_viewport().get_camera_3d(), head.global_position)
	var cell := 0.072 * far
	var front := t * Vector3(0, h.y * 0.12, h.z + 0.05 * far)
	for c in range(-5, 6):
		var a := c * 0.27
		var drop := 1 + absi(c * 3 + 1) % 3     # (icicles of different length along the lower edge)
		for y in range(-drop, 3):
			var r := Vector3(sin(a) * (h.x + 0.05 * far), h.y * 0.12 + y * cell * 0.92, cos(a) * (h.z + 0.05 * far))
			out.append(VoxelShape.cube(t * r, cell * (1.0 if y > -drop else 0.7) * k, Ice.CORE if (c + y) % 3 else Ice.ICE[2], 0.75, 1.0, 1.0))
	for i in 14:     # frost right round the head, so that it reads from the side and from behind
		var a := TAU * i / 14.0
		out.append(VoxelShape.cube(t * Vector3(sin(a) * (h.x + 0.04), h.y * 0.42, cos(a) * (h.z + 0.04)), cell * 0.9 * k, Ice.ICE[2], 0.6, 1.0, 1.0))
	var land := clampf(1.0 - on / float(cfg.land_s), 0.0, 1.0)
	Ice.star(out, front, (float(cfg.eye_star_m) + float(cfg.land_star_m) * land) * far, k, 0.0)
	if land > 0.0:
		var r := float(cfg.halo_m) * far * (1.0 - 0.45 * land)
		var side := t.basis.x
		for i in 20:
			var a := TAU * i / 20.0
			out.append(VoxelShape.cube(front + (side * cos(a) + t.basis.y * sin(a)) * r, 0.10 * far * land, Color.WHITE, 2.6 * land))


func _armour_cubes(out: Array) -> void:
	var n := 0
	var k := clampf(age * 4.0, 0.0, 1.0) * clampf(armour * 2.0, 0.0, 1.0)
	for p: VoxelPart in source.parts:
		n += 1
		if not is_instance_valid(p) or p.severed or p == source.head:
			continue
		var t := p.global_transform.orthonormalized()
		for i in 5:
			var a := TAU * i / 5.0 + n
			var y := lerpf(-0.6, 0.7, Ice.rnd(n, i))
			var c := t * Vector3(cos(a) * (p.half_ext.x + 0.05), y * p.half_ext.y, sin(a) * (p.half_ext.z + 0.05))
			var shine := maxf(0.0, sin(age * 2.4 + n + i * 1.9) - 0.8) * 8.0
			out.append(VoxelShape.cube(c, 0.125 * k, Ice.ICE[(i + n) % 4], 0.25 + shine, 1.0, 1.0))
			out.append(VoxelShape.cube(c + UP * 0.07, 0.07 * k, Ice.CORE, 0.4 + shine, 1.0, 1.0))


func _lamps() -> void:
	var d := VfxDirector.current
	if not is_instance_valid(d):
		return
	var spots := []
	for x: Dictionary in flashes:
		if x.kind == "burst" and spots.size() < 2:
			spots.append([x.at, Color.WHITE, 7.0 * maxf(0.0, 1.0 - float(x.t) / 0.36)])
	for m: Dictionary in masks:
		if spots.size() < 3 and is_instance_valid(m.f) and is_instance_valid(m.f.torso):
			spots.append([_eyes(m.f), Ice.CORE, 1.6])
	while lamps.size() > spots.size():
		d.lights.release(lamps.pop_back())
	for i in spots.size():
		if i >= lamps.size():
			lamps.append(d.lights.request("travel", spots[i][1], 3.0, 6.0, spots[i][0]))
		d.lights.move(lamps[i], spots[i][0])
		d.lights.set_energy(lamps[i], spots[i][2])


func _exit_tree() -> void:
	if is_instance_valid(VfxDirector.current):
		for l in lamps:
			VfxDirector.current.lights.release(l)


## Where a bot at `at` would be caught (see UniquePairs.hazard).
func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	return pulses.at if not pulses.is_empty() and near_flat(pulses.at, at, float(pulses.r)) else Vector3.INF
