extends "res://scripts/creatures/puzzles/puzzle.gd"
## The silent organ. Kind: tuning. Water stands in three glass pipes, a bell hangs over each. Every breath of the bellows sends rings
## of air out of the pipes, wide from an empty one and narrow from a full one, and a bell answers only its own kind of ring.
const PIPES := [Vector3(0.3, 1.55, -1.9), Vector3(0.3, 1.55, 0), Vector3(0.3, 1.55, 1.9)]
const TALL := 1.7
const PITCH := [0.75, 1.0, 1.5]        # by level: the fuller, the higher
const CHESTNUT := Color("8a4229")
const COPPER := Color("e08a4a")
var level: Array[int] = []
var fill_t: Array[float] = [-1e6, -1e6, -1e6]
var boil_t: Array[float] = [-1e6, -1e6, -1e6]
var spill_t: Array[float] = [-1e6, -1e6, -1e6]
var tuned_t: Array[float] = [-1e6, -1e6, -1e6]
var _sigh_t := 0.0
var _was: Array[float] = [0.0, 0.0, 0.0]
var _bells: Array[Node3D] = []
var _bellows: Node3D
var _lights: Array[OmniLight3D] = []


func _build() -> void:
	for n in row("levels"):
		level.append(int(n))
	targets.assign(PIPES)
	overview = Vector3(0.5, 1.75, 0)
	for i in 3:
		_area(i, PIPES[i], Vector3(0.9, 3.0, 1.1))
		_was[i] = float(level[i])
	_sigh_t = d.clock


func fits(i: int) -> bool:
	return level[i] == int(row("tuned")[i])


func clues() -> Array[String]:
	return [Loc.t("Compare each pipe with the bell above it. One pair already agrees."), Loc.t("The fuller the pipe, the smaller the bell that answers. Water can be added, or boiled away.")]


func answer() -> Dictionary:
	if completed >= 0.0:
		return {}
	for i in 3:
		if level[i] < int(row("tuned")[i]):
			return {"school": "water", "form": "bolt", "at": PIPES[i], "goal": Loc.t("Add water to this pipe with a Water Bolt.")}
		if level[i] > int(row("tuned")[i]):
			return {"school": "fire", "form": "bolt", "at": PIPES[i], "goal": Loc.t("Boil water out of this pipe with a Fire Bolt.")}
	return {}


func _strike(slot: int, spec: SpellSpec, _p: Vector3, _v: Vector3) -> void:
	var before := fits(slot)
	if has(spec, WIND):
		_sigh()                       # wind blows the pipes, now instead of at the next breath
		miss()
		return
	if has(spec, WET + COLD) and not has(spec, ["fire"]):
		if level[slot] >= 2:
			spill_t[slot] = d.clock
			miss()
			return
		level[slot] += 1
		fill_t[slot] = d.clock
	elif has(spec, ["fire", "lightning", "telekinesis"]) and not has(spec, WET):
		boil_t[slot] = d.clock
		if level[slot] <= 0:
			miss()
			return
		level[slot] -= 1
	else:
		miss()
		return
	if fits(slot):
		tuned_t[slot] = d.clock       # its bell answers at once
		ring(PIPES[slot] + Y * 1.5, PITCH[level[slot]])
		progress()
	elif before:
		miss()
	else:
		progress()
	if fits(0) and fits(1) and fits(2):
		finish()
		sfx("horn", PIPES[1], 0.7)


func _sigh() -> void:
	_sigh_t = d.clock
	for i in 3:
		ring(PIPES[i], PITCH[level[i]], true)
		if fits(i):
			ring(PIPES[i] + Y * 1.5, PITCH[level[i]])


func _step(_dt: float) -> void:
	if d.clock - _sigh_t >= num("sigh_s"):
		_sigh()


static func _bell_size(kind: int) -> float:
	return [1.35, 1.0, 0.66][kind]


func _paint_room() -> void:
	var out := []
	slab(out, Vector3(1.0, 0.3, 0), Vector3(0.9, 0.6, 5.2), 0.2, CHESTNUT, GOLD)
	for i in 3:
		var at: Vector3 = PIPES[i]
		# A copper kettle for a foot, over an iron grate.
		for h in 4:
			rim(out, Vector3(at.x, 0.16 + 0.12 * h, at.z), 0.40 - 0.03 * absf(h - 1.5), 0.13, COPPER if h < 3 else GOLD, 0.15)
		line(out, Vector3(at.x - 0.40, 0.40, at.z + 0.25), Vector3(at.x - 0.62, 0.62, at.z + 0.42), 0.09, COPPER)
		for k in 4:
			var ray := X.rotated(Y, k * PI / 2 + PI / 4) * 0.27
			line(out, Vector3(at.x, 0.66, at.z) + ray, Vector3(at.x, 0.66 + TALL, at.z) + ray, 0.075, GOLD, 0.1)
		for h: float in [0.66, 0.66 + TALL * 0.5, 0.66 + TALL]:
			rim(out, Vector3(at.x, h, at.z), 0.30, 0.085, GOLD, 0.15)
		for h in 3:       # the funnel
			rim(out, Vector3(at.x, 0.76 + TALL + 0.09 * h, at.z), 0.33 + 0.07 * h, 0.09, BRASS)
		line(out, Vector3(at.x + 0.7, 0.5, at.z), Vector3(at.x + 0.7, 3.9, at.z), 0.13, CHESTNUT)
		line(out, Vector3(at.x + 0.7, 3.9, at.z), Vector3(at.x, 3.9, at.z), 0.12, CHESTNUT)
		var hang := pivot(Vector3(at.x, 3.85, at.z))
		var k := _bell_size(int(row("tuned")[i]))
		var bell := []
		line(bell, Vector3.ZERO, Y * -0.14, 0.06, GOLD)
		for h in 8:
			var u := h / 7.0
			rim(bell, Y * (-0.16 - 0.62 * u * k), (0.10 + 0.17 * u + 0.15 * u * u * u) * k, 0.10 * k, GOLD if h in [0, 7] else Color("d98b45"), 0.22)
		v(bell, Y * (-0.20 - 0.66 * k), 0.13 * k, GOLD)
		part(bell, Vector3.ZERO, hang)
		_bells.append(hang)
		_lights.append(lamp(at + Y * 1.4 + X * -0.6, Color("ffe386"), 0.0, 2.4))
	part(out)
	_bellows = pivot(Vector3(1.7, 0.9, 0))
	for i in 4:
		box(Y * 0.16 * i, Vector3(0.7, 0.10, 1.5 - 0.12 * (i % 2)), CHESTNUT if i % 2 else Color("6f2442"), _bellows)


