extends "res://scripts/duel/pairs/pair_cast.gd"
## Light then Ice: PRISM. A bar of white light that arrives at once; where it lands a crystal of ice grows out of the spot,
## and the same light leaves the crystal as THREE, red, gold and blue, fanned out behind it. The crystal locks the joint
## it grew on. Any ray of this spell that meets ice anywhere in the arena splits again, whoever made that ice.
## Fire melts the crystal and with it the split; shadow swallows the ray that passes it; the Ward stops the ray that meets it.
const Ice := preload("res://scripts/duel/pairs/crystal.gd")
const WHITE_RAY := Color("8fdcff")
var rays: Array = []                 # {a, b, wide, edge, t, life}
var gems: Array = []                 # {at, axis, size, t, life, melt, lit, f, part, local, body}
var grips: Array = []
var spent := {}                      # fighter id -> J this cast has given him
var dark: Array = []                 # shadow that hangs in the way: {at, r, until}
var pending: Array = []              # {at, run}
var hold_t := -1.0
var _tick := 0.0
var charges := 0
var hover := {}
var trap := {}
var vox: VoxelShape
var lamps: Array = []


func start() -> void:
	if DisplayServer.get_name() != "headless":
		vox = VoxelShape.new()
		vox.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(vox)
	super()


func release_look() -> Dictionary:
	return {"chunks": [Ice.ICE[0], Ice.ICE[2], Ice.ICE[1]], "sparks": Ice.EDGE, "shape": "shard", "light": Ice.GOLD, "n": 22}


func bolt() -> void:
	_shoot(ev.tip, ev.aim_dir, by_size("reach_m"), 1.0, 0, true)
	cue("prism_ray", ev.tip)


func burst() -> void:
	for i in 3:
		_shoot(ev.tip, ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.burst_deg)) * (i - 1)), by_size("reach_m") * 0.6, 1.0 / 3.0, 0, true)
	cue("prism_ray", ev.tip)


func beam() -> void:
	hold_t = 0.0
	cue("prism_ray", ev.tip)


func wall() -> void:
	var spot := ground(ev.lock_point + UP * 0.2)
	if not spot.is_finite():
		return
	lasting = true
	var way := flat_aim()
	var side := way.cross(UP).normalized()
	var n := int(cfg.wall_gems)
	for i in n:
		var foot := ground(spot + side * lerpf(-1.0, 1.0, float(i) / (n - 1)) * spec.radius_m * float(cfg.wall_k) + way * 0.12 * (1 if i % 2 == 0 else -1))
		if foot.is_finite():
			_gem(foot, UP + side * 0.12 * sin(i * 2.3), float(cfg.wall_tall_m) * (0.86 + 0.14 * sin(i * 1.7)), spec.duration_s, true, 0.04 * i)
	# Once it stands, his own light goes through it.
	if gems.is_empty():
		return
	var mid: Vector3 = gems[gems.size() / 2].at + UP * float(cfg.wall_tall_m) * 0.6
	var prey := foe()
	if prey is Creature:     # (low or high, he sends the light through the wall where it will come out at the beast)
		var line := prey.torso.global_position - ev.caster.tip()
		var far := line.slide(UP).length()
		if far > 0.5:
			mid.y = clampf(ev.caster.tip().y + line.y * (mid - ev.caster.tip()).slide(UP).length() / far, spot.y + 0.25, spot.y + float(cfg.wall_tall_m) * 0.9)
	pending.append({"at": age + float(cfg.wall_wait_s), "run": func(): _shoot(ev.caster.tip(), ev.caster.tip().direction_to(mid), by_size("reach_m"), 1.0, 0, false)})
	cue("ice_grow", spot)


