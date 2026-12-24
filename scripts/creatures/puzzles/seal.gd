extends "res://scripts/creatures/puzzles/puzzle.gd"
## The sealed atlas. Kind: an order read from a knot. Four ribbons cross over the book. What lies on top of everything comes off
## first; anything under another ribbon is drawn tight and knits. The loose ends always belong to the top one.
const BOOK := Vector3(0.7, 2.02, 0)
const HALF := Vector2(1.3, 1.5)       # half height, half width
const WIDE := 0.46
const FACE := -0.24                    # the cover, toward the player
## From the top of the stack down: vertical?, where it crosses the cover, colour.
const RIBBONS := [[true, 0.66, "ff4468"], [false, 0.58, "ffc04a"], [true, -0.66, "2fd6b0"], [false, -0.58, "f4f0ff"]]
var left: Array[int] = [0, 1, 2, 3]   # ribbons still tied, top first
var cut_t: Array[float] = [-1e6, -1e6, -1e6, -1e6]
var burnt: Array[bool] = [false, false, false, false]
var knit := -1             # the covered ribbon that was cut last
var knit_t := -1e6
var _covers: Array[Node3D] = []
var _bands: Array[Node3D] = []
var _keeper: VoxelShape
var _light: OmniLight3D


func _build() -> void:
	targets.assign([BOOK])
	overview = BOOK + Y * -0.2
	_area(0, BOOK, Vector3(0.7, 2.9, 3.3))


func clues() -> Array[String]:
	return [Loc.t("Look at the places where two ribbons cross."), Loc.t("The one that lies over all the others comes off first.")]


func answer() -> Dictionary:
	if completed >= 0.0 or left.is_empty():
		return {}
	return {"school": "blades", "form": "bolt", "at": _bare(left[0]), "goal": Loc.t("Cut the top ribbon with a Blades Bolt.")}


## A spot on ribbon `r` away from every crossing.
func _bare(r: int) -> Vector3:
	return BOOK + (Vector3(FACE, 0, RIBBONS[r][1]) if RIBBONS[r][0] else Vector3(FACE, RIBBONS[r][1], 0))


## The ribbons under a hit, the top one first.
func _under(p: Vector3) -> Array[int]:
	var out: Array[int] = []
	for r in left:
		if absf((p.z - BOOK.z if RIBBONS[r][0] else p.y - BOOK.y) - RIBBONS[r][1]) <= WIDE * 0.5 + 0.13:
			out.append(r)
	return out


func _strike(_slot: int, spec: SpellSpec, p: Vector3, v0: Vector3) -> void:
	var cuts := has(spec, EDGE)
	var burns := has(spec, ["fire", "lightning"])
	var pulls := has(spec, ["telekinesis", "animation"])
	if not (cuts or burns or pulls):
		miss()
		return
	var met := _under(p)
	if v0.is_zero_approx() and met.is_empty():
		met = [left[0]]             # a wave or a rune finds the loose ends that hang down to the floor
	if met.is_empty():
		miss()
		return
	var r := met[0]
	if r != left[0]:
		knit = r
		knit_t = d.clock
		sfx("tick", BOOK)
		miss()
		return
	left.erase(r)
	cut_t[r] = d.clock
	burnt[r] = burns and not cuts
	sfx("slash", BOOK)
	progress()
	if left.is_empty():
		finish()


func _paint_room() -> void:
	pedestal(Vector3(BOOK.x + 0.1, 0.62, 0), 2.1, BLUE)
	box(BOOK + X * 0.12, Vector3(0.22, HALF.y * 1.72, HALF.x * 2.0), IVORY)
	box(BOOK + X * 0.26, Vector3(0.08, HALF.y * 1.9, HALF.x * 2.24), Color("24375f"))
	for s: int in [-1, 1]:
		var hinge := pivot(BOOK + Vector3(-0.02, 0, HALF.y * s))
		box(Vector3(0, 0, -s * HALF.y * 0.5), Vector3(0.09, HALF.x * 1.96, HALF.y), Color("24375f"), hinge)
		for h: float in [-1.14, 1.14]:
			box(Vector3(-0.03, h, -s * 0.16), Vector3(0.1, 0.22, 0.3), GOLD, hinge)
		_covers.append(hinge)
	for r in 4:
		var row: Array = RIBBONS[r]
		var ink := Color(row[2])
		var band := pivot(BOOK + X * (FACE - 0.12 + 0.075 * r))
		var out := []
		var reach := (HALF.x if row[0] else HALF.y) + 0.10
		var n := ceili(reach * 2.0 / 0.085)
		for i in n + 1:
			for k in 6:
				var along := lerpf(-reach, reach, i / float(n))
				var across: float = row[1] + (k - 2.5) * WIDE / 6.0
				var p := Vector3(0, along, across) if row[0] else Vector3(0, across, along)
				# A thin dark edge, and a shadow where another ribbon lies over this one: the eye sees which one runs unbroken.
				var shade := 0.0
				for over in r:
					if RIBBONS[over][0] != row[0] and absf(along - float(RIBBONS[over][1])) < WIDE * 0.5 + 0.17:
						shade = 0.62
				v(out, p, 0.088, ink.darkened(maxf(shade, 0.5 if k in [0, 5] else 0.0)), 0.34 if shade == 0.0 and k not in [0, 5] else 0.0)
		part(out, Vector3.ZERO, band)
		_bands.append(band)
	var man := []
	_figure(man)
	_keeper = part(man, BOOK)
	_light = lamp(BOOK + X * -1.0, Color("ffe386"), 0.5, 3.6)


