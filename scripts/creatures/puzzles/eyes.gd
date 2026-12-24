extends "res://scripts/creatures/puzzles/puzzle.gd"
## The dreaming eye. Kind: leading an animal. A moth keeps to the brightest lamp. When that lamp gutters it leaves for the next
## brightest, and comes back. Whoever makes the bowl under the eye the brightest light in the room brings the moth to it.
const EYE := Vector3(1.5, 2.55, 0)
const BOWL := Vector3(0.2, 1.12, 0)
const LAMPS := [Vector3(0.4, 1.75, -2.3), Vector3(1.3, 1.95, 2.0), Vector3(-0.4, 1.55, 2.5)]
const VIOLET := Color("7354a7")
var bright: Array[float] = []
var bowl := 0.0
var white := false          # the bowl burns with plain light, not fire
var moth := Vector3.ZERO
var goal := 0               # the lamp it goes to: 0..2, 3 the bowl, -1 none
var _rest := 0.0
var _scare_t := -1e6
var _wince_t := -1e6
var _out_t: Array[float] = [-1e6, -1e6, -1e6, -1e6]
var _wing: Array[Node3D] = []
var _guide: Node3D
var _body: Area3D
var _lids: Array[Node3D] = []
var _iris: Node3D
var _lights: Array[OmniLight3D] = []


func _build() -> void:
	targets.assign(LAMPS)
	targets.append(BOWL)
	targets.append(EYE)
	targets.append(LAMPS[0])
	overview = Vector3(0.5, 1.75, 0.1)
	for i in 3:
		bright.append(float(row("lamps")[i]))
		_area(i, LAMPS[i], Vector3(0.8, 1.0, 0.8))
	_area(3, BOWL, Vector3(1.0, 0.9, 1.0))
	_area(4, EYE, Vector3(0.8, 1.5, 2.0))
	moth = LAMPS[0] + Y * 0.6
	_body = _area(5, moth, Vector3(0.45, 0.45, 0.5))


## The brightest of the lamps still burning gutters on its own beat. It is the clue: the moth shows the rule each time.
func guttering() -> int:
	if fposmod(d.clock + 1.5, num("gutter_every_s")) > num("gutter_s"):
		return -1
	var best := -1
	for i in 3:
		if bright[i] > 0.0 and (best < 0 or bright[i] > bright[best]):
			best = i
	return best


func shine(i: int) -> float:
	if i == 3:
		return bowl
	return bright[i] * (0.12 if guttering() == i else 1.0)


func clues() -> Array[String]:
	return [Loc.t("Watch the moth when its lamp gutters."), Loc.t("It goes wherever the light is strongest.")]


func answer() -> Dictionary:
	if completed >= 0.0 or bowl >= num("bowl_light"):
		return {}
	return {"school": "light", "form": "bolt", "at": BOWL, "goal": Loc.t("Light the bowl under the eye with a Light Bolt.")}


func _strike(slot: int, spec: SpellSpec, _p: Vector3, _v: Vector3) -> void:
	var heat := has(spec, HOT) and not has(spec, WET + COLD)
	var quench := has(spec, WET + COLD + WIND + HEAVY + ["shadow"])
	if slot == 5:
		_scare_t = d.clock
		miss()
	elif slot == 4:
		_wince_t = d.clock
		miss()
	elif slot == 3:
		if heat:
			white = has(spec, ["light"])
			bowl = minf(num("bowl_light"), num("bowl_light") if white else bowl + num("bowl_step"))
			sfx("whoosh", BOWL)
			progress()
		else:
			if quench and bowl > 0.0:
				bowl = 0.0
				_out_t[3] = d.clock
			miss()
	elif heat:
		if bright[slot] <= 0.0:
			sfx("whoosh", LAMPS[slot])
		bright[slot] = float(row("lamps")[slot])
		miss()
	elif quench and bright[slot] > 0.0:
		bright[slot] = 0.0
		_out_t[slot] = d.clock
		progress()
	else:
		miss()