func nova() -> void:
	var c := feet_point()
	var r := spec.radius_m * float(cfg.nova_k)
	for i in 8:
		var a := TAU * i / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		var foot := ground(c + d * r)
		if foot.is_finite() and sees(c + UP * 0.8, foot + UP * 0.8):
			var g := _gem(foot, UP + d * 0.35, float(cfg.nova_tall_m), float(cfg.gem_s), false, 0.02 * i)
			var beam_way := d
			var prey := foe()
			if prey is Creature:     # (the crystal on its side turns its light up or down to a beast)
				var to := prey.torso.global_position - (g.at as Vector3) - UP * 0.6
				if to.slide(UP).length() > 0.05 and d.angle_to(to.slide(UP)) <= PI / 8.0 + 0.01:
					beam_way = to.normalized()
			pending.append({"at": age + 0.24 + 0.02 * i, "run": func(): _fan(g.at + UP * 0.6, beam_way, by_size("child_m") * 0.8, 1.0 / 8.0, 1, UP)})
	pending.append({"at": age + 0.12, "run": func():
		for i in 8:
			var a := TAU * i / 8.0
			_bar(c + UP * 0.9, c + UP * 0.6 + Vector3(cos(a), 0, sin(a)) * r, float(cfg.wide_m) * 0.8, Ice.EDGE[1])
		for f: Fighter in others():
			if f is Creature and flat_gap(f, c) <= r:     # (a great beast stands over the crystals: the light meets it on the way)
				var chest := c + UP * 0.9
				var to := f.torso.global_position - chest
				_shoot(chest + to.normalized() * 0.4, to.normalized(), r + to.length(), 0.5, 1, false, Ice.EDGE[1])})
	cue("ice_grow", c)


func rune() -> void:
	var spot := ground(ev.lock_point + UP * 0.2)
	if spot.is_finite():
		lasting = true
		trap = {"at": spot, "r": spec.radius_m, "arm": age + float(cfg.arm_s)}
		cue("ice_grow", spot)


func raise() -> void:
	var spot := ground(ev.lock_point + UP * 0.2)
	if spot.is_finite():
		lasting = true
		var g := _gem(spot + UP * float(cfg.hover_m), UP, float(cfg.hover_tall_m), spec.duration_s, false, 0.0)
		g.hover = true
		hover = {"gem": g, "next": age + 0.55, "left": int(cfg.hover_shots)}
		cue("ice_grow", spot)


func imbue() -> void:
	# A prism set on the wand: the next few Bolts he looses, of any school, leave three rays of light beside them.
	charges = int(cfg.wand_shots)
	(court.get_node("DuelSpells") as DuelSpells).released.connect(_wand_fired)
	cue("ice_grow", ev.caster.tip())


func _wand_fired(other: CastEvent, _effects: Array) -> void:
	if charges <= 0 or other == ev or other.caster != ev.caster or other.spec.form not in ["bolt", "burst", "beam"] or age > spec.duration_s:
		return
	charges -= 1
	note("wand", charges)
	_fan(other.tip, other.aim_dir, by_size("child_m"), 1.0 / float(cfg.wand_shots), 1, UP)
	cue("prism_ray", other.tip)


# ------------------------------------------------------------------------------------------------ light

func _bar(a: Vector3, b: Vector3, wide: float, edge: Color, life := -1.0) -> void:
	rays.append({"a": a, "b": b, "wide": wide, "edge": edge, "t": 0.0, "life": life if life > 0.0 else float(cfg.ray_s)})