static func _figure(out: Array) -> void:
	for i in 40:
		var h := i / 40.0
		var r := 0.26 * (1.0 - h * 0.75)
		v(out, Vector3(cos(i * 2.4) * r, h * 0.85 - 0.5, sin(i * 2.4) * r), 0.11, Color("f6ecd0"), 0.3)
	disc(out, Vector3(0, 0.46, 0), 0.10, 0.11, Color("e8b48c"), 0.2)
	rim(out, Vector3(0, 0.56, 0), 0.17, 0.08, Color("f6ecd0"), 0.3)
	line(out, Vector3(0, 0.6, 0), Vector3(0, 0.86, 0.04), 0.10, Color("f6ecd0"), 0.3)


func _show(out: Array, time: float) -> void:
	var done := completed >= 0.0
	var age := time - completed if done else -1.0
	for r in 4:
		var row: Array = RIBBONS[r]
		var ink := Color(row[2])
		var gone := time - cut_t[r]
		_bands[r].visible = r in left or gone < 0.05
		if gone < 1.8:       # it falls away in two halves, or burns along its length
			for i in 24:
				var along := lerpf(-HALF.y, HALF.y, i / 23.0)
				var p := Vector3(FACE - 0.1, along, row[1]) if row[0] else Vector3(FACE - 0.1, row[1], along)
				if burnt[r]:
					if absf(along) < gone * 0.8:
						continue
					v(out, BOOK + p, 0.16, FLAME if absf(along) < gone * 0.8 + 0.2 else ink, 1.1 if absf(along) < gone * 0.8 + 0.2 else 0.1)
				else:
					v(out, BOOK + p + Vector3(-0.5 * gone, -2.2 * gone * gone, signf(along) * 0.4 * gone), 0.15 * maxf(0.0, 1.0 - gone / 1.8) + 0.01, ink, 0.1)
	if not left.is_empty():     # only the top ribbon has loose ends, and they stir
		var top := left[0]
		var row: Array = RIBBONS[top]
		for s: int in [-1, 1]:
			var root := BOOK + (Vector3(FACE - 0.16, -HALF.x, row[1] + 0.12 * s) if row[0] else Vector3(FACE - 0.16, row[1] - 0.05 + 0.1 * s, -HALF.y - 0.08))
			for i in 13:       # long, free and stirring: nothing holds this one down
				var sway := 0.035 * i * sin(time * 2.2 + i * 0.35 + s)
				for w in 2:
					v(out, root + Vector3(-0.055 * i, -0.06 * i, sway + 0.045 * s * i + 0.09 * w), 0.11, Color(row[2]).lightened(0.15), 0.45)
		var bow := BOOK + (Vector3(FACE - 0.22, -0.02, row[1]) if row[0] else Vector3(FACE - 0.22, row[1], 0.0))
		for s: int in [-1, 1]:
			for i in 12:
				var a := i * TAU / 12.0
				v(out, bow + Vector3(-0.03, 0.17 * sin(a) + 0.02 * sin(time * 2 + i), s * (0.26 + 0.22 * cos(a))), 0.11, Color(row[2]).lightened(0.2), 0.4)
	var k := time - knit_t
	if knit >= 0 and knit in left and k < num("knit_s"):
		# Cut under another: the gap opens, the ones above it squeeze, and it is whole again.
		var row: Array = RIBBONS[knit]
		var u := k / num("knit_s")
		var gap := sin(u * PI) * 0.16
		var at := _bare(knit) + X * (0.075 * knit - 0.20)
		var dir := Y if row[0] else Z
		for s: int in [-1, 1]:
			for i in 4:
				v(out, at + dir * s * (gap + 0.03 * i), 0.13, Color(row[2]).lightened(0.4), 0.9)
		for r in left:
			if r == knit:
				break
			var over: Array = RIBBONS[r]
			for i in 14:
				var along := lerpf(-HALF.x, HALF.x, i / 13.0)
				var q := Vector3(FACE - 0.2, along, over[1]) if over[0] else Vector3(FACE - 0.2, over[1], along)
				v(out, BOOK + q, 0.12 + 0.07 * sin(u * PI), Color(over[2]), 1.1 * sin(u * PI))
	var knock := maxf(0.0, sin(time * 0.9)) * absf(sin(time * 9.0)) * 0.03      # someone knocks from inside
	knock += 0.05 * absf(sin(time * 40.0)) * maxf(0.0, 0.3 - since(0))
	var open := smoothstep(0.5, 1.6, age) if done else 0.0
	for i in 2:
		var s: int = [-1, 1][i]
		_covers[i].rotation.y = s * (2.2 * open + (knock if left.size() < 4 or knock > 0.0 else 0.0))
	_keeper.visible = done and age > 0.7
	if done:
		var u := smoothstep(0.7, 2.6, age)
		_keeper.position = BOOK + Vector3(-1.3 * u, -0.35 * u + 0.35 * sin(u * PI), 0)
		_keeper.scale = Vector3.ONE * (0.4 + 0.75 * u)
		_keeper.rotation.y = 0.2 * sin(age * 3.0)
		stream(out, BOOK, BOOK + Vector3(-1.6, 1.2, 0), 26, time * 0.7, 0.07, GOLD, 1.0, 0.6)
	_light.light_energy = 0.5 + 2.0 * open
