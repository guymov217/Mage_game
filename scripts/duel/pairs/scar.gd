extends Node3D
## What a unique pair leaves behind when it is over: scorched, frosted or cracked stone, and heavy smoke in blocks. One of
## these serves every cast (UniquePairs.scar), so a duel's floor remembers it. Old marks go first. Picture only.
const UP := Vector3.UP
const KINDS := {
	"char": {"dark": [Color("16100e"), Color("241814"), Color("0d0a09")], "hot": [Color("ff6a14"), Color("c2320c")]},
	"frost": {"dark": [Color("8fd0e4"), Color("74bcd4"), Color("5fb6d6")], "hot": [Color("eafcff"), Color("eafcff")]},
	"blood": {"dark": [Color("6e0d10"), Color("8c1216"), Color("4d080b")], "hot": []},
	"soil": {"dark": [Color("3a2d1f"), Color("4b3c2c"), Color("2b2118")], "hot": []},
}
const SMOKE := [Color("0d0b0c"), Color("141112"), Color("1b1718"), Color("231e20")]
const MARKS := 300
const PLUMES := 26
var life := 14.0
var age := 0.0
var marks: Array = []                # {at, r, kind, t0, seed}
var plumes: Array = []               # {at, r, t0, life, dark}
var floor_vox: VoxelShape
var air_vox: VoxelShape
var _beat := 0
var _count := 0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in 2:
		var v := VoxelShape.new()
		v.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(v)
		if i == 0:
			floor_vox = v
		else:
			air_vox = v


static func h(i: int, k: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + float(k) * 78.233) * 43758.5453, 1.0)


func mark(at: Vector3, r: float, kind := "char") -> void:
	for m: Dictionary in marks:
		if m.kind == kind and (m.at as Vector3).distance_to(at) < r * 0.55:
			m.r = maxf(float(m.r), r)
			return
	_count += 1
	marks.append({"at": at, "r": r, "kind": kind, "t0": age, "seed": _count})
	if marks.size() > MARKS:
		marks.pop_front()


## Where a body came down: the stone sunk and split, its cracks running out past the place, broken edges standing round it.
## `stone`: the floor's own colours [dark, mid, light].
func crater(at: Vector3, r: float, stone: Array) -> void:
	_count += 1
	if floor_vox == null:
		return
	var cubes := []
	var dark: Color = (stone[0] as Color).darkened(0.72)
	for i in 9:
		var a := (i + 0.7 * h(i, _count)) / 9.0 * TAU
		var d := r * 0.12
		var far := r * lerpf(0.75, 1.5, h(i, _count + 3))
		var k := 0
		while d < far:
			var s := lerpf(0.10, 0.035, d / far)
			cubes.append(VoxelShape.cube(at + Vector3(cos(a) * d, 0.012 - s * 0.5, sin(a) * d), s, dark, 0.0))
			d += s * 0.92
			if k % 3 == 2:
				a += (h(k, i + _count) - 0.5) * 0.55
			k += 1
	for i in 34:
		var a := i * 2.39996 + _count
		var d := r * lerpf(0.16, 0.86, sqrt(h(i, _count + 7)))
		var s := lerpf(0.17, 0.05, h(i, _count + 9)) * (1.0 if i % 3 else 0.6)
		cubes.append(VoxelShape.cube(at + Vector3(cos(a) * d, s * lerpf(-0.36, 0.12, h(i, _count + 11)), sin(a) * d), s, stone[i % 3], 0.0))
	marks.append({"at": at, "r": r, "kind": "soil", "t0": age, "seed": _count, "cubes": cubes})
	if marks.size() > MARKS:
		marks.pop_front()


## Blocky dark smoke that keeps coming from `at` for `secs`.
func smoke(at: Vector3, r: float, secs: float) -> void:
	_count += 1
	plumes.append({"at": at, "r": r, "t0": age, "life": secs, "seed": _count})
	if plumes.size() > PLUMES:
		plumes.pop_front()


func _physics_process(dt: float) -> void:
	age += dt
	marks = marks.filter(func(m): return age - float(m.t0) < life)
	plumes = plumes.filter(func(p): return age - float(p.t0) < float(p.life) + 1.1)


func _process(_dt: float) -> void:
	if floor_vox == null:
		return
	_beat += 1
	if _beat % 4 == 0:
		var out := []
		for m: Dictionary in marks:
			_mark(out, m)
		floor_vox.set_cubes(out)
	var puffs := []
	for p: Dictionary in plumes:
		_plume(puffs, p)
	air_vox.set_cubes(puffs)


func _mark(out: Array, m: Dictionary) -> void:
	var t: float = age - float(m.t0)
	var row: Dictionary = KINDS[m.kind]
	var gone := smoothstep(life - 2.0, life, t)
	if m.has("cubes"):
		if gone <= 0.0:
			out.append_array(m.cubes)
		else:
			for c: Array in m.cubes:
				var small := c.duplicate()
				small[1] = float(small[1]) * (1.0 - gone)
				out.append(small)
		return
	var n := clampi(int(float(m.r) / 0.045), 4, 11)
	for i in n:
		var a := i * 2.39996 + float(m.seed)
		var d := float(m.r) * sqrt((i + 0.5) / n)
		var s := float(m.r) * lerpf(0.75, 0.42, float(i) / n) * minf(1.0, t * 5.0) * (1.0 - gone)
		var c: Color = row.dark[(i + int(m.seed)) % 3]
		var glow := 0.0
		if not (row.hot as Array).is_empty() and h(i, int(m.seed)) < 0.28 and t < 3.4:
			var k := 1.0 - t / 3.4
			c = (row.hot[i % 2] as Color).lerp(c, 1.0 - k)
			glow = 0.9 * k * (0.7 + 0.3 * sin(age * 7.0 + i))
		out.append(VoxelShape.cube((m.at as Vector3) + Vector3(cos(a) * d, -s * 0.43, sin(a) * d), s, c, glow))


func _plume(out: Array, p: Dictionary) -> void:
	var t: float = age - float(p.t0)
	for i in 7:
		var phase := h(i, int(p.seed)) + t * 0.9
		var born := t - fposmod(phase, 1.0) / 0.9
		if born < 0.0 or born > float(p.life):
			continue
		var u := fposmod(phase, 1.0)
		var a := i * 2.4 + float(p.seed)
		var s := float(p.r) * lerpf(0.55, 1.05, u) * (1.0 - u * u) * (1.0 - 0.6 * smoothstep(0.4, 1.0, t / float(p.life)))
		var at := (p.at as Vector3) + Vector3(sin(u * 3.0 + a) * 0.22 * u + 0.3 * u * u, 0.12 + 1.9 * u, cos(u * 2.6 + a) * 0.2 * u)
		out.append(VoxelShape.cube(at, s, SMOKE[clampi(int(u * 3.0) + i % 2, 0, 3)], 0.0))
		# A clump, not a crate: three smaller blocks sunk into its shoulders.
		for j in 3:
			var b := a + TAU * j / 3.0 + u * 2.0
			out.append(VoxelShape.cube(at + Vector3(cos(b), 0.5 * (j - 1), sin(b)) * s * 0.55, s * (0.78 - 0.1 * j), SMOKE[(i + j + 1) % 4], 0.0))
