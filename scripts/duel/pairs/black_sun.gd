extends Node3D
## A black sun over the hall: a disc without any light in it and a burning rim. The lamps go out one after another, the nearest
## first, and its rim is then the one light there is, so everybody is a dark figure with a long shadow that turns as it circles.
## At its end the rim draws in for a beat, and one ring of white fire dazzles whoever looks at it. Light breaks it before that.
## Every lamp it put out is given back, one after another. Counted on the physics step; only the flames are drawn by the frame.
const Lamps := preload("res://scripts/duel/pairs/snuffer_lamps.gd")
const UP := Vector3.UP
const SHADE := &"ord_black_sun_shade"
const CORE := Color("fffbea")
const GOLD := Color("ffc65a")
const EMBER := Color("ff8a2c")
var c: Node
var cfg: Dictionary
var mid := Vector3.ZERO              # the place it circles, on the floor
var ring := 0.0
var high := 3.0
var r := 1.1
var turn := 0.0                      # radians over its life
var a0 := 0.0
var born := 0.0
var life := 3.0
var reach := 9.0                     # how far its last flash carries
var follow: Fighter                  # it stands over him
var rises := 0.0                     # seconds of a slow rise from the floor
var band := 0.0                      # half length of the wall's black band (0: a disc)
var across := Vector3.RIGHT
var closing := false
var broken := false
var flashed := -1.0
var at := Vector3.ZERO
var cloaked: Array = []
var _queue: Array = []
var _lamp_at := 0.0
var _gap := 0.08
var _light: OmniLight3D
var _black: Node3D
var _rim: VoxelShape
var _sky: WorldEnvironment


func open(cast: Node, centre: Vector3, toward: Vector3, how: Dictionary) -> void:
	c = cast
	cfg = cast.cfg
	mid = centre
	for key: String in how:
		set(key, how[key])
	born += float(c.age)
	a0 = atan2(toward.x, toward.z) - turn * 0.5
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	at = _place(0.0)
	if float(how.get("lamps", 0.0)) > 0.0 or not how.has("lamps"):
		var far := float(how.get("lamps", cfg.lamps_m))
		for lamp: Light3D in Lamps.fixtures(c.court):
			if lamp.global_position.distance_to(mid) <= far:
				_queue.append(lamp)
		_queue.sort_custom(func(x: Light3D, y: Light3D) -> bool: return x.global_position.distance_squared_to(mid) < y.global_position.distance_squared_to(mid))
		_gap = minf(float(cfg.lamp_gap_s), float(cfg.lamps_s) / maxf(1.0, _queue.size()))
	_lamp_at = born
	if DisplayServer.get_name() != "headless":
		_dress()


func _dress() -> void:
	_light = OmniLight3D.new()
	_light.light_color = Color("ffd9a0")
	_light.omni_range = float(cfg.sun_m)
	_light.omni_attenuation = 0.85
	_light.shadow_enabled = true
	_light.shadow_blur = 0.6
	_light.light_specular = 0.3
	_light.light_energy = 0.0
	add_child(_light)
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color.BLACK
	ink.disable_fog = true
	var body := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	mm.mesh = box
	var cells := []
	if band > 0.0:
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3(band * 2.0, r * 2.0, 0.14)), Vector3.ZERO))
	else:
		# The disc turns to whoever looks: from every side the same circle, stepped on the voxel grid.
		var s := r / 9.0
		for x in range(-9, 10):
			for y in range(-9, 10):
				if Vector2(x, y).length() < 9.1:
					cells.append(Vector3(x, y, 0.0) * s)
		mm.instance_count = cells.size()
		for i in cells.size():
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s * 1.02, s * 1.02, s * 0.6)), cells[i]))
	body.multimesh = mm
	body.material_override = ink
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(body)
	_black = body
	_rim = VoxelShape.new()
	_rim.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_rim)


func live() -> bool:
	return not broken and flashed < 0.0


func over() -> bool:
	return not live() and cloaked.is_empty() and (broken or c.age > flashed + float(cfg.fire_s))


## 0 while it opens, 1 when it stands.
func grown() -> float:
	return smoothstep(0.0, 0.3, float(c.age) - born)


func _place(t: float) -> Vector3:
	var from := mid
	if is_instance_valid(follow) and is_instance_valid(follow.torso):
		from = Vector3(follow.torso.global_position.x, follow.ground_level if follow.on_ground else follow.torso.global_position.y - 1.0, follow.torso.global_position.z)
	var a := a0 + turn * clampf(t / maxf(0.1, life), 0.0, 1.0)
	var out := Vector3(sin(a), 0.0, cos(a)) * ring
	var lift := high * (smoothstep(0.0, 1.0, clampf(0.12 + t / rises, 0.0, 1.0)) if rises > 0.0 else 1.0)
	var spot := from + out + UP * lift
	var eye := from + UP * minf(1.5, lift)
	if ring > 0.0 or lift > 2.2:
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, spot, VoxelPart.LAYER_WORLD)) if is_inside_tree() else {}
		if not hit.is_empty():
			spot = eye.lerp(spot, clampf(eye.distance_to(hit.position) / eye.distance_to(spot) - 0.12, 0.0, 1.0))
	return spot


