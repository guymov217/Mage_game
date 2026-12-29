extends Node3D
## What a unique pair does to the BODY, so that a hit can be read from across the arena: the pair's matter climbs him from
## where it took hold, he is thrown back by it, and it stays on him afterwards. The blow and the recoil belong to the cast
## (PairCast.pay_off); this draws them and tells the cast which part the climb has just reached.
signal climbed(part: VoxelPart, at: Vector3)
const UP := Vector3.UP
const FLAME := [Color("ffdc86"), Color("ffb52e"), Color("ff7a1a"), Color("e0400e"), Color("8c1f0c")]
const FROST := [Color("eafcff"), Color("b6f2ff"), Color("7fe3ff"), Color("4cc7f0")]
const CHAR := [Color("17110f"), Color("261a15"), Color("0e0b0a")]
var f: Fighter
var kind := "flame"
var climb_s := 0.45                  # from his boots to `top`
var top := 0.9                       # share of his height it reaches
var burn_s := 1.3
var linger_s := 4.5
var age := 0.0
var vox: VoxelShape
var light := -1
var look := {}
var _low := 0.0
var _tall := 1.7
var _met := {}


# Position the first visible residue in the struck limb's moving frame.
# A general aura still starts at ground level when there was no contact.
var origin_part: VoxelPart
var origin_local := Vector3.ZERO


func impact_at() -> Vector3:
	if not is_instance_valid(origin_part) or origin_part.severed or origin_part.missing:
		return Vector3.INF
	return origin_part.to_global(origin_local)


func _distance(at: Vector3) -> float:
	var start := impact_at()
	return start.distance_to(at) / _tall if start.is_finite() else (at.y - _low) / _tall


func _first_mark(out: Array, tint: Color) -> void:
	if age >= 0.24:
		return
	var point := impact_at()
	if point.is_finite():
		var remaining := 1.0 - age / 0.24
		out.append(VoxelShape.cube(point,0.092 * remaining,tint,remaining * 0.8))


func setup(victim: Fighter, look_: Dictionary, limb: VoxelPart = null, point := Vector3.INF) -> void:
	if is_instance_valid(limb) and limb.fighter == victim and point.is_finite():
		origin_part = limb
		origin_local = limb.to_local(point)
	f = victim
	look = look_
	kind = look.get("kind", "flame")
	climb_s = float(look.get("climb_s", climb_s))
	top = float(look.get("top", top))
	burn_s = float(look.get("burn_s", burn_s))
	linger_s = float(look.get("linger_s", linger_s))


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group("pair_payoffs")
	_measure()
	if DisplayServer.get_name() != "headless":
		vox = VoxelShape.new()
		vox.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(vox)


func _measure() -> void:
	_low = INF
	var high := -INF
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing:
			_low = minf(_low, p.global_position.y - p.half_ext.y)
			high = maxf(high, p.global_position.y + p.half_ext.y)
	_tall = maxf(0.3, high - _low)


## Water on him ends it.
func douse() -> void:
	age = maxf(age, climb_s + burn_s)


func alight() -> bool:
	return age < climb_s + burn_s


func _physics_process(dt: float) -> void:
	age += dt
	if not is_instance_valid(f) or not is_instance_valid(f.torso) or age > climb_s + burn_s + linger_s:
		queue_free()
		return
	_measure()
	if not alight():
		return
	if impact_at().is_finite() and not _met.has(origin_part):
		_met[origin_part] = true
		climbed.emit(origin_part,impact_at())
	var reach := age / climb_s * top
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing and not _met.has(p) and _distance(p.global_position) <= reach:
			_met[p] = true
			climbed.emit(p, p.global_position)


static func h(i: int, k: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + float(k) * 78.233) * 43758.5453, 1.0)


