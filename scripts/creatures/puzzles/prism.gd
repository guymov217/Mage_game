extends "res://scripts/creatures/puzzles/puzzle.gd"
## The weather jar. Kind: a route for light. A moonbeam falls on the left mirror and goes on to wherever that throws it. The jar is
## plated in front and open on its right. The mirrors turn on their pivots, a notch for every push, two for a heavy one.
const LEFT := Vector3(0, 1.55, -2.0)
const RIGHT := Vector3(0, 1.55, 2.0)
const JAR := Vector3(1.0, 1.55, 0)
const WINDOW := Vector3(1.0, 1.55, 0.62)
const MOON := Vector3(1.6, 5.2, -3.4)
const FROM_LEFT := [Vector3(-0.8, 0.05, -3.7), RIGHT, Vector3(-1.5, 0.05, -0.9), Vector3(2.2, 4.8, -1.0)]
const FROM_RIGHT := [Vector3(-1.4, 0.05, 1.0), Vector3(1.6, 4.8, 3.0), WINDOW, Vector3(3.6, 2.2, 3.6)]
const L_OPEN := 1
const R_OPEN := 2
const MOONLIGHT := Color("cfe4ff")
var notch: Array[int] = [0, 0]
var turn_t: Array[float] = [-1e6, -1e6]
var stir_t := -1e6         # something else woke the cloud for a moment
var _heads: Array[Node3D] = []
var _glow: OmniLight3D


func _build() -> void:
	targets.assign([LEFT, RIGHT, JAR, WINDOW])
	overview = Vector3(0.5, 1.45, 0)
	for i in 2:
		_area(i, targets[i], Vector3(0.8, 1.5, 1.2))
	_area(2, JAR + X * -0.05, Vector3(0.9, 1.5, 0.95))
	_area(3, WINDOW, Vector3(0.8, 0.9, 0.28))


func clues() -> Array[String]:
	return [Loc.t("Follow the moonlight to the place where it lands."), Loc.t("The mirrors turn when something pushes them. The jar is open on one side.")]


func answer() -> Dictionary:
	if completed >= 0.0:
		return {}
	if notch[0] != L_OPEN:
		return {"school": "telekinesis", "form": "bolt", "at": LEFT, "goal": Loc.t("Turn the left mirror with a Telekinesis Bolt.")}
	return {"school": "telekinesis", "form": "bolt", "at": RIGHT, "goal": Loc.t("Turn the right mirror with a Telekinesis Bolt.")}


func _strike(slot: int, spec: SpellSpec, _p: Vector3, _v: Vector3) -> void:
	var light := has(spec, ["light"])
	if slot == 3 and light:
		finish()
	elif slot >= 2:
		stir_t = d.clock
		miss()
	elif light and slot == 1 and notch[1] == R_OPEN:
		finish()                 # the player's own light takes the same road
	elif light and slot == 0 and notch[0] == L_OPEN and notch[1] == R_OPEN:
		finish()
	elif has(spec, PUSH + BLOW):
		var before := _right()
		notch[slot] = (notch[slot] + (2 if has(spec, HEAVY) else 1)) % 4
		turn_t[slot] = d.clock
		sfx("scrape", targets[slot])
		if notch[0] == L_OPEN and notch[1] == R_OPEN:
			finish()
		elif _right() > before:
			progress()
		else:
			miss()
	else:
		miss()
	if completed >= 0.0:
		sfx("thunder", JAR, 0.7)


func _right() -> int:
	return int(notch[0] == L_OPEN) + int(notch[1] == R_OPEN)


func _paint_room() -> void:
	for i in 2:
		var at := targets[i]
		var out := []
		stand(out, at, 0.5, 0.55)
		line(out, Vector3(at.x, 0.5, at.z), Vector3(at.x, 0.88, at.z), 0.16, GOLD)
		rim(out, Vector3(at.x, 0.72, at.z), 0.34, 0.09, BRASS)
		for k in 4:       # the four notches of the pivot, and the arc the foot has worn in the floor
			var ray := X.rotated(Y, k * TAU / 4 + 0.4)
			v(out, Vector3(at.x, 0.76, at.z) + ray * 0.42, 0.12, Color("ffe386"), 0.4)
		rim(out, Vector3(at.x, 0.03, at.z), 0.95, 0.06, Color("e9dcc0"), 0.1)
		part(out)
		var head := pivot(at)
		var glass := []
		disc(glass, Vector3.ZERO, 0.50, 0.105, Color("b9d8f2"), 0.12, Z)
		rim(glass, Vector3.ZERO, 0.60, 0.12, GOLD, 0.1, Z)
		rim(glass, Z * -0.09, 0.55, 0.10, BRASS, 0.0, Z)
		line(glass, Vector3(-0.32, 0.18, 0.06), Vector3(-0.12, 0.36, 0.06), 0.05, Color.WHITE, 0.6)
		part(glass, Vector3.ZERO, head)
		_heads.append(head)
	# The jar: brass plates on the player's side and on the left, an open window with a gold lip on the right.
	var jar := []
	stand(jar, JAR, 0.6, 0.84)
	for i in 4:
		rim(jar, JAR + Y * (0.62 + 0.1 * i), 0.42 - 0.09 * i, 0.11, GOLD)
	disc(jar, JAR + Y * 1.02, 0.14, 0.12, Color("ffe386"), 0.3)
	rim(jar, JAR + Y * -0.62, 0.48, 0.12, GOLD)
	for h in 10:
		for i in 26:
			var a := TAU * i / 26.0
			var p := Vector3(cos(a), 0, sin(a)) * 0.48
			if p.z > 0.30 and absf(p.x) < 0.38:
				continue              # the window
			if p.x < 0.1 or p.z < 0.1:
				v(jar, JAR + p + Y * (-0.52 + 0.115 * h), 0.125, BRASS if (i + h) % 5 else GOLD)
	for s: float in [-0.36, 0.36]:
		line(jar, WINDOW + Vector3(s, -0.52, -0.16), WINDOW + Vector3(s, 0.52, -0.16), 0.10, Color("ffe386"), 0.7)
	for h: float in [-0.54, 0.54]:
		line(jar, WINDOW + Vector3(-0.36, h, -0.16), WINDOW + Vector3(0.36, h, -0.16), 0.10, Color("ffe386"), 0.7)
	part(jar)
	_glow = lamp(JAR + Vector3(-0.2, 0.3, 0.9), MOONLIGHT, 0.3, 3.0)
	for i in 2:
		_heads[i].quaternion = _facing(i)


