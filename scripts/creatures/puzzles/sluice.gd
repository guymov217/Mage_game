extends "res://scripts/creatures/puzzles/puzzle.gd"
## The ink sluice. Kind: a balance. The gate hangs from one end of a chain, a pierced pan from the other. Weight that stays in the
## pan lifts it, and so does a gate that weighs less. Water shows the way and runs out again.
const PAN := Vector3(0.3, 1.5, -1.6)
const GATE := Vector3(0.7, 0.95, 1.5)
const BEAM := 3.1                      # height of the wheels the chain runs over
const NIGHT := Color("323156")
var stones: Array[String] = []         # what lies in the pan: a school per unit of weight
var wet_t := -1e6
var pull_t := -1e6                     # gravity on the pan
var light_t := -1e6                    # levitation on the gate
var swing_t := -1e6
var push_t := -1e6                     # the gate itself was struck
var _tilt := 0.0
var _open := 0.0
var _pan: Node3D
var _body: Area3D
var _gate: Node3D
var _needle: Node3D
var _pool: MeshInstance3D


func _build() -> void:
	targets.assign([PAN, GATE])
	overview = Vector3(0.4, 1.6, 0)
	_body = _area(0, PAN, Vector3(1.2, 1.5, 1.3))
	_area(1, GATE, Vector3(0.6, 1.9, 1.7))


func load_now() -> float:
	var sum := float(stones.size())
	if d.clock - pull_t < num("force_s"):
		sum = maxf(1.0, sum * 2.0)
	return sum + 2.0 * clampf(1.0 - (d.clock - wet_t) / num("drain_s"), 0.0, 1.0)


func need() -> float:
	return num("need") - (num("lighter") if d.clock - light_t < num("force_s") else 0.0)


func clues() -> Array[String]:
	return [Loc.t("Watch the pointer when something lands in the pan."), Loc.t("Water runs out through the holes. The weight must stay.")]


func answer() -> Dictionary:
	return {} if completed >= 0.0 else {"school": "earth", "form": "bolt", "at": PAN, "goal": Loc.t("Load the pan with Earth Bolts.")}


func _strike(slot: int, spec: SpellSpec, _p: Vector3, _v: Vector3) -> void:
	if slot == 1:
		if has(spec, ["levitation"]):
			light_t = d.clock
			progress()
		else:
			push_t = d.clock
			sfx("thud" if has(spec, BLOW) else "tick", GATE)
			miss()
		return
	swing_t = d.clock
	if has(spec, ["gravity"]):
		pull_t = d.clock
		if stones.is_empty():
			miss()
		else:
			progress()
	elif has(spec, ["earth", "metal", "ice", "nature", "blades"]):
		var kind := ""
		for school: String in ["metal", "earth", "ice", "nature", "blades"]:
			if has(spec, [school]):
				kind = school
				break
		var units := 2 if kind == "metal" or spec.size_class == RecognitionResult.Size.LARGE else 1
		for i in units:
			stones.append(kind)
		sfx("thud", PAN)
		progress()
	elif has(spec, WET):
		wet_t = d.clock
		miss()
	elif has(spec, HOT) and "ice" in stones:
		while "ice" in stones:
			stones.erase("ice")
		wet_t = d.clock
		miss()
	else:
		miss()


## Stone pushed up under the gate lifts it without the chain.
func _field(live: Dictionary, _dt: float) -> void:
	var top := pillar(live)
	if top.is_finite() and top.y > 0.6 and Vector2(top.x - GATE.x, top.z - GATE.z).length() < live.spec.radius_m + 0.7:
		_done()


func _step(_dt: float) -> void:
	if load_now() >= need() and wet_t + num("drain_s") < d.clock:
		_done()


func _done() -> void:
	if completed < 0.0:
		finish()
		sfx("scrape", GATE, 0.9)