func close_now() -> void:
	life = minf(life, float(c.age) - born + float(cfg.warn_s))


func step(_dt: float) -> void:
	var now := float(c.age)
	if now < born:
		return
	if live():
		var t := now - born
		at = _place(t)
		while not _queue.is_empty() and now >= _lamp_at:
			_lamp_at += _gap
			var lamp: Variant = _queue.pop_front()
			if is_instance_valid(lamp) and Lamps.claim(lamp, get_instance_id(), c.court):
				cloaked.append(lamp)
				c.note("lamps_out", cloaked.size())
				if cloaked.size() % 3 == 1:
					c.cue("coal_out", lamp.global_position)
		if not closing and t >= life - float(cfg.warn_s):
			closing = true
			c.note("closing", at)
			c.cue("charge_hum_rise", at)
		if t >= life:
			flashed = now
			_lamp_at = now + float(cfg.fire_s) * 0.5
			_queue.clear()
			c.note("ring_of_fire", at)
			c.cue("academy_ward_flare", at)
			c.look_at_me(self)
	elif not cloaked.is_empty() and now >= _lamp_at:
		_lamp_at = now + _gap
		var lamp: Variant = cloaked.pop_front()
		if is_instance_valid(lamp):
			Lamps.release(lamp, get_instance_id())
			if cloaked.size() % 4 == 0:
				c.cue("fuse_light", lamp.global_position)


## Light has met it: it goes to pieces and nobody is dazzled.
func crack() -> void:
	if not live():
		return
	broken = true
	_queue.clear()
	_lamp_at = c.age
	c.note("broken", at)
	c.cue("prism_split", at)
	c.splash(at, UP, 26, 3.2, r * 0.11, [Color("0a0808"), GOLD, CORE, Color("0a0808")], 0.8)


func touches(p: Vector3, reach_m: float) -> bool:
	if band > 0.0:
		var d := p - at
		return absf(d.dot(across)) <= band + reach_m and absf(d.y) <= r + reach_m and absf(d.dot(across.cross(UP))) <= 0.2 + reach_m
	return p.distance_to(at) <= r + reach_m


func give_back() -> void:
	for lamp: Variant in cloaked:
		if is_instance_valid(lamp):
			Lamps.release(lamp, get_instance_id())
	cloaked.clear()
	_queue.clear()


func _exit_tree() -> void:
	give_back()
	_shade(0.0)


## The lamps are not all the light a hall has: what comes from nowhere goes down with them, and comes back with them. Drawing only.
func _shade(k: float) -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(c) or not is_instance_valid(c.court):
		return
	if not is_instance_valid(_sky):
		var found: Array = c.court.find_children("*", "WorldEnvironment", true, false)
		if found.is_empty():
			return
		_sky = found[0]
	var node := _sky
	if node.environment == null:
		return
	var env: Environment = node.environment
	if not node.has_meta(SHADE):
		if k <= 0.0:
			return
		node.set_meta(SHADE, {"base": env.ambient_light_energy, "by": {}})
	var held: Dictionary = node.get_meta(SHADE)
	if k > 0.0:
		held.by[get_instance_id()] = k
	else:
		held.by.erase(get_instance_id())
	var most := 0.0
	for id: int in held.by:
		most = maxf(most, held.by[id])
	env.ambient_light_energy = float(held.base) * (1.0 - float(cfg.shade_k) * most)
	if held.by.is_empty():
		node.remove_meta(SHADE)


# ------------------------------------------------------------------------------------------------ the picture

func _process(_dt: float) -> void:
	if _rim == null:
		return
	var now := float(c.age)
	var calm: bool = c.quiet
	# (a wall's band and the small sun of a burst darken nothing but their lamps)
	if band <= 0.0 and now >= born:
		_shade(smoothstep(0.0, 0.7, now - born) if live() else 0.0 if broken else maxf(0.0, 1.0 - (now - flashed) / float(cfg.fire_s)))
	visible = now >= born and (live() or (not broken and now < flashed + float(cfg.fire_s)))
	if not visible:
		return
	var cam := get_viewport().get_camera_3d()
	var out := []
	var see := at - (cam.global_position if cam != null else at + Vector3.BACK)
	var fwd := see.normalized() if see.length() > 0.1 else Vector3.FORWARD
	var x := fwd.cross(UP).normalized() if absf(fwd.y) < 0.98 else Vector3.RIGHT
	var y := x.cross(fwd)
	if band > 0.0:
		x = across
		y = UP
		fwd = y.cross(x)
	var t := now - born
	var k := grown()
	var shut := clampf((t - life + float(cfg.warn_s)) / float(cfg.warn_s), 0.0, 1.0) if closing else 0.0
	if flashed >= 0.0:
		_ring_of_fire(out, x, y, (now - flashed) / float(cfg.fire_s), calm)
		_black.visible = false
		_light.light_energy = float(cfg.sun_e) * (1.6 if calm else 4.0) * pow(1.0 - clampf((now - flashed) / float(cfg.fire_s), 0.0, 1.0), 2.0)
		_light.global_position = at
		_rim.set_cubes(out)
		return
	var size := k * (1.0 - 0.72 * shut * shut)
	_black.global_transform = Transform3D(Basis(x, y, x.cross(y)).scaled_local(Vector3.ONE * maxf(0.001, size)), at)
	_light.global_position = at - fwd * 0.25
	_light.light_energy = float(cfg.sun_e) * k * (1.0 - 0.55 * shut) * (1.0 if calm else 0.94 + 0.06 * sin(t * 13.0) * sin(t * 7.3))
	if band > 0.0:
		_edge(out, x, t if not calm else 0.0, size, shut)
	else:
		_corona(out, x, y, t if not calm else t * 0.25, size, shut)
	_rim.set_cubes(out)


