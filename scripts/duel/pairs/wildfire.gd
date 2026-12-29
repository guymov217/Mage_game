extends "res://scripts/duel/pairs/pair_cast.gd"
## Nature and Fire. Living roots are the road and the fire is what drives on it.
## Nature first: the root arrives, takes the ankles, and a spark runs after it along the wood it laid (a fuse).
## Fire first: a burning seed bursts, its roots are lit as they sprout and carry the flame outward to any wood they touch.
## Water breaks the road, a blade parts it, a spark from anybody else lights it early.
var roots: Growth
var grips: Array = []
var fuse := []                       # {node, at}: when a spark is set to a root
var fuse_first := false              # nature first: the fuse is the whole point
var heat := 0.0
var burnt := {}                      # fighter id -> times this cast's strip has licked him
var _lick := 0.0
var _withered := false
var posts: Array = []                # hedge columns: {body, nodes, hp}
var trunk: RigidBody3D
var trunk_nodes := PackedInt32Array()
var trunk_local := PackedVector3Array()
var trunk_hit := false
var whip := {}
var trap := {}
var coat := {}
const Sleeve := preload("res://scripts/duel/pairs/pair_forms.gd")
var _splinters := {}
var _reply_until := 0.0
var _stake_id := 0
var _stake_part: VoxelPart
var vines: Array = []               # {f, node, left, nodes, rest, ...}: up to a beast that hangs over the roots
var _known := 0


func start() -> void:
	fuse_first = spec.subject == "nature"
	heat = float(share.get("fire", 0.0)) * float(cfg.heat_k)
	if spec.form == "wall":
		cfg = cfg.duplicate()
		cfg.fire_mps = cfg.hedge_fire_mps      # (a standing hedge is eaten column by column, not run through like a fuse)
	roots = Growth.new(cfg, rng.randi(), source)
	roots.wet_at = home.soaked
	roots.hot = not fuse_first
	add_child(roots)
	roots.reached.connect(_reached)
	roots.lit.connect(_lit)
	roots.charred.connect(_scorch)
	lasting = spec.form != "imbue"
	super()


## The wand's side, unless furniture stands there: nobody should have to look for his own spell behind a table.
func _open_side(way: Vector3) -> float:
	var from := feet_point() + UP * 0.45
	var side := way.cross(UP)
	for s: float in [1.0, -1.0]:
		var out := from + side * s * float(cfg.start_clear_m)
		if sees(from, out) and sees(out, out + way * float(cfg.start_m) * 1.6):
			return s
	return 1.0


func release_look() -> Dictionary:
	if spec.subject == "nature":
		return {"chunks": [Color("7ed957"), Color("4caf50"), Color("5d4a26"), Color("6f5b30")], "sparks": [Color("ff7a1a"), Color("ffb52e")], "shape": "leaf", "light": Color("9fd65a")}
	return {"chunks": [Color("3a2a17"), Color("17110f"), Color("5d4a26")], "sparks": [Color("ff7a1a"), Color("ffb52e"), Color("e0400e")], "shape": "block", "light": Color("ff8a2a"), "n": 32}


## Where wood has burnt out the stone under it stays black, and every few steps it goes on smoking.
func _scorch(i: int) -> void:
	var at := ground(roots.pos[i], 0.6)
	if at.is_finite():
		home.scar.mark(at, roots.girth[i] * float(cfg.scorch_k), "char")
	if i % int(cfg.smoke_every) == 0:
		home.scar.smoke(roots.pos[i], float(cfg.smoke_m), float(cfg.smoke_s))


# ------------------------------------------------------------------------------------------------ the forms

func bolt() -> void:
	if fuse_first:
		var way := flat_aim()
		# It breaks out beside his boots on the wand's side, where he and his foe both see it leave.
		var base := ground(feet_point() + way * float(cfg.start_m) + way.cross(UP) * float(cfg.start_side_m) * _open_side(way))
		if not base.is_finite():
			return
		var i := roots.add(base, -1, _girth())
		var seek := ev.lock_point if ev.lock_point.distance_to(base) > 1.0 else Vector3.INF
		# A root cannot see, but it feels a step: a shot along the floor that passes near his boots is a shot at his boots.
		var prey := foe()
		if prey != null and seek.is_finite():
			var boots := Vector3(prey.torso.global_position.x, base.y, prey.torso.global_position.z)
			boots += (prey.torso.linear_velocity.slide(UP) * boots.distance_to(base) / float(cfg.root_mps)).limit_length(1.2)
			if Geometry3D.get_closest_point_to_segment(boots, base, Vector3(seek.x, base.y, seek.z)).distance_to(boots) < float(cfg.aim_feel_m):
				seek = boots
		var road := PackedVector3Array()
		if seek.is_finite():
			var goal := base + (seek - base).slide(UP).limit_length(by_size("reach_m"))
			road = roots.route(base, goal, float(cfg.detour_k))
		roots.arm(i, way, by_size("reach_m"), {"main": true, "shoots": true, "seek": road[0] if not road.is_empty() else seek, "road": road, "thick": _girth()})
		_fuse(i, float(cfg.fuse_s))
		cue("root_creep", base)
	else:
		throw_body("fire", budget, _burst_open, _seed_cubes)


func burst() -> void:
	var at := ev.lock_point
	var d := (at - source.torso.global_position).slide(UP).limit_length(float(cfg.burst_reach_m))
	var spot := ground(source.torso.global_position + d)
	if not spot.is_finite():
		return
	# A closed ring of root with spokes standing up inside it. The spark goes round the ring, not straight across.
	var r := spec.radius_m * float(cfg.burst_k)
	var ring := _ring(spot, r, 20, _girth())
	for i in range(0, ring.size(), 3):
		roots.arm(ring[i], spot - roots.pos[ring[i]], r * 0.8, {"wait": float(cfg.erupt_s) + 0.02 * i, "mps": 6.0})
	_fuse(ring[0], float(cfg.fuse_s) + float(cfg.erupt_s))
	_heave(spot, r, "nature")
	cue("root_burst", spot)


func beam() -> void:
	# A vine whip held in the hand. It strikes along the aim while it is held and burns from the handle out.
	var n := int(cfg.whip_nodes)
	var last_i := -1
	for i in n:
		last_i = roots.add(ev.tip + ev.aim_dir * 0.02 * i, last_i, _girth() * lerpf(0.95, 0.5, float(i) / n), UP)
	whip = {"len": 0.4, "acc": {}, "tick": 0.0, "hold": 0.0, "grip": false}
	if roots.art != null:
		roots.art.moving = true
	_fuse(0, float(cfg.whip_fuse_s))
	cue("root_creep", ev.tip)


