extends RefCounted
## SNOW. Big square flakes that go where the wind of their owner sends them, and the snow that stays: packed on whoever stood in it, on the
## side the wind came from, and in drifts on the floor. Falling snow is a picture (nothing is made headless); what hides, pushes or
## buries is the owner's own arithmetic.
const Lodged := preload("res://scripts/duel/pairs/lodged.gd")
const UP := Vector3.UP
const WHITE := [Color("fcfeff"), Color("e6f1f8"), Color("cfe2ee"), Color("b3cfe0")]
var cast: Node3D
var flakes: Array = []               # {at, vel, s, t, life, n}
var packs := {}                      # id -> {f, k, on: [[Lodged, size, n]], t}
var wind: Callable                   # (flake) -> Vector3: the speed the air has there
var drag := 6.0                      # how soon a flake goes with the air (1/s)
var most := 320
var _n := 0


func _init(owner: Node3D) -> void:
	cast = owner


func flake(at: Vector3, vel: Vector3, s: float, life: float) -> void:
	if cast.vox != null and flakes.size() < most:
		_n += 1
		flakes.append({"at": at, "vel": vel, "s": s, "t": 0.0, "life": life, "n": _n})


func step(dt: float) -> void:
	var fields: Array = cast.get_tree().get_nodes_in_group(&"pair_hour_fields") if cast.is_inside_tree() and cast.get_tree().has_group(&"pair_hour_fields") else []
	for p: Dictionary in flakes:
		var local_dt := dt
		for hour: Node in fields:
			if is_instance_valid(hour) and hour.solid == cast.court.solid:
				local_dt = minf(local_dt, dt * float(hour.rate(p.at)))
		p.t = float(p.t) + local_dt
		var air: Vector3 = wind.call(p) if wind.is_valid() else Vector3.DOWN
		p.vel = (p.vel as Vector3).lerp(air, minf(1.0, drag * local_dt))
		p.at += (p.vel as Vector3) * local_dt
	flakes = flakes.filter(func(p): return float(p.t) < float(p.life))
	for id: int in packs.keys():
		var pack: Dictionary = packs[id]
		pack.t = float(pack.t) + dt
		if not is_instance_valid(pack.f) or not pack.f.alive or float(pack.t) > float(pack.keep):
			packs.erase(id)


## Snow sticks to him where the wind `way` meets him. Returns how deep he is in it, 0..1.
func pack(f: Fighter, way: Vector3, more: float, keep: float) -> float:
	var id := f.get_instance_id()
	var p: Dictionary = packs.get_or_add(id, {"f": f, "k": 0.0, "on": [], "t": 0.0, "keep": keep})
	p.k = minf(1.0, float(p.k) + more)
	p.t = 0.0
	p.keep = keep
	while (p.on as Array).size() < int(float(p.k) * 46.0):
		var i: int = p.on.size()
		var live: Array = f.parts.filter(func(q): return is_instance_valid(q) and not q.severed and not q.missing)
		if live.is_empty():
			break
		var part: VoxelPart = live[(i * 7 + cast.cast_id) % live.size()]
		var side := way.cross(UP).normalized()
		var at: Vector3 = part.global_position - way * part.half_ext.z + side * (cast.rnd(i, 1) - 0.5) * 1.8 * part.half_ext.x + UP * (cast.rnd(i, 2) - 0.4) * 1.8 * part.half_ext.y
		p.on.append([Lodged.new(f, part, at, -way), 0.1 + 0.1 * cast.rnd(i, 3), i])
	return float(p.k)


func packed(f: Fighter) -> float:
	return float(packs[f.get_instance_id()].k) if packs.has(f.get_instance_id()) else 0.0


## It is shaken or knocked off him.
func shed(f: Fighter) -> void:
	var p: Dictionary = packs.get(f.get_instance_id(), {})
	for q: Array in p.get("on", []):
		if q[0].holds():
			cast.fling(q[0].at(), (q[0].out() as Vector3) * 1.4 + UP * 1.2, float(q[1]), WHITE[int(q[2]) % 3], 0.0, 1.0)
	packs.erase(f.get_instance_id())


func paint(out: Array) -> void:
	for p: Dictionary in flakes:
		var u := float(p.t) / float(p.life)
		out.append(VoxelShape.cube(p.at, float(p.s) * minf(1.0, minf(u * 8.0 + 0.3, (1.0 - u) * 4.0)), WHITE[int(p.n) % 4], 0.0))
	for id: int in packs:
		for q: Array in packs[id].on:
			if q[0].holds():
				var left := clampf((float(packs[id].keep) - float(packs[id].t)) * 1.5, 0.0, 1.0)
				out.append(VoxelShape.cube(q[0].at(), float(q[1]) * left, WHITE[int(q[2]) % 3], 0.0))
