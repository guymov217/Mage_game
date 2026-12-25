extends "res://scripts/creatures/puzzles/puzzle.gd"
## The frozen dial. Kind: an open circuit. The storm rod is alive: every few seconds a spark runs down its copper rail and dies at a
## dry trough. Something in the trough must carry charge, and then the rod needs a real bolt.
const ROD := Vector3(0.6, 1.75, 2.25)
const TROUGH := Vector3(0.6, 0.62, 0.55)
const DIAL := Vector3(0.95, 1.95, -1.6)
const NEAR := Vector3(0.6, 0.72, 1.15)    # the plate on the rod's side of the gap
const FAR := Vector3(0.6, 0.72, -0.05)    # the plate on the dial's side
const COPPER := Color("c9713c")
var fill := "dry"          # dry, wet, ice, metal
var fill_t := -1e6
var surge_t := -1e6        # a real bolt struck the rod
var surge_through := false
var jump_t := -1e6         # lightning on the dial itself
var steam_t := -1e6
var _hands: Array[Node3D] = []
var _rime: VoxelShape
var _face: OmniLight3D


func _build() -> void:
	targets.assign([ROD, TROUGH, DIAL])
	overview = Vector3(0.7, 1.25, 0.1)
	_area(0, ROD, Vector3(0.8, 2.6, 0.8))
	_area(1, TROUGH, Vector3(1.0, 0.9, 1.7))
	_area(2, DIAL, Vector3(0.6, 2.0, 2.0))


func closed() -> bool:
	return fill in ["wet", "metal"]


func clues() -> Array[String]:
	if not closed():
		return [Loc.t("Follow the spark and see where it dies."), Loc.t("Something must carry the charge across the gap.")]
	return [Loc.t("Now the spark reaches the dial, but it is weak."), Loc.t("The rod is waiting for a far stronger charge.")]


func answer() -> Dictionary:
	if completed >= 0.0:
		return {}
	if fill == "dry":
		return {"school": "water", "form": "bolt", "at": TROUGH, "goal": Loc.t("Fill the dry trough with a Water Bolt.")}
	if fill == "ice":
		return {"school": "fire", "form": "bolt", "at": TROUGH, "goal": Loc.t("Melt the ice with a Fire Bolt.")}
	return {"school": "lightning", "form": "bolt", "at": ROD, "goal": Loc.t("Strike the brass rod with a Lightning Bolt.")}


func _pour(what: String) -> void:
	var was := closed()
	fill = what
	fill_t = d.clock
	if closed() and not was:
		progress()
	elif not closed():
		miss()


func _strike(slot: int, spec: SpellSpec, _p: Vector3, _v: Vector3) -> void:
	var charge := has(spec, ["lightning"])
	if charge and (slot == 0 or (slot == 1 and closed())):
		surge_t = d.clock
		surge_through = closed()
		sfx("zap", ROD if slot == 0 else TROUGH)
		if closed():
			finish()
			sfx("thunder", DIAL, 0.6)
		else:
			miss()
	elif slot == 2:
		if charge:
			jump_t = d.clock     # the hands leap, and there is nothing behind them to keep them going
			sfx("zap", DIAL)
		miss()
	elif slot == 0:
		miss()
	elif has(spec, ["metal"]):
		_pour("metal")
	elif has(spec, WET):
		if fill != "metal":
			_pour("wet")
	elif has(spec, COLD):
		if fill != "metal":
			_pour("ice")
	elif has(spec, ["fire", "light"]):
		if fill == "ice":
			_pour("wet")
		elif fill == "wet" and has(spec, ["fire"]):
			steam_t = d.clock
			_pour("dry")
		else:
			miss()
	else:
		miss()