## One ray. `k` is its share of the cast. `seed_ice`: it carries the ice, so it grows a crystal where it lands.
func _shoot(from: Vector3, dir: Vector3, reach: float, k: float, depth: int, seed_ice: bool, edge := WHITE_RAY, show := true) -> Dictionary:
	var d := dir.normalized()
	var route := preload("res://scripts/duel/pairs/light_path.gd").trace(self, from, from + d * reach, depth == 0)
	var hit: Dictionary = route.hit
	var end: Vector3 = route.to
	if route.turn.is_finite():
		for patch: Dictionary in dark:
			var first := Geometry3D.get_closest_point_to_segment(patch.at, from, route.turn)
			if first.distance_to(patch.at) < float(patch.r):
				_bar(from, first, float(cfg.wide_m) * sqrt(k), edge)
				note("swallowed", first)
				return {}
		if show:
			_bar(from, route.turn, float(cfg.wide_m) * sqrt(k), edge)
		reach -= from.distance_to(route.turn)
		from = route.turn
		d = route.dir
		note("mirage", from)
	for s: Dictionary in dark:
		var near := Geometry3D.get_closest_point_to_segment(s.at, from, end)
		if near.distance_to(s.at) < float(s.r):
			_bar(from, near, float(cfg.wide_m) * sqrt(k) * 1.2, edge)
			note("swallowed", near)
			return {}
	if show:
		_bar(from, end, float(cfg.wide_m) * clampf(sqrt(k) * 1.4, 0.72, 1.0), edge)
	if hit.is_empty():
		return {}
	if ground(end + UP * 0.1, 0.3).is_finite():
		home.scar.mark(end, 0.16, "char")
	var part := hit.collider as VoxelPart
	var f: Fighter = part.fighter if part != null else null
	if f != null:
		if f != source and home.can_hit(f) and not warded(f, d, end, "light"):
			_burn(f, part, end, d, k)
			if seed_ice:
				_seed(f, part, end, d, k, depth, reach)
		return hit
	var gem := _gem_of(hit.collider)
	var ice := not gem.is_empty() or _icy(hit.collider)
	if ice and depth < int(cfg.depth_max):
		if not gem.is_empty():
			gem.lit = 1.0
		note("split", end)
		cue("prism_split", end)
		_fan(end + d * (0.45 if not gem.is_empty() else 0.3), d, by_size("child_m"), k, depth + 1, UP)
	elif seed_ice:
		var wood: Breakable = SolidPieces.breakable_of(hit.collider)
		if wood != null:
			wood.struck(end, budget * k * float(cfg.ray_k), d)
		_gem(end, (hit.normal as Vector3 if hit.has("normal") else -d) + UP * 0.2, by_size("gem_m"), float(cfg.gem_s), true, 0.0)
		pending.append({"at": age + float(cfg.split_s), "run": func(): _fan(end + (hit.get("normal", -d) as Vector3) * 0.35, d.bounce((hit.get("normal", -d) as Vector3).normalized()), by_size("child_m"), k, depth + 1, UP)})
	return hit


## Three from one. The three together never carry more than the one did.
func _fan(from: Vector3, dir: Vector3, reach: float, k: float, depth: int, about: Vector3) -> void:
	note("fan", from)
	for i in 3:
		var d := dir.rotated(about, deg_to_rad(float(cfg.spread_deg)) * (i - 1))
		_shoot(from, d, reach, k * float(cfg.child_power), maxi(depth, 1), false, Ice.EDGE[i])
		if not rays.is_empty():
			rays[-1].life = float(cfg.child_s)
			rays[-1].hold = float(cfg.child_hold_s)


## The crystal on a body: it takes the joint, and its three rays leave behind him toward whoever stands there.
func _seed(f: Fighter, part: VoxelPart, at: Vector3, d: Vector3, k: float, depth: int, _reach: float) -> void:
	var g := _gem(at, -d + UP * 0.5, by_size("gem_m") * 0.8, float(cfg.gem_s), false, 0.0)
	g.part = part
	g.local = part.to_local(at)
	g.f = f
	ClothLayer.frost(f, part, at, 1.0)
	var grip := hold(f, at, float(cfg.lock_s), {"limbs": [part], "slow": float(cfg.lock_slow), "colors": [Ice.ICE[0], Ice.ICE[1], Ice.ICE[2]], "turns": 1.2, "width_m": 0.075, "emit": 0.35, "wrap_s": 0.12})
	if grip != null:
		grips.append(grip)
		note("locked", String(part.part_name))
	pending.append({"at": age + float(cfg.split_s), "run": func():
		if float(g.melt) > 0.0:
			return
		pay_off(f, d.slide(UP).normalized() + UP * 0.1, float(cfg.recoil_mps), {"kind": "frost", "climb_s": 0.2, "burn_s": 0.2, "linger_s": 3.0, "top": 0.8}, "light")
		g.lit = 1.0
		cue("prism_split", at)
		_fan(at + d * float(cfg.through_m), d, by_size("child_m"), k, depth + 1, UP)})


