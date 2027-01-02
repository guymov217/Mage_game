extends Node3D
## A rainbow somebody can stand on. Solid boxes laid one after another along one curve, seven bands thick, as slick as ice: whoever
## runs or is thrown onto it is carried along its line, up, over and down the far side. A piece waits until its place is free of
## bodies and things, so nobody is ever closed in. Everything is counted on the physics step and nothing is random.
const VoxelArt := preload("res://scripts/duel/pairs/glare_art.gd")
const UP := Vector3.UP
const CUBE := 0.1
var c: Node                          # the cast that laid it
var cfg: Dictionary
var a := Vector3.ZERO                # its two feet, on the floor
var b := Vector3.ZERO
var high := 2.0
var wide := 1.2
var bands_out := false               # the wall: bands run up its face, not across its back
var segs: Array = []
var riders := {}                     # id -> {f, way, hip, jump, until}
var leaving := {}                    # id -> who has let go of it and is not clear of it yet
var rest := {}                       # id -> age from which it takes him again
var born := 0.0
var end := 0.0
var dull := false
var gone := false
var _along := Vector3.FORWARD
var _span := 1.0
var _drop_at := -1.0
var _drawn := false


func lay(cast: Node, from: Vector3, to: Vector3, height: float, width: float, stand_s: float) -> void:
	c = cast
	cfg = cast.cfg
	a = from
	b = to
	high = height
	wide = width
	born = c.age
	end = born + stand_s
	_along = (b - a).slide(UP).normalized()
	_span = maxf(0.5, (b - a).slide(UP).length())
	_drawn = DisplayServer.get_name() != "headless"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var n := int(cfg.segments)
	for i in n:
		segs.append({"i": i, "u0": float(i) / n, "u1": float(i + 1) / n, "node": null, "at": 0, "wait": 0.0, "hurt": 0.0})


func point(u: float) -> Vector3:
	return a.lerp(b, u) + UP * high * sin(PI * clampf(u, 0.0, 1.0))


func tangent(u: float) -> Vector3:
	return (point(minf(1.0, u + 0.01)) - point(maxf(0.0, u - 0.01))).normalized()


## How far along the line somebody is (0 at its first foot, 1 at the second), and how far beside it.
func along(p: Vector3) -> float:
	return (p - a).slide(UP).dot(_along) / _span


## How long the way over it is from u to the far foot, m. A steep one is twice as long as it is wide.
func way_left(u: float, way: float) -> float:
	var u_end := 1.0 if way > 0.0 else 0.0
	var sum := 0.0
	for i in 12:
		sum += point(lerpf(clampf(u, 0.0, 1.0), u_end, i / 12.0)).distance_to(point(lerpf(clampf(u, 0.0, 1.0), u_end, (i + 1) / 12.0)))
	return sum


func beside(p: Vector3) -> float:
	return (p - a).slide(UP).dot(_along.cross(UP))


func seg_at(u: float) -> Dictionary:
	return segs[clampi(int(u * segs.size()), 0, segs.size() - 1)]


func standing(q: Dictionary) -> bool:
	return int(q.at) == 1


func alive() -> bool:
	return not gone or segs.any(standing)


func near(at: Vector3, r: float) -> Array:
	return segs.filter(func(q): return standing(q) and ((q.node as Node3D).to_local(at).abs() - q.half as Vector3).max(Vector3.ZERO).length() <= r)


func _frame(q: Dictionary) -> Transform3D:
	var p0 := point(q.u0)
	var p1 := point(q.u1)
	var z := (p1 - p0).normalized()
	var x := _along.cross(UP)
	var y := x.cross(z).normalized()
	if y.y < 0.0:
		y = -y
	return Transform3D(Basis(y.cross(z), y, z), (p0 + p1) * 0.5 - y * float(cfg.thick_m) * 0.5)


func _free(q: Dictionary, at: Transform3D, half: Vector3) -> int:
	var space := get_world_3d().direct_space_state
	var ask := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	ask.shape = box
	# (Whom it carries is no hindrance: his way goes over the piece, never into it, see _pass.)
	var but: Array[RID] = c.arch_rids()
	for id: int in riders:
		if is_instance_valid(riders[id].f):
			for part: VoxelPart in (riders[id].f as Fighter).parts:
				if is_instance_valid(part):
					but.append(part.get_rid())
	ask.exclude = but
	box.size = (half * 2.0 - Vector3(0.1, 0.0, 0.05)).max(Vector3.ONE * 0.1)
	ask.transform = at
	ask.collision_mask = VoxelPart.LAYER_BODY
	if not space.intersect_shape(ask, 1).is_empty():
		return 1
	# (Its feet stand in the floor: only its back is asked for, and that only where it is clear of the ground.)
	var back := at.origin + at.basis.y * half.y
	if back.y - minf(a.y, b.y) < 0.4:
		return 0
	box.size = Vector3(half.x * 1.8, 0.14, half.z * 1.6)
	ask.transform = Transform3D(at.basis, back)
	ask.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
	return 0 if space.intersect_shape(ask, 1).is_empty() else 2


