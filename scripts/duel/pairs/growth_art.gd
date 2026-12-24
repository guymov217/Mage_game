extends Node3D
## The look of a Growth: three braided strands of bark, thorns and leaves that shove up out of the floor, a white-hot
## head that runs along them, tongues behind it and black cinders after. All of it is voxel matter; nothing is a ribbon.
const CHUNK := 10
const UP := Vector3.UP
const BARK := [Color("4a3a1e"), Color("5d4a26"), Color("6f5b30")]
const MOSS := Color("6f9a35")
const LEAF := [Color("7ed957"), Color("4caf50"), Color("a6e86b")]
const THORN := Color("e6d9a4")
const CINDER := [Color("17110f"), Color("221815"), Color("0e0b0a")]
const EMBER := Color("ff5a14")
const FLAME := [Color("ffcf62"), Color("ffb52e"), Color("ff7a1a"), Color("dc3c0c"), Color("7a1c0c")]
const DIRT := Color("4b3c2c")
var growth: Node3D
var leafy := 1.0
var bodies: Array[VoxelShape] = []
var drawn := PackedFloat32Array()
var fire: VoxelShape
var beat := 0
var fade := 1.0
var moving := false                  # its nodes are carried (a whip, a tether): draw every chunk each frame
var light := -1
var light_b := -1


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fire = _shape()


func _shape() -> VoxelShape:
	var v := VoxelShape.new()
	v.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(v)
	return v


func _exit_tree() -> void:
	var d := VfxDirector.current
	if is_instance_valid(d):
		d.lights.release(light)
		d.lights.release(light_b)


func _process(_dt: float) -> void:
	beat += 1
	var g := growth
	var n: int = g.pos.size()
	var grow_s: float = g.cfg.rise_s
	var ember_s: float = g.cfg.ember_s
	for c in ceili(float(n) / CHUNK):
		if bodies.size() <= c:
			bodies.append(_shape())
			drawn.append(-1.0)
		var fresh := moving
		for i in range(c * CHUNK, mini(n, (c + 1) * CHUNK)):
			var since: float = g.age - g.changed[i]
			fresh = fresh or g.changed[i] > drawn[c] or since < grow_s or (g.state[i] == g.BURN and beat % 3 == c % 3) \
				or (g.state[i] == g.CHAR and since < ember_s and beat % 6 == c % 6)
		if fresh:
			drawn[c] = g.age
			var cubes := []
			for i in range(c * CHUNK, mini(n, (c + 1) * CHUNK)):
				_bark(cubes, i)
			bodies[c].set_cubes(cubes)
			bodies[c].set_fade(fade)
	if beat % 2 == 0 or moving:
		_flames()


func h(i: int, k: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + float(k) * 78.233) * 43758.5453, 1.0)


