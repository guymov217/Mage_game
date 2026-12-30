extends RefCounted
## A hand-plane shaving with a pale cut edge and dark bark underneath.
## The rails and three crooked fletchings remain in reduced motion.
const HONEY := Color("ffb845")
const SHADOW := Color("8a3b18")
const CREAM := Color("fff1a8")
const MINT := Color("6affda")
const UP := Vector3.UP


static func draw(out: Array, lane: Dictionary, ready: float, spent: float, reduced: bool, half: float, face_gap: float) -> void:
	var line: Vector3 = lane.line
	var axis := line.normalized()
	var side: Vector3 = lane.side
	var at: Vector3 = lane.at
	var origin := at.slide(UP) + axis * face_gap
	var fade := 1.0 - spent * spent
	# The uncoiled length and both sidelines match the host's actual
	# strip. Arrow tips advertise the sideways hop even without colour.
	for i in 13:
		var k := i / 12.0
		var spot := origin + line * k + UP * 0.054
		for hand: int in [-1, 1]:
			var hot := k <= ready
			var tint := CREAM if hot else HONEY
			out.append(VoxelShape.cube(spot + side * hand * half, 0.078 * fade, tint, 1.22 if hot else 0.45))
	var stride := minf(0.117, line.length() * 0.055)
	for i in 3:
		var tip := origin + line * (0.25 + i * 0.30) + UP * 0.07 + side * 0.26
		for j in range(-2, 3):
			var p := tip + axis * (j * stride) - side * (0.11 * absi(j))
			out.append(VoxelShape.cube(p, 0.126 * fade, MINT, 1.17))
		for j in 2:
			out.append(VoxelShape.cube(tip - side * (0.32 + j * 0.12), 0.13 * fade, CREAM, 1.08))
	# The strip peels from the actual scar, not a prop's pivot.
	var turn := 0.0 if reduced else spent
	var feed := (0.25 + ready * 0.11) if not reduced else 0.36
	var hub := origin + axis * minf(0.48, line.length() * 0.34) + UP * (feed + 0.11)
	hub += axis * turn * minf(1.8, line.length() * 0.6)
	for i in 10:
		var u := i / 10.0
		var p := at.lerp(hub + UP * feed, u) + UP * (0.16 * sin(PI * u))
		out.append(VoxelShape.cube(p, 0.148 * fade, HONEY, 0.49))
		out.append(VoxelShape.cube(p + side * 0.105, 0.075 * fade, CREAM, 1.16))
	for i in 25:
		var u := i / 24.0
		var spin := u * (1.32 - turn * 0.38) * TAU
		var r := feed * (1.0 - 0.72 * u)
		var p := hub + (UP * cos(spin) + axis * sin(spin)) * r
		p += side * (0.115 * u + turn * u * 0.65)
		out.append(VoxelShape.cube(p, 0.14 * fade, SHADOW if i % 3 == 0 else HONEY, 0.39))
		out.append(VoxelShape.cube(p + side * 0.087, 0.076 * fade, CREAM, 1.1))
	if spent > 0.0 and not reduced:
		for i in 9:
			var h := sin(PI * spent) * (0.25 + (i % 3) * 0.16)
			var chip := origin + line * ((1.0 + i) / 10.0) + side * (0.17 + spent * 0.5) + UP * h
			out.append(VoxelShape.cube(chip, 0.105 * fade, CREAM if i % 2 == 0 else HONEY, 1.28))