func _set_down(q: Dictionary) -> void:
	var at := _frame(q)
	var half := Vector3(wide, float(cfg.thick_m), point(q.u0).distance_to(point(q.u1)) * 1.05) * 0.5
	match _free(q, at, half):
		1:
			return
		2:
			q.wait = float(q.wait) + get_physics_process_delta_time()
			if float(q.wait) > float(cfg.stuck_s):
				q.at = 2
			return
	var body := StaticBody3D.new()
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = 0
	body.set_meta(&"spell_solid", true)
	body.set_meta(&"kind", "ice")
	var slick := PhysicsMaterial.new()
	slick.friction = 0.0
	body.physics_material_override = slick
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = half * 2.0
	cs.shape = box
	body.add_child(cs)
	add_child(body)
	body.global_transform = at
	q.node = body
	q.half = half
	q.at = 1
	q.set_at = c.age
	for id: int in riders:
		_pass(riders[id].f, body, true)
	if _drawn:
		_dress(q, half)


func _dress(q: Dictionary, half: Vector3) -> void:
	var look := VoxelShape.new()
	look.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var out := []
	var nx := maxi(3, roundi(half.x * 2.0 / CUBE))
	var nz := maxi(2, roundi(half.z * 2.0 / CUBE))
	var ny := 7
	var dy := half.y * 2.0 / ny
	var s := maxf(maxf(half.x * 2.0 / nx, half.z * 2.0 / nz), dy) * 1.02
	var n := segs.size()
	for iz in nz:
		var u := (float(q.i) + (iz + 0.5) / nz) / n
		for ix in nx:
			var edge := mini(ix, nx - 1 - ix)
			for iy in ny:
				if iy not in [0, ny - 1] and edge > 0 and not (iz in [0, nz - 1] and int(q.i) in [0, n - 1]):
					continue
				var band := ny - 1 - iy
				if iy == ny - 1:
					# From above it is a road of the same seven colours; the wall shows them one over the other to whoever faces it.
					band = clampi(int((1.0 - sin(PI * u)) * 7.0), 0, 6) if bands_out else mini(edge, 6)
				var grain := 0.5 + 0.5 * sin(float(ix * 37 + iy * 91 + (iz + int(q.i) * nz) * 53))
				var wet := iy == ny - 1 and grain > 0.993
				var hue: Color = VoxelArt.WHITE if wet else (VoxelArt.SPECTRUM[band] as Color).lightened(0.06 * grain)
				out.append(VoxelShape.cube(Vector3((ix + 0.5) / nx * 2.0 - 1.0, (iy + 0.5) / ny * 2.0 - 1.0, (iz + 0.5) / nz * 2.0 - 1.0) * half,
					s, hue, 0.95 if wet else 0.5 + 0.12 * grain, 0.5, 1.0))
	look.set_cubes(out)
	(q.node as Node3D).add_child(look)
	q.look = look


func _process(_dt: float) -> void:
	if not _drawn or c == null:
		return
	var calm: bool = is_instance_valid(c.court.hud) and c.court.hud.reduce_motion
	for q: Dictionary in segs:
		if not standing(q) or not q.has("look"):
			continue
		var t := float(c.age) - float(q.set_at)
		var pop := smoothstep(0.0, 0.13, t)
		(q.look as Node3D).scale = Vector3.ONE * (0.35 + 0.65 * pop)
		# One slow gleam runs along it, foot to foot.
		var run := fposmod((float(c.age) - born) * 0.45, 1.6)
		var gleam := 0.0 if calm else exp(-pow((float(q.i) / segs.size() - run) * 7.0, 2.0))
		(q.look as VoxelShape).set_fade(1.0, (0.25 if dull else 1.0) * (1.0 + (1.0 - pop) * 1.6 + gleam * 0.5))