func _bark(out: Array, i: int) -> void:
	var g := growth
	if g.state[i] == g.GONE:
		return
	var p: Vector3 = g.pos[i]
	var from: int = g.parent[i]
	var root: Vector3 = g.pos[from] if from >= 0 and g.state[from] != g.GONE else p - UP * 0.08
	var axis := p - root
	var run := axis.length()
	axis = axis / run if run > 0.001 else UP
	var n: Vector3 = g.up[i]
	var side := axis.cross(n)
	side = side.normalized() if side.length() > 0.05 else axis.cross(Vector3.RIGHT).normalized()
	var lift := side.cross(axis).normalized()
	var w: float = g.girth[i]
	var born: float = g.age - g.born[i]
	var rise := clampf(born / float(g.cfg.rise_s), 0.0, 1.0)
	# It shoves up past its own height and settles: growth, not a fade.
	rise = 1.0 + 1.9 * pow(rise - 1.0, 3.0) + 0.9 * pow(rise - 1.0, 2.0)
	var sink := n * w * 1.1 * (rise - 1.0)
	var burnt: bool = g.state[i] == g.CHAR
	var hot := 0.0
	if g.state[i] == g.BURN:
		hot = clampf((g.age - g.lit_at[i]) / float(g.cfg.burn_s), 0.0, 1.0)
	var cool := clampf((g.age - g.changed[i]) / float(g.cfg.ember_s), 0.0, 1.0) if burnt else 0.0
	var drowned: bool = burnt and g.lit_at[i] == -INF
	var size := w * rise * (0.86 if burnt else 1.0)
	var steps := maxi(1, ceili(run / (w * 0.95)))
	for j in steps:
		var u := (float(j) + 0.5) / steps
		for k in 3:
			var turn := TAU * k / 3.0 + (float(i) + u) * 1.15
			var off := (side * cos(turn) + lift * sin(turn)) * w * 0.42
			var sz := size * (0.60 + 0.26 * h(i * 7 + j, k))
			var col: Color = BARK[(i + k + j) % 3]
			var glow := 0.0
			if sin(turn) > 0.55 and h(i, k + 9) < 0.55:
				col = MOSS
			if burnt:
				col = CINDER[(i + k) % 3]
				if not drowned and cool < 1.0 and h(i * 3 + j, k) < 0.34:
					col = EMBER.lerp(CINDER[0], cool)
					glow = 1.5 * (1.0 - cool)
			elif g.state[i] == g.BURN:
				col = col.lerp(CINDER[k], minf(1.0, hot * 1.5))
				if h(i * 3 + j + int(g.age * 9.0), k) < 0.38:
					col = EMBER.lerp(FLAME[1], h(i, k + 2))
					glow = 1.25
			elif g.wet[i] > 0.4:
				col = col.darkened(0.3)
			out.append(VoxelShape.cube(root + axis * run * u + lift * w * 0.3 + off + sink, sz, col, glow, 1.0, 0.45 if g.wet[i] > 0.4 else 0.0))
	if burnt or w < 0.03:
		return
	var shrivel := 1.0 - minf(1.0, hot * 3.0)
	if h(i, 21) < 0.5 and shrivel > 0.05:
		var flip := 1.0 if h(i, 22) < 0.5 else -1.0
		var tip := p + side * flip * w * 0.75 + lift * w * 0.8 + sink
		out.append(VoxelShape.cube(tip, w * 0.36 * rise * shrivel, THORN, 0.0))
		out.append(VoxelShape.cube(tip + side * flip * w * 0.24 + lift * w * 0.3, w * 0.22 * rise * shrivel, THORN, 0.0))
	if h(i, 31) < 0.46 * leafy and shrivel > 0.05:
		var flip := 1.0 if h(i, 32) < 0.5 else -1.0
		var stem := p + side * flip * w * 0.95 + lift * w * (0.5 + 0.5 * h(i, 33)) + sink
		for k in 3:
			var leaf: Vector3 = stem + (side * flip * 0.42 + axis * (0.35 if k == 1 else -0.2 * k) + lift * 0.24 * k) * w
			out.append(VoxelShape.cube(leaf, w * (0.62 - 0.12 * k) * rise * shrivel, LEAF[(i + k) % 3], 0.12))


