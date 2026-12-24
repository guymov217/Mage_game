extends "res://scripts/creatures/puzzles/puzzle.gd"
## The clockwork heart. Kind: seen only in reflection. Three equal hearts beat under glass. The mirror shows all three stands and one
## heart, and since a mirror turns the order round, the stands are known again by their candles. Break the glass over the real one,
## then hand the loose heart to the figure whose chest is empty.
const STANDS := [Vector3(0.0, 1.55, -1.9), Vector3(0.0, 1.55, -0.2), Vector3(0.0, 1.55, 1.5)]
const MIRROR := Vector3(0.9, 1.75, 3.25)
const FIGURE := Vector3(2.6, 2.35, 0.65)
const RUBY := Color("f72652")
const GLASS := Color("a6efff")
var real := 0
var cracks := 0
var free := false
var swap_t := -1e6
var ripple_t := -1e6
var ripple := -1
var ring_t := -1e6
var _free_t := 0.0
var _from: Array[int] = [0, 1, 2]     # where each heart came from in the last change of places
var _rng := RandomNumberGenerator.new()
var _hearts: Array[VoxelShape] = []
var _ghost: VoxelShape
var _room: Node3D                    # the little room inside the mirror
var _glow: OmniLight3D


func _build() -> void:
	_rng.seed = hash("pulse")
	real = _rng.randi_range(0, 2)
	targets.assign(STANDS)
	targets.append(MIRROR)
	targets.append(FIGURE)
	overview = Vector3(0.6, 1.55, 0.55)
	for i in 3:
		_area(i, STANDS[i], Vector3(0.9, 1.3, 1.0))
	_area(3, MIRROR, Vector3(1.6, 2.0, 0.8))
	_area(4, FIGURE, Vector3(0.8, 2.4, 1.3))


func clues() -> Array[String]:
	if free:
		return [Loc.t("Look at the hollow in the figure's chest."), Loc.t("The heart is loose now. It only has to get there.")]
	return [Loc.t("Look into the mirror, and count the candles."), Loc.t("A mirror shows only what is really there.")]


func answer() -> Dictionary:
	if completed >= 0.0:
		return {}
	if free:
		return {"school": "telekinesis", "form": "bolt", "at": STANDS[real], "goal": Loc.t("Send the heart to the empty chest with a Telekinesis Bolt.")}
	return {"school": "earth", "form": "bolt", "at": STANDS[real], "goal": Loc.t("Break the glass over the heart the mirror shows with Earth Bolts.")}


func _strike(slot: int, spec: SpellSpec, _p: Vector3, _v: Vector3) -> void:
	if slot >= 3:
		ring_t = d.clock if slot == 3 else ring_t
		miss()
	elif free:
		if slot == real and has(spec, PUSH + BLOW + ["levitation", "animation", "necromancy", "life", "blood", "lightning"]):
			finish()
			sfx("whoosh", STANDS[real])
		else:
			miss()
	elif slot != real:
		ripple = slot                # the spell goes straight through, and the picture slides to another stand
		ripple_t = d.clock
		_change_places()
		miss()
	elif has(spec, BLOW + EDGE):
		cracks += 1
		ring_t = d.clock
		sfx("crack", STANDS[slot], 0.8)
		progress()
		if cracks >= int(num("blows")):
			free = true
			_free_t = d.clock
		else:
			_change_places()
	else:
		ring_t = d.clock             # real glass rings, whatever touches it
		sfx("tick", STANDS[slot])
		miss()


## The hearts change stands. The candles do not.
func _change_places() -> void:
	var step := _rng.randi_range(1, 2)
	for i in 3:
		_from[i] = posmod(i - step, 3)
	real = (real + step) % 3
	swap_t = d.clock


