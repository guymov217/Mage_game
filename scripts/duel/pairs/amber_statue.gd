extends Node3D
## One instant of somebody, standing in amber light: his size, his pose, every fold of the robe. It lights the hall and never
## moves. It becomes solid once whoever it shows has left the place, so nobody is ever shut in it. A body that runs into it, a
## thing thrown at it or a great blow bursts it, and its splinters scratch whoever stands close.
const Print := preload("res://scripts/duel/pairs/light_print.gd")
const UP := Vector3.UP
const HONEY := Color("e0912c")
const DEEP := Color("8a4209")
const DAWN := Color("ffe2a0")
var c: Node
var cfg: Dictionary
var f: Fighter                       # whom it shows
var id := 0
var at := Vector3.ZERO               # his trunk then
var foot := 0.0                      # the floor under it
var tall := 1.8
var parts: Array = []                # {pose, half}
var born := 0.0
var end := 0.0
var hurt := 0.0
var dark := false                    # shadow has put its light out
var gone := false
var body: StaticBody3D
var image: Print
var grow_s := 0.22


func stand(cast: Node, whom: Fighter, point: Vector3, seconds: float, develop: float) -> bool:
	c = cast
	cfg = cast.cfg
	f = whom
	id = whom.get_instance_id()
	at = point
	born = c.age
	end = born + seconds
	grow_s = develop
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var shift := point - whom.torso.global_position
	var low := INF
	var high := -INF
	for p: VoxelPart in whom.parts:
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		var pose := p.global_transform
		pose.origin += shift
		parts.append({"pose": pose, "half": p.half_ext, "name": p.part_name})
		var up := (pose.basis * p.half_ext).abs().y
		low = minf(low, pose.origin.y - up)
		high = maxf(high, pose.origin.y + up)
	if parts.is_empty():
		return false
	foot = low
	tall = high - low
	if DisplayServer.get_name() != "headless":
		if not whom is Creature:
			image = Print.new()
			image.deep = DEEP
			image.edge = Color("f2a93e")
			image.rim = DAWN
			image.top = foot
			add_child(image)
			image.place(whom, point, seconds)
		else:
			_blocks()
	return true


## A beast has a skin of its own; its figure is cut from blocks.
func _blocks() -> void:
	var look := VoxelShape.new()
	look.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var out := []
	for q: Dictionary in parts:
		var half: Vector3 = q.half
		var s := clampf(half.length() * 0.3, 0.07, 0.24)
		var n := Vector3i(maxi(1, roundi(half.x * 2.0 / s)), maxi(1, roundi(half.y * 2.0 / s)), maxi(1, roundi(half.z * 2.0 / s)))
		for x in n.x:
			for y in n.y:
				for z in n.z:
					if x not in [0, n.x - 1] and y not in [0, n.y - 1] and z not in [0, n.z - 1] or out.size() > 1800:
						continue
					var p := (Vector3(x + 0.5, y + 0.5, z + 0.5) / Vector3(n) * 2.0 - Vector3.ONE) * half
					out.append(VoxelShape.cube(q.pose * p, s, HONEY if (x + y + z) % 3 else DAWN, 0.5, 1.0, 1.0))
	look.set_cubes(out)
	add_child(look)


func near(spot: Vector3, r: float) -> bool:
	return parts.any(func(q): return (((q.pose as Transform3D).affine_inverse() * spot).abs() - (q.half as Vector3)).max(Vector3.ZERO).length() <= r)


