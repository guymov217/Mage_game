extends RefCounted
## A folded page gets away from the Air class. All geometry goes into the
## original study group's one culled batch. The shared lesson clock is the
## only time source, so a pupil and their misplaced hat ornament stay in sync.
const TERRACE := 11
const GATE := 15
const UP := Vector3.UP
const PAPER := Color("fff3cb")
const MINT := Color("78ffdb")
const WATER := Color("49bacc")
const GOLD := Color("ffd269")
const GOLD_EDGE := Color("b16626")
const INK := Color("20243c")
const SEAL := Color("dd4755")
const BOX := Vector3(0, 1.28, 0)
const SKY := Vector3(0, 2.38, 0)


static func hosts(i: int) -> bool:
	return i == TERRACE or i == GATE


## The teacher goes first. The partner tries the same stunt after the handoff.
## Map the two different slot lengths onto one eight-beat arrangement.
static func beat(clock: float, handoff: float, bell: float) -> float:
	if clock < handoff:
		return 8.0 * clock / handoff
	return 8.0 * clampf((clock - handoff) / (bell - handoff), 0.0, 1.0)


static func _window(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, t) * (1.0 - smoothstep(c, d, t))


## Left takes cover at touchdown, right sheepishly reaches to retrieve it.
## Once both pupils can cast, they conduct their paper birds in turn.
static func reaction(t: float, mistake: bool, right: bool) -> float:
	if mistake:
		if right:
			return _window(t, 0.68, 1.00, 1.33, 1.6) + _window(t, 3.3, 4.15, 4.8, 5.3)
		return _window(t, 2.28, 2.58, 2.95, 3.44) + 0.48 * _window(t, 4.71, 4.95, 5.12, 5.37)
	return _window(t, 3.35, 3.83, 4.4, 5.2) if right else _window(t, 0.59, 0.93, 1.57, 2.44)


static func flight(t: float, hat: Vector3, mistake: bool) -> Vector3:
	# Out of the box, one full flourish, back between the covers.
	var raised := _window(t, 0.92, 1.82, 6.29, 7.29)
	var centre := (BOX + UP * 0.24).lerp(SKY, raised)
	if mistake:
		var landing := smoothstep(1.72, 2.65, t)
		var away := smoothstep(4.81, 6.18, t)
		var perch := landing * (1.0 - away)
		var hop := 0.56 * sin(PI * landing) + 0.43 * sin(PI * away)
		if t > 2.65 and t < 2.98:
			hop += 0.105 * sin(PI * (t - 2.65) / 0.33)
		return centre.lerp(hat, perch) + UP * hop
	var u := smoothstep(1.55, 6.41, t)
	return centre + Vector3(-0.71 * sin(TAU * u), 0.32 * sin(2.0 * TAU * u), 0.41 * sin(PI * u))


static func paint(life, i: int, t: float, mistake: bool, trained: bool, detail: bool, still: bool) -> void:
	var face := -1.0 if i == GATE else 1.0
	var student: Node3D = life._people[life._desk_start + i * 2][0]
	# Use the actual scaled hat. Even while greeting, the page follows its tip.
	var hat: Vector3 = student.transform * Vector3(0.24, 2.32, 0.0) - life._class_feet[i]
	var open := _window(t, 0.66, 1.17, 7.02, 7.67)
	var fold := _window(t, 0.99, 1.74, 6.34, 7.18)
	_box_lesson(life, t, open, detail)
	var at := flight(t, hat, mistake)
	if open > 0.01 and fold < 0.99:
		# Page lifts flat, folds along the spine and becomes the wings.
		for side: float in [-1.0, 1.0]:
			var panel := Basis(Vector3.BACK, side * fold * 1.27)
			life._box(at + panel.x * side * 0.102, Vector3(0.205, 0.025, 0.36), PAPER, 0.98, panel)
	if fold <= 0.01:
		return
	var sitting := _window(t, 2.5, 2.9, 4.76, 5.09) if mistake else 0.0
	var face_in := 0.76 if mistake else -0.73 * cos(TAU * smoothstep(1.55, 6.41, t))
	var bank := 0.29 * sin(2.87 * t) * (1.0 - sitting)
	if mistake:
		bank -= TAU * smoothstep(1.58, 2.49, t)
	var pose := Basis(UP, atan2(face_in, face)) * Basis(Vector3.BACK, bank)
	var flap := lerpf(0.24 + 0.73 * sin(10.2 * t), 0.17, sitting)
	_bird(life, at, pose, flap, fold, MINT if not trained else GOLD, detail)
	if mistake and detail:
		# Three little stars over a very surprised pupil.
		var jump := _window(t, 2.64, 2.91, 3.62, 4.09)
		if jump > 0.02:
			for j in 3:
				var offset := Vector3((j - 1) * 0.196, 0.52 + (j % 2) * 0.1, 0.0)
				var spin := Basis(Vector3.BACK, PI / 4.0 + t * 2.4)
				life._box(at + offset * jump, Vector3(0.093, 0.14, 0.083) * jump, GOLD, 2.4, spin)
	elif detail and (trained or life._story_stage > 0):
		# The library escort recognises the freed page. With the Air seal
		# the class also folds its own second bird before the library is clear.
		var partner := SKY * 2.0 - at + UP * 0.38
		var pair := _window(t, 1.64, 2.26, 5.78, 6.22)
		if pair > 0.02:
			var mirror := Basis(UP, atan2(-face_in, face)) * Basis(Vector3.BACK, -bank)
			_bird(life, at.lerp(partner, pair), mirror, -0.54 * flap, pair * 0.64, WATER, false)
	if detail and not still and sitting < 0.01:
		# Torn flecks follow the actual path, never a complete orbit or ring.
		for j in 8:
			var p := flight(t - 0.051 * (j + 1), hat, mistake)
			var drift := Vector3(0.063 * sin(j * 4.0), -j * 0.034, 0.04 * face)
			life._box(p + drift, Vector3(0.044, 0.08, 0.032) * (1.0 - 0.083 * j) * fold, MINT if j % 2 else GOLD, 1.55, pose)