func _process(_dt: float) -> void:
	if vox == null or not is_instance_valid(f):
		return
	if kind == "frost":
		_frost()
		return
	if kind == "plaster":
		_plaster()
		return
	if kind == "smoulder":
		return          # (the pair draws its own wound; only the recoil and the smoke below it are shared)
	var out := []
	var n := 0
	var reach := minf(1.0, age / climb_s) * top
	var fire := clampf(1.0 - (age - climb_s - burn_s * 0.55) / (burn_s * 0.45), 0.0, 1.0)
	var left := clampf((climb_s + burn_s + linger_s - age) / 1.2, 0.0, 1.0)
	for p: VoxelPart in f.parts:
		n += 1
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var t := p.global_transform.orthonormalized()
		for i in 15:
			var id := n * 31 + i
			var a := TAU * h(id, 1)
			var y := lerpf(-1.0, 1.0, (i + 0.5) / 15.0)
			var d := Vector3(cos(a), 0, sin(a))
			var at := t * (Vector3(d.x * p.half_ext.x, y * p.half_ext.y, d.z * p.half_ext.z) + d * 0.045)
			var u := _distance(at)
			if u > reach:
				continue
			var out_way := t.basis * d
			# Under the flame and after it: black crust, embers still alive in its cracks.
			if h(id, 2) < 0.62:
				var ember := maxf(0.0, 1.0 - age / (climb_s + burn_s + 1.6)) if h(id, 3) < 0.4 else 0.0
				out.append(VoxelShape.cube(at, 0.085 * left, (CHAR[id % 3] as Color).lerp(FLAME[3], ember * 0.9), 0.9 * ember))
			if fire > 0.02 and h(id, 4) < 0.55:
				var wild := 0.6 + 0.4 * sin(age * (11.0 + 6.0 * h(id, 5)) + id)
				var edge := 1.0 + 0.8 * maxf(0.0, 1.0 - (reach - u) * 5.0) * float(age < climb_s)
				var tall := (0.20 + 0.26 * h(id, 6)) * fire * wild * edge
				for j in 4:
					var v := (j + 0.4) / 4.0
					var sway := Vector3(sin(age * 9.0 + id - v * 3.0), 0, cos(age * 8.0 + id * 1.3 - v * 3.0)) * 0.05 * v
					out.append(VoxelShape.cube(at + out_way * 0.05 + UP * tall * v + sway, 0.13 * fire * (1.0 - 0.62 * v), FLAME[clampi(int(v * 3.4 + 0.9 * h(id, 7) + 0.7 * u), 0, 4)], 0.95 - 0.6 * v))
	# The blast as it takes him: a collar of heavy tongues thrown out from the boots, gone in a third of a second.
	var boom := 1.0 - age / 0.34
	if boom > 0.0:
		var c := Vector3(f.torso.global_position.x, _low + 0.1, f.torso.global_position.z)
		for i in 18:
			var a := TAU * i / 18.0
			var d := Vector3(cos(a), 0, sin(a))
			for j in 5:
				out.append(VoxelShape.cube(c + d * (0.25 + age * 3.4 + 0.05 * j) + UP * (0.13 * j * (0.5 + h(i, 8)) + age * 1.6), 0.17 * boom * (1.0 - 0.14 * j), FLAME[clampi(j + i % 2, 1, 4)], 1.0 - 0.15 * j))
	# What comes off him while he stands there smoking.
	if age > 0.25:
		var smoke := clampf((climb_s + burn_s + linger_s * 0.6 - age) / 1.5, 0.0, 1.0)
		for i in 9:
			var u := fposmod(age * 0.7 + h(i, 11), 1.0)
			var a := i * 2.4
			var s := (0.10 + 0.13 * u) * smoke * (1.0 - pow(u, 4.0))
			out.append(VoxelShape.cube(Vector3(f.torso.global_position.x, _low + _tall * (0.75 + 0.1 * h(i, 12)), f.torso.global_position.z) + Vector3(cos(a) * 0.2, u * 1.2, sin(a) * 0.2), s, Color("0f0d0e").lerp(Color("231e20"), u), 0.0))
	_first_mark(out,FLAME[0])
	vox.set_cubes(out)
	var dir := VfxDirector.current
	if is_instance_valid(dir) and alight():
		if light < 0:
			light = dir.lights.request("travel", FLAME[2], 3.2, 4.5, f.torso.global_position)
		dir.lights.move(light, f.torso.global_position + UP * 0.2)
		dir.lights.set_energy(light, 3.2 * fire)
	elif light >= 0 and is_instance_valid(dir):
		dir.lights.release(light)
		light = -1