func _show(out: Array, time: float) -> void:
	var done := completed >= 0.0
	var breath := time - _sigh_t
	_bellows.scale.y = 1.0 + 0.5 * sin(clampf(breath / num("sigh_s"), 0.0, 1.0) * PI)
	for i in 3:
		var at: Vector3 = PIPES[i]
		_was[i] = move_toward(_was[i], float(level[i]), 0.045)
		var top := 0.70 + TALL * 0.94 * _was[i] / 2.0
		var y := 0.70
		while y < top:
			for k in 6:
				var a := k * TAU / 6.0
				v(out, Vector3(at.x + cos(a) * 0.17, y, at.z + sin(a) * 0.17), 0.17, WATER if y < top - 0.13 else Color("8fd6ff"), 0.45)
			y += 0.15
		if _was[i] < 0.05:
			v(out, Vector3(at.x, 0.72, at.z), 0.10, Color("8d94ad"))
		# Heat steams it off; water falls in through the funnel; a full pipe runs over.
		puff(out, Vector3(at.x, 0.85 + TALL, at.z), time - boil_t[i], 1.5, 26, Color("eef6fa"), 1.2)
		if time - boil_t[i] < 1.2:
			flame(out, Vector3(at.x - 0.3, 0.05, at.z), 0.8, time)
		if time - fill_t[i] < 0.9:
			stream(out, Vector3(at.x, 1.3 + TALL, at.z), Vector3(at.x, top, at.z), 10, time * 1.6, 0.11, WATER, 0.6)
		if time - spill_t[i] < 1.2:
			for k in 5:
				var a := PI + (k - 2) * 0.5
				stream(out, Vector3(at.x + cos(a) * 0.4, 0.95 + TALL, at.z + sin(a) * 0.4), Vector3(at.x + cos(a) * 0.75, 0.2, at.z + sin(a) * 0.75), 7, time * 1.4, 0.09, WATER, 0.6)
		# The breath: rings out of the pipe mouth, as wide as its note is low. A bell rocks in rings of its own width.
		var ok := fits(i) or done
		var bell_k := _bell_size(int(row("tuned")[i]))
		var mouth := Vector3(at.x - 0.42, 2.0, at.z)
		var wide: float = [0.62, 0.42, 0.24][level[i]]
		var count: int = [2, 3, 5][level[i]]
		if breath < 2.2 or done:
			for r in count:
				var u := (breath - r * (0.9 / count)) / 1.3 if not done else fposmod(time * 0.9 + r / float(count), 1.0)
				if u > 0.0 and u < 1.0:
					rim(out, mouth + Vector3(-0.35 * u, 0.55 * u, 0), wide * (0.55 + 0.45 * u), 0.075 * (1.0 - 0.6 * u), Color("ffe386") if ok else Color("9db4c8"), 1.2 if ok else 0.6, X)
			var bu := clampf((breath - 0.3) / 1.6, 0.0, 1.0)
			rim(out, Vector3(at.x - 0.5, 3.35, at.z), 0.62 * bell_k * (0.6 + 0.4 * bu), 0.07 * (1.0 - bu) + 0.012, Color("ffe386") if ok else Color("8b8f9c"), 1.2 if ok else 0.25, X)
		var swing := exp(-1.3 * maxf(0.0, minf(breath, time - tuned_t[i])))
		_bells[i].rotation.x = (0.38 * (1.0 if done else swing) * sin(time * 8.0 + i)) if ok else 0.03 * sin(time * 30.0) * maxf(0.0, 0.4 - since(i))
		_lights[i].light_energy = (0.9 + 1.2 * swing) if ok else 0.0
		if ok:
			for k in 7:
				var a := k * 2.4 + time
				v(out, Vector3(at.x + cos(a) * 0.5 * bell_k, 3.45 + 0.35 * sin(a * 1.7), at.z + sin(a) * 0.55 * bell_k), 0.06, Color("ffe386"), 1.4)
	if done:
		for i in 40:
			var u := fposmod(i * 0.618 + time * 0.35, 1.0)
			var z := -2.2 + 4.4 * fposmod(i * 0.382, 1.0)
			v(out, Vector3(-0.2 - 1.3 * u, 2.4 + 1.8 * u, z + 0.3 * sin(time * 2 + i)), 0.12 * (1.0 - u) + 0.01, [Color("ffe386"), MINT, Color("ff9167")][i % 3], 1.3)