func _burn(f: Fighter, part: VoxelPart, at: Vector3, d: Vector3, k: float) -> void:
	var id := f.get_instance_id()
	var J := minf(budget * k * float(cfg.ray_k), budget - float(spent.get(id, 0.0)))
	if J <= 0.0:
		return
	spent[id] = float(spent.get(id, 0.0)) + J
	strike(f, part, at, d, J, "light", "burn", float(cfg.heat) * k)
	note("burned", spent.size())


# ------------------------------------------------------------------------------------------------ crystals

func _gem(at: Vector3, axis: Vector3, size: float, life: float, solid: bool, wait: float) -> Dictionary:
	var g := {"at": at, "axis": axis.normalized(), "size": size, "t": -wait, "life": life, "melt": 0.0, "lit": 0.0, "body": null, "seed": gems.size() + cast_id % 7}
	if solid:
		var b := StaticBody3D.new()
		b.collision_layer = VoxelPart.LAYER_WORLD
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = size * 0.27
		shape.height = size
		cs.shape = shape
		b.add_child(cs)
		add_child(b)
		var up: Vector3 = g.axis
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.FORWARD).normalized()
		b.global_transform = Transform3D(Basis(side, up, side.cross(up)).orthonormalized(), at + up * size * 0.5)
		b.set_meta(&"pair_ice", true)
		g.body = b
	gems.append(g)
	note("crystal", at)
	return g


func _gem_of(col: Object) -> Dictionary:
	for g: Dictionary in gems:
		if g.body != null and g.body == col:
			return g
	return {}


func _icy(col: Object) -> bool:
	if col is Node and (col as Node).has_meta(&"pair_ice"):
		return true
	var b := SolidPieces.breakable_of(col)
	return b != null and b.kind in ["ice", "glass", "crystal"]


func ice_points() -> Array:
	return gems.filter(func(g): return float(g.melt) <= 0.0 and float(g.t) > 0.0).map(func(g): return g.at + g.axis * float(g.size) * 0.5)


func _melt(g: Dictionary) -> void:
	if float(g.melt) > 0.0:
		return
	g.melt = 0.001
	if is_instance_valid(g.body):
		g.body.queue_free()
		g.body = null
	for grip: Variant in grips:
		if is_instance_valid(grip) and g.has("part") and grip.f == g.f:
			grip.release("melted")
	note("melted", g.at)
	cue("steam_hiss", g.at)


# ------------------------------------------------------------------------------------------------ each step

func step(dt: float) -> void:
	for r: Dictionary in rays:
		r.t = float(r.t) + dt
	rays = rays.filter(func(r): return float(r.t) < float(r.life))
	dark = dark.filter(func(s): return age < float(s.until))
	for k in range(pending.size() - 1, -1, -1):
		if age >= float(pending[k].at):
			var job: Callable = pending[k].run
			pending.remove_at(k)
			job.call()
	for g: Dictionary in gems:
		g.t = float(g.t) + dt
		g.lit = maxf(0.0, float(g.lit) - dt * 2.4)
		if float(g.melt) > 0.0:
			g.melt = float(g.melt) + dt * 2.2
		elif float(g.t) > float(g.life) or retired:
			_melt(g)
		if g.has("part"):
			if is_instance_valid(g.part) and not g.part.severed:
				g.at = g.part.to_global(g.local)
			else:
				_melt(g)
	gems = gems.filter(func(g): return float(g.melt) < 1.0)
	if hold_t >= 0.0:
		_sweep(dt)
	if not trap.is_empty():
		_wait_trap()
	if not hover.is_empty():
		_hover()