func wall() -> void:
	var at := ground(Vector3(ev.lock_point.x, ev.lock_point.y + 0.3, ev.lock_point.z))
	if not at.is_finite():
		return
	var way := flat_aim()
	var side := way.cross(UP).normalized()
	var half := spec.radius_m * float(cfg.hedge_k)
	var cols := maxi(5, roundi(half * 2.0 / float(cfg.hedge_step_m)))
	var prev := PackedInt32Array()
	for c in cols:
		var x := lerpf(-half, half, float(c) / (cols - 1))
		var foot := ground(at + side * x)
		if not foot.is_finite() or not sees(at + UP * 0.4, foot + UP * 0.4):
			continue      # (furniture stands here: the hedge closes over the gap, so the fire has a road across it)
		if not prev.is_empty() and roots.pos[prev[0]].distance_to(foot) > float(cfg.hedge_gap_m):
			prev = PackedInt32Array()
		var stack := PackedInt32Array()
		var rows := int(cfg.hedge_rows)
		for y in rows:
			var p := foot + UP * float(cfg.hedge_rise_m) * y + side * sin(c * 1.9 + y * 0.8) * 0.07 + way * sin(c * 2.7 + y * 1.3) * 0.10
			var i := roots.add(p, stack[-1] if y > 0 else (prev[0] if not prev.is_empty() else -1), _girth() * 1.05, way)
			if i < 0:
				break
			roots.born[i] = age + 0.035 * y + 0.05 * absf(c - cols * 0.5)
			roots.changed[i] = roots.born[i]
			if y > 0 and y < prev.size() and (c + y) % 2 == 0:
				roots.join(i, prev[y])
			stack.append(i)
		posts.append(_post(foot, way, stack))
		prev = stack
	if posts.is_empty():
		return
	if fuse_first:
		# Its near end catches first and the hedge is eaten column by column.
		var near: Dictionary = posts[0] if (posts[0].foot as Vector3).distance_to(source.torso.global_position) < (posts[-1].foot as Vector3).distance_to(source.torso.global_position) else posts[-1]
		_fuse(near.nodes[0], float(cfg.hedge_fuse_s))
	else:
		# Alight as it stands, and its roots carry the fire on sideways past both ends.
		_fuse(posts[posts.size() / 2].nodes[0], 0.12)
		roots.arm(posts[0].nodes[0], -side, float(cfg.hedge_run_m), {"wait": 0.35, "shoots": true, "mps": 3.4})
		roots.arm(posts[-1].nodes[0], side, float(cfg.hedge_run_m), {"wait": 0.35, "shoots": true, "mps": 3.4})
	cue("root_burst", at)


func nova() -> void:
	var c := feet_point()
	var r := spec.radius_m * float(cfg.nova_k)
	if fuse_first:
		# Spokes race out of his feet and the fire follows them from the caster outward.
		var hub := _ring(c, 0.5, 10, _girth())
		for i in hub.size():
			roots.arm(hub[i], roots.pos[hub[i]] - c, r - 0.5, {"shoots": i % 2 == 0, "mps": 9.0})
		_fuse(hub[0], float(cfg.fuse_s) * 0.8)
		_fuse(hub[5], float(cfg.fuse_s) * 0.8)
	else:
		# A wheel of roots that is born burning. He stands in the calm middle of it.
		var ring := _ring(c, r * 0.62, 24, _girth())
		for i in range(0, ring.size(), 2):
			roots.arm(ring[i], roots.pos[ring[i]] - c, r * 0.38, {"mps": 7.0, "wait": 0.10})
		for i in range(0, ring.size(), 6):
			_fuse(ring[i], 0.05)
	_heave(c, r, spec.subject)
	cue("root_burst", c)


func rune() -> void:
	var at := ground(ev.lock_point)
	if not at.is_finite():
		return
	# A flat knot of root sunk in the paving: outer band, inner coil, a dark seed. It waits; a boot springs it.
	var r := spec.radius_m * float(cfg.rune_k)
	var ring := _ring(at, r, 22, _girth() * 0.7)
	var coil := -1
	for i in 26:
		var u := float(i) / 25.0
		var a := TAU * 1.7 * u
		coil = roots.add(at + Vector3(cos(a), 0, sin(a)) * r * lerpf(0.12, 0.86, u), coil, _girth() * 0.55)
	roots.join(coil, ring[int(22 * 0.7) % ring.size()])
	trap = {"at": at, "r": r, "ring": ring, "seed": 22, "sprung": false, "arm": age + float(cfg.rune_arm_s)}
	cue("root_creep", at)


func raise() -> void:
	var at := ground(ev.lock_point)
	if not at.is_finite():
		return
	var prev := -1
	var rows := int(cfg.tree_rows)
	for y in rows:
		prev = roots.add(at + UP * float(cfg.tree_rise_m) * y + Vector3(sin(y * 0.9), 0, cos(y * 1.3)) * 0.035, prev, _girth() * lerpf(1.75, 0.9, float(y) / rows))
		roots.born[prev] = age + 0.045 * y
		roots.changed[prev] = roots.born[prev]
		trunk_nodes.append(prev)
		if y >= rows / 2:
			var a := y * 2.4
			var twig := prev
			for k in 3:
				twig = roots.add(roots.pos[twig] + Vector3(cos(a), 0.55 - 0.1 * k, sin(a)) * 0.17, twig, _girth() * (0.8 - 0.16 * k))
				roots.born[twig] = age + 0.045 * y + 0.07 * (k + 1)
				roots.changed[twig] = roots.born[twig]
				trunk_nodes.append(twig)
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		roots.arm(trunk_nodes[0], Vector3(cos(a), 0, sin(a)), spec.radius_m * 1.7, {"shoots": i % 2 == 0, "mps": 4.0})
	posts.append(_post(at, flat_aim(), trunk_nodes, Vector3(0.34, float(cfg.tree_rise_m) * rows, 0.34)))
	_fuse(trunk_nodes[0], float(cfg.tree_fuse_s) if fuse_first else 0.15)
	_heave(at, spec.radius_m * 1.6, spec.subject)
	cue("root_burst", at)