func _paint_room() -> void:
	var out := []
	stand(out, ROD, 0.55, 0.62)
	stand(out, DIAL + X * 0.25, 0.75, 0.80)
	# The rod: brass, a ball on top, three collars, forks that spit the spark.
	line(out, Vector3(ROD.x, 0.6, ROD.z), Vector3(ROD.x, 2.55, ROD.z), 0.13, GOLD, 0.1)
	for h: float in [0.95, 1.45, 1.95]:
		rim(out, Vector3(ROD.x, h, ROD.z), 0.16, 0.09, COPPER)
	disc(out, Vector3(ROD.x, 2.70, ROD.z), 0.12, 0.13, Color("ffe386"), 0.4)
	rim(out, Vector3(ROD.x, 2.70, ROD.z), 0.21, 0.11, GOLD, 0.2, X)
	# Copper from the rod to the trough, and from the trough to the dial.
	for w: float in [-0.05, 0.05]:
		line(out, Vector3(0.6 + w, 0.72, ROD.z - 0.1), NEAR + X * w, 0.1, COPPER, 0.1)
		line(out, FAR + X * w, Vector3(0.6 + w, 0.72, DIAL.z), 0.1, COPPER, 0.1)
		line(out, Vector3(0.6 + w, 0.72, DIAL.z), DIAL + Vector3(-0.2 + w, -0.7, 0), 0.1, COPPER, 0.1)
	for plate: Vector3 in [NEAR, FAR]:
		slab(out, plate, Vector3(0.5, 0.42, 0.1), 0.1, COPPER, GOLD)
	part(out)
	# The stone trough: open to the player, with a pale waterline.
	pedestal(Vector3(TROUGH.x, 0.42, TROUGH.z), 0.9, Color("55618f"))
	box(Vector3(TROUGH.x, 0.47, TROUGH.z), Vector3(0.9, 0.1, 1.36), Color("8d94ad"))
	box(Vector3(TROUGH.x + 0.42, 0.63, TROUGH.z), Vector3(0.1, 0.36, 1.36), Color("8d94ad"))
	box(Vector3(TROUGH.x - 0.42, 0.55, TROUGH.z), Vector3(0.1, 0.18, 1.36), Color("8d94ad"))
	box(Vector3(TROUGH.x + 0.365, 0.70, TROUGH.z), Vector3(0.02, 0.035, 1.05), Color("dfe9f2"), null, 0.3)
	# The dial.
	box(DIAL + X * 0.12, Vector3(0.14, 1.55, 1.55), BLUE)
	var face := []
	rim(face, DIAL, 0.92, 0.13, GOLD, 0.1, X)
	rim(face, DIAL + X * 0.02, 0.78, 0.08, BRASS, 0.0, X)
	for i in 12:
		var ray := Y.rotated(X, i * TAU / 12)
		v(face, DIAL + ray * 0.66 + X * -0.02, 0.13 if i % 3 == 0 else 0.07, IVORY, 0.3)
	part(face)
	for i in 2:
		var hand := pivot(DIAL + X * (-0.06 - 0.05 * i))
		box(Y * (0.24 if i else 0.31), Vector3(0.05, 0.48 if i else 0.64, 0.08), Color("ffda57") if i else GOLD, hand, 0.3)
		_hands.append(hand)
	box(DIAL + X * -0.1, Vector3(0.12, 0.16, 0.16), GOLD)
	var rime := []
	for i in 60:
		var a := i * 2.4
		var r := 0.9 * sqrt(fposmod(i * 0.618, 1.0))
		v(rime, Vector3(-0.12, sin(a) * r, cos(a) * r), 0.10 + 0.05 * (i % 3), FROST if i % 2 else Color("8fd3ef"), 0.1)
	_rime = part(rime, DIAL)
	_face = lamp(DIAL + X * -0.9, Color("ffe9a8"), 0.0, 4.0)