## Held: the ray stays on, its crystal rides the point it lands on and the three behind it rake with every turn of the wrist.
func _sweep(dt: float) -> void:
	hold_t += dt
	if hold_t > spec.duration_s or (ev.held_fn.is_valid() and not bool(ev.held_fn.call())) or not source.alive:
		hold_t = -1.0
		return
	_tick -= dt
	if _tick > 0.0:
		return
	_tick = float(cfg.beam_tick_s)
	var hand := ev.caster.tip()
	var aim: Vector3 = ((ev.aim_fn.call() as Vector3) - hand).normalized() if ev.aim_fn.is_valid() else ev.aim_dir
	var k := float(cfg.beam_tick_s) / spec.duration_s
	var hit := _shoot(hand, aim, by_size("reach_m"), k, 0, false, WHITE_RAY, false)
	var end: Vector3 = hit.at if not hit.is_empty() else hand + aim * by_size("reach_m")
	_bar(hand, end, float(cfg.wide_m) * 0.8, WHITE_RAY, float(cfg.beam_tick_s) * 1.35)
	if hit.is_empty():
		return
	if gems.is_empty():
		_gem(end, -aim + UP * 0.4, by_size("gem_m") * 0.75, spec.duration_s, false, 0.0)
		cue("ice_grow", end)
	gems[0].at = (gems[0].at as Vector3).lerp(end, 0.55)
	gems[0].lit = 0.9
	var part := hit.collider as VoxelPart
	if part != null and part.fighter != source and home.can_hit(part.fighter) and not told.has("locked") and not blocked.has(part.fighter.get_instance_id()):
		var grip := hold(part.fighter, end, float(cfg.lock_s), {"limbs": [part], "slow": float(cfg.lock_slow), "colors": [Ice.ICE[0], Ice.ICE[1], Ice.ICE[2]], "turns": 1.2, "width_m": 0.075, "emit": 0.35})
		if grip != null:
			grips.append(grip)
			note("locked", String(part.part_name))
	if blocked.is_empty():
		var out_way := aim if part != null else aim.bounce((hit.get("normal", -aim) as Vector3).normalized())
		for i in 3:
			var d := out_way.rotated(UP, deg_to_rad(float(cfg.spread_deg)) * (i - 1))
			var from: Vector3 = end + d * (float(cfg.through_m) if part != null else 0.35)
			var branch := preload("res://scripts/duel/pairs/light_path.gd").trace(self, from, from + d * by_size("child_m"), false)
			var h: Dictionary = branch.hit
			var to: Vector3 = branch.to
			if branch.turn.is_finite():
				_bar(from, branch.turn, float(cfg.wide_m) * 0.75, Ice.EDGE[i], float(cfg.beam_tick_s) * 1.35)
				from = branch.turn
				d = branch.dir
				note("mirage", from)
			_bar(from, to, float(cfg.wide_m) * 0.75, Ice.EDGE[i], float(cfg.beam_tick_s) * 1.35)
			var p2 := h.get("collider") as VoxelPart
			if p2 != null and p2.fighter != source and home.can_hit(p2.fighter) and not warded(p2.fighter, d, to, "light"):
				_burn(p2.fighter, p2, to, d, k * float(cfg.child_power))
		note("fan", end)


func _wait_trap() -> void:
	if age > spec.duration_s or retired:
		trap = {}
		return
	if age < float(trap.arm):
		return
	for f: Fighter in others():
		if f.in_air() or flat_gap(f, trap.at) > float(trap.r):
			continue
		# The crystal shoots up under his boot, and the light it kept leaves it upward in three.
		var at: Vector3 = trap.at
		trap = {}
		note("sprung", f)
		cue("prism_split", at)
		var g := _gem(at, UP, by_size("gem_m") * 1.3, float(cfg.gem_s), false, 0.0)
		g.lit = 1.0
		var limb: VoxelPart = Growth.lowest(f)
		if Knockback.rune_ward_k(f) >= 1.0:
			strike(f, limb, limb.global_position, UP, budget * 0.5, "ice", "stab")
			var grip := hold(f, limb.global_position, float(cfg.lock_s), {"limbs": [limb], "slow": 0.0, "colors": [Ice.ICE[0], Ice.ICE[1], Ice.ICE[2]], "turns": 1.2, "width_m": 0.075, "emit": 0.35})
			if grip != null:
				grips.append(grip)
				note("locked", String(limb.part_name))
		var to_him := (f.torso.global_position - at).normalized()
		_fan(at + UP * 0.35, to_him, by_size("child_m") * 0.6, 0.5, 1, to_him.cross(flat_aim()).normalized() if to_him.cross(flat_aim()).length() > 0.1 else Vector3.RIGHT)
		return