func _step(dt: float) -> void:
	goal = -1
	for i in 4:
		if shine(i) > 0.05 and (goal < 0 or shine(i) > shine(goal)):
			goal = i
	var to := EYE + Vector3(-1.4, 0.5, 0) + Vector3(0, 0.3 * sin(d.clock * 2.0), 1.3 * sin(d.clock * 1.1))      # in the dark it circles
	if d.clock - _scare_t < num("scare_s"):
		to = moth + Vector3(0, 0.6 * sin(d.clock * 13.0), 0.8 * cos(d.clock * 11.0)) + Y * 0.2
	elif goal >= 0:
		to = targets[goal] + Vector3(-0.15, 0.55, 0) + Vector3(0.12 * sin(d.clock * 3.1), 0.08 * sin(d.clock * 4.3), 0.16 * cos(d.clock * 2.7))
	moth = moth.move_toward(to, num("moth_mps") * dt)
	moth.y = clampf(moth.y, 0.8, 3.6)
	_body.position = moth
	_rest = _rest + dt if goal == 3 and moth.distance_to(BOWL) < 0.95 else 0.0
	if _rest >= num("settle_s"):
		finish()
		sfx("bell", EYE)


func _paint_room() -> void:
	var out := []
	for i in 3:
		var at: Vector3 = LAMPS[i]
		stand(out, at, 0.34, at.y - 0.42, Color("49325e"))
		rim(out, at + Y * -0.30, 0.26, 0.10, GOLD, 0.2)
		rim(out, at + Y * -0.36, 0.18, 0.10, BRASS)
		for k in 4:
			var ray := X.rotated(Y, k * PI / 2 + 0.6) * 0.27
			line(out, at + ray + Y * -0.28, at + ray * 0.7 + Y * 0.42, 0.045, GOLD)
	# The bowl, a brass moth on its front lip.
	stand(out, BOWL, 0.5, BOWL.y - 0.32, Color("49325e"))
	for i in 4:
		rim(out, BOWL + Y * (-0.26 + 0.08 * i), 0.24 + 0.075 * i, 0.10, GOLD if i == 3 else BRASS, 0.2)
	for s: int in [-1, 1]:
		for i in 4:
			for k in 3 - i / 2:
				v(out, BOWL + Vector3(-0.56, -0.32 + 0.09 * k + 0.03 * i, s * (0.07 + 0.085 * i)), 0.095, Color("ffe386"), 0.7)
	line(out, BOWL + Vector3(-0.58, -0.38, 0), BOWL + Vector3(-0.58, -0.05, 0), 0.08, IVORY, 0.5)
	# The eye's frame and its stem.
	stand(out, EYE + X * 0.2, 0.55, 1.35, Color("49325e"))
	for i in 60:
		var a := TAU * i / 60.0
		v(out, EYE + Vector3(0.0, sin(a) * 0.72, cos(a) * 1.15), 0.14, GOLD if i % 5 else VIOLET, 0.15)
	part(out)
	var ball := []
	for i in 9:
		for k in 15:
			var p := Vector3(0.12, (i - 4) * 0.14, (k - 7) * 0.14)
			if pow(p.y / 0.62, 2) + pow(p.z / 1.03, 2) < 1.0:
				v(ball, p, 0.145, IVORY, 0.25)
	part(ball, EYE)
	_iris = pivot(EYE + X * 0.0)
	var iris := []
	disc(iris, Vector3.ZERO, 0.36, 0.10, Color("51ead4"), 0.8, X)
	disc(iris, X * -0.07, 0.16, 0.10, DARK, 0.0, X)
	v(iris, Vector3(-0.13, 0.12, 0.1), 0.09, Color.WHITE, 1.2)
	part(iris, Vector3.ZERO, _iris)
	for s: int in [-1, 1]:
		var lid := pivot(EYE + Vector3(-0.12, 0, 0))
		var skin := []
		for i in 5:
			for k in 16:
				var p := Vector3(0.0, s * (0.05 + i * 0.13), (k - 7.5) * 0.14)
				if pow(p.y / 0.70, 2) + pow(p.z / 1.10, 2) < 1.0:
					v(skin, p, 0.145, Color("8a63b8") if i else Color("c9a0d8"), 0.22)
		if s < 0:
			for k in 9:
				line(skin, Vector3(-0.05, -0.08, (k - 4) * 0.2), Vector3(-0.22, -0.20, (k - 4) * 0.23), 0.06, GOLD, 0.4)
		part(skin, Vector3.ZERO, lid)
		_lids.append(lid)
	_guide = pivot(moth)
	var body := []
	for i in 6:
		v(body, Vector3(0, 0.04 * i - 0.1, 0), 0.10 - 0.008 * i, IVORY, 0.5)
	for s: float in [-0.05, 0.05]:
		line(body, Vector3(-0.02, 0.12, s), Vector3(-0.06, 0.28, s * 3.0), 0.03, GOLD, 0.6)
	part(body, Vector3.ZERO, _guide)
	for s: int in [-1, 1]:
		var wing := pivot(Vector3.ZERO, _guide)
		var w := []
		for i in 5:
			for k in 5 - absi(i - 2):
				v(w, Vector3(0, 0.16 - 0.08 * i + 0.02 * k, s * (0.06 + 0.075 * k)), 0.08, Color("f0ffd9") if (i + k) % 3 else Color("ff78bb"), 0.7)
		part(w, Vector3.ZERO, wing)
		_wing.append(wing)
	for i in 4:
		_lights.append(lamp(targets[i] + Y * 0.2, Color("ffc16a"), 0.0, 3.2))