func _ask(r: float, mask: int) -> Array:
	var ask := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = r
	shape.height = maxf(tall - 0.12, r * 2.0 + 0.01)
	ask.shape = shape
	ask.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, foot + tall * 0.5 + 0.06, at.z))
	ask.collision_mask = mask
	if body != null:
		ask.exclude = [body.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(ask, 12)


func _harden() -> void:
	if not _ask(0.36, VoxelPart.LAYER_BODY).is_empty():
		return
	body = StaticBody3D.new()
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = 0
	body.set_meta(&"kind", "ice")
	for q: Dictionary in parts:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = (q.half as Vector3) * 1.9
		cs.shape = box
		body.add_child(cs)
		cs.transform = q.pose
	add_child(body)
	body.global_transform = Transform3D.IDENTITY
	c.note("statue_set", at)


func step(_dt: float) -> void:
	if gone:
		return
	if c.age >= end:
		_fade()
		return
	if body == null:
		_harden()
		return
	# Whoever comes at it fast goes through it and is cut where he meets it.
	for who: Fighter in c.Growth.bodies():
		if not is_instance_valid(who) or not who.alive or not is_instance_valid(who.torso):
			continue
		var v: Vector3 = who.torso.linear_velocity
		var gap := at - who.torso.global_position
		if v.length() < float(cfg.ram_mps) or gap.slide(UP).length() > 0.75 or absf(gap.y) > tall or v.dot(gap) <= 0.0:
			continue
		var part: VoxelPart = who.torso
		for p: VoxelPart in who.parts:
			if is_instance_valid(p) and not p.severed and not p.missing and p.global_position.distance_squared_to(at) < part.global_position.distance_squared_to(at):
				part = p
		burst(v, who, part)
		return
	for hit: Dictionary in _ask(0.4, VoxelPart.LAYER_DEBRIS | VoxelPart.LAYER_CORPSE | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_WORLD):
		var thing := hit.collider as RigidBody3D
		if thing != null and not thing.freeze and thing.mass > 0.6 and thing.linear_velocity.length() > float(cfg.ram_mps):
			burst(thing.linear_velocity)
			return


func struck(J: float, from: Vector3) -> void:
	hurt += J
	if hurt >= (float(cfg.dark_J) if dark else float(cfg.break_J)):
		burst(at - from if from.is_finite() else UP)
		return
	c.cue("shard_out", at)


func shade() -> void:
	if not dark:
		dark = true
		c.note("dimmed", at)
		c.cue("fuse_light", at)


## A crack through all of it at once.
func burst(way: Vector3, who: Fighter = null, part: VoxelPart = null) -> void:
	if gone:
		return
	gone = true
	c.note("statue_burst", at)
	c.cue("prism_split", at)
	c.cue("ice_crack", at)
	_chips(way.normalized() * 2.6, 3.2, 1.6)
	c.splinters(self, way, who, part)


## Its time is over: it comes apart from the head down and goes out on the floor.
func _fade() -> void:
	gone = true
	c.note("statue_ended", at)
	c.cue("crumble", at)
	_chips(Vector3.ZERO, 0.7, 1.9)


func _chips(push: Vector3, mps: float, life: float) -> void:
	hide()
	if body != null:
		body.queue_free()
		body = null
	var n := 0
	for q: Dictionary in parts:
		var many := clampi(roundi((q.half as Vector3).length() * 22.0), 2, 9)
		for i in many:
			n += 1
			var spot: Vector3 = (q.pose as Transform3D) * ((Vector3(c.rnd(n, 1), c.rnd(n, 2), c.rnd(n, 3)) * 2.0 - Vector3.ONE) * (q.half as Vector3))
			var out := (spot - at).normalized()
			var hue: Color = [HONEY, DAWN, DEEP, HONEY][n % 4]
			c.fling(spot, push * c.rnd(n, 4) + (out + UP * 0.5) * mps * (0.35 + c.rnd(n, 5)), 0.045 + 0.06 * c.rnd(n, 6), hue, 0.2 if dark else 1.1, life * (0.7 + 0.9 * c.rnd(n, 7)), 1.0)


func glow() -> Dictionary:
	if gone or dark:
		return {}
	var k := smoothstep(0.0, grow_s, float(c.age) - born) * clampf((end - float(c.age)) / 0.6, 0.0, 1.0)
	return {"at": at + UP * 0.25, "c": Color("ffb545"), "e": float(cfg.light_e) * k, "r": float(cfg.light_m)}


func _process(_dt: float) -> void:
	if image == null or gone:
		return
	var u := clampf((float(c.age) - born) / maxf(0.01, grow_s), 0.0, 1.0)
	var over := clampf((end - float(c.age)) / 0.45, 0.0, 1.0)
	var flash := maxf(0.0, 1.0 - (float(c.age) - born) / 0.35)
	image.show_as((0.06 if dark else 0.4) + flash * 1.6, 1.0, 1e9 if u >= 1.0 and over >= 1.0 else foot + (tall + 0.6) * minf(u, over))
