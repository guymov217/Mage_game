extends "res://scripts/creatures/puzzles/puzzle.gd"
## The enchanted quill. Kind: making something. The quill dips into a bowl of dry twigs, draws a line that leaves nothing, and shakes
## itself. The bowl is stained black. Burnt twigs give a black that will not hold, water gives a shine that dries: ink is both.
const BOWL := Vector3(0.0, 1.05, -1.6)
const PAGE := Vector3(0.7, 1.75, 0.8)
const PAPER := Color("f8ecd2")
const INKY := Color("1a1230")
enum {RAW, SOAKED, SOOT, FULL}
var state := RAW
var burn_t := -1e6
var wet_t := -1e6
var blow_t := -1e6
var cycle_t := 0.0             # when the quill's present round began
var drew := -1                 # what it carried to the page this round
var _pen: Node3D
var _bowl: OmniLight3D


func _build() -> void:
	targets.assign([BOWL, PAGE])
	overview = Vector3(0.4, 1.45, -0.1)
	_area(0, BOWL, Vector3(1.1, 1.2, 1.1))
	_area(1, PAGE, Vector3(0.7, 1.9, 2.3))
	cycle_t = d.clock


func clues() -> Array[String]:
	if state == SOOT:
		return [Loc.t("Look at the black dust sliding off the page."), Loc.t("The dust is black enough. It needs something to bind it.")]
	return [Loc.t("Watch what the quill brings up from the bowl."), Loc.t("The bowl is stained black. Something was burnt in it.")]


func answer() -> Dictionary:
	if completed >= 0.0 or state == FULL:
		return {}
	if state == SOOT:
		return {"school": "water", "form": "bolt", "at": BOWL, "goal": Loc.t("Wet the soot in the bowl with a Water Bolt.")}
	return {"school": "fire", "form": "bolt", "at": BOWL, "goal": Loc.t("Burn the twigs in the bowl with Fire Bolts.")}


func _strike(slot: int, spec: SpellSpec, _p: Vector3, _v: Vector3) -> void:
	if slot == 1:
		if has(spec, ["animation", "necromancy", "telekinesis", "life"]):
			cycle_t = d.clock       # woken, it tries again at once, with whatever is in the bowl
			drew = -1
		miss()
		return
	# One glyph after the other, in the order they were drawn: fire then water is ink, water then fire is a dried twig.
	var before := state
	_pour(spec.subject)
	if spec.payload != "":
		_pour(spec.payload)
	if state == FULL or (before in [RAW, SOAKED] and state == SOOT):
		progress()
	else:
		miss()


func _pour(school: String) -> void:
	if school == "blood":
		state = FULL                 # quills have written with that before
		wet_t = d.clock
	elif school in WET:
		state = {RAW: SOAKED, SOAKED: SOAKED, SOOT: FULL, FULL: FULL}[state]
		wet_t = d.clock
	elif school in ["fire", "lightning"]:
		state = {RAW: SOOT, SOAKED: RAW, SOOT: SOOT, FULL: SOOT}[state]
		burn_t = d.clock
		sfx("whoosh", BOWL)
	elif school in WIND and state == SOOT:
		state = RAW                  # the soot is gone; there are twigs left underneath
		blow_t = d.clock


func _step(_dt: float) -> void:
	var t := d.clock - cycle_t
	if t > 1.0 and drew < 0:
		drew = state
	if t > 2.6 and drew == FULL:
		finish()
		sfx("bell", PAGE)
	elif t > num("cycle_s"):
		cycle_t = d.clock
		drew = -1


