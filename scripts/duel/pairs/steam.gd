extends Node3D
## STEAM: parcels of white, hot air with a speed of their own. They rise, lose speed, spread, slide along walls and ceilings
## and are pushed aside by whoever walks through. Together they hide what is behind them, from a player's eye because they are
## drawn and from a bot's because it asks here. The floor clears first: the parcels leave it. Air drives them off, frost makes
## them fall as sleet.
const UP := Vector3.UP
const WHITE := [Color("fbfdfd"), Color("e4ebef"), Color("c3ced6"), Color("9fadb8")]
var cast: Node3D
var t := {}                          # tuning pairs.steam
var parcels: Array = []              # {at, vel, r, r1, t, life, n, wet}
var hot := 0.0                       # 1: born from fire, it glows through while it opens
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
	var fields: Array = self.get_tree().get_nodes_in_group(&"pair_hour_fields") if self.is_inside_tree() and self.get_tree().has_group(&"pair_hour_fields") else []
	for i in parcels.size():
		var p: Dictionary = parcels[i]
		var local_dt := dt
		for hour: Node in fields:
			if is_instance_valid(hour) and hour.solid == cast.court.solid:
				local_dt = minf(local_dt, dt * float(hour.rate(p.at)))
		p.t += local_dt
		p.r = move_toward(float(p.r), float(p.r1), float(p.r1) * local_dt / float(t.open_s))
		p.vel += (UP * float(t.rise_mps2) - (p.vel as Vector3) * float(t.drag)) * local_dt
		p.vel += Vector3(sin(p.n * 1.7 + float(p.t) * 2.1), 0.0, cos(p.n * 2.3 + float(p.t) * 1.7)) * float(t.curl_mps2) * local_dt
		if (i + _beat) % 4 == 0:
			var way: Vector3 = p.vel * local_dt * 4.0
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p.at, p.at + way + way.normalized() * float(p.r) * 0.6, cast.MASK))
			if not hit.is_empty() and way.dot(hit.normal) < 0.0:
				p.vel = (p.vel as Vector3).slide(hit.normal) * 0.9
			for f: Fighter in men:
				if is_instance_valid(f.torso):
					var d: Vector3 = (p.at - f.torso.global_position).slide(UP)
					if d.length() < float(t.wake_m) and absf(p.at.y - f.torso.global_position.y) < 1.1:
						p.vel += f.torso.linear_velocity.slide(UP) * float(t.wake_k) * local_dt * 4.0
		p.at += (p.vel as Vector3) * local_dt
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
	var low := INF
	var high := -INF
	for p: Dictionary in parcels:
		low = minf(low, p.at.y - float(p.r))
		high = maxf(high, p.at.y + float(p.r))
	var tall := maxf(0.6, high - low)
	for p: Dictionary in parcels:
		var k := fade(p)
		var r := float(p.r)
		var glow := hot * maxf(0.0, 1.0 - float(p.t) / float(t.glow_s))
		for i in 22:
			var id := int(p.n) * 22 + i
			var a := i * 2.4 + float(p.n) + float(p.t) * 0.7
			var y := 1.0 - 2.0 * (i + 0.5) / 22.0
			var f := sqrt(1.0 - y * y)
			var s: float = r * (0.17 + 0.15 * cast.rnd(id, 2)) * k
			var at: Vector3 = p.at + Vector3(cos(a) * f, y * 0.85, sin(a) * f) * r * (0.62 + 0.4 * cast.rnd(id, 5))
			# (flat steps of white, never see-through: a blocky cloud, bright on top and grey beneath)
			var shade := clampi(int((1.0 - (at.y - low) / tall) * 4.0 + cast.rnd(id, 3) * 1.4 - 0.7), 0, 3)
			var lit: float = glow * (1.3 - 0.7 * f) - 0.35 * cast.rnd(id, 6)
			if lit > 0.35:       # (still fire: a cube glows or is lit, never a little of both, which would draw it dark)
				out.append(VoxelShape.cube(at, s, Color("ffd9a0").lerp(Color("ff8a2e"), cast.rnd(id, 7)), 1.5))
			else:
				out.append(VoxelShape.cube(at, s, WHITE[shade], 0.0))
	vox.set_cubes(cast.Eye.clear_eye(out, eye) if eye != null else out)