func step(dt: float) -> void:
	var n := segs.size()
	if not gone:
		for q: Dictionary in segs:
			if int(q.at) == 0 and c.age >= born + float(cfg.lay_s) * float(q.i) / n:
				_set_down(q)
	if not gone and c.age >= end:
		drop()
	if gone and _drop_at >= 0.0:
		for q: Dictionary in segs:
			if c.age >= _drop_at + float(cfg.drop_s) * float(q.i) / n:
				_burst(q, Vector3.ZERO)
	_ride(dt)


## It ends as it began, piece after piece, and falls as coloured drops.
func drop(at_once := false) -> void:
	if gone:
		return
	gone = true
	_drop_at = float(c.age) - (float(cfg.drop_s) if at_once else 0.0)
	c.note("arch_drops", a)
	c.cue("rain_fall", point(0.5))


func blown(way: Vector3) -> void:
	if gone:
		return
	gone = true
	_drop_at = -1.0
	for q: Dictionary in segs:
		_burst(q, way)


func _burst(q: Dictionary, push: Vector3) -> void:
	if int(q.at) == 1:
		var node: Node3D = q.node
		if _drawn:
			for i in 9:
				var spot := node.to_global(Vector3(c.rnd(i, int(q.i)) * 2.0 - 1.0, 1.0 - 2.0 * float(i % 7) / 6.0, c.rnd(i, int(q.i) + 9) * 2.0 - 1.0) * (q.half as Vector3))
				c.fling(spot, push + Vector3(c.rnd(i, 3) - 0.5, 0.3 + c.rnd(i, 4), c.rnd(i, 5) - 0.5) * 1.3, 0.085, VoxelArt.SPECTRUM[i % 7], 0.75, 1.5, 1.0)
		node.queue_free()
		q.node = null
	q.at = 2


## A great blow takes the two pieces nearest to it. Whoever was on them falls through.
func struck(at: Vector3, r: float, energy: float) -> void:
	var hit := near(at, minf(r, 0.45))
	if hit.is_empty():
		return
	hit.sort_custom(func(x, y): return (x.node as Node3D).global_position.distance_squared_to(at) < (y.node as Node3D).global_position.distance_squared_to(at))
	hit[0].hurt = float(hit[0].hurt) + energy
	if float(hit[0].hurt) < float(cfg.break_J):
		c.cue("prism_split", at)
		return
	var i := int(hit[0].i)
	var other := i + 1 if along(at) * segs.size() > i + 0.5 else i - 1
	_burst(hit[0], Vector3.ZERO)
	if other >= 0 and other < segs.size():
		_burst(segs[other], Vector3.ZERO)
	c.note("arch_broken", at)
	c.cue("ice_crack", at)


# ------------------------------------------------------------------------------------------------ over it

## Whoever rides glides on the line itself; the pieces do not catch his feet, his hem or his staff.
func _pass(f: Fighter, body: StaticBody3D, on: bool) -> void:
	if not is_instance_valid(f) or not is_instance_valid(body):
		return
	for part: VoxelPart in f.parts:
		if is_instance_valid(part):
			if on:
				body.add_collision_exception_with(part)
			else:
				body.remove_collision_exception_with(part)


func _pass_all(f: Fighter, on: bool) -> void:
	for q: Dictionary in segs:
		if standing(q):
			_pass(f, q.node, on)

func _soles(f: Fighter) -> float:
	if f.on_ground and f.state == "stand":
		return f.ground_level
	var low := INF
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing:
			low = minf(low, p.global_position.y - p.half_ext.y)
	return low


func _board(f: Fighter) -> void:
	var id := f.get_instance_id()
	if riders.has(id) or c.age < float(rest.get(id, -1.0)) or f is Creature or f.torso.freeze or is_instance_valid(f.grabbed_by) or f.state == "rising":
		return
	var p := f.torso.global_position
	var u := along(p)
	var out := float(cfg.board_m) / _span
	if u < -out or u > 1.0 + out or absf(beside(p)) > wide * 0.5 + 0.2 or not standing(seg_at(u)):
		return
	var over := _soles(f) - point(u).y
	if over < -float(cfg.board_low_m) or over > 0.35:
		return
	var v: Vector3 = f.torso.linear_velocity
	var go := v.dot(tangent(clampf(u, 0.0, 1.0)))
	if u < 0.0 or u > 1.0:
		# From the floor only he who comes at it goes up it. (Whom the spell itself struck is carried on, whatever his feet want.)
		go = v.slide(UP).dot(_along)
		if not c.granted(f) and go * signf(0.5 - u) < float(cfg.board_mps):
			return
		if c.granted(f):
			go = signf(0.5 - u)
	elif absf(go) < 0.3:
		go = 1.0 if u > 0.5 else -1.0
	if f != c.source and not c.friend(f) and not c.may_ride(f):
		rest[id] = c.age + 0.6
		return
	# (A foe is held no longer than the one control he was asked for. Who rides of his own will has the time the way takes.)
	var longest := float(cfg.ride_s) * 1.25
	if f == c.source or c.friend(f):
		longest = maxf(longest, way_left(u, signf(go)) / (float(cfg.ride_mps) * 0.6))
	riders[id] = {"f": f, "way": signf(go), "hip": clampf(p.y - _soles(f), 0.55 * f.S, 1.2 * f.S) if f.state == "stand" else 0.45, "jump": f.jump_t, "until": c.age + longest, "from": c.age, "mps": clampf(absf(go), 2.5, float(cfg.ride_mps))}
	_pass_all(f, true)
	c.note("ride", id)
	c.cue("snow_wind", p)