func _hover() -> void:
	var g: Dictionary = hover.gem
	if float(g.melt) > 0.0 or int(hover.left) <= 0 or not source.alive:
		hover = {}
		return
	if age < float(hover.next):
		return
	hover.next = age + float(cfg.hover_every_s)
	hover.left = int(hover.left) - 1
	var mid: Vector3 = g.at + UP * float(g.size) * 0.5
	var tip := ev.caster.tip()
	if not sees(tip, mid):
		return
	g.lit = 1.0
	_bar(tip, mid, float(cfg.wide_m) * 0.8, WHITE_RAY)
	cue("prism_split", mid)
	var target := foe()
	var way := mid.direction_to(target.torso.global_position) if target != null and mid.distance_to(target.torso.global_position) < by_size("child_m") else tip.direction_to(mid)
	_fan(mid + way * 0.3, way, by_size("child_m"), 1.0 / float(cfg.hover_shots), 1, UP)


# ------------------------------------------------------------------------------------------------ counters

func flame(at: Vector3, r: float) -> void:
	for g: Dictionary in gems:
		if ((g.at as Vector3) + g.axis * float(g.size) * 0.4).distance_to(at) <= r + float(g.size) * 0.4:
			_melt(g)
	if not trap.is_empty() and (trap.at as Vector3).distance_to(at) <= r + float(trap.r) * 0.5:
		trap = {}
		note("melted", at)


func shade(at: Vector3, r: float) -> void:
	dark.append({"at": at, "r": r, "until": age + float(cfg.shade_s)})
	note("shaded", at)


func over() -> bool:
	return age > 0.3 and rays.is_empty() and gems.is_empty() and pending.is_empty() and hold_t < 0.0 and trap.is_empty() and hover.is_empty() \
		and (charges <= 0 or age > spec.duration_s) and not grips.any(func(g): return is_instance_valid(g))


# ------------------------------------------------------------------------------------------------ the look

func _process(_dt: float) -> void:
	if vox == null:
		return
	var out := []
	for g: Dictionary in gems:
		if float(g.t) < 0.0:
			continue
		var grow := clampf(float(g.t) / float(cfg.grow_s), 0.0, 1.0)
		grow = 1.0 + 1.9 * pow(grow - 1.0, 3.0) + 0.9 * pow(grow - 1.0, 2.0)
		var m := float(g.melt)
		var at: Vector3 = g.at
		if g.get("hover", false):
			at += UP * 0.07 * sin(age * 2.2)
			var axis := (UP + Vector3(sin(age * 0.9), 0, cos(age * 0.7)) * 0.12).normalized()
			Ice.spire(out, Transform3D(Basis(Vector3.UP, age * 0.8) * Basis(axis.cross(Vector3.RIGHT).normalized(), axis, axis.cross(Vector3.RIGHT).normalized().cross(axis)).orthonormalized(), at + UP * float(g.size) * 0.5), float(g.size) * 0.5 * grow * (1.0 - m), float(g.size) * 0.42, float(g.lit))
			Ice.spire(out, Transform3D(Basis(Vector3.UP, age * 0.8) * Basis(Vector3.RIGHT, PI), at + UP * float(g.size) * 0.5), float(g.size) * 0.5 * grow * (1.0 - m), float(g.size) * 0.42, float(g.lit))
		else:
			Ice.cluster(out, at, g.axis, float(g.size) * (1.0 - m * 0.8), float(g.lit), grow * (1.0 - m), int(g.seed))
		if float(g.lit) > 0.5:
			Ice.star(out, at + g.axis * float(g.size) * 0.5, float(g.size) * 0.9, float(g.lit), 0.4)
		if m > 0.0:
			for i in 10:
				var a := i * 2.4
				out.append(VoxelShape.cube(at + Vector3(cos(a), 0, sin(a)) * m * 0.5 + UP * (0.3 * (1.0 - m) - 0.2 * m), 0.07 * (1.0 - m), Ice.ICE[i % 4], 0.3))
	var eye := get_viewport().get_camera_3d()
	for r: Dictionary in rays:
		var k := 1.0 - float(r.t) / float(r.life)
		var wide := float(r.wide)
		if r.has("hold"):
			# A coloured ray stands whole for `hold`, then burns away from its tail. The hit was over in its first step.
			# From across the yard it is drawn wider, so the three colours still part to the eye.
			k = 1.0 if float(r.t) < float(r.hold) else 0.52 * (float(r.life) - float(r.t)) / maxf(0.01, float(r.life) - float(r.hold))
			if eye != null:
				wide *= clampf(eye.global_position.distance_to(r.a) / float(cfg.child_near_m), 1.0, float(cfg.child_far_k))
		Ice.bar(out, r.a, r.b, wide, r.edge, k, age)
	if not trap.is_empty():
		_sigil(out)
	if charges > 0:
		var tip := ev.caster.tip()
		for i in charges:
			var a := age * 2.6 + TAU * i / charges
			Ice.spire(out, Transform3D(Basis(Vector3.UP, a), tip + Vector3(cos(a), 0.05, sin(a)) * 0.2 - UP * 0.1), 0.26, 0.12, 0.45 + 0.3 * sin(age * 5.0 + i), i)
	vox.set_cubes(Ice.clear_eye(out, get_viewport().get_camera_3d()))
	_lamps()