## A thin core of white gold, and flames that lean the way it turns.
func _corona(out: Array, x: Vector3, y: Vector3, t: float, size: float, shut: float) -> void:
	var n := clampi(roundi(TAU * r / 0.075), 30, 96)
	var s := TAU * r * size / n * 1.25
	for i in n:
		var a := TAU * i / n
		var d := x * cos(a) + y * sin(a)
		var side := y * cos(a) - x * sin(a)
		out.append(VoxelShape.cube(at + d * r * size, s, CORE, 1.9))
		out.append(VoxelShape.cube(at + d * (r * size + s * 0.8), s * 0.8, GOLD, 1.5))
		var lick := pow(0.5 + 0.5 * sin(a * 5.0 + t * 2.3 + sin(a * 3.0 - t * 1.4) * 1.7), 3.0) * 0.75 + 0.25 * pow(0.5 + 0.5 * sin(a * 11.0 - t * 4.1), 2.0)
		var tall := r * float(cfg.flame_k) * lick * (1.0 - shut)
		var steps := clampi(ceili(tall / 0.075), 0, 9)
		for j in steps:
			var u := (j + 1.0) / (steps + 0.5)
			out.append(VoxelShape.cube(at + d * (r * size + s + tall * u) + side * tall * u * u * 0.55, s * (0.85 - 0.6 * u), GOLD.lerp(EMBER, u), 1.45 - 0.7 * u))


func _edge(out: Array, x: Vector3, t: float, size: float, shut: float) -> void:
	var w := band * size
	var h := r * size
	var n := clampi(roundi(w * 2.0 / 0.085), 12, 64)
	for i in n:
		var u := (i + 0.5) / n * 2.0 - 1.0
		for side: float in [-1.0, 1.0]:
			out.append(VoxelShape.cube(at + x * u * w + UP * h * side, 0.09, CORE, 1.8))
			var lick := pow(0.5 + 0.5 * sin(u * 17.0 + t * 3.1 + side + sin(u * 7.0 - t * 2.0)), 3.0) * (1.0 - shut)
			for j in (5 if side > 0.0 else 2):
				if lick * 5.0 > j:
					out.append(VoxelShape.cube(at + x * (u * w + j * 0.03) + UP * (h * side + (0.09 + j * 0.08) * side), 0.08 - 0.011 * j, GOLD.lerp(EMBER, j / 5.0), 1.4 - 0.15 * j))
	for i in 26:
		var v := (i + 0.5) / 26.0 * 2.0 - 1.0
		for side: float in [-1.0, 1.0]:
			out.append(VoxelShape.cube(at + x * w * side + UP * v * h, 0.09, CORE, 1.8))


func _ring_of_fire(out: Array, x: Vector3, y: Vector3, u: float, calm: bool) -> void:
	u = clampf(u, 0.0, 1.0)
	var far := lerpf(r * 0.3, r * (2.2 if calm else 4.2), 1.0 - pow(1.0 - u, 2.4))
	var fade := (1.0 - u) * (0.4 if calm else 1.0)
	var n := 110
	for i in n:
		var a := TAU * i / n
		var d := x * cos(a) + y * sin(a)
		var s := TAU * far / n * 1.3 * maxf(0.12, 1.0 - u)
		out.append(VoxelShape.cube(at + d * far, s, CORE, 2.4 * fade))
		out.append(VoxelShape.cube(at + d * far * 0.93, s * 0.7, GOLD, 1.7 * fade))
		if i % 5 == 0 and not calm:
			for j in 5:
				out.append(VoxelShape.cube(at + d * far * (1.04 + 0.07 * j), s * (0.8 - 0.13 * j), CORE.lerp(GOLD, j / 5.0), 1.9 * fade))
	if u < 0.35:
		# (The last of the sun goes out as a round bead, not as a brick.)
		var bead := r * 0.22 * (1.0 - u / 0.35)
		for ix in range(-2, 3):
			for iy in range(-2, 3):
				for iz in range(-2, 3):
					var c := Vector3(ix, iy, iz)
					if c.length() < 2.4 and c.length() > 1.3:
						out.append(VoxelShape.cube(at + c * bead * 0.4, bead * 0.42, CORE if (ix + iy + iz) % 2 else GOLD, 2.4))