func _show(out: Array, time: float) -> void:
	var done := completed >= 0.0
	var age := time - completed if done else 0.0
	match fill:
		"wet":
			for i in 30:
				v(out, Vector3(TROUGH.x - 0.32 + 0.13 * (i % 6), 0.69 + 0.015 * sin(time * 3 + i), TROUGH.z - 0.46 + 0.23 * (i / 6)), 0.2, WATER.lightened(0.15 * (i % 2)), 0.35)
		"ice":
			for i in 30:
				v(out, Vector3(TROUGH.x - 0.32 + 0.13 * (i % 6), 0.70 + 0.05 * (i % 2), TROUGH.z - 0.46 + 0.23 * (i / 6)), 0.21, FROST, 0.15)
		"metal":
			for i in 22:
				v(out, Vector3(TROUGH.x - 0.12 + 0.12 * (i % 3), 0.74 + 0.03 * (i % 2), lerpf(NEAR.z, FAR.z, (i / 3) / 7.0)), 0.17, Color("9fb3c8"), 0.1)
	puff(out, TROUGH + Y * 0.2, time - steam_t, 1.8, 24, Color("e8f2f8"), 1.3)
	if fill == "wet":
		puff(out, TROUGH + Y * 0.2, time - fill_t, 0.8, 14, WATER, 0.9)

	# The idle spark: the whole clue. It runs from the rod and shows how far a charge gets.
	var big := time - surge_t < 1.2
	var beat := (time - surge_t) / 1.2 if big else fposmod(time, 3.0) / 1.5
	var size := 0.10 if big else 0.055
	var top := Vector3(ROD.x, 2.7, ROD.z)
	v(out, top, 0.2 + 0.05 * sin(time * 20.0), SPARK, 1.0)
	if big:
		zap(out, top + Y * 1.6, top, time, SPARK, 0.09)
	if beat < 1.0 and not done:
		var a := Vector3(ROD.x, 0.76, ROD.z)
		var b := NEAR + Y * 0.06
		if beat < 0.25:
			zap(out, top, a, time, SPARK, size)
		elif beat < 0.5:
			zap(out, a, a.lerp(b, (beat - 0.25) * 4.0), time, SPARK, size)
		elif closed():
			zap(out, b, b.lerp(DIAL + Y * -0.7, (beat - 0.5) * 2.0), time, SPARK, size)
		elif fill == "ice":       # it skids off the ice and out of the trough
			zap(out, b, b.lerp(TROUGH + Vector3(-0.7, 0.9, 0.0), (beat - 0.5) * 2.0), time, Color("9fecff"), size)
		else:                     # it fizzles between the plates
			burst(out, b + Z * -0.08, (beat - 0.5) * 1.2, 0.6, 22 if big else 12, SPARK, 0.8 if big else 0.45, 1.2)
	var twitch := 0.0
	if closed() and not done:
		twitch = 0.16 * maxf(0.0, sin(clampf((fposmod(time, 3.0) - 1.4) / 0.8, 0.0, 1.0) * PI))
	twitch += 0.9 * maxf(0.0, 1.0 - (time - jump_t) / 0.9) * absf(sin((time - jump_t) * 9.0)) if time > jump_t else 0.0
	_hands[0].rotation.x = 0.5 - twitch - (age * 2.2 if done else 0.0)
	_hands[1].rotation.x = -1.9 - twitch * 0.5 - (age * 0.5 if done else 0.0)
	_rime.visible = not done or age < 0.35
	_face.light_energy = 2.2 * smoothstep(0.2, 1.0, age) if done else 0.0
	if done:
		burst(out, DIAL + X * -0.2, age - 0.3, 1.2, 60, FROST, 1.7, 0.4)
		zap(out, NEAR, FAR, time, SPARK, 0.07)
		zap(out, FAR, DIAL + Y * -0.7, time, SPARK, 0.07)
		for i in 12:
			var u := clampf(age * 1.4 - i * 0.12, 0.0, 1.0)
			var ray := Y.rotated(X, i * TAU / 12)
			v(out, DIAL + ray * (0.66 + 0.75 * u) + X * (-0.1 - 0.6 * u), 0.13 * minf(u * 4.0, 1.0) + 0.01, Color("ffe386"), 1.3)