func _flames() -> void:
	var g := growth
	var out := []
	var head := -1
	var last := -INF
	var sum := Vector3.ZERO
	var count := 0
	var room := int(g.cfg.flame_cubes)
	# A great fire keeps its whole length: with more wood alight than the budget, every second or third node carries a
	# broader tongue for its neighbours instead of the far end going dark.
	var stride := maxi(1, ceili(float(g.burning) * 5.5 / room))
	var broad := 1.0 + 0.10 * (stride - 1)
	# Wood standing in a stack (a hedge, a tree): only its foot burns white. Above it the tongues are orange, then red, and
	# there is room between them for the black stems.
	var stack: bool = g.burning > 45
	for i in range(g.pos.size() - 1, -1, -1):
		var t: float = g.age - g.lit_at[i]
		var w: float = g.girth[i] / float(g.cfg.girth_m)
		# Chips thrown out of the floor while a root forces its way up.
		var young: float = g.age - g.born[i]
		if young < 0.42 and h(i, 40) < 0.62 and g.up[i].y > 0.5:
			for k in 2:
				var v := Vector3(h(i, 41 + k) - 0.5, 1.15 + h(i, 43 + k), h(i, 45 + k) - 0.5) * 1.7
				out.append(VoxelShape.cube(g.pos[i] + v * young - UP * 4.9 * young * young, 0.045 * w * (1.0 - young * 1.6), DIRT, 0.0))
		if g.state[i] != g.BURN:
			continue
		sum += g.pos[i]
		count += 1
		if g.lit_at[i] > last:
			last = g.lit_at[i]
			head = i
		if i % stride != 0:
			continue
		var life: float = g.cfg.burn_s
		var k_in := minf(1.0, t / 0.10)
		var strength := k_in * (1.0 - smoothstep(0.62, 1.05, t / life)) * (0.78 + 0.44 * h(i, 3))
		var rush := 1.0 + 0.9 * maxf(0.0, 1.0 - t / 0.35)
		# One tongue: a leaning, tapering stack that licks up and drops back, with a single flake torn off its tip.
		var lick := 0.62 + 0.38 * sin(t * (8.0 + 5.0 * h(i, 4)) + TAU * h(i, 5)) * sin(t * 5.3 + i)
		w *= broad
		var low: bool = g.parent[i] < 0 or g.links[i].size() > 2 or g.pos[i].y < g.pos[0].y + 0.3
		var core := 0.0 if not stack or low else 1.0 + 0.9 * h(i, 14)
		var tall := (0.42 + 0.34 * h(i, 6)) * w * strength * rush * lick
		var lean := Vector3(sin(t * 4.1 + i * 0.55), 0.0, cos(t * 3.4 + i * 0.7)) * 0.16
		for j in 5:
			var u := (j + 0.4) / 5.0
			var sz := (0.155 if not stack else 0.14) * w * strength * (1.0 - u * 0.74)
			var bend := lean * u * u + Vector3(sin(t * 13.0 - u * 5.0 + i), 0.0, cos(t * 11.0 - u * 5.0 + i)) * 0.035 * u
			if sz > 0.012:
				out.append(VoxelShape.cube(g.pos[i] + UP * (0.04 + u * tall) + bend, sz, FLAME[clampi(int(u * 3.6 + core + (1.0 - strength) * 1.6 + 0.3 * h(i, j) + (0.0 if j == 0 else 0.35)), 0, 4)], (1.0 if not stack else 0.7) * (1.0 - 0.62 * u)))
		if h(i, 7) < 0.4:
			var fly := fposmod(t * 1.4 + h(i, 8), 1.0)
			out.append(VoxelShape.cube(g.pos[i] + UP * (tall + fly * 0.55) + lean * (1.0 + fly * 1.6), 0.055 * w * (1.0 - fly), FLAME[2], 1.3 * (1.0 - fly)))
	if head >= 0:
		_head(out, head, g.age - last)
	fire.set_cubes(out)
	fire.set_fade(fade)
	_lamp(head, sum / maxf(1.0, count), count)


## The running head: a knot of white heat with sparks thrown back over the way it came.
func _head(out: Array, i: int, t: float) -> void:
	var g := growth
	var p: Vector3 = g.pos[i]
	var from: int = g.parent[i]
	var back: Vector3 = (g.pos[from] - p).normalized() if from >= 0 else UP
	var knot := maxf(0.0, 1.0 - t / 0.35)
	for k in 9:
		var a: float = TAU * k / 9.0 + g.age * 14.0
		var r := 0.08 + 0.055 * float(k % 3)
		out.append(VoxelShape.cube(p + Vector3(cos(a) * r, 0.10 + 0.07 * float(k % 4), sin(a) * r), 0.10 * knot, FLAME[k % 3], 1.5))
	var j := i
	var hops := 0
	while j >= 0 and hops < 7:
		var age: float = g.age - g.lit_at[j]
		if g.lit_at[j] > 0.0 and age < 0.55:
			for k in 2:
				var v := (back * (1.0 + h(j, 50 + k)) + UP * (1.6 + 1.5 * h(j, 52 + k)) + Vector3(h(j, 54 + k) - 0.5, 0, h(j, 56 + k) - 0.5) * 2.4)
				out.append(VoxelShape.cube(g.pos[j] + v * age - UP * 4.9 * age * age + UP * 0.08, 0.05 * (1.0 - age * 1.7), FLAME[(j + k) % 3], 2.0))
		j = g.parent[j]
		hops += 1


func _lamp(head: int, centre: Vector3, count: int) -> void:
	var d := VfxDirector.current
	if not is_instance_valid(d):
		return
	if count == 0:
		d.lights.release(light)
		d.lights.release(light_b)
		light = -1
		light_b = -1
		return
	if light < 0 or not d.lights.alive(light):
		light = d.lights.request("travel", FLAME[2], 2.6, 4.2, centre, {"flicker_hz": 9.0, "flicker_amp": 0.22})
	if light_b < 0 or not d.lights.alive(light_b):
		light_b = d.lights.request("travel", FLAME[1], 1.8, 5.0, centre, {"flicker_hz": 6.0, "flicker_amp": 0.2})
	d.lights.move(light, growth.pos[head] + UP * 0.45)
	d.lights.move(light_b, centre + UP * 0.6)
	d.lights.set_energy(light_b, minf(3.2, 0.3 * count))
