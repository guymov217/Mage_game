extends "res://scripts/creatures/puzzles/puzzle.gd"
## The missing page. Kind: the property of a material. A dead lamp beside a book under a cracked clasp. The page needs light, the
## clasp needs a blow (or a chill while it is red). Either order; a book opened in the dark shows a black page and falls shut.
const LAMP := Vector3(-1.0, 1.36, -1.35)
const BOOK := Vector3(-1.0, 1.28, 1.05)
const TILT := 0.85
var lit := false
var loose := false
var hot_t := -1e6
var dark_t := -1e6        # the lamp went out
var _loose_t := 0.0
var _root: Node3D
var _cover: Node3D
var _clasp: Node3D
var _fire: OmniLight3D
var _chart: VoxelShape


func _build() -> void:
	targets.assign([LAMP, BOOK])
	overview = Vector3(-1.0, 1.25, -0.1)
	_area(0, LAMP, Vector3(0.9, 1.5, 0.9))
	_area(1, BOOK, Vector3(1.0, 1.3, 1.5))


func riddle() -> String:
	return Loc.t("The page will not show itself in the dark.")


func clues() -> Array[String]:
	if not lit:
		return [Loc.t("Look at what stands beside the book."), Loc.t("A dry wick is only waiting for heat.")]
	return [Loc.t("Look closely at the clasp."), Loc.t("The brass is already cracked. It will not stand a hard blow.")]


func answer() -> Dictionary:
	if completed >= 0.0:
		return {}
	if not lit:
		return {"school": "fire", "form": "bolt", "at": LAMP, "goal": Loc.t("Light the reading lamp with a Fire Bolt.")}
	return {"school": "earth", "form": "bolt", "at": BOOK, "goal": Loc.t("Strike the brass lock with an Earth Bolt.")}


func _strike(slot: int, spec: SpellSpec, _p: Vector3, _v: Vector3) -> void:
	if slot == 0:
		if has(spec, HOT) and not has(spec, WET):
			if not lit:
				lit = true
				sfx("whoosh", LAMP)
				progress()
		elif lit and has(spec, WET + COLD + WIND + ["shadow"]):
			lit = false
			dark_t = d.clock
			miss(Loc.t("The flame went out."))
		else:
			miss(Loc.t("The wick stays cold."))
	elif loose:
		if spec.subject == "light" or spec.payload == "light":
			lit = true      # a light held over the open page is as good as a lamp
		else:
			miss(Loc.t("The book is open, but the page is still black."))
	elif has(spec, BLOW + EDGE) or (d.clock - hot_t < num("hot_s") and has(spec, COLD + WET)):
		loose = true
		_loose_t = d.clock
		sfx("crack", BOOK, 0.8)
		progress()
		if not lit:
			miss(Loc.t("The book is open, but the page is still black."))
	elif has(spec, HOT):
		hot_t = d.clock
		miss(Loc.t("The clasp glows, but it holds."))
	else:
		sfx("tick", BOOK)
		miss(Loc.t("The clasp only rattled."))
	if lit and loose:
		finish()
		sfx("bell", BOOK)


func _paint_room() -> void:
	pedestal(Vector3(LAMP.x, 0.86, LAMP.z), 0.74)
	for h: float in [0.94, 1.84]:
		box(Vector3(LAMP.x, h, LAMP.z), Vector3(0.72, 0.11, 0.72), GOLD)
	for i in 3:
		box(LAMP + Y * (0.56 + 0.12 * i), Vector3(0.62 - i * 0.2, 0.12, 0.62 - i * 0.2), BRASS)
	for x: float in [-0.28, 0.28]:
		for z: float in [-0.28, 0.28]:
			box(LAMP + Vector3(x, 0.03, z), Vector3(0.06, 0.8, 0.06), GOLD)
	box(LAMP + Y * -0.27, Vector3(0.36, 0.24, 0.36), Color("e8dcc0"))
	box(LAMP + Y * -0.08, Vector3(0.07, 0.16, 0.07), DARK)
	_fire = lamp(LAMP, Color("ffae43"), 3.2, 4.6)

	pedestal(Vector3(BOOK.x + 0.12, 0.82, BOOK.z), 0.8)
	_root = pivot(BOOK)
	_root.rotation.z = TILT
	box(Vector3(0, -0.15, 0), Vector3(1.16, 0.09, 1.46), Color("703c34"), _root)
	box(Vector3(-0.57, -0.06, 0), Vector3(0.07, 0.2, 1.46), GOLD, _root)
	box(Vector3(0, -0.02, 0), Vector3(0.98, 0.17, 1.2), IVORY, _root)
	box(Vector3(0, -0.10, 0), Vector3(1.06, 0.05, 1.3), Color("7d2b3d"), _root)
	box(Vector3(-0.52, -0.01, 0.35), Vector3(0.16, 0.02, 0.2), Color("ffe9b8"), _root, 0.2)      # the corner that sticks out
	_chart = part(_map(), Vector3(0, 0.085, 0), _root)
	_cover = pivot(Vector3(0, 0.1, -0.64), _root)
	box(Vector3(0, 0, 0.64), Vector3(1.06, 0.06, 1.3), Color("8f3046"), _cover)
	for x: float in [-0.44, 0.44]:
		for z: float in [0.12, 1.16]:
			box(Vector3(x, 0.02, z), Vector3(0.17, 0.07, 0.2), GOLD, _cover)
	var crest := []
	rim(crest, Vector3(0, 0.05, 0.56), 0.27, 0.055, GOLD, 0.2)
	for i in 8:
		line(crest, Vector3(0, 0.05, 0.56), Vector3(0, 0.05, 0.56) + Z.rotated(Y, i * PI / 4) * 0.19, 0.045, GOLD, 0.2)
	part(crest, Vector3.ZERO, _cover)
	_clasp = pivot(Vector3(0, 0.12, 0.45), _root)
	box(Vector3(0, 0.05, 0.02), Vector3(0.30, 0.09, 0.58), Color("d99a3c"), _clasp)
	box(Vector3(0, 0.07, 0.14), Vector3(0.40, 0.10, 0.18), Color("d99a3c"), _clasp)
	box(Vector3(0, -0.07, 0.30), Vector3(0.30, 0.26, 0.07), Color("d99a3c"), _clasp)
	# The crack across it, black and jagged: the brass is weak here.
	var crack := []
	for i in 9:
		v(crack, Vector3(-0.17 + i * 0.043, 0.105, -0.06 + 0.05 * (i % 2) + 0.012 * i), 0.047, DARK)
	part(crack, Vector3.ZERO, _clasp)



