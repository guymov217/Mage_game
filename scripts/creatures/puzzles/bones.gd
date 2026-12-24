extends "res://scripts/creatures/puzzles/puzzle.gd"
## The bone bird. Kind: what is missing. The bones nearly make a bird and fall apart. Something to hold them together, something on
## the wings to catch the air, then air: nothing moves down here.
const PERCH := Vector3(0.3, 2.05, 0.5)
const NEST := Vector3(1.9, 3.9, -1.7)
const CORD := Vector3(1.6, 3.3, 0.5)
const BIG := 1.3                       # the bird, against the size its bones were drawn at
const BONE := Color("e9dcc0")
const PLUME := [Color("1fb7c4"), Color("2f7be0"), Color("ff9d4d")]
enum {PILE, BARE, FEATHERED}
var state := PILE
var grip_t := -1e6         # telekinesis holds the bones for a while
var fall_t := -1e6         # it tried to fly on bare ribs
var moss_t := -1e6
var heavy_t := -1e6        # metal feathers
var float_t := -1e6
var _grow_t := 0.0
var _bird: Node3D
var _wings: Array[Node3D] = []
var _plumes: Array[VoxelShape] = []
var _nest: OmniLight3D


func _build() -> void:
	targets.assign([PERCH])
	overview = Vector3(0.7, 1.9, 0)
	_area(0, PERCH + Y * 0.1, Vector3(1.1, 1.7, 2.4))


func clues() -> Array[String]:
	match state:
		PILE: return [Loc.t("Watch what the bones try to do."), Loc.t("They need something that will hold them together.")]
		BARE: return [Loc.t("Look at its wings."), Loc.t("Bare bones cannot hold air. Something has to grow on them.")]
	return [Loc.t("Look at the cloth strips. Nothing stirs them."), Loc.t("The wings are ready. The air is not.")]


func answer() -> Dictionary:
	if completed >= 0.0:
		return {}
	match state:
		PILE: return {"school": "necromancy", "form": "bolt", "at": PERCH, "goal": Loc.t("Awaken the bones with a Necromancy Bolt.")}
		BARE: return {"school": "life", "form": "bolt", "at": PERCH, "goal": Loc.t("Give the bird wings with a Life Bolt.")}
	return {"school": "air", "form": "bolt", "at": PERCH, "goal": Loc.t("Lift the bird with an Air Bolt.")}


func held() -> bool:
	return state == PILE and d.clock - grip_t < num("grip_s")


func _strike(_slot: int, spec: SpellSpec, _p: Vector3, _v: Vector3) -> void:
	var wind := has(spec, WIND)
	if state == PILE and has(spec, ["necromancy", "animation"]):
		state = BARE
		sfx("scrape", PERCH)
		progress()
	elif state == BARE and has(spec, ["life", "nature", "beasts"]):
		state = FEATHERED
		_grow_t = d.clock
		progress()
	elif state == FEATHERED and (wind or has(spec, ["levitation"])):
		finish()
		sfx("whoosh", PERCH, 0.8)
	else:
		if state == PILE and has(spec, ["telekinesis"]):
			grip_t = d.clock
		elif state == PILE and has(spec, GROWTH):
			moss_t = d.clock
		elif state == BARE and wind:
			fall_t = d.clock
		elif state == BARE and has(spec, ["levitation"]):
			float_t = d.clock
		elif state == BARE and has(spec, ["metal"]):
			heavy_t = d.clock
		miss()


