extends "res://scripts/creatures/puzzles/puzzle.gd"
## The floating type. Kind: weight and direction. A stone letter has sunk into its plinth, and its empty frame hangs at head height
## to the right. Take the weight away, then push it from its far side: it goes the way the spell flies.
const HOME := Vector3(0.3, 1.02, -1.7)
const FRAME := Vector3(0.3, 2.35, 1.7)
const STONE := Color("c9c2b4")
const BLUESTONE := Color("31507c")
var lift_t := -1e6        # it was made light
var prop_id := 0          # a live pillar stands under it
var _prop_t := -1e6
var push_t := -1e6
var push_v := Vector3.ZERO
var grind_t := -1e6
var small_t := -1e6
var at := HOME            # where the letter is
var _high := 0.0
var _tile: Node3D
var _body: Area3D
var _hum: OmniLight3D


func _build() -> void:
	targets.assign([HOME, FRAME])
	overview = Vector3(0.3, 1.5, 0)
	_body = _area(0, HOME, Vector3(1.0, 1.4, 1.1))
	_area(1, FRAME, Vector3(0.6, 1.7, 0.7))


func light() -> bool:
	return d.clock - lift_t < num("float_s") or propped()


func propped() -> bool:
	return d.clock - _prop_t < 0.1


func clues() -> Array[String]:
	if not light():
		return [Loc.t("Look at the empty frame, and at how deep the letter has sunk."), Loc.t("Nothing this heavy slides. Take its weight away first.")]
	return [Loc.t("Push it, and watch which way it drifts."), Loc.t("It moves the way your spell flies. Choose where you stand.")]


func answer() -> Dictionary:
	if completed >= 0.0:
		return {}
	if not light():
		return {"school": "levitation", "form": "bolt", "at": at, "goal": Loc.t("Lift the stone letter with a Levitation Bolt.")}
	return {"school": "telekinesis", "form": "bolt", "at": at, "from": Vector3(0.3, 0, -4.9),
		"goal": Loc.t("Stand to the left of the letter and push it with a Telekinesis Bolt.")}


func _strike(slot: int, spec: SpellSpec, _p: Vector3, v0: Vector3) -> void:
	if slot == 1:
		miss()
		return
	if has(spec, ["levitation", "gravity"]):
		if light():
			lift_t = d.clock
		else:
			lift_t = d.clock
			sfx("hum", at)
			progress()
	elif has(spec, ["size"]):
		small_t = d.clock
		miss()
	elif has(spec, PUSH + BLOW + ["life", "animation"]):
		if not light():
			grind_t = d.clock
			sfx("scrape", at)
			miss()
			return
		var way := v0 if not v0.is_zero_approx() else at - d.player()
		way.y = 0.0
		way = way.normalized()
		if spec.polarity != RecognitionResult.Polarity.NORMAL:
			way = -way             # reversed, it pulls
		push_v = way
		push_t = d.clock
		sfx("whoosh", at)
		if not _meets(way):
			miss()
	else:
		miss()


## A push from here carries the letter past its hollow, close enough for the frame to take it.
func _meets(way: Vector3) -> bool:
	var gap := FRAME - HOME
	return way.z > 0.1 and absf(way.x / way.z * gap.z - gap.x) < num("catch_m") and d.clock - small_t > num("shrink_s")


func _field(live: Dictionary, _dt: float) -> void:
	var top := pillar(live)
	if top.is_finite() and Vector2(top.x - HOME.x, top.z - HOME.z).length() < live.spec.radius_m + 0.45 and top.y > 0.7:
		if not light():
			progress()
		_prop_t = d.clock


func _step(dt: float) -> void:
	_high = move_toward(_high, 1.0 if light() else 0.0, dt * (1.1 if light() else 0.45))
	var drift := _drift()
	at = HOME + Y * (FRAME.y - HOME.y) * smoothstep(0.0, 1.0, _high) + push_v * drift
	_body.position = at
	if drift > 0.0 and _meets(push_v) and at.z >= FRAME.z - 0.25 and _high > 0.9:
		finish()
		sfx("thud", FRAME)


## Out along the push, a pause, and home again.
func _drift() -> float:
	var t := d.clock - push_t
	return num("reach_m") * smoothstep(0.0, 1.3, t) * (1.0 - smoothstep(2.0, 4.2, t))