func _map() -> Array:
	var out := []
	for i in 7:
		line(out, Vector3(0.40 - i * 0.12, 0, -0.5), Vector3(0.40 - i * 0.12, 0, 0.42 - 0.07 * (i % 3)), 0.032, Color("4b3d63"))
	line(out, Vector3(-0.35, 0.02, -0.4), Vector3(0.05, 0.02, 0.0), 0.05, GOLD, 1.0)
	line(out, Vector3(0.05, 0.02, 0.0), Vector3(0.3, 0.02, 0.38), 0.05, GOLD, 1.0)
	rim(out, Vector3(0.3, 0.02, 0.38), 0.09, 0.05, FLAME, 1.0)
	return out


func _show(out: Array, time: float) -> void:
	_fire.light_energy = (3.2 + 0.3 * sin(time * 12.0)) if lit else 0.0
	if lit:
		flame(out, LAMP + Y * -0.02, 1.15, time)
	else:
		puff(out, LAMP + Y * 0.1, d.clock - dark_t, 1.6, 12, SMOKE, 0.9)
		if since(0) < 1.0:
			puff(out, LAMP, since(0), 1.0, 7, SMOKE, 0.5)
	_clasp.visible = not loose
	var heat := clampf(1.0 - (time - hot_t) / num("hot_s"), 0.0, 1.0)
	if not loose and heat > 0.0:
		var at := _root.to_global(Vector3(0, 0.24, 0.45))
		for i in 26:
			var p := Vector3(-0.17 + 0.07 * (i % 6), 0.24, 0.22 + 0.11 * (i / 6))
			v(out, _root.transform * p, 0.075, Color("ff3b1c").lerp(Color("ffb04a"), 0.5 * heat), 1.5 * heat)
		stream(out, at, at + Y * 0.8, 5, time * 0.5, 0.05 * heat, SMOKE)
	var jolt := maxf(0.0, 0.5 - since(1))
	_clasp.position.y = 0.12 + (0.05 * absf(sin(time * 40.0)) * jolt if not loose else 0.0)
	var open := 0.0
	if loose:
		burst(out, BOOK + Vector3(-0.3, 0.3, 0.4), time - _loose_t, 0.9, 24, Color("d99a3c"), 1.3, 0.25)
		if completed >= 0.0:
			open = smoothstep(0.0, 0.9, time - completed)
		else:
			var u := fposmod(time - _loose_t, num("peek_s"))
			open = 0.34 * smoothstep(0.0, 0.6, u) * (1.0 - smoothstep(1.6, 1.8, u))
			if open > 0.05:       # black, whatever is written there
				for i in 24:
					v(out, _root.transform * Vector3(-0.42 + 0.12 * (i % 8), 0.12 + 0.03 * sin(time * 5.0 + i), 0.05 + 0.2 * (i / 8)), 0.12, Color("0c0a14"))
	_cover.rotation.x = -2.75 * open
	_chart.visible = completed >= 0.0
	if completed >= 0.0:
		var u := clampf((time - completed - 0.8) / 2.0, 0.0, 1.0)
		_chart.position.y = 0.085 + 0.75 * smoothstep(0.0, 1.0, u)
		_chart.scale = Vector3.ONE * (1.0 + 0.5 * u)
		stream(out, BOOK + Y * 0.4, LAMP + Y * 0.5, 9, time * 0.8, 0.06, GOLD, 1.0, 0.4)