## The mirror stands halfway between where its light comes from and where it goes.
func _facing(i: int) -> Quaternion:
	var source := MOON if i == 0 else LEFT
	var out: Vector3 = (FROM_LEFT if i == 0 else FROM_RIGHT)[notch[i]]
	var normal := (targets[i].direction_to(source) + targets[i].direction_to(out)).normalized()
	return Basis.looking_at(-normal, Y).get_rotation_quaternion()


func _show(out: Array, time: float) -> void:
	var done := completed >= 0.0
	for i in 2:
		_heads[i].quaternion = _heads[i].quaternion.slerp(_facing(i), 0.16)
		_heads[i].position = targets[i] + X * 0.05 * sin(time * 40.0) * maxf(0.0, 0.4 - since(i))
	_ray(out, MOON, LEFT, time)
	if time - turn_t[0] > 0.45:
		var land: Vector3 = FROM_LEFT[notch[0]]
		_ray(out, LEFT, land, time)
		if notch[0] == L_OPEN:
			if time - turn_t[1] > 0.45:
				_ray(out, RIGHT, FROM_RIGHT[notch[1]], time)
				if notch[1] != R_OPEN:
					_pool_of_light(out, FROM_RIGHT[notch[1]], time)
		else:
			_pool_of_light(out, land, time)
	# The storm: a grey cloud, asleep. It turns over when the jar is knocked, and wakes for good in the light.
	var wake := smoothstep(0.0, 1.0, time - completed) if done else 0.55 * maxf(0.0, 1.0 - (time - stir_t))
	var rise := smoothstep(1.2, 3.2, time - completed) if done else 0.0
	for i in 34:
		var a := i * 2.4 + time * (0.15 + 2.6 * wake)
		var r := (0.10 + 0.24 * fposmod(i * 0.618, 1.0)) * (1.0 + 2.2 * rise)
		var p := JAR + Vector3(cos(a) * r, 0.05 + 0.06 * sin(time * 1.3 + i) + rise * 1.6 + 0.1 * (i % 3), sin(a) * r)
		v(out, p, 0.17, Color("5c6488").lerp(Color("cfe0ff"), wake * 0.7), 0.1 + 0.5 * wake)
	if wake > 0.3:
		zap(out, JAR + Y * (0.2 + rise * 1.5), JAR + Vector3(0.2 * sin(time * 9), -0.5 + rise, 0.25), time, SPARK, 0.05)
	if done:
		stream(out, JAR + Y * (0.2 + rise * 1.6), JAR + Y * -0.4, 26, time * 1.3, 0.05, WATER, 0.6)
		for i in 20:
			var a := i * 2.4
			var u := fposmod(i * 0.31 + time * 1.1, 1.0)
			v(out, JAR + Vector3(cos(a) * 0.9 * rise, 1.7 * rise * (1.0 - u), sin(a) * 0.9 * rise), 0.05, Color("9fe0ff"), 0.7)
	_glow.light_energy = 0.3 + 2.6 * wake


func _ray(out: Array, a: Vector3, b: Vector3, time: float) -> void:
	line(out, a, b, 0.075, MOONLIGHT, 1.05)
	stream(out, a, b, maxi(3, int(a.distance_to(b) * 2.0)), time * 0.35, 0.11, Color.WHITE, 1.2)


func _pool_of_light(out: Array, at: Vector3, time: float) -> void:
	for i in 14:
		var a := i * 2.4
		v(out, at + Vector3(cos(a), 0.0, sin(a)) * 0.35 * sqrt(i / 14.0), 0.13 + 0.02 * sin(time * 4 + i), MOONLIGHT, 1.0)