func _ride(dt: float) -> void:
	for id: int in leaving.keys():
		# Solid to him again as soon as he is clear of it.
		var f: Fighter = leaving[id] if is_instance_valid(leaving[id]) else null
		if f == null or riders.has(id):
			leaving.erase(id)
			continue
		var p := f.torso.global_position
		var u := along(p)
		if u < -0.12 or u > 1.12 or absf(beside(p)) > wide * 0.5 + 0.4 or _soles(f) > point(u).y - 0.03:
			_pass_all(f, false)
			leaving.erase(id)
	for f: Fighter in c.Growth.bodies():
		if is_instance_valid(f) and f.alive and is_instance_valid(f.torso) and not gone:
			_board(f)
	for id: int in riders.keys():
		var q: Dictionary = riders[id]
		var f: Fighter = q.f if is_instance_valid(q.f) else null
		if f == null or not f.alive or not is_instance_valid(f.torso) or f.torso.freeze or is_instance_valid(f.grabbed_by):
			riders.erase(id)
			continue
		var p := f.torso.global_position
		var u := along(p)
		var way := float(q.way)
		if f.jump_t > float(q.jump) + 0.05:
			_let_go(id, q, "jumped_off")
			continue
		q.jump = f.jump_t
		if (u > 1.0 and way > 0.0) or (u < 0.0 and way < 0.0):
			_let_go(id, q, "over")
			continue
		if c.age > float(q.until) or not standing(seg_at(clampf(u, 0.0, 1.0))):
			_let_go(id, q, "fell")
			continue
		q.mps = move_toward(float(q.mps), float(cfg.ride_mps), 9.0 * dt)
		var top := point(clampf(u, 0.0, 1.0)).y
		var want := tangent(clampf(u, 0.02, 0.98)) * way * float(q.mps)
		want += UP * clampf((top + float(q.hip) - p.y) * 10.0, -3.0, 4.5) - _along.cross(UP) * clampf(beside(p) * 4.0, -1.5, 1.5)
		var dv := (want - f.torso.linear_velocity).limit_length(float(cfg.ride_mps2) * dt)
		for part: VoxelPart in f.parts:
			if is_instance_valid(part) and not part.severed and not part.missing and not part.freeze:
				part.apply_central_impulse(dv * part.mass)
		if f.state == "stand":
			f.reel_v = want.slide(UP)
			f.reel_s = dt
			f.reel_t = 2.0 * dt
			for foot: Variant in f.feet.values():
				if foot != null and not foot.swing:
					foot.anchor += want * dt
		c.told["ride_top"] = maxf(float(c.told.get("ride_top", -INF)), _soles(f) - minf(a.y, b.y))


func _let_go(id: int, q: Dictionary, why: String) -> void:
	riders.erase(id)
	rest[id] = c.age + float(cfg.again_s)
	var f: Fighter = q.f
	if why == "over":
		# The slope gives his speed back to the floor: he runs on, he is not driven into it.
		var v := f.torso.linear_velocity
		var on := _along * float(q.way) * float(cfg.off_mps)
		var dv := on - v
		for part: VoxelPart in f.parts:
			if is_instance_valid(part) and not part.severed and not part.missing and not part.freeze:
				part.apply_central_impulse(dv * part.mass)
		if f.state == "stand":
			f.reel(on, float(cfg.off_s))
	leaving[id] = f
	c.note(why, id)
	if why == "over":
		c.cue("snow_glint", f.torso.global_position)