func imbue() -> void:
	coat = {"left": int(cfg.coat_plates), "until": age + spec.duration_s, "next": 0.0, "vox": null, "hot": 0.0}
	if DisplayServer.get_name() != "headless":
		coat.vox = VoxelShape.new()
		(coat.vox as VoxelShape).physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(coat.vox)
	court.hits.landed.connect(_coat_struck)
	cue("root_creep", source.torso.global_position)


# ------------------------------------------------------------------------------------------------ shared pieces

func _girth() -> float:
	return by_size("girths_m")


func _fuse(node: int, wait: float) -> void:
	fuse.append({"node": node, "at": age + wait})


func _ring(c: Vector3, r: float, n: int, thick: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in n:
		var a := TAU * i / n
		var p := ground(c + Vector3(cos(a), 0, sin(a)) * r, 0.6)
		if not p.is_finite():
			p = c + Vector3(cos(a), 0, sin(a)) * r
		out.append(roots.add(p, out[-1] if i > 0 else -1, thick))
	roots.join(out[0], out[-1])
	return out


func _post(foot: Vector3, way: Vector3, nodes: PackedInt32Array, size := Vector3.ZERO) -> Dictionary:
	var b := StaticBody3D.new()
	b.collision_layer = VoxelPart.LAYER_WORLD
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size if size != Vector3.ZERO else Vector3(float(cfg.hedge_step_m) * 1.1, float(cfg.hedge_rise_m) * int(cfg.hedge_rows), 0.24)
	cs.shape = box
	b.add_child(cs)
	add_child(b)
	b.global_transform = Transform3D(Basis(way.cross(UP).normalized(), UP, -way).orthonormalized(), foot + UP * box.size.y * 0.5)
	return {"body": b, "nodes": nodes, "foot": foot, "hp": float(cfg.post_J), "up": true}


## Roots breaking through the floor lift whoever stands there: one blow, one cast, falling off with distance.
func _heave(c: Vector3, r: float, school: String) -> void:
	for f: Fighter in others():
		var d := (f.torso.global_position - c).slide(UP)
		if flat_gap(f, c) > r + 0.3 or f.in_air() or not sees(c + UP * 0.5, f.torso.global_position):
			continue
		var way := (d.normalized() + UP * float(cfg.heave_up)).normalized() if d.length() > 0.05 else UP
		if warded(f, way.slide(UP).normalized(), f.torso.global_position, school):
			continue
		var limb: VoxelPart = Growth.lowest(f)
		strike(f, limb, limb.global_position, way, budget * float(cfg.tip_k) * (1.0 - 0.5 * d.length() / (r + 0.3)), school)
		_hold_at(f, _nearest(f.torso.global_position))


func _reached(f: Fighter, node: int, way: Vector3) -> void:
	if not home.can_hit(f) or grips.any(func(g): return is_instance_valid(g) and g.f == f):
		return
	var at := roots.pos[node]
	if warded(f, way, at + UP * 0.6, "nature"):
		return
	if not struck.has(f.get_instance_id()):
		var limb: VoxelPart = Growth.lowest(f)
		strike(f, limb, limb.global_position, (way + UP * float(cfg.heave_up)).normalized(), budget * float(cfg.tip_k), "nature")
	# A crown of rootlets breaks out round his boots.
	for i in 5:
		roots.arm(node, way.rotated(UP, TAU * (i + 0.5) / 5.0), float(cfg.crown_m), {"grab": false, "mps": 5.0, "thick": _girth() * 0.75})
	_hold_at(f, node)


## A beast that hangs over the roots is not out of their reach: a vine stands up out of the floor under it, winds itself to its
## underside and takes hold there. The fire climbs the same vine.
func _reach_up() -> void:
	for v: Dictionary in vines:
		if is_instance_valid(v.f) and v.f.alive:
			# It hangs on as the beast drifts: the vine leans after it from the root up.
			var gone := ((v.limb as VoxelPart).global_position + (v.hook as Vector3) - (v.low as Vector3)).limit_length(float(v.give)) if is_instance_valid(v.limb) else Vector3.ZERO
			for k in v.nodes.size():
				var u: float = (k + 1.0) / v.nodes.size()
				roots.pos[v.nodes[k]] = v.rest[k] + gone * u * u
		if v.left > 0.0:
			v.left = float(v.left) - get_physics_process_delta_time()
			if v.left <= 0.0 and is_instance_valid(v.f) and v.f.alive and roots.state[v.node] in [Growth.GREEN, Growth.BURN]:
				_reached(v.f, v.node, UP)
	var n := roots.pos.size()
	if n == _known or not trap.is_empty():
		return
	var tune: Dictionary = Tuning.value("pairs.afloat")
	for f: Fighter in others():
		if vines.any(func(v): return v.f == f):
			continue
		var air := afloat(f)
		if air.is_empty():
			continue
		for i in range(_known, n):
			if (roots.pos[i] - (air.under as Vector3)).slide(UP).length() <= float(tune.near_m):
				_vine(f, i, air.low, tune)
				break
	_known = roots.pos.size()


func _vine(f: Fighter, from: int, low: Vector3, tune: Dictionary) -> void:
	var a := roots.pos[from]
	var rows := maxi(3, int(a.distance_to(low) / float(tune.step_m)))
	var last := from
	var wide := float(tune.sway_m)
	var nodes := PackedInt32Array()
	var rest := PackedVector3Array()
	for k in rows:
		var u := (k + 1.0) / rows
		var turn := u * TAU * 1.5
		var i := roots.add(a.lerp(low, u) + Vector3(cos(turn), 0, sin(turn)) * wide * sin(u * PI), last, _girth() * lerpf(1.5, 0.9, u))
		if i < 0:
			break
		roots.born[i] = age + a.distance_to(roots.pos[i]) / float(tune.vine_mps)
		roots.changed[i] = roots.born[i]
		last = i
		nodes.append(i)
		rest.append(roots.pos[i])
	var limb := Growth.lowest(f)
	if roots.art != null:
		roots.art.moving = true
	vines.append({"f": f, "node": last, "left": maxf(0.01, roots.born[last] - age), "nodes": nodes, "rest": rest, "low": low,
		"limb": limb, "hook": low - limb.global_position, "give": float(tune.give_m)})
	cue("root_burst", a)


func _nearest(at: Vector3) -> int:
	var best := -1
	for i in roots.pos.size():
		if best < 0 or roots.pos[i].distance_squared_to(at) < roots.pos[best].distance_squared_to(at):
			best = i
	return best


func _hold_at(f: Fighter, node: int) -> void:
	var under := ground(f.torso.global_position, 3.0 if not f is Creature else float(Tuning.value("pairs.afloat").top_m))
	var knot := _knot()
	if vines.any(func(v): return v.f == f):     # (no boots, no floor: the vine drags at what hangs from it)
		knot.merge({"limbs": [Growth.lowest(f)], "claws": 0, "slow": float(Tuning.value("pairs.afloat").drag)}, true)
	var g := hold(f, under if under.is_finite() else roots.pos[node], float(cfg.hold_max_s), knot)
	if g == null:
		return
	g.set_meta("node", node)
	g.ended.connect(_let_go.bind(g))
	grips.append(g)
	note("gripped", f)
	cue("root_grab", f.torso.global_position)
	if roots.state[maxi(node, 0)] == Growth.BURN:
		_burn_grip(g)


## Roots as thick as his arm, up to the knee.
func _knot(limbs := []) -> Dictionary:
	return {"limbs": limbs, "width_m": float(cfg.knot_m), "turns": 2.6, "strands": 3, "bulk": 1.45, "claws": int(cfg.claws), "knee_m": float(cfg.knee_m)}


func _let_go(why: String, g: Grip) -> void:
	note("released", why)
	cue("root_snap", g.anchor)


## THE PAYOFF. The fire has come as far as his boots: it bursts there, throws him back off the roots and climbs his robe.
## The heat is shared out over the parts it climbs, so the whole of it is still one cast's burn.
func _burn_grip(g: Grip) -> void:
	if g.burning or g.done:
		return
	g.burn()
	note("fire_arrived", age)
	cue("wildfire_blast", g.anchor)
	var f := g.f
	var limb: VoxelPart = g.limbs[0] if is_instance_valid(g.limbs[0]) else f.torso
	var back := (f.torso.global_position - source.torso.global_position).slide(UP).normalized()
	strike(f, limb, limb.global_position, (back + UP * 0.4).normalized(), budget * float(cfg.fire_k), "fire", "burn", heat * 0.4)
	var p := pay_off(f, (back + UP * 0.15).normalized(), float(cfg.recoil_mps), {"kind": "flame", "climb_s": float(cfg.climb_s), "burn_s": float(cfg.robe_burn_s), "linger_s": float(cfg.robe_char_s)}, "fire")
	if p != null:
		p.climbed.connect(_climb.bind(f))
		home.scar.mark(g.anchor, 0.42, "char")
		home.scar.smoke(g.anchor + UP * 0.2, float(cfg.smoke_m) * 1.4, float(cfg.smoke_s) * 1.5)


func _climb(part: VoxelPart, at: Vector3, f: Fighter) -> void:
	if is_instance_valid(f) and f.alive:
		if f is Creature and home.room.scorches():
			strike(f, part, at, UP, budget * float(cfg.fire_k) / float(cfg.climb_parts), "fire", "burn", heat * 0.6 / float(cfg.climb_parts))
			return     # (it wears no robe: the flame that climbs it eats into its own matter)
		ClothLayer.ignite(f, part, at, heat * 0.6 / float(cfg.climb_parts) * SpellHits.damage_scale(source.slot, f))


func _lit(node: int) -> void:
	for g: Variant in grips:
		if is_instance_valid(g) and not g.done and (int(g.get_meta("node", -1)) == node or roots.pos[node].distance_to(g.anchor) <= float(cfg.arrive_m)):
			_burn_grip(g)
	if not told.has("alight"):
		note("alight", age)
		cue("fuse_light", roots.pos[node])
	elif node % 9 == 0:
		cue("fuse_spit", roots.pos[node])


# ------------------------------------------------------------------------------------------------ fire first: the burning seed

func _seed_cubes(t: float, _v: float) -> Array:
	var out := []
	# A knot of wood split by heat, with live roots already whipping behind it.
	for i in 26:
		var y := 1.0 - 2.0 * (i + 0.5) / 26.0
		var a := i * 2.39996 + t * 5.0
		var r := sqrt(1.0 - y * y)
		var hot := i % 3 == 0
		out.append(VoxelShape.cube(Vector3(cos(a) * r, y, sin(a) * r) * 0.17, 0.105, Color("ffc23d") if hot else Color("3a2a17"), 2.0 if hot else 0.0))
	for i in 5:
		var a := TAU * i / 5.0 + t * 2.2
		for k in 7:
			var u := float(k) / 6.0
			var w := sin(t * 16.0 + k * 0.9 + i) * 0.07 * u
			out.append(VoxelShape.cube(Vector3(cos(a) * (0.16 + 0.10 * sin(u * PI)) + w, sin(a) * (0.16 + 0.10 * sin(u * PI)), 0.10 + u * 0.62), 0.062 * (1.0 - u * 0.5),
				Color("ff8a1a") if (k + int(t * 20.0)) % 4 == 0 else (Color("6f9a35") if k > 4 else Color("5d4a26")), 1.5 if (k + int(t * 20.0)) % 4 == 0 else 0.0))
	for i in 16:
		var u := fposmod(t * 3.2 + i * 0.137, 1.0)
		var a := i * 2.4
		out.append(VoxelShape.cube(Vector3(cos(a) * 0.15 * (1.0 - u), sin(a) * 0.15 * (1.0 - u) + 0.10 * u, 0.12 + u * 0.75), 0.13 * (1.0 - u), Color("ffc23d") if u < 0.35 else Color("ff6a14"), 1.8 - u))
	return out


func _burst_open(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if p.ward_hit or not hit.get("first", false) or hit.get("curtain", false) or told.has("opened"):
		return
	var at: Vector3 = hit.at + hit.normal * 0.06
	note("opened", at)
	cue("wildfire_catch", at)
	var f: Fighter = hit.fighter if hit.body else null
	var foot := ground(at, 2.6)
	for back: float in [0.35, 0.8]:       # (a chair rail or a book under the hit: the floor just this side of it will do)
		if not foot.is_finite():
			foot = ground(at + ((hit.normal as Vector3).slide(UP) - (hit.dir as Vector3).slide(UP)).normalized() * back, 2.6)
	var hub := roots.add(foot if foot.is_finite() else at, -1, _girth())
	var wood: Breakable = Growth.fuel_of(hit.get("collider"))
	if wood != null:
		roots._catch(wood, at, hub)
	if foot.is_finite():
		var way: Vector3 = (hit.dir as Vector3).slide(UP).normalized()
		_erupt(at if wood != null else foot, foot, hub, way)
	_fuse(hub, float(cfg.seed_fuse_s))
	if f != null and home.can_hit(f):
		var part: VoxelPart = hit.part
		var g := hold(f, at if not foot.is_finite() else foot, float(cfg.hold_max_s) * 0.6, _knot([part] + RuneTrap.shins_of(f)))
		if g != null:
			g.ended.connect(_let_go.bind(g))
			grips.append(g)
			note("gripped", f)
			_burn_grip(g)
		else:
			ClothLayer.ignite(f, part, at, heat)


## Roots as thick as a leg heave out of the struck wood, arch over and come down on the floor all round it. One of them has
## heard a footstep: it goes on alone, thick and fast, for the foe. The fire is still in the seed; it follows a beat later.
func _erupt(top: Vector3, foot: Vector3, hub: int, way: Vector3) -> void:
	var n := int(cfg.seed_arms)
	var prey := foe()
	var hunt := way
	if prey != null:
		var to := (prey.torso.global_position - foot).slide(UP)
		hunt = to.normalized() if to.length() > 0.3 else way
	for i in n:
		var d := hunt.rotated(UP, TAU * i / n)
		var reach := float(cfg.arch_m) * (0.85 + 0.3 * rng.randf())
		var land := Vector3.INF
		for k: float in [1.0, 1.5, 0.6]:      # (past a fallen chair, not onto it)
			land = ground(foot + d * reach * k + UP * 0.6, 2.0)
			if land.is_finite() and absf(land.y - foot.y) < 0.2:
				break
		if not land.is_finite():
			continue
		var thick := _girth() * (float(cfg.hunt_k) if i == 0 else float(cfg.arch_k))
		var last := hub
		for j in int(cfg.arch_nodes):
			var u := (j + 1.0) / float(cfg.arch_nodes)
			var p := top.lerp(land, u) + UP * float(cfg.arch_up_m) * sin(u * PI) * (1.15 if i % 2 == 0 else 0.8)
			var k := roots.add(p, last, thick * (1.0 - 0.25 * u), d.cross(UP).cross(d) if u < 0.9 else UP)
			if k < 0:
				break
			roots.born[k] = age + 0.045 * j + 0.03 * i
			roots.changed[k] = roots.born[k]
			last = k
		if last == hub:
			continue
		if i == 0 and prey != null:
			var road := roots.route(land, land + hunt * minf(by_size("hunt_m"), (prey.torso.global_position - land).slide(UP).length()), float(cfg.detour_k))
			roots.arm(last, hunt, by_size("hunt_m"), {"main": true, "shoots": true, "thick": thick * 0.85, "wait": 0.1, "mps": float(cfg.root_mps) * float(cfg.hunt_mps_k), "seek": road[0] if not road.is_empty() else prey.torso.global_position, "road": road})
		else:
			roots.arm(last, d, by_size("seed_reach_m"), {"shoots": true, "mps": 7.5, "thick": _girth(), "wait": 0.25})
	cue("root_burst", top)


# ------------------------------------------------------------------------------------------------ each step

func step(dt: float) -> void:
	if not _splinters.is_empty():
		_cast_splinters()
	for k in range(fuse.size() - 1, -1, -1):
		if age >= float(fuse[k].at):
			if roots.ignite(int(fuse[k].node)) == false:
				note("damp")
			fuse.remove_at(k)
	if not whip.is_empty():
		_swing(dt)
	if not trap.is_empty():
		_wait_trap()
	if not coat.is_empty():
		_wear(dt)
	roots.tick(dt)
	_reach_up()
	_stand_posts()
	_topple(dt)
	_lick -= dt
	if _lick <= 0.0:
		_lick = float(cfg.lick_s)
		_scorch_feet()
	if roots.burning == 0 and not roots.growing() and fuse.is_empty() and trap.is_empty() and coat.is_empty() and not _withered \
			and age > float(cfg.wither_s):
		_wither()


## A boot on a burning root. The hem goes first; the same cast licks one man only so many times.
func _scorch_feet() -> void:
	if roots.burning == 0:
		return
	for f: Fighter in Growth.bodies():
		if not home.can_hit(f) or f.in_air() or int(burnt.get(f.get_instance_id(), 0)) >= int(cfg.licks_max):
			continue
		if f == source and age < 1.0:
			continue
		if f is Creature and home.room.scorches():
			_scorch_beast(f)
			continue
		for foot: Vector3 in Growth.feet(f):
			var i := roots.fire_at(foot, float(cfg.lick_m))
			if i < 0 or blocked.has(f.get_instance_id()):
				continue
			burnt[f.get_instance_id()] = int(burnt.get(f.get_instance_id(), 0)) + 1
			note("licked", burnt.size())
			var limb: VoxelPart = Growth.lowest(f)
			ClothLayer.ignite(f, limb, foot + UP * 0.12, float(cfg.lick_heat) * float(share.get("fire", 0.0)) * SpellHits.damage_scale(source.slot, f))
			break


## Whatever part of a beast is in the flames is eaten by them, a lick at a time.
func _scorch_beast(f: Fighter) -> void:
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var i := roots.fire_at(p.global_position, float(cfg.lick_m) + maxf(p.half_ext.x, p.half_ext.z))
		if i < 0:
			continue
		var limb := brushes(f, roots.pos[i], float(cfg.lick_m) * 2.0)
		if limb == null:
			continue
		burnt[f.get_instance_id()] = int(burnt.get(f.get_instance_id(), 0)) + 1
		note("licked", burnt.size())
		var burn := strike(f, limb, roots.pos[i], UP, budget * float(cfg.fire_k) / float(cfg.licks_max), "fire", "burn", float(cfg.lick_heat) * float(share.get("fire", 0.0)))
		if burn!=null and spec.form=="wall" and get_meta(&"rolled_receipt","")=="chaos+fire" and not told.has("paid_off"):
			var away := (limb.global_position-source.torso.global_position).slide(UP)
			pay_off(f,(away.normalized()+UP*0.15).normalized(),float(cfg.recoil_mps)/float(cfg.licks_max),
				{"kind":"flame","climb_s":float(cfg.climb_s),"burn_s":float(cfg.robe_burn_s),"linger_s":float(cfg.robe_char_s)},"fire")
		return


func _wither() -> void:
	_withered = true
	roots.wither()


func _stand_posts() -> void:
	for v: Dictionary in posts:
		if not v.up:
			continue
		var left := 0
		for i in v.nodes:
			if roots.state[i] in [Growth.GREEN, Growth.BURN]:
				left += 1
		if left < v.nodes.size() * float(cfg.post_left):
			v.up = false
			if spec.form == "raise":
				_fell(v)
			else:
				(v.body as StaticBody3D).queue_free()
				_crumble(v.nodes)
				cue("root_snap", v.foot)


func _crumble(nodes: PackedInt32Array) -> void:
	for i in nodes:
		if roots.state[i] == Growth.BURN:
			roots.burning -= 1
		var foot := ground(roots.pos[i], 4.0)
		if foot.is_finite() and roots.pos[i].y - foot.y > 0.2:
			roots.state[i] = Growth.GONE
		else:
			roots.state[i] = Growth.CHAR
		roots.changed[i] = roots.age
		roots.front.erase(i)


## The trunk is burnt through at the root: it comes down as one heavy log, toward the foe, and hits what it meets.
func _fell(v: Dictionary) -> void:
	var size: Vector3 = ((v.body as StaticBody3D).get_child(0) as CollisionShape3D).shape.size
	var where := (v.body as StaticBody3D).global_transform
	(v.body as StaticBody3D).queue_free()
	trunk = RigidBody3D.new()
	trunk.mass = float(cfg.log_kg)
	trunk.collision_layer = Breakable.LAYER_RUBBLE
	trunk.collision_mask = MASK | VoxelPart.LAYER_WORLD
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size * Vector3(0.8, 0.92, 0.8)
	cs.shape = box
	trunk.add_child(cs)
	add_child(trunk)
	trunk.global_transform = where
	for i in trunk_nodes:
		trunk_local.append(trunk.to_local(roots.pos[i]))
	var target := foe()
	var way := flat_aim()
	if target != null and target.torso.global_position.distance_to(where.origin) < size.y + 1.2:
		way = (target.torso.global_position - where.origin).slide(UP).normalized()
	trunk.angular_velocity = UP.cross(way) * float(cfg.log_spin)
	if roots.art != null:
		roots.art.moving = true
	note("felled", way)
	cue("wood_groan", where.origin)


func _topple(_dt: float) -> void:
	if not is_instance_valid(trunk):
		return
	for k in trunk_nodes.size():
		roots.pos[trunk_nodes[k]] = trunk.to_global(trunk_local[k])
	if trunk_hit:
		return
	var a := trunk.global_position - trunk.global_basis.y * 0.9
	var b := trunk.global_position + trunk.global_basis.y * 1.1
	for f: Fighter in others():
		for part: VoxelPart in f.parts:
			if not is_instance_valid(part) or part.severed:
				continue
			var near := Geometry3D.get_closest_point_to_segment(part.global_position, a, b)
			if near.distance_to(part.global_position) > maxf(part.half_ext.x, part.half_ext.z) + 0.16:
				continue
			trunk_hit = true
			var v := trunk.linear_velocity + trunk.angular_velocity.cross(near - trunk.global_position)
			var way := v.normalized() if v.length() > 0.3 else Vector3.DOWN
			if not warded(f, way, near, "nature"):
				strike(f, part, near, way, budget * float(cfg.log_k), "nature")
				strike(f, part, near, way, budget * float(cfg.fire_k), "fire", "burn", heat)
			note("log_hit", String(part.part_name))
			trunk.linear_velocity *= 0.3
			trunk.angular_velocity *= 0.3
			cue("log_land", near)
			return
	if trunk.global_basis.y.y < 0.25:
		trunk_hit = true
		cue("log_land", trunk.global_position)


# ------------------------------------------------------------------------------------------------ the whip, the trap, the coat

# Route the physically resolved whip, with its original surface and
# momentum. This combustible vine cannot soak its own target. External
# water still stops both the whip and the fire travelling down it.
func _fuel_window(h: HitEvent, body: Fighter, limb: VoxelPart, J: float) -> bool:
	if J<=0.0 or not is_instance_valid(limb) or limb.fighter!=body or not home.can_hit(body) \
			or _allied_summon(body) or (not body is Creature and friend(body)) or fuel_soaked(body):
		return true
	h.wet = 0.0
	h.set_meta(&"pair","chaos+fire")
	h.set_meta(&"no_auto_ignite",true)
	struck[body.get_instance_id()] = true
	return home.room.strike(self,body,h,J)


func _swing(dt: float) -> void:
	var held: bool = whip.hold < spec.duration_s and (not ev.held_fn.is_valid() or bool(ev.held_fn.call())) and source.alive
	var hand := ev.caster.tip()
	var aim := ev.aim_dir
	if ev.aim_fn.is_valid():
		aim = ((ev.aim_fn.call() as Vector3) - hand).normalized()
	whip.hold = float(whip.hold) + dt
	var reach := by_size("whip_m")
	whip.len = minf(reach, float(whip.len) + float(cfg.whip_mps) * dt)
	var c := SpellPhysics.beam_contact(hand, hand + aim * float(whip.len), source)
	var len_m: float = whip.len if c.is_empty() else hand.distance_to(c.at)
	var n := roots.pos.size()
	for i in n:
		var u := float(i) / (n - 1)
		var wave := (aim.cross(UP).normalized() * sin(age * 19.0 - u * 8.0) + UP * cos(age * 15.0 - u * 7.0) * 0.6) * 0.22 * sin(u * PI)
		var goal := hand + aim * len_m * u + wave - UP * 0.35 * u * (1.0 - u)
		roots.pos[i] = goal if i == 0 else roots.pos[i].lerp(goal, clampf(dt * lerpf(60.0, 20.0, u), 0.0, 1.0))
	whip.tick = float(whip.tick) + dt
	if float(whip.tick) >= float(SpellContact.t("beam_agg_s")) and held:
		whip.tick = 0.0
		if not c.is_empty():
			var flux := float(Grammar.extras(spec).get("flux", budget))
			var fuel: bool = get_meta(&"rolled_receipt","")=="chaos+fire"
			var route: Callable = _fuel_window if fuel else Callable()
			var result := SpellPhysics.beam_window(cast_id, "nature", flux, SpellContact.t("beam_agg_s"), float(cfg.strike_mps), c, whip.acc, false, spec.charge, null, NAN, route)
			if fuel and (result.get("ward",false) or (is_instance_valid(c.fighter) and fuel_soaked(c.fighter))):
				return
			var part := c.collider as VoxelPart
			var f: Fighter = part.fighter if part != null else null
			if f != null and home.can_hit(f):
				if not whip.grip:
					whip.grip = true
					var g := hold(f, f.torso.global_position.slide(UP), float(cfg.hold_max_s), {"limbs": [part]})
					if g != null:
						g.ended.connect(_let_go.bind(g))
						grips.append(g)
						note("gripped", f)
				if roots.state[n - 1] == Growth.BURN:
					for g: Variant in grips:
						if is_instance_valid(g):
							_burn_grip(g)
			elif roots.state[n - 1] == Growth.BURN:
				var wood: Breakable = Growth.fuel_of(c.collider)
				if wood != null:
					roots._catch(wood, c.at, n - 1)
	if not held or roots.state[0] == Growth.CHAR and roots.state[n - 1] == Growth.CHAR:
		# Let go, it falls: what still burns goes on burning where it lies.
		whip = {}
		roots.fall(1.2)


func _wait_trap() -> void:
	if trap.sprung:
		return
	if age > spec.duration_s:
		trap = {}
		_wither()
		return
	if age < float(trap.arm):
		return
	for f: Fighter in others():
		if f.in_air():
			continue
		if f is Creature and flat_gap(f, trap.at) < float(trap.r) and not afloat(f).is_empty():
			trap.sprung = true
			_spring(f)
			trap = {}
			return
		for foot: Vector3 in Growth.feet(f):
			if (foot - (trap.at as Vector3)).slide(UP).length() < float(trap.r) and absf(foot.y - (trap.at as Vector3).y) < 0.3:
				trap.sprung = true
				_spring(f)
				trap = {}
				return


func _spring(f: Fighter) -> void:
	note("sprung", f)
	cue("root_burst", trap.at)
	if Knockback.rune_ward_k(f) < 1.0:
		blocked[f.get_instance_id()] = true
	else:
		var limb: VoxelPart = Growth.lowest(f)
		strike(f, limb, limb.global_position, UP, budget * float(cfg.tip_k), "nature")
		_hold_at(f, int(trap.seed))
	var ring: PackedInt32Array = trap.ring
	for i in range(0, ring.size(), 2):
		roots.arm(ring[i], roots.pos[ring[i]] - (trap.at as Vector3), 0.7, {"mps": 6.0, "grab": false})
	# Nature first: a spark from the rim winds down the coil to the seed under his boot. Fire first: the seed is the spark.
	if fuse_first:
		_fuse(ring[0], 0.05)
	else:
		_fuse(int(trap.seed), 0.02)


## Smouldering bark on his own body. A blow that lands on him cracks off a plate, and it leaves toward whoever struck.
func _wear(dt: float) -> void:
	if age > float(coat.until) or int(coat.left) <= 0 or not source.alive:
		coat = {}
		_wither()
		return
	coat.hot = move_toward(float(coat.hot), 0.35 + 0.15 * sin(age * 3.0), dt)
	if coat.vox == null:
		return
	var out := []
	var n := 0
	for p: VoxelPart in source.parts:
		if not is_instance_valid(p) or p.severed or p == source.head:
			continue
		var t := p.global_transform.orthonormalized()
		var h := p.half_ext
		for i in 9:
			if float(i % int(cfg.coat_plates)) >= float(coat.left):
				continue
			var a := TAU * i / 9.0 + n
			var y := lerpf(-0.75, 0.8, fposmod(i * 0.37 + n * 0.21, 1.0))
			var at := t * Vector3(cos(a) * (h.x + 0.05), y * h.y, sin(a) * (h.z + 0.05))
			var born := clampf(age * 4.0 - n * 0.12, 0.0, 1.0)
			var seam := fposmod(sin(n * 3.3 + i * 12.9) * 91.7 + age * 0.7, 1.0) < float(coat.hot)
			out.append(VoxelShape.cube(at, 0.105 * born, [Color("4a3a1e"), Color("5d4a26"), Color("33260f")][i % 3], 0.0))
			out.append(VoxelShape.cube(at + (at - p.global_position).normalized() * 0.035, 0.05 * born, Color("ff7a1a") if seam else Color("6f5b30"), 1.6 if seam else 0.0))
			if seam and i % 3 == 0:
				var u := fposmod(age * 1.3 + i * 0.3, 1.0)
				out.append(VoxelShape.cube(at + UP * u * 0.4, 0.06 * (1.0 - u), Color("ffb52e"), 1.4))
		n += 1
	(coat.vox as VoxelShape).set_cubes(out)


# Only the original hostile source can spend this rolled reply. The
# splinters still have to travel and collide with its actual body.
func _fuel_sender(h: HitEvent, at: Vector3, result: Dictionary) -> void:
	if _reply_until>0.0 or coat.left<=0 or h.wet>0.4 or source.untouchable:
		return
	var sender: Dictionary
	var holder: Variant = h.get_meta(&"attacking_creature",0)
	if holder is Creature:
		if source.grabbed_by!=holder:
			return
		sender = {"slot":holder.slot,"beast":holder.get_instance_id(),"at":at}
	else:
		if not Sleeve.robe_contact(result) and (not is_instance_valid(source.grabbed_by) or source.grabbed_by.slot!=h.caster_id):
			return
		sender = Sleeve.coat_hit(h,at)
	for foe_: Fighter in others():
		if not Sleeve.coat_from(foe_,sender) or _allied_summon(foe_) or (not foe_ is Creature and friend(foe_)):
			continue
		coat.left = 0
		_reply_until = age+1.0
		_splinters = {"id":foe_.get_instance_id(),"at":at}
		note("shed",0)
		return


func _cast_splinters() -> void:
	var at: Vector3 = _splinters.at
	var target := instance_from_id(int(_splinters.id)) as Fighter
	_splinters.clear()
	if not is_instance_valid(target) or not target.alive or not is_instance_valid(source) or not source.alive:
		return
	var limb := brushes(target,at,float(cfg.burst_reach_m))
	if not is_instance_valid(limb) or not sees(at,limb.global_position) or fuel_soaked(target):
		return
	var aim := limb.global_position-at
	var speed := float(cfg.splinter_mps)
	_spray(at,(aim.normalized()+UP*4.9*aim.length()/(speed*speed)).normalized(),speed,target)


func _stake_contact(p: SolidPieces.Piece, info: Dictionary) -> void:
	if p.ward_hit or p.cast!=cast_id or p.caster!=source or not info.get("body",false) or info.J<=0.0 or _stake_id!=0:
		return
	var body: Fighter = info.fighter
	if not is_instance_valid(body) or body.get_instance_id()!=p.get_meta(&"stake_for",0):
		return
	_stake_id = body.get_instance_id()
	_stake_part = info.part
	if body is Creature and trial_id>0:
		var director: CreatureDirector = home.room.d
		director.impact_landed.connect(_stake_accepted)
	else:
		court.hits.landed.connect(_stake_accepted)


func _stake_accepted(h: HitEvent, body: Fighter, part: VoxelPart, result: Dictionary, trial := 0) -> void:
	if _stake_id==0 or retired or not is_instance_valid(source) or not is_instance_valid(body) or not is_instance_valid(part) \
			or part.fighter!=body or body.get_instance_id()!=_stake_id or trial!=trial_id or h.momentum()<=0.0 or result.is_empty() \
			or blocked.has(_stake_id) or struck.has(_stake_id) or fuel_soaked(body):
		return
	if trial>0:
		if home.room.d.projectiles.event_for(trial)!=ev or not result.has("removed"):
			return
	elif part!=_stake_part or h.caster_id!=source.slot or h.get_meta(&"rolled_native",-1)!=get_instance_id() \
			or h.get_meta(&"rolled_cast_id",-1)!=cast_id or not Sleeve.robe_contact(result):
		return
	struck[_stake_id] = true
	_stake_id = 0
	var away := (part.global_position-source.torso.global_position).slide(UP)
	pay_off(body,(away.normalized()+UP*0.15).normalized(),float(cfg.recoil_mps)*float(cfg.coat_k),
		{"kind":"flame","climb_s":float(cfg.climb_s),"burn_s":float(cfg.robe_burn_s),"linger_s":float(cfg.robe_char_s)},"nature")


func _coat_struck(h: HitEvent, f: Fighter, part: VoxelPart, _res: Dictionary) -> void:
	if get_meta(&"rolled_receipt","")=="chaos+fire":
		if not coat.is_empty() and f==source and age>=float(coat.next):
			_fuel_sender(h,part.global_position,_res)
		return
	if coat.is_empty() or f != source or h.caster_id == source.slot or age < float(coat.next):
		return
	coat.next = age + 0.25
	coat.left = int(coat.left) - 1
	if h.wet > 0.4:
		note("damp")
		return
	var at := part.global_position
	var target := foe()
	var way := (-h.velocity).normalized() if h.velocity.length() > 0.1 else flat_aim()
	var mps := float(cfg.splinter_mps)
	if target != null:
		var to := target.torso.global_position - at
		way = (to.normalized() + UP * 4.9 * to.length() / (mps * mps)).normalized()
	note("shed", int(coat.left))
	_spray(at,way,mps)


func _spray(at: Vector3, way: Vector3, mps: float, sender: Fighter = null) -> void:
	cue("root_snap", at)
	for i in int(cfg.coat_shards):
		var dir := way.rotated(UP, (i - 1) * 0.12)
		var J := budget * float(cfg.coat_k) / int(cfg.coat_shards)
		var stake := SolidPieces.current.spawn({"school": "nature", "form": "burst", "mat": "wood_stake", "cast": cast_id, "g": 9.8, "pos": at + dir * 0.45, "vel": dir * mps,
			"caster": source, "can_sever": false, "mass_kg": J / mps, "size_m": 0.2, "thick_m": 0.1, "basis": SolidPieces.basis_fwd(dir), "heat": heat,
			"cubes": [VoxelShape.cube(Vector3.ZERO, 0.10, Color("3a2a17"), 0.0), VoxelShape.cube(Vector3(0, 0.02, 0.08), 0.08, Color("ff7a1a"), 1.8), VoxelShape.cube(Vector3(0, 0, -0.08), 0.07, Color("5d4a26"), 0.0)]})
		if sender!=null and stake!=null:
			stake.set_meta(&"school_trial",true)
			stake.set_meta(&"unique_pair",self)
			stake.set_meta(&"stake_for",sender.get_instance_id())
			stake.on_contact = _stake_contact


# ------------------------------------------------------------------------------------------------ counters

func water(at: Vector3, r: float) -> void:
	var before := roots.doused
	# Water that lands high runs down the stems: the whole column under it is wet, so no flame creeps past at the foot.
	var under := ground(at, 3.0)
	var low := under.y if under.is_finite() else at.y
	var y := at.y
	var got := 0
	while y > low - 0.01:
		got += roots.douse(Vector3(at.x, y, at.z), r)
		y -= r * 0.7
	if got > 0:
		note("wet", at)
	if roots.doused > before:
		note("doused", roots.doused)
		cue("steam_hiss", at)


func burning_roots() -> Growth:
	return roots


func flame(at: Vector3, r: float) -> void:
	if roots.ignite_near(at, r * 0.7) > 0:
		note("early")


func blade(a: Vector3, b: Vector3, r: float) -> void:
	for v: Dictionary in posts:
		if v.up and (v.body as Node3D).global_position.distance_to(b) < 1.2:
			v.hp = 0.0
	if roots.cut(a, b, r) > 0:
		note("cut", roots.cut_n)
		cue("root_snap", b)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	var i := roots.fire_at(at, float(cfg.lick_m) * 2.0)
	return roots.pos[i] if i >= 0 else Vector3.INF


func retire() -> void:
	super()
	if not trap.is_empty():
		trap = {}
	_wither()
	for v: Dictionary in posts:
		if v.up and is_instance_valid(v.body):
			v.up = false
			v.body.queue_free()


func over() -> bool:
	return age>=_reply_until and age > 0.5 and fuse.is_empty() and trap.is_empty() and coat.is_empty() and whip.is_empty() \
		and not grips.any(func(g): return is_instance_valid(g)) and roots.spent()