## Matter that sticks: lumps of `colors` on his limbs up to `top`, `fill` of them, hot ones cooling into `cold`; `steam` wisps
## that go on rising from him; and what does not hold on drips off.
func _plaster() -> void:
	var out := []
	var n := 0
	var reach := minf(1.0, age / climb_s) * top
	var left := clampf((climb_s + burn_s + linger_s - age) / 1.2, 0.0, 1.0)
	var hot := float(look.get("emit", 0.0)) * clampf(1.0 - (age - climb_s) / maxf(0.1, burn_s), 0.0, 1.0)
	var cols: Array = look.colors
	var cold: Array = look.get("cold", cols)
	_first_mark(out,cols[0])
	for p: VoxelPart in f.parts:
		n += 1
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var t := p.global_transform.orthonormalized()
		for i in 18:
			var id := n * 31 + i
			if h(id, 9) > float(look.get("fill", 0.6)):
				continue
			var a := TAU * h(id, 1)
			var d := Vector3(cos(a), 0, sin(a))
			var y := lerpf(-1.0, 1.0, (i + 0.5) / 18.0)
			var s := float(look.get("size", 0.09)) * (0.6 + 0.8 * h(id, 5)) * left
			var run := float(look.get("run_m", 0.0)) * minf(1.0, age * (0.3 + 0.5 * h(id, 6)))
			var at := t * (Vector3(d.x * p.half_ext.x, y * p.half_ext.y, d.z * p.half_ext.z) + d * s * 0.3) - UP * run
			if _distance(at) > reach:
				continue
			out.append(VoxelShape.cube(at, s, (cold[id % cold.size()] as Color).lerp(cols[id % cols.size()], clampf(hot * 2.0, 0.0, 1.0) if look.has("cold") else 1.0), hot * h(id, 7), 1.0, float(look.get("sheen", 0.0)) * left))
	for i in int(look.get("steam", 0)):
		var u := fposmod(age * (0.55 + 0.3 * h(i, 3)) + h(i, 11), 1.0)
		var s := (0.07 + 0.15 * u) * (1.0 - pow(u, 3.0)) * minf(1.0, left * 1.5)
		var a := i * 2.4
		out.append(VoxelShape.cube(Vector3(f.torso.global_position.x, _low + _tall * (0.35 + 0.6 * h(i, 12)), f.torso.global_position.z) + Vector3(cos(a), 0, sin(a)) * (0.24 + 0.12 * u) + UP * u * 0.9, s, Color("ffffff").lerp(Color("cdd7dc"), u), 0.0))
	vox.set_cubes(out)


## Ice: needles burst off him, and what is left is a rime that whitens his clothes and drops away flake by flake.
func _frost() -> void:
	var out := []
	_first_mark(out,FROST[0])
	var n := 0
	var reach := minf(1.0, age / climb_s) * top
	var left := clampf((climb_s + burn_s + linger_s - age) / linger_s, 0.0, 1.0)
	for p: VoxelPart in f.parts:
		n += 1
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var t := p.global_transform.orthonormalized()
		for i in 26:
			var id := n * 31 + i
			if h(id, 9) > left * 1.15:
				continue
			var a := TAU * h(id, 1)
			var d := Vector3(cos(a), 0, sin(a))
			var y := lerpf(-1.0, 1.0, (i + 0.5) / 26.0)
			var at := t * (Vector3(d.x * p.half_ext.x, y * p.half_ext.y, d.z * p.half_ext.z) + d * 0.028)
			if _distance(at) > reach:
				continue
			out.append(VoxelShape.cube(at, 0.06 + 0.03 * h(id, 5), FROST[id % 4], 0.18, 1.0, 0.9))
			if h(id, 2) < 0.3:
				out.append(VoxelShape.cube(at + t.basis * d * 0.05, 0.04, FROST[0], 0.35, 1.0, 0.9))
	var boom := 1.0 - age / 0.4
	if boom > 0.0:
		for i in 26:
			var a := i * 2.39996
			var d := Vector3(cos(a), 0.7 * h(i, 3) - 0.1, sin(a)).normalized()
			var c := f.torso.global_position + UP * lerpf(-0.7, 0.4, h(i, 4))
			for j in 4:
				out.append(VoxelShape.cube(c + d * (0.25 + age * 5.5 - 0.09 * j) - UP * 3.0 * age * age, (0.13 - 0.024 * j) * (0.4 + 0.6 * boom), FROST[j], 0.6, 1.0, 0.8))
	vox.set_cubes(out)


func _exit_tree() -> void:
	if is_instance_valid(VfxDirector.current):
		VfxDirector.current.lights.release(light)