## The waiting snare: a flat snow star of ice set in the floor, three coloured seams and a white seed.
func _sigil(out: Array) -> void:
	var at: Vector3 = trap.at
	var r := float(trap.r) * clampf(age * 2.5, 0.0, 1.0)
	for k in 6:
		var a := TAU * k / 6.0
		var d := Vector3(cos(a), 0, sin(a))
		for j in 9:
			var u := (j + 1.0) / 9.0
			out.append(VoxelShape.cube(at + d * r * u + UP * 0.03, 0.10 - 0.04 * u, Ice.ICE[j % 4], 0.3, 1.0, 0.8))
			if j in [3, 5, 7]:
				for f in [-1.0, 1.0]:
					var b := d.rotated(UP, f * 0.95)
					for q in 3:
						out.append(VoxelShape.cube(at + d * r * u + b * 0.09 * (q + 1) + UP * 0.03, 0.065, Ice.ICE[(q + k) % 4], 0.35, 1.0, 0.8))
		if k % 2 == 0:
			for j in 6:
				out.append(VoxelShape.cube(at + d.rotated(UP, 0.52) * r * (0.25 + 0.12 * j) + UP * 0.05, 0.06, Ice.EDGE[k / 2], 1.0 + 0.5 * sin(age * 3.0 - j)))
	Ice.star(out, at + UP * 0.12, 0.22, 0.7 + 0.3 * sin(age * 2.4), age * 0.5)


func _lamps() -> void:
	var d := VfxDirector.current
	if not is_instance_valid(d):
		return
	var spots := []
	for r: Dictionary in rays:
		if spots.size() < 3:
			spots.append([r.b, r.edge if (r.edge as Color) != WHITE_RAY else Ice.GOLD])
	for g: Dictionary in gems:
		if spots.size() < 4 and float(g.t) > 0.0:
			spots.append([g.at + UP * 0.4, Ice.ICE[0]])
	while lamps.size() > spots.size():
		d.lights.release(lamps.pop_back())
	for i in spots.size():
		if i >= lamps.size():
			lamps.append(d.lights.request("travel", spots[i][1], 2.6, 4.0, spots[i][0]))
		d.lights.move(lamps[i], spots[i][0])


func _exit_tree() -> void:
	if is_instance_valid(VfxDirector.current):
		for l in lamps:
			VfxDirector.current.lights.release(l)


## Where a bot at `at` would be caught (see UniquePairs.hazard).
func hazard(at: Vector3) -> Vector3:
	return trap.at if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)) else Vector3.INF
