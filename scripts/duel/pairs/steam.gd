extends Node3D
## STEAM: parcels of white, hot air with a speed of their own. They rise, lose speed, spread, slide along walls and ceilings
## and are pushed aside by whoever walks through. Together they hide what is behind them, from a player's eye because they are
## drawn and from a bot's because it asks here. The floor clears first: the parcels leave it. Air drives them off, frost makes
## them fall as sleet.
const UP := Vector3.UP
const WHITE := [Color("f4f7f8"), Color("e6ecef"), Color("d3dce1"), Color("bcc8cf")]
var cast: Node3D
var t := {}                          # tuning pairs.steam
var parcels: Array = []              # {at, vel, r, r1, t, life, n, wet}
var thick := 1.0
var vox: VoxelShape
var _beat := 0
var _count := 0


func _init(owner: Node3D) -> void:
	cast = owner
	t = Tuning.value("pairs.steam")


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if DisplayServer.get_name() != "headless":
		vox = VoxelShape.new()
		vox.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(vox)


func puff(at: Vector3, vel: Vector3, r: float, life: float) -> void:
	_count += 1
	if parcels.size() >= int(t.max):
		parcels.pop_front()
	parcels.append({"at": at, "vel": vel, "r": r * 0.35, "r1": r, "t": 0.0, "life": life, "n": _count})


## A ball of `n` parcels bursting out from `at`.
func burst(at: Vector3, n: int, mps: float, r: float, life: float) -> void:
	for i in n:
		var a := i * 2.39996
		var y := 1.0 - 1.15 * (i + 0.5) / n
		var flat := sqrt(maxf(0.0, 1.0 - y * y))
		puff(at, Vector3(cos(a) * flat, y * 0.55, sin(a) * flat) * mps * (0.45 + 0.55 * fposmod(i * 0.618, 1.0)), r, life * (0.75 + 0.35 * fposmod(i * 0.377, 1.0)))


func _physics_process(dt: float) -> void:
	_beat += 1
	var space := get_world_3d().direct_space_state
	var men: Array = cast.Growth.bodies()
	for i in parcels.size():
		var p: Dictionary = parcels[i]
		p.t += dt
		p.r = move_toward(float(p.r), float(p.r1), float(p.r1) * dt / float(t.open_s))
		p.vel += (UP * float(t.rise_mps2) - (p.vel as Vector3) * float(t.drag)) * dt
		p.vel += Vector3(sin(p.n * 1.7 + float(p.t) * 2.1), 0.0, cos(p.n * 2.3 + float(p.t) * 1.7)) * float(t.curl_mps2) * dt
		if (i + _beat) % 4 == 0:
			var way: Vector3 = p.vel * dt * 4.0
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p.at, p.at + way + way.normalized() * float(p.r) * 0.6, cast.MASK))
			if not hit.is_empty() and way.dot(hit.normal) < 0.0:
				p.vel = (p.vel as Vector3).slide(hit.normal) * 0.9
			for f: Fighter in men:
				if is_instance_valid(f.torso):
					var d: Vector3 = (p.at - f.torso.global_position).slide(UP)
					if d.length() < float(t.wake_m) and absf(p.at.y - f.torso.global_position.y) < 1.1:
						p.vel += f.torso.linear_velocity.slide(UP) * float(t.wake_k) * dt * 4.0
		p.at += (p.vel as Vector3) * dt
	parcels = parcels.filter(func(p): return float(p.t) < float(p.life))


static func fade(p: Dictionary) -> float:
	return clampf((float(p.life) - float(p.t)) * 1.4, 0.0, 1.0)


## How many metres of it lie on the way from `a` to `b`.
func depth(a: Vector3, b: Vector3) -> float:
	var sum := 0.0
	var way := b - a
	var far := maxf(0.01, way.length())
	way /= far
	for p: Dictionary in parcels:
		var d: Vector3 = p.at - a
		var u := d.dot(way)
		var r := float(p.r) * fade(p)
		var off := d.length_squared() - u * u
		if off < r * r and u > -r and u < far + r:
			sum += 2.0 * sqrt(r * r - off)
	return sum


func obscures(a: Vector3, b: Vector3) -> bool:
	return not parcels.is_empty() and depth(a, b) >= float(t.hide_m)


## How deep in it `at` stands (0..1).
func at_point(at: Vector3) -> float:
	var k := 0.0
	for p: Dictionary in parcels:
		k = maxf(k, 1.0 - at.distance_to(p.at) / maxf(0.01, float(p.r) * fade(p) * 1.25))
	return k


## Wind: every parcel near `at` is thrown away from it and thins out.
func scatter(at: Vector3, r: float) -> int:
	var n := 0
	for p: Dictionary in parcels:
		var d: Vector3 = p.at - at
		if d.length() < r:
			n += 1
			p.vel += (d.normalized() + UP * 0.2) * float(t.scatter_mps)
			p.life = minf(float(p.life), float(p.t) + 0.55)
	return n


## Frost: the parcels near `at` are water again, all at once. Returns where they were.
func condense(at: Vector3, r: float) -> Array:
	var out := []
	for p: Dictionary in parcels:
		if at.distance_to(p.at) < r:
			out.append(p.at)
			p.t = p.life
	return out


func _process(_dt: float) -> void:
	if vox == null:
		return
	var out := []
	var eye := get_viewport().get_camera_3d()
	for p: Dictionary in parcels:
		var k := fade(p)
		var r := float(p.r)
		for i in 7:
			var id := int(p.n) * 7 + i
			var a := i * 2.4 + float(p.n) + float(p.t) * 0.7
			var y := 1.0 - 2.0 * (i + 0.5) / 7.0
			var f := sqrt(1.0 - y * y)
			var s: float = r * (0.62 + 0.3 * cast.rnd(id, 2)) * k
			# (flat steps of white, never see-through: a blocky cloud, lighter on top)
			out.append(VoxelShape.cube(p.at + Vector3(cos(a) * f, y * 0.85, sin(a) * f) * r * 0.55, s, WHITE[clampi(int(2.4 - 1.7 * y + cast.rnd(id, 3)), 0, 3)], 0.0))
	vox.set_cubes(cast.Eye.clear_eye(out, eye) if eye != null else out)