static func _box_lesson(life, t: float, open: float, detail: bool) -> void:
	var twist := 0.49 + 0.07 * sin(23.0 * t) * _window(t, 0.09, 0.31, 0.7, 0.96)
	var yaw := Basis(UP, twist)
	life._box(BOX, Vector3(0.49, 0.069, 0.49), WATER, 0.54, yaw)
	for j in 4:
		var hinge := yaw * Basis(UP, j * PI * 0.5)
		var flap := hinge * Basis(Vector3.RIGHT, 1.42 * open)
		var centre := BOX + hinge.z * 0.219 + flap.y * 0.191
		life._box(centre, Vector3(0.46, 0.38, 0.046), PAPER, 0.62, flap)
		life._box(centre + flap.z * 0.028, Vector3(0.134, 0.134, 0.029), SEAL, 0.47, flap * Basis(Vector3.BACK, PI * 0.25))
		if detail:
			life._box(centre + flap.y * 0.165, Vector3(0.46, 0.046, 0.063), GOLD_EDGE, 0.51, flap)
	# A mint-painted lid hinges away instead of intersecting the emerging page.
	var lid := yaw * Basis(Vector3.RIGHT, -open * 2.95)
	var top := BOX + yaw.z * -0.23 + UP * 0.40 + lid.z * 0.23
	life._box(top, Vector3(0.50, 0.066, 0.50), WATER, 0.65, lid)
	life._box(top + lid.y * 0.037, Vector3(0.15, 0.036, 0.49), GOLD, 0.82, lid)
	var air := _window(t, 0.64, 0.95, 1.18, 1.58)
	if air > 0.01:
		# Short paired gusts travel out from the box, as in the Burst exercise.
		var travel := smoothstep(0.64, 1.58, t)
		for j in (12 if detail else 6):
			var outward := Basis(UP, 2.4 * j)
			var pos := BOX + UP * (0.38 + travel * (0.3 + 0.17 * (j % 3))) + outward.x * (0.24 + 0.48 * travel)
			life._box(pos, Vector3(0.204, 0.04, 0.054) * air, MINT, 1.8, outward * Basis(Vector3.BACK, 0.37))


static func _bird(life, at: Vector3, pose: Basis, flap: float, size: float, trim: Color, detail: bool) -> void:
	var frame := Transform3D(pose.scaled_local(Vector3.ONE * size), at)
	life._box(at, Vector3(0.182, 0.152, 0.414) * size, PAPER, 0.82, pose)
	life._box(frame * Vector3(0, 0.013, -0.246), Vector3(0.155, 0.046, 0.235) * size, trim, 0.84, pose * Basis(Vector3.RIGHT, 0.24))
	life._box(frame * Vector3(0, 0.118, 0.146), Vector3(0.132, 0.296, 0.134) * size, PAPER, 0.72, pose * Basis(Vector3.RIGHT, 0.25))
	life._box(frame * Vector3(0, 0.274, 0.197), Vector3(0.218, 0.184, 0.18) * size, PAPER, 0.86, pose)
	life._box(frame * Vector3(0, 0.24, 0.346), Vector3(0.151, 0.072, 0.163) * size, GOLD, 0.98, pose * Basis(Vector3.RIGHT, 0.14))
	for s: float in [-1.0, 1.0]:
		life._box(frame * Vector3(s * 0.094, 0.287, 0.25), Vector3.ONE * (0.052 * size), INK, 0.08, pose)
		var wing := pose * Basis(Vector3.BACK, s * flap)
		var root := frame * Vector3(s * 0.073, 0.037, 0.0)
		for j in 4:
			var point := root + (wing.x * s * (0.056 + 0.109 * j) - wing.z * j * 0.04) * size
			life._box(point, Vector3(0.119, 0.047, 0.32 - 0.061 * j) * size, trim if j == 3 else PAPER, 0.94, wing)
			if detail:
				life._box(point + wing.y * size * 0.025, Vector3(0.098, 0.014, 0.066) * size, trim, 0.96, wing)