func _show(out: Array, time: float) -> void:
	var done := completed >= 0.0
	for i in 4:
		var s := shine(i)
		var at := targets[i] + Y * (-0.22 if i < 3 else -0.05)
		_lights[i].light_energy = 1.5 * s
		_lights[i].light_color = Color("eaf4ff") if i == 3 and white else Color("ffc16a")
		if s > 0.02:
			flame(out, at, 0.35 + 1.05 * s, time + i * 1.7, Color("cfe6ff") if i == 3 and white else FLAME)
			for k in int(9.0 * s):      # its glow, bigger for a brighter lamp
				var a := k * 2.4 + time * 0.3
				v(out, at + Vector3(-0.05, 0.28 + sin(a) * (0.25 + 0.42 * s), cos(a) * (0.25 + 0.42 * s)), 0.05, Color("ffe9b0"), 1.2)
		else:
			puff(out, at + Y * 0.1, fposmod(time + i, 2.4), 2.4, 5, SMOKE, 0.8)
		if i < 3 and guttering() == i:
			puff(out, at + Y * 0.2, fposmod(time, 0.8), 0.8, 8, SMOKE, 0.7)
		burst(out, at + Y * 0.2, time - _out_t[i], 0.8, 16, SMOKE, 0.9, 0.0)
	if not done:
		_guide.position = moth
	else:
		_guide.position = _guide.position.lerp(BOWL + Vector3(-0.1, 0.62, 0), 0.08)
	var flap := sin(time * (26.0 if time - _scare_t < num("scare_s") else 13.0))
	if done and time - completed > 0.8:
		flap = 0.35 * sin(time * 2.0)
	for i in 2:
		_wing[i].rotation.y = ([1, -1][i] as int) * (0.35 + 0.65 * flap)
	stream(out, _guide.position + X * 0.1, _guide.position + Vector3(0.45, -0.35, 0), 5, time * 0.8, 0.04, Color("ffd3ee"), 0.9)
	burst(out, moth, time - _scare_t, 0.9, 18, Color("ffd3ee"), 0.8, 0.9)
	# The lids stay shut, tremble at a blow, and open for the moth.
	var open := smoothstep(0.6, 1.8, time - completed) if done else 0.0
	var squeeze := maxf(0.0, 1.0 - (time - _wince_t) / 1.2)
	for i in 2:
		var s := [1, -1][i] as int
		_lids[i].position = EYE + Vector3(-0.12 - 0.05 * squeeze, 0.0, 0.03 * squeeze * sin(time * 40.0))
		_lids[i].scale.y = lerpf(1.0, 0.16, open)
		_lids[i].position.y += s * 0.58 * open
	_iris.position = EYE + Vector3(0.0, 0.0, 0.0) if not done else EYE + (_guide.position - EYE).normalized() * Vector3(0, 0.16, 0.16)
	if done:       # the letter it kept
		var u := smoothstep(1.8, 3.4, time - completed)
		for i in 26:
			var p := Vector3(-0.4 - 0.9 * u, 0.36 - 0.12 * (i / 7) - 0.15 * u, -0.36 + 0.12 * (i % 7))
			v(out, EYE + p, 0.12 * u + 0.002, IVORY if i % 9 else Color("e84b5b"), 0.7)