func _paint_room() -> void:
	var out := []
	for i in 3:
		_stand_art(out, STANDS[i], int(row("candles")[i]), 1.0)
	# The mirror, tall and tilted toward the player.
	stand(out, MIRROR + X * 0.2, 0.5, 0.5, Color("254561"))
	part(out)
	_room = pivot(MIRROR)
	_room.rotation.y = -0.62       # its face looks back along the player's line of sight
	var frame := []
	for s: float in [-1.0, 1.0]:
		line(frame, Vector3(-0.05, -1.05, s * 1.36), Vector3(-0.05, 1.15, s * 1.36), 0.15, GOLD, 0.15)
		line(frame, Vector3(-0.05, s * 1.1 + 0.05, -1.36), Vector3(-0.05, s * 1.1 + 0.05, 1.36), 0.15, GOLD, 0.15)
		v(frame, Vector3(-0.08, 1.28, s * 1.36), 0.26, Color("ffe386"), 0.4)
	part(frame, Vector3.ZERO, _room)
	box(Vector3(0.10, 0.05, 0), Vector3(0.05, 2.15, 2.65), Color("1b3350"), _room, 0.10)
	var far := []
	for i in 3:                    # the order turned round, the nearest stand first
		var at := Vector3(-0.02, 0.12, (1 - i) * 0.86)
		_stand_art(far, at, int(row("candles")[i]), 0.62, 0.85)
	for i in 5:
		line(far, Vector3(0.05, 0.55 + 0.1 * i, -1.2 + 0.1 * i), Vector3(0.05, 0.95 + 0.04 * i, -0.8 + 0.1 * i), 0.03, Color.WHITE, 0.5)
	part(far, Vector3.ZERO, _room)
	for i in 3:
		_hearts.append(part(_heart(0.075), STANDS[i]))
	_ghost = part(_heart(0.05), Vector3.ZERO, _room)
	# The figure: brass ribs, an empty heart-shaped hollow, slack tubes.
	var man := []
	stand(man, FIGURE + X * 0.1, 0.6, 0.95, Color("254561"))
	for s: float in [-1.0, 1.0]:
		line(man, FIGURE + Vector3(0, -1.3, s * 0.24), FIGURE + Vector3(0, -0.6, s * 0.28), 0.17, BRASS)
		line(man, FIGURE + Vector3(0, 0.45, s * 0.55), FIGURE + Vector3(-0.1, -0.35, s * 0.78), 0.14, BRASS)
		v(man, FIGURE + Vector3(0, 0.5, s * 0.55), 0.26, GOLD)
	for i in 7:
		var w := 0.52 - 0.05 * absf(i - 4)
		for k in 9:
			var p := Vector3(0.05, -0.5 + 0.17 * i, lerpf(-w, w, k / 8.0))
			if not _in_heart(p.z / 0.33, (p.y + 0.02) / 0.33):
				v(man, FIGURE + p, 0.165, BRASS if (i + k) % 4 else GOLD)
	for cell: Array in _heart(0.09):
		var q: Vector3 = cell[0]
		v(man, FIGURE + Vector3(0.12, q.y - 0.02, q.z), 0.095, DARK)
	disc(man, FIGURE + Vector3(0, 0.92, 0), 0.24, 0.13, GOLD, 0.0, X)
	for s: float in [-0.1, 0.1]:
		v(man, FIGURE + Vector3(-0.09, 0.95, s), 0.09, DARK)
	part(man)
	_glow = lamp(FIGURE + X * -0.8, RUBY, 0.0, 3.4)


func _stand_art(out: Array, at: Vector3, candles: int, k: float, tint := 1.0) -> void:
	var dim := func(c: Color) -> Color: return c.darkened(1.0 - tint)
	if k == 1.0:
		stand(out, at, 0.46, at.y - 0.62, Color("254561"))
	else:
		line(out, at + Y * -0.95, at + Y * -0.42, 0.13, dim.call(Color("254561")))
	disc(out, at + Y * -0.52 * k, 0.38 * k, 0.12 * k, dim.call(GOLD), 0.1)
	# A glass dome: ribs only, so the heart is plain to see.
	for i in 6:
		var ray := X.rotated(Y, i * TAU / 6.0 + 0.5)
		for h in 6:
			var u := h / 6.0
			v(out, at + (ray * 0.42 * cos(u * 1.35) + Y * (-0.38 + 0.92 * sin(u * 1.5))) * k, 0.045 * k, GLASS, 0.5)
	v(out, at + Y * 0.60 * k, 0.11 * k, dim.call(GOLD), 0.3)
	for i in candles:
		var c := at + Vector3(-0.5 * k, -0.66 * k, (i - (candles - 1) * 0.5) * 0.25 * k)
		for h in 3:
			v(out, c + Y * 0.09 * k * h, 0.11 * k, IVORY, 0.35)
		v(out, c + Y * 0.32 * k, 0.11 * k, Color("ffb13d"), 1.5)
		v(out, c + Y * 0.42 * k, 0.06 * k, Color("fff3b0"), 1.5)
	line(out, at + Vector3(-0.5, -0.74, -0.36) * k, at + Vector3(-0.5, -0.74, 0.36) * k, 0.09 * k, dim.call(BRASS))