func _paint_room() -> void:
	var out := []
	stand(out, BOWL, 0.55, BOWL.y - 0.34, Color("335153"))
	for i in 5:
		rim(out, BOWL + Y * (-0.28 + 0.09 * i), 0.24 + 0.07 * i, 0.11, GOLD if i == 4 else Color("335153"), 0.1)
	for i in 3:          # the stain: something black was made here before
		rim(out, BOWL + Y * (0.03 + 0.05 * i), 0.41 + 0.02 * i, 0.075, INKY)
	for i in 9:
		v(out, BOWL + Vector3(-0.56, 0.02 - 0.075 * i * (0.6 + 0.4 * (i % 2)), 0.12), 0.085, INKY)
	stand(out, PAGE + X * 0.35, 0.9, 0.6, Color("335153"))
	part(out)
	var book := pivot(PAGE)
	book.rotation.z = 0.32
	box(X * 0.10, Vector3(0.12, 1.75, 2.35), Color("6f2442"), book)
	for s: float in [-1.0, 1.0]:
		box(Vector3(0.0, 0, s * 0.56), Vector3(0.12, 1.6, 1.06), PAPER, book, 0.12, Vector3(0, s * 0.10, 0))
		for h: float in [-0.8, 0.8]:
			box(Vector3(-0.02, h, s * 1.08), Vector3(0.2, 0.2, 0.2), GOLD, book)
	box(X * -0.02, Vector3(0.1, 1.62, 0.07), Color("c8a77d"), book)
	_pen = pivot(BOWL + Y * 0.6)
	var pen := []
	line(pen, Vector3.ZERO, Y * 0.95, 0.045, IVORY, 0.2)
	v(pen, Y * -0.03, 0.05, INKY)
	for i in 11:
		var w := 0.17 * sin(PI * (0.15 + 0.8 * i / 11.0))
		for s: int in [-1, 1]:
			for k in 3:
				v(pen, Vector3(0, 0.24 + 0.068 * i + 0.03 * k, s * (0.03 + w * k / 2.0)), 0.07, Color("9fecff") if (i + k) % 4 else Color.WHITE, 0.35)
	part(pen, Vector3.ZERO, _pen)
	_bowl = lamp(BOWL + Y * 0.4, FLAME, 0.0, 3.0)


## Where the nib is `u` (0..1) along its line on the page.
func _line_at(u: float, line_no := 0) -> Vector3:
	var z := lerpf(-0.95, -0.12, u) if u < 1.0 else -0.12
	var y := 0.45 - 0.2 * line_no + 0.045 * sin(u * 22.0)
	return PAGE + Vector3(-0.10 - y * 0.33, y, z)