func _paint_room() -> void:
	var out := []
	stand(out, PERCH, 0.75, PERCH.y - 0.65, Color("49557b"))
	rim(out, PERCH + Y * -0.57, 0.72, 0.13, Color("6b4b35"))
	rim(out, PERCH + Y * -0.49, 0.80, 0.12, Color("80603f"))
	line(out, PERCH + Vector3(0, -0.45, -0.55), PERCH + Vector3(0, -0.45, 0.55), 0.10, Color("80603f"))
	# What it has lost: three great feathers stuck in the rim, the last of a coat.
	for i in 3:
		var root := PERCH + Vector3(-0.35 + 0.1 * i, -0.45, [-0.75, 0.72, 0.95][i])
		var tip := root + Vector3(-0.1, [0.75, 0.85, 0.55][i], [-0.45, 0.25, 0.65][i])
		line(out, root, tip, 0.05, IVORY, 0.3)
		for k in 8:
			var u := 0.25 + 0.75 * k / 7.0
			for s: float in [-1.0, 1.0]:
				for w in 2:
					v(out, root.lerp(tip, u) + Vector3(-0.02, -0.03 * w, s * (0.05 + 0.06 * w) * (1.15 - 0.8 * absf(u - 0.55))), 0.085, PLUME[(i + w) % 3], 0.35)
	# Its real nest, high on a bracket, warm and empty.
	for i in 3:
		rim(out, NEST + Y * (-0.12 + 0.1 * i), 0.42 + 0.06 * i, 0.12, Color("80603f") if i % 2 else Color("6b4b35"))
	disc(out, NEST + Y * -0.2, 0.4, 0.14, Color("6b4b35"))
	line(out, NEST + Y * -0.3, NEST + Vector3(0.9, -1.1, -0.2), 0.14, BRASS)
	line(out, NEST + Y * -0.26, NEST + Vector3(1.1, -0.2, -0.2), 0.14, BRASS)
	line(out, NEST + Vector3(1.0, -3.7, -0.2), NEST + Vector3(1.0, 0.9, -0.2), 0.2, Color("49557b"))
	line(out, NEST + Vector3(1.0, 0.9, -0.2), NEST + Vector3(0, 0.95, 0), 0.12, BRASS)
	rim(out, NEST + Y * 0.72, 0.16, 0.10, GOLD, 0.5)
	disc(out, NEST + Y * 0.60, 0.10, 0.12, Color("ffe386"), 1.2)
	for s: float in [CORD.z - 2.0, CORD.z + 2.0]:
		line(out, Vector3(CORD.x, 0.1, s), Vector3(CORD.x, CORD.y + 0.1, s), 0.13, Color("49557b"))
		v(out, Vector3(CORD.x, CORD.y + 0.25, s), 0.2, GOLD, 0.3)
	for i in 41:
		v(out, Vector3(CORD.x, CORD.y - 0.16 + 0.16 * pow((i - 20) / 20.0, 2.0), CORD.z - 2.0 + 0.1 * i), 0.06, Color("6b4b35"))
	part(out)
	_nest = lamp(NEST + Y * 0.4, Color("ffcf72"), 1.5, 2.6)
	_bird = pivot(PERCH)
	_bird.scale = Vector3.ONE * BIG
	var body := []
	for i in 7:       # spine and ribs, seen from the front: the chest faces the player
		v(body, Vector3(0.10, -0.30 + i * 0.1, 0), 0.10, BONE)
	for i in 3:
		rim(body, Vector3(0.0, -0.12 + i * 0.15, 0), 0.17 - 0.02 * i, 0.055, BONE)
	disc(body, Vector3(-0.02, 0.52, 0), 0.13, 0.10, BONE, 0.0, X)
	for s: float in [-0.07, 0.07]:
		v(body, Vector3(-0.09, 0.55, s), 0.07, DARK)
	for i in 5:
		v(body, Vector3(-0.12 - 0.07 * i, 0.48 - 0.015 * i, 0), 0.085 - 0.01 * i, Color("ffb35c"))
	for s: float in [-0.1, 0.1]:
		line(body, Vector3(0, -0.3, s), Vector3(-0.02, -0.46, s), 0.05, BONE)
	part(body, Vector3.ZERO, _bird)
	var coat := []
	for i in 60:
		var h := i / 60.0
		var r := 0.23 * sin(PI * (0.2 + 0.7 * h))
		v(coat, Vector3(cos(i * 2.4) * r, -0.32 + 0.75 * h, sin(i * 2.4) * r), 0.12, PLUME[2] if cos(i * 2.4) < -0.4 else PLUME[i % 2], 0.2)
	for i in 14:
		v(coat, Vector3(0.1 + 0.03 * i, -0.35 - 0.04 * i, 0.05 * (i % 3 - 1)), 0.11, PLUME[i % 2], 0.2)
	for i in 5:
		v(coat, Vector3(0.03 * i, 0.66 + 0.05 * i, 0), 0.08, PLUME[1], 0.4)
	_plumes.append(part(coat, Vector3.ZERO, _bird))
	for s: int in [-1, 1]:
		var wing := pivot(Vector3(0.05, 0.22, s * 0.16), _bird)
		var bones := []
		line(bones, Vector3.ZERO, Vector3(0, 0.12, s * 0.45), 0.07, BONE)
		line(bones, Vector3(0, 0.12, s * 0.45), Vector3(0, 0.02, s * 0.95), 0.06, BONE)
		for i in 4:
			line(bones, Vector3(0, 0.1 - 0.02 * i, s * (0.3 + 0.2 * i)), Vector3(0, -0.22 - 0.02 * i, s * (0.36 + 0.24 * i)), 0.035, BONE)
		part(bones, Vector3.ZERO, wing)
		var plumes := []
		for i in 9:
			for k in 5:
				v(plumes, Vector3(-0.02, 0.12 - 0.095 * k, s * (0.08 + 0.115 * i + 0.02 * k)), 0.125, PLUME[(i + k) % 2] if k < 4 else PLUME[2], 0.25)
		_plumes.append(part(plumes, Vector3.ZERO, wing))
		_wings.append(wing)


