extends Node3D
## What leaves the wand with a unique pair: a fistful of its OWN matter, torn off in chunks and thrown along the aim.
## No ring, no disc, no wash of colour. UniquePairs takes the common flash away from a cast it owns and puts this there.
## look: {"chunks": [colours of the dull matter], "sparks": [colours of what glows], "shape": leaf | shard | scale | block,
## "light": Color, "n": how many}
const UP := Vector3.UP
const LIFE := 0.62
var age := 0.0
var bits: Array = []
var vox: VoxelShape
var light := -1
var tint := Color.WHITE


static func spawn(home: Node, at: Vector3, aim: Vector3, size: int, look: Dictionary, seed_: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var r = new()
	home.add_child(r)
	r.top_level = true
	r.global_transform = Transform3D(Basis.IDENTITY, at)
	r._fill(aim.normalized(), size, look, seed_)


static func h(i: int, k: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + float(k) * 78.233) * 43758.5453, 1.0)


func _fill(aim: Vector3, size: int, look: Dictionary, seed_: int) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	vox = VoxelShape.new()
	vox.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(vox)
	tint = look.get("light", Color.WHITE)
	var side := aim.cross(UP).normalized() if absf(aim.y) < 0.95 else Vector3.RIGHT
	var lift := side.cross(aim)
	var chunks: Array = look.chunks
	var sparks: Array = look.get("sparks", [])
	var n := int(look.get("n", 26)) + size * 6
	for i in n:
		var a := i * 2.39996 + seed_
		var wide := 0.25 + 0.75 * h(i, seed_ % 13)
		var hot: bool = not sparks.is_empty() and i % 3 == 0
		var fast := lerpf(2.6, 7.5, h(i, 5)) * (1.25 if hot else 1.0)
		bits.append({"v": (aim + (side * cos(a) + lift * sin(a)) * wide * 0.75).normalized() * fast, "s": lerpf(0.05, 0.12, h(i, 7)) * (0.7 if hot else 1.0) * (1.0 + 0.15 * size),
			"c": (sparks if hot else chunks)[i % (sparks if hot else chunks).size()], "hot": hot, "i": i, "shape": "block" if hot else String(look.get("shape", "block"))})


func _process(dt: float) -> void:
	age += dt
	if age >= LIFE:
		queue_free()
		return
	var out := []
	for b: Dictionary in bits:
		var drag := (1.0 - exp(-3.4 * age)) / 3.4
		var p: Vector3 = (b.v as Vector3) * drag + UP * (-3.2 * age * age if not b.hot else 0.5 * age * age)
		var k := 1.0 - pow(age / LIFE, 2.5)
		var s: float = float(b.s) * k
		var way: Vector3 = ((b.v as Vector3) * exp(-3.4 * age) + UP * -6.4 * age).normalized()
		var glow := 1.5 * k if b.hot else 0.1
		var turn: float = age * (9.0 + 8.0 * h(b.i, 9)) + b.i
		var off := way.cross(Vector3(sin(turn), cos(turn), 0.3)).normalized()
		match b.shape:
			"leaf":
				for j in 3:
					out.append(VoxelShape.cube(p + off * s * (j - 1) * 0.8, s * (1.0 - 0.3 * absi(j - 1)), b.c, glow))
			"shard":
				for j in 4:
					out.append(VoxelShape.cube(p - way * s * 0.62 * j, s * (0.95 - 0.2 * j), b.c, 0.3, 1.0, 0.8))
			"scale":
				out.append(VoxelShape.cube(p, s, b.c, glow, 1.0, 0.9))
				out.append(VoxelShape.cube(p + off * s * 0.7, s * 0.85, (b.c as Color).darkened(0.25), glow, 1.0, 0.9))
			_:
				out.append(VoxelShape.cube(p, s, b.c, glow))
	vox.set_cubes(out)
	var d := VfxDirector.current
	if is_instance_valid(d) and tint != Color.BLACK:
		if light < 0:
			light = d.lights.request("travel", tint, 1.6, 2.6, global_position)
		d.lights.set_energy(light, 1.6 * maxf(0.0, 1.0 - age / 0.3))


func _exit_tree() -> void:
	if is_instance_valid(VfxDirector.current):
		VfxDirector.current.lights.release(light)