func _paint_room() -> void:
	# The cracked plinth, a step deep, with the letter sunk in it.
	pedestal(Vector3(HOME.x, 0.42, HOME.z), 1.25, BLUESTONE)
	var out := []
	for i in 22:
		var a := i * 2.4
		v(out, Vector3(HOME.x + cos(a) * 0.62, 0.52 + 0.05 * (i % 3), HOME.z + sin(a) * 0.62), 0.16, Color("55618f").darkened(0.12 * (i % 3)))
	for i in 9:
		v(out, Vector3(HOME.x - 0.68, 0.10 + 0.04 * i, HOME.z - 0.3 + 0.07 * i + 0.05 * (i % 2)), 0.06, DARK)
	# An inlaid line on the floor from the plinth to the frame.
	line(out, Vector3(0.3, 0.02, HOME.z + 0.8), Vector3(0.3, 0.02, FRAME.z - 0.5), 0.07, GOLD, 0.4)
	part(out)
	# The frame: open on the letter's side, its hollow in the letter's own shape.
	var f := []
	for x: float in [-0.52, 0.52]:
		line(f, Vector3(FRAME.x + x, 0.1, FRAME.z + 0.15), FRAME + Vector3(x, 0.85, 0.15), 0.15, BLUESTONE)
		line(f, FRAME + Vector3(x, -0.72, 0.0), FRAME + Vector3(x, 0.72, 0.0), 0.11, GOLD, 0.2)
		v(f, FRAME + Vector3(x, 0.98, 0.15), 0.22, GOLD, 0.4)
	for h: float in [-0.76, 0.76]:
		line(f, FRAME + Vector3(-0.5, h, 0.05), FRAME + Vector3(0.5, h, 0.05), 0.14, GOLD, 0.1)
	line(f, FRAME + Vector3(-0.5, -0.9, 0.15), FRAME + Vector3(0.5, -0.9, 0.15), 0.14, BLUESTONE)
	part(f)
	box(FRAME + Z * 0.26, Vector3(0.95, 1.4, 0.06), DARK)
	var hollow := []
	_letter(hollow, 0.10, Color("6ff0dc"), 0.55)
	part(hollow, FRAME + Z * 0.2)
	# Seen from where the player stands the frame is edge on, so the hollow is drawn on its near post as well.
	var badge := []
	_letter(badge, 0.055, Color("6ff0dc"), 0.7)
	var b := part(badge, FRAME + Vector3(-0.62, 0.0, 0.15))
	b.rotation.y = -PI / 2
	b.scale = Vector3.ONE * 0.62
	box(FRAME + Vector3(-0.59, 0.0, 0.15), Vector3(0.05, 0.95, 0.72), DARK)
	_tile = pivot(HOME)
	box(Vector3.ZERO, Vector3(0.92, 1.32, 0.30), STONE, _tile)
	box(X * -0.02, Vector3(0.98, 1.18, 0.24), STONE.darkened(0.18), _tile)
	for z: float in [0.2, -0.2]:
		var letter := []
		_letter(letter, 0.10, GOLD, 0.35)
		part(letter, Z * z, _tile)
	var side := []
	_letter(side, 0.055, GOLD, 0.35)
	var s := part(side, Vector3(-0.52, 0.0, 0.0), _tile)
	s.rotation.y = -PI / 2
	s.scale = Vector3.ONE * 0.45
	_hum = lamp(HOME, Color("c69aff"), 0.0, 2.6)


## An open A in the XY plane.
static func _letter(out: Array, size: float, ink: Color, glow: float) -> void:
	line(out, Vector3(-0.3, -0.42, 0), Vector3(0, 0.46, 0), size, ink, glow)
	line(out, Vector3(0.3, -0.42, 0), Vector3(0, 0.46, 0), size, ink, glow)
	line(out, Vector3(-0.17, -0.08, 0), Vector3(0.17, -0.08, 0), size, ink, glow)


func _show(out: Array, time: float) -> void:
	var done := completed >= 0.0
	var where := FRAME if done else at
	var left := num("float_s") - (time - lift_t)
	var bob := 0.05 * sin(time * 1.9) * _high if not done else 0.0
	_tile.position = _tile.position.lerp(where + Y * bob, 0.35)
	_tile.position += Vector3(0.02 * sin(time * 70.0), 0.0, 0.02 * cos(time * 61.0)) * maxf(0.0, 0.7 - (time - grind_t))
	_tile.rotation.x = (0.03 * sin(time * 1.3) if light() and not done else 0.0)
	var tiny := smoothstep(0.0, 0.25, time - small_t) * (1.0 - smoothstep(num("shrink_s") - 0.6, num("shrink_s"), time - small_t))
	_tile.scale = Vector3.ONE * (1.0 - 0.55 * tiny)
	puff(out, Vector3(HOME.x, 0.55, HOME.z), time - grind_t, 1.2, 26, Color("b9b1a3"), 0.6)
	puff(out, Vector3(HOME.x, 0.5, HOME.z), time - lift_t, 1.3, 26, Color("c69aff"), 1.0, 0.6)
	_hum.position = _tile.position + Y * -0.8
	_hum.light_energy = 1.4 * _high * (0.45 + 0.55 * clampf(left / 5.0, 0.0, 1.0)) if not done else 0.0
	if light() and not propped() and not done:
		for i in 14:        # motes hold it up, fewer and fewer as the lightness wears off
			if i > int(14.0 * clampf(left / num("float_s"), 0.0, 1.0)):
				break
			var a := i * 2.4 + time * 0.9
			var u := fposmod(i * 0.29 + time * 0.4, 1.0)
			v(out, Vector3(_tile.position.x + cos(a) * 0.5, lerpf(0.55, _tile.position.y - 0.7, u), _tile.position.z + sin(a) * 0.4), 0.08, Color("d9bfff"), 1.0)
	if time - push_t < 2.0 and not done:
		stream(out, _tile.position - push_v * 1.6, _tile.position - push_v * 0.6, 8, time * 1.5, 0.07, Color("c69aff"), 0.8)
	if done:
		var age := time - completed
		burst(out, FRAME, age, 1.1, 40, GOLD, 1.8, 0.9)
		for i in 5:         # the rest of its word lights along the wall of air above
			var u := clampf((age - 0.5 - i * 0.25) * 2.0, 0.0, 1.0)
			var word := []
			_letter(word, 0.05, Color("ffe386"), 1.2)
			for cell: Array in word:
				var p: Vector3 = cell[0]
				out.append(VoxelShape.cube(Vector3(0.3, 3.0 + 0.5 * u, -1.6 + 0.8 * i) + Vector3(0, p.y * 0.7, p.x * 0.7), 0.055 * u + 0.002, cell[2], cell[3], 0.0))