func _show(out: Array, time: float) -> void:
	var done := completed >= 0.0
	# The bowl.
	if state in [RAW, SOAKED]:
		for i in 9:
			var a := i * 2.4
			var foot := BOWL + Vector3(cos(a) * 0.10, -0.08, sin(a) * 0.10)
			var tip := BOWL + Vector3(cos(a) * 0.38, 0.30 + 0.05 * (i % 3), sin(a) * 0.38)
			line(out, foot, tip, 0.065, Color("9a6b3f") if state == RAW else Color("4f3a2c"))
			v(out, tip, 0.10, INKY)
	if state == SOAKED:
		for i in 12:
			v(out, BOWL + Vector3(cos(i * 2.4) * 0.09 * sqrt(i), 0.05 + 0.01 * sin(time * 3 + i), sin(i * 2.4) * 0.09 * sqrt(i)), 0.17, WATER.lightened(0.1), 0.35)
	elif state in [SOOT, FULL]:
		for i in 24:
			var p := Vector3(cos(i * 2.4) * 0.075 * sqrt(i), 0.02 + (0.10 - 0.02 * sqrt(i) if state == SOOT else 0.05), sin(i * 2.4) * 0.075 * sqrt(i))
			v(out, BOWL + p, 0.15, Color("2a262d") if state == SOOT else INKY, 0.0)
		for i in 6:
			if state == SOOT:
				v(out, BOWL + Vector3(cos(i * 1.9) * 0.2, 0.14, sin(i * 1.9) * 0.2), 0.07, Color("ff6a2c") if time - burn_t < 5.0 else Color("55505a"), 1.0 if time - burn_t < 5.0 else 0.0)
			else:
				v(out, BOWL + Vector3(cos(i * 1.9 + time) * 0.22, 0.13, sin(i * 1.9 + time) * 0.22), 0.05, Color("8f7bff"), 0.9)
	if time - burn_t < 1.6:
		flame(out, BOWL, 1.5 * (1.0 - (time - burn_t) / 1.6), time)
		puff(out, BOWL + Y * 0.4, time - burn_t, 1.6, 22, Color("e8f2f8") if state in [RAW, FULL] else Color("2a262d"), 1.5)
	puff(out, BOWL + Y * 0.2, time - wet_t, 0.8, 14, WATER, 0.8)
	stream(out, BOWL, BOWL + Vector3(1.6, 0.8, 0.0), 26 if time - blow_t < 1.0 else 0, time * 1.4, 0.12, Color("2a262d"), 0.0, 0.3)
	_bowl.light_energy = 2.2 * maxf(0.0, 1.0 - (time - burn_t) / 1.6)
	# The quill's round: rise and dip, cross to the page, draw, shake itself, drop back.
	var t := time - cycle_t if not done else 2.6
	var above := BOWL + Vector3(0, 0.55, 0)
	var at := above + Y * 0.05 * sin(time * 2.0)
	var lean := 0.35
	if t < 1.2:
		at = above + Y * -0.50 * sin(clampf(t / 1.2, 0.0, 1.0) * PI)
	elif t < 1.7:
		at = above.lerp(_line_at(0.0), smoothstep(1.2, 1.7, t)) + Y * 0.35 * sin((t - 1.2) / 0.5 * PI)
	elif t < 2.9:
		at = _line_at((t - 1.7) / 1.2)
		lean = 0.5 + 0.12 * sin(time * 20.0)
	elif t < 3.5:
		at = _line_at(1.0) + Vector3(-0.15, 0.2, 0.06 * sin(time * 45.0))
		lean = 0.35 + 0.35 * sin(time * 45.0)
	else:
		at = _line_at(1.0).lerp(above, smoothstep(3.5, 4.2, t)) + Y * 0.3 * sin(clampf((t - 3.5) / 0.7, 0.0, 1.0) * PI)
	if t > 1.0 and t < 3.0 and drew > RAW and not done:
		v(out, at, 0.09, [Color.WHITE, Color("9fe0ff"), Color("2a262d"), INKY][drew], 0.8 if drew == SOAKED else 0.0)
	if not done and drew >= 0 and t > 1.7:
		var reach := clampf((t - 1.7) / 1.2, 0.0, 1.0)
		var fade := smoothstep(3.0, 4.3, t)
		for i in 34:
			var u := i / 33.0
			if u > reach:
				break
			var p := _line_at(u)
			match drew:
				RAW:       # a scratch that was never there
					v(out, p, 0.028 * (1.0 - fade), Color("d9c6a2"), 0.0)
				SOAKED:
					v(out, p, 0.075 * (1.0 - fade) + 0.002, Color("b5e8ff"), 1.0)
				SOOT:
					v(out, p + Vector3(-0.25 * fade, -1.1 * fade * (0.5 + 0.5 * fposmod(i * 0.618, 1.0)), 0), 0.07, Color("2a262d"), 0.0)
				FULL:
					v(out, p, 0.085, INKY, 0.0)
	if done:
		var age := time - completed
		for n in 6:
			var reach := clampf(age * 1.5 - n * 0.45, 0.0, 1.0) if n else 1.0
			for i in 22:
				if i / 21.0 <= reach:
					v(out, _line_at(i / 21.0, n), 0.07, INKY)
		var lit := smoothstep(1.6, 2.8, age)
		for i in 30:       # and on the far page a drawing nobody dictated: two glyphs, joined
			var a := i * TAU / 30.0
			var p := Vector3(-0.12, 0.05 + 0.30 * sin(a), 0.56 + (0.18 if i % 2 else -0.18) * 0.8 + 0.30 * cos(a))
			v(out, PAGE + Vector3(-0.05 - 0.33 * p.y, 0, 0) + p, 0.075 * lit + 0.002, Color("8f7bff") if i % 2 else Color("ffb45a"), 1.2)
		at = _line_at(clampf(fposmod(age * 1.5, 1.0), 0.0, 1.0), mini(5, int(age * 2.2)))
		lean = 0.5
	_pen.position = at + Y * 0.03
	_pen.rotation.z = lean * 0.6
	_pen.rotation.x = lean