func _show(out: Array, time: float) -> void:
	var done := completed >= 0.0
	var age := time - completed if done else 0.0
	var whole := state != PILE or held()
	_bird.visible = whole
	var grown := smoothstep(0.0, 0.8, time - _grow_t) if state == FEATHERED else 0.0
	for shape in _plumes:
		shape.visible = grown > 0.02
		shape.scale = Vector3.ONE * maxf(0.05, grown)
	if not whole:       # the bones rise, nearly find their places, and drop
		var u := fposmod(time, 4.5) / 4.5
		var rise := smoothstep(0.35, 0.62, u) * (1.0 - smoothstep(0.72, 0.78, u))
		for i in 30:
			var a := i * 2.4
			var heap := PERCH + Vector3(cos(a) * 0.55 * sqrt(i / 30.0), -0.43 + 0.05 * (i % 3), sin(a) * 0.55 * sqrt(i / 30.0))
			var s := 1.0 if i % 2 else -1.0
			var goal := PERCH + Vector3(0.05, -0.3 + 0.13 * (i % 7), 0.0) if i < 12 else PERCH + Vector3(0.05, 0.24 + 0.1 * sin((i - 12) * 0.3), s * (0.15 + 0.05 * (i - 12)))
			var shake := 0.012 * sin(time * 31.0 + i) * float(rise > 0.0 or since(0) < 0.5)
			v(out, heap.lerp(goal, rise * 0.88) + Vector3(shake, 0, shake), 0.11 if i % 3 else 0.15, BONE, 0.35)
		# The skull and two long wing bones lie on top, so the heap is plainly what is left of a bird.
		var skull := PERCH + Vector3(-0.35, -0.05, 0.0).lerp(Vector3(-0.02, 0.72, 0.0), rise) + X * 0.012 * sin(time * 31.0) * float(rise > 0.0)
		disc(out, skull, 0.23, 0.11, BONE, 0.4, X)
		v(out, skull + Vector3(0.12, 0.05, 0), 0.32, BONE, 0.35)
		for s: float in [-0.11, 0.11]:
			v(out, skull + Vector3(-0.09, 0.05, s), 0.12, DARK)
		for i in 4:
			v(out, skull + Vector3(-0.12 - 0.05 * i, -0.08 - 0.055 * i, 0), 0.15 - 0.022 * i, Color("ffa23c"), 0.4)
		for s: float in [-1.0, 1.0]:
			var elbow := PERCH + Vector3(-0.1, -0.30, s * 0.40).lerp(Vector3(0.05, 0.48, s * 0.70), rise)
			var tip := PERCH + Vector3(-0.2, 0.12, s * 1.25).lerp(Vector3(0.05, 0.30, s * 1.5), rise)
			line(out, elbow, tip, 0.10, BONE, 0.4)
			for i in 3:
				line(out, elbow.lerp(tip, 0.3 + 0.3 * i), elbow.lerp(tip, 0.3 + 0.3 * i) + Vector3(0, -0.36 * rise - 0.02, s * 0.16), 0.06, BONE, 0.2)
		var moss := (1.0 - smoothstep(5.0, 7.0, time - moss_t)) * smoothstep(0.0, 0.5, time - moss_t)
		for i in 24:
			v(out, PERCH + Vector3(cos(i * 2.4) * 0.45 * sqrt(i / 24.0), -0.34, sin(i * 2.4) * 0.45 * sqrt(i / 24.0)), 0.12 * moss + 0.002, Color("6fae4a"), 0.1)
	var pose := PERCH
	var roll := 0.0
	var spread := 0.15 + 0.10 * sin(time * 1.4)        # folded, breathing
	if held():
		pose += Y * 0.05 * sin(time * 6.0)
		roll = 0.06 * sin(time * 9.0)
		stream(out, PERCH + Y * -0.4, PERCH + Y * 0.8, 8, time * 0.8, 0.06, Color("c69aff"), 1.0)
	if state == FEATHERED and not done:
		spread = 0.95 + 0.05 * sin(time * 1.4)          # held wide open, waiting: the air is dead
	var tumble := (time - fall_t) / num("fall_s")
	if tumble > 0.0 and tumble < 1.0:
		pose += Vector3(0.3, 0.45 - 1.1 * tumble, 0.0) * sin(tumble * PI)
		roll = tumble * TAU
		spread = 0.9
		stream(out, PERCH + Vector3(-1.4, 0, 0), PERCH + Vector3(1.3, 0.1, 0), 16, time * 1.6, 0.06, Color("dff4ff"), 0.6)     # straight through the ribs
	var lift := (time - float_t) / 3.0
	if lift > 0.0 and lift < 1.0:
		pose += Y * 0.7 * sin(lift * PI)
		spread = 0.5 + 0.4 * sin(time * 12.0)
	var load := time - heavy_t
	if load < 1.8:
		spread = lerpf(0.9, -0.5, clampf(load, 0.0, 1.0))
		for i in 12:
			v(out, PERCH + Vector3(-0.15, 0.2 - 1.3 * maxf(0.0, load - 0.7) - 0.05 * (i % 3), 0.17 * (i - 5.5)), 0.13 if load < 1.6 else 0.02, Color("9fb3c8"), 0.1)
	if done:
		var u := clampf((age - 0.3) / 2.6, 0.0, 1.0)
		var circle := Vector3(-1.2 * sin(u * PI), 1.3 * sin(u * PI * 0.5), 1.9 * sin(u * TAU))
		pose = PERCH.lerp(NEST + Y * 0.35, smoothstep(0.0, 1.0, u)) + circle * (1.0 - u)
		spread = 0.6 + 0.6 * sin(time * 16.0) * (1.0 - u) if u < 1.0 else 0.15
		roll = -0.35 * sin(u * TAU)
		stream(out, PERCH + Vector3(-1.4, -0.4, 0), PERCH + Vector3(1.2, 1.6, 0), 22, time * 1.2, 0.07, Color("dff4ff"), 0.8)
		if u >= 1.0:
			puff(out, NEST + Y * 0.5, fposmod(age, 1.6), 1.6, 14, Color("ffe386"), 1.0, 1.0)
	_bird.position = pose
	_bird.rotation.x = roll
	for i in 2:
		_wings[i].rotation.x = ([-1, 1][i] as int) * (1.15 - 1.35 * spread) * 1.0
	# Strips of cloth on a cord behind the perch. They hang dead still until there is wind.
	var gust := maxf(0.0, 1.0 - since(0) / 1.5) if touched.has(0) and has(touched[0].spec, WIND) else 0.0
	if done:
		gust = 1.0
	for i in 8:
		var z := CORD.z - 1.75 + 0.5 * i
		var root := Vector3(CORD.x, CORD.y - 0.16 + 0.05 * absf(i - 3.5), z)
		for k in 9:
			var blow := gust * k
			v(out, root + Vector3(0.10 * blow + 0.03 * gust * sin(time * 14 + k), -0.10 * k + 0.055 * blow, 0.03 * blow), 0.125, Color("c2435c") if i % 2 else Color("e0b45e"), 0.15)