func _paint_room() -> void:
	var out := []
	for z: float in [PAN.z - 1.0, GATE.z + 1.05]:
		slab(out, Vector3(1.1, BEAM * 0.5 + 0.05, z), Vector3(0.36, BEAM + 0.1, 0.36), 0.16, NIGHT, BRASS)
	slab(out, Vector3(1.1, BEAM + 0.25, -0.02), Vector3(0.34, 0.3, 4.9), 0.16, NIGHT, BRASS)
	for z: float in [PAN.z, GATE.z]:
		rim(out, Vector3(0.75, BEAM, z), 0.26, 0.11, GOLD, 0.2, X)
		line(out, Vector3(0.75, BEAM, z), Vector3(1.1, BEAM + 0.1, z), 0.11, BRASS)
	line(out, Vector3(0.75, BEAM + 0.3, PAN.z), Vector3(0.75, BEAM + 0.3, GATE.z), 0.075, GOLD, 0.1)
	# The balance dial between them: a red half, a green half, one pointer.
	disc(out, Vector3(0.82, 2.35, 0), 0.42, 0.12, DARK, 0.0, X)
	rim(out, Vector3(0.76, 2.35, 0), 0.50, 0.11, GOLD, 0.2, X)
	for i in 9:
		var ray := Y.rotated(X, lerpf(-1.3, 1.3, i / 8.0))
		v(out, Vector3(0.72, 2.35, 0) + ray * 0.36, 0.10, Color("63ffb0") if ray.z < -0.2 else (Color("e84b5b") if ray.z > 0.2 else IVORY), 0.8)
	# The gate's stone frame and the ink held back behind it.
	for z: float in [-0.95, 0.95]:
		slab(out, Vector3(GATE.x + 0.1, 0.95, GATE.z + z), Vector3(0.42, 1.9, 0.28), 0.14, Color("49557b"), NIGHT)
	slab(out, Vector3(GATE.x + 0.1, 0.06, GATE.z), Vector3(0.5, 0.12, 1.7), 0.12, Color("49557b"))
	part(out)
	_pool = box(Vector3(GATE.x + 1.5, 0.75, GATE.z), Vector3(2.6, 1.4, 1.62), Color("4a1f8f"), null, 0.35)
	for x: float in [GATE.x + 2.85]:
		box(Vector3(x, 0.8, GATE.z), Vector3(0.2, 1.6, 1.9), Color("49557b"))
	for z: float in [-0.9, 0.9]:
		box(Vector3(GATE.x + 1.5, 0.8, GATE.z + z), Vector3(2.7, 1.6, 0.16), Color("49557b"))
	_gate = pivot(GATE)
	var gate := []
	slab(gate, Vector3.ZERO, Vector3(0.16, 1.6, 1.56), 0.13, Color("6f7aa3"), GOLD)
	rim(gate, X * -0.1, 0.42, 0.10, GOLD, 0.2, X)
	line(gate, Vector3(-0.1, 0.0, -0.42), Vector3(-0.1, 0.0, 0.42), 0.08, GOLD, 0.2)
	line(gate, Vector3(-0.1, -0.42, 0), Vector3(-0.1, 0.42, 0), 0.08, GOLD, 0.2)
	part(gate, Vector3.ZERO, _gate)
	_pan = pivot(PAN)
	var pan := []
	for i in 6:
		rim(pan, Y * (-0.32 + 0.07 * i), 0.30 + 0.055 * i, 0.10, GOLD if i == 5 else BRASS, 0.1)
	for i in 8:         # the holes, dark, all round its skirt
		v(pan, Vector3(cos(i * PI / 4), 0, sin(i * PI / 4)) * 0.44 + Y * -0.2, 0.12, DARK)
	disc(pan, Y * -0.34, 0.28, 0.11, BRASS)
	for i in 3:
		var ray := Z.rotated(Y, i * TAU / 3.0)
		line(pan, ray * 0.56 + Y * 0.04, Y * 0.95, 0.045, GOLD)
	part(pan, Vector3.ZERO, _pan)
	_needle = pivot(Vector3(0.66, 2.35, 0))
	box(Y * 0.18, Vector3(0.06, 0.42, 0.07), IVORY, _needle, 0.6)
	box(Vector3.ZERO, Vector3(0.1, 0.14, 0.14), GOLD, _needle)


