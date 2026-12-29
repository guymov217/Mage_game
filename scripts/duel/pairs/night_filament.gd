extends RefCounted
## The underside of a manta, a folded pink ear, a broken fork. Each wisp
## gets one pale bead. The air bends round it only at close range.
const UP := Vector3.UP
const INK := [Color("171126"), Color("281f39"), Color("423256"), Color("624e76")]
const LINE := preload("res://scripts/duel/pairs/wing_etch.gd")


static func color(which: String) -> Color:
	return Color("c7a1ff") if which == "levitation" else (Color("ff89b7") if which == "psychic" else Color("e3eeff"))


static func powder(which: String) -> Dictionary:
	return {"kind":"plaster", "colors":INK, "cold":[INK[0],color(which)], "emit":0.0,
		"size":0.055, "fill":0.11, "climb_s":0.14, "burn_s":0.19, "linger_s":0.54, "top":0.91, "run_m":0.24}


static func wisp(t: float, speed: float, look: Dictionary, which: String, quiet: bool) -> Array:
	var out := []
	var dotc := color(which)
	var phase := 0.0 if quiet else 5.7 * t
	for j in 16:
		var u := j / 15.0
		var p := Vector3(0, 0.055 * sin(phase - u * 7.0), u * minf(1.14, 0.22 + t * speed) - 0.17)
		var width := 0.149 - 0.095 * u
		out.append(VoxelShape.cube(p, width, dotc if j == 0 else INK[0], 0.0))
		for s: float in [-1.0, 1.0]:
			var offset := Vector3(s * 0.26 * sin(PI * u), 0.09 * cos(u * PI + phase), u * 0.17)
			if which == "psychic":
				var a := TAU * u
				offset = Vector3(0.105 * (cos(a) + s), 0.155 * sin(a), 0.0)
			elif which == "lightning":
				offset = Vector3(s * (0.04 + 0.174 * absf(sin(8.0 * u))), 0.047 * (j % 3) * s, 0.0)
			var ink: Color = dotc if (look.bright and j % 2 == 0) or j == 6 else INK[2]
			out.append(VoxelShape.cube(p + offset, width * 0.83, ink, 0.0))
			if look.haze and j % 3 == 0:
				out.append(VoxelShape.cube(p + offset * 1.53, width * 0.41, INK[3], 0.0))
	return out


static func draft(out: Array, c: Node, quiet: bool) -> void:
	var mark := color(c.spec.payload)
	var phase := 0.0 if quiet else float(c.age) * 4.1
	if not c.ray.is_empty():
		var a: Vector3 = c.ray.from
		var b: Vector3 = c.ray.to
		var side := (b-a).cross(UP).normalized()
		var n := clampi(ceili(a.distance_to(b) / 0.104), 4, 148)
		for j: int in n:
			var u := float(j) / n
			var p := a.lerp(b,u)
			var off := sin(phase + u * 26.0)
			# The lifted and whispering wisps orbit the true contact line.
			# Keep the filament steady while the envelope curls around it.
			if c.spec.payload in ["levitation", "psychic"]:
				var core := mark.lerp(Color.WHITE, 0.22)
				out.append(VoxelShape.cube(p, 0.115, core, 1.08))
			if c.spec.payload == "levitation":
				p.y += 0.28 * sin(PI * u)
			elif c.spec.payload == "lightning":
				p += side * (0.061 * ((j % 6) - 3))
			else:
				p += side * (0.12 * off)
			out.append(VoxelShape.cube(p, 0.131, INK[0], 0.0))
			out.append(VoxelShape.cube(p + UP * 0.074 + side * (off * 0.082), 0.069, mark if j % 5 == 1 else INK[2], 0.0))
	if c.trap.is_empty():
		return
	var at: Vector3 = c.trap.at + UP * 0.05
	var spread := float(c.trap.r)
	var glow := 0.47 if c.age >= c.trap.arm else 0.12
	for k in 3:
		var axis := Vector3.RIGHT.rotated(UP, TAU * k / 3.0)
		for i in 12:
			var u := i / 11.0
			var p := at + axis.rotated(UP, u * 1.28) * spread * (0.19 + u * 0.81)
			out.append(VoxelShape.cube(p, 0.172 - u * 0.119, INK[1], 0.0))
			out.append(VoxelShape.cube(p + UP * 0.081, 0.053, mark, glow))