static func _in_heart(x: float, y: float) -> bool:
	var a := x * x + y * y - 0.72
	return a * a * a - x * x * y * y * y * 1.4 < 0.0


static func _heart(size: float) -> Array:
	var out := []
	for i in range(-5, 6):
		for k in range(-5, 6):
			for w in range(-1, 2):
				if _in_heart(k / 4.2, i / 4.2) and (w == 0 or _in_heart(k / 3.1, i / 3.1)):
					v(out, Vector3(w, i, k) * size, size * 1.04, RUBY if (i + k + w) % 4 else Color("ff7f8d"), 0.55)
	return out


func _show(out: Array, time: float) -> void:
	var done := completed >= 0.0
	var beat := 1.0 + 0.13 * pow(maxf(0.0, sin(time * 5.2)), 4.0) + 0.07 * pow(maxf(0.0, sin(time * 5.2 - 0.9)), 4.0)
	var move := smoothstep(0.35, num("swap_s") + 0.35, time - swap_t)
	for i in 3:
		var a: Vector3 = STANDS[_from[i]]
		var at: Vector3 = a.lerp(STANDS[i], move)
		if move < 1.0:
			at += Vector3(-0.7, 0.5, 0) * sin(move * PI)
		var size := beat
		if i == real and free:
			at = STANDS[i] + Vector3(-0.12, -0.12 + 0.16 * absf(sin(time * 5.2)), 0)       # it hops, loose
		elif time - ring_t < 0.7 and i == real and move >= 1.0:
			size *= 1.0 + 0.4 * sin((time - ring_t) / 0.7 * PI)
		_hearts[i].visible = not (free and i != real)
		_hearts[i].position = at
		_hearts[i].scale = Vector3.ONE * size
		if i != real and move < 0.4 and time - ripple_t < 0.6:       # it was only a picture: rings run across it
			for r in 3:
				rim(out, STANDS[ripple] + X * -0.2, 0.12 + 0.55 * fposmod((time - ripple_t) / 0.6 + r / 3.0, 1.0), 0.05, GLASS, 1.2, X)
	if done:
		var u := smoothstep(0.0, 1.1, time - completed)
		_hearts[real].position = (STANDS[real] as Vector3).lerp(FIGURE + X * -0.06, u) + Y * 0.8 * sin(u * PI)
		_hearts[real].scale = Vector3.ONE * lerpf(1.0, 1.05, u) * beat
	# What the mirror shows: three stands, one heart.
	_ghost.visible = not done
	_ghost.position = Vector3(-0.04, 0.14, (1.0 - lerpf(_from[real], real, move)) * 0.86)
	_ghost.scale = Vector3.ONE * beat
	if cracks > 0 and not free:
		for i in 3:          # every dome wears the crack: it must not give the real one away
			for k in 11:
				v(out, STANDS[i] + Vector3(-0.40, -0.25 + 0.07 * k, 0.16 * sin(k * 2.3)), 0.05, Color.WHITE, 1.0)
	if free:
		burst(out, STANDS[real], time - _free_t, 1.1, 44, GLASS, 1.6, 0.9)
	# The tubes hang slack and grey, and fill when the heart is home.
	var fill := smoothstep(1.1, 2.4, time - completed) if done else 0.0
	for s: int in [-1, 1]:
		for k in 16:
			var u := k / 15.0
			var sag := 0.55 * sin(u * PI) * (1.0 - 0.6 * fill)
			var p := FIGURE + Vector3(-0.12, lerpf(0.0, 0.5 if s > 0 else -0.55, u) - sag, s * (0.2 + 0.55 * u))
			var full := u < fill * 1.2
			v(out, p, 0.085 + 0.03 * float(full) * beat, RUBY if full else Color("6e6d7b"), 0.9 if full else 0.0)
	if done:
		_glow.light_energy = 1.8 * fill * beat
		for s: float in [-0.1, 0.1]:
			v(out, FIGURE + Vector3(-0.15, 0.95, s), 0.10 * fill + 0.002, Color("ffe386"), 1.5)
		for s: float in [-1.0, 1.0]:     # it lifts its arms
			line(out, FIGURE + Vector3(-0.1, 0.45, s * 0.6), FIGURE + Vector3(-0.2, 0.45 + 0.75 * fill, s * (0.95 - 0.1 * fill)), 0.13, GOLD, 0.3 * fill)