func _show(out: Array, time: float) -> void:
	var done := completed >= 0.0
	var share := clampf(load_now() / need(), 0.0, 1.2) if not done else 1.2
	_tilt = lerpf(_tilt, share, 0.12)
	_open = lerpf(_open, 1.0 if done else 0.05 * share + 0.04 * maxf(0.0, 0.4 - (time - push_t)) * absf(sin(time * 40.0)), 0.06 if done else 0.3)
	var rock := maxf(0.0, 1.0 - (time - swing_t) / num("swing_s"))
	_pan.position = PAN + Vector3(0, 0.42 - 0.62 * _tilt, 0.24 * rock * sin(time * 8.0))
	_pan.rotation.x = 0.28 * rock * sin(time * 8.0)
	_body.position = _pan.position
	_gate.position = GATE + Y * (1.55 * _open)
	_needle.rotation.x = lerpf(1.25, -0.9, clampf(_tilt, 0.0, 1.2) / 1.2) + 0.12 * rock * sin(time * 11.0)
	line(out, _pan.position + Y * 0.95, Vector3(0.75, BEAM + 0.2, PAN.z), 0.06, GOLD)
	line(out, _gate.position + Vector3(0, 0.8, 0), Vector3(0.75, BEAM + 0.2, GATE.z), 0.06, GOLD)
	for i in stones.size():
		var ink := {"earth": Color("8c8577"), "metal": Color("9fb3c8"), "ice": FROST, "nature": Color("7a5a38"), "blades": Color("d5dde8")}[stones[i]] as Color
		var p := _pan.position + Vector3(0.17 * cos(i * 2.2), -0.12 + 0.17 * (i / 3), 0.2 * sin(i * 2.2))
		v(out, p, 0.27, ink, 0.05)
		v(out, p + Vector3(-0.1, 0.1, 0.05), 0.16, ink.lightened(0.15), 0.05)
	var wet := clampf(1.0 - (time - wet_t) / num("drain_s"), 0.0, 1.0)
	if wet > 0.0:
		for i in 18:
			var a := i * 2.4
			v(out, _pan.position + Vector3(cos(a) * 0.4 * sqrt(i / 18.0), -0.22 + 0.25 * wet, sin(a) * 0.4 * sqrt(i / 18.0)), 0.2 * sqrt(wet), WATER, 0.4)
		for i in 8:       # and out it goes, a jet from every hole
			var ray := Vector3(cos(i * PI / 4), 0, sin(i * PI / 4))
			for k in 6:
				var u := fposmod(k / 6.0 + time * 1.7, 1.0)
				v(out, _pan.position + ray * (0.48 + 0.4 * u) + Y * (-0.2 - 1.1 * u * u), 0.075, WATER.lightened(0.2), 0.6)
	if time - pull_t < num("force_s") and not done:
		stream(out, _pan.position + Y * -0.2, _pan.position + Y * -0.9, 12, time * 1.2, 0.09, Color("7b5bd0"), 0.9)
	if time - light_t < num("force_s") and not done:
		for z: float in [-0.5, 0.0, 0.5]:
			stream(out, GATE + Vector3(-0.2, -0.7, z), GATE + Vector3(-0.2, 0.9, z), 6, time * 0.7, 0.08, Color("d9bfff"), 1.0)
	# Ink seeps under the gate, and pours when it opens.
	stream(out, GATE + Vector3(0.0, -0.86, 0), GATE + Vector3(-0.9, -0.92, 0), 6, time * 0.2, 0.10, Color("6f3fd0"), 0.3)
	if done:
		var age := time - completed
		var ebb := smoothstep(0.6, 3.4, age)
		_pool.scale.y = maxf(0.03, 1.0 - ebb)
		_pool.position.y = 0.06 + 0.70 * (1.0 - ebb)
		if ebb < 1.0:
			for i in 60:
				var u := fposmod(i * 0.0618 * 2.7 + time * 0.9, 1.0)
				v(out, Vector3(GATE.x - 2.6 * u, 0.12 + 0.5 * (1.0 - ebb) * (1.0 - u) * (1.0 - u) + 0.05 * sin(i + time * 9), GATE.z - 0.65 + 1.3 * fposmod(i * 0.618, 1.0) * (1.0 + 0.5 * u)), 0.17 * (1.0 - 0.5 * u), Color("6f3fd0") if i % 3 else Color("a57bff"), 0.5)
		for i in 9:       # the first letter, dry at the bottom of the pool
			var u := smoothstep(2.0, 3.2, age)
			v(out, Vector3(GATE.x - 0.2, 0.5 + 0.9 * u, GATE.z) + Vector3(0, 0.1 * (i % 5), 0.0 if i < 5 else 0.1 * (i - 4)), 0.13 * u + 0.002, Color("ffe386"), 1.3)
