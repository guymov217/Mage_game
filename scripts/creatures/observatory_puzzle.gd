extends Node3D
## A living sundial and a pressure vessel in the observatory. The spell
## executor owns the swept contacts, including sustained Beam pulses.
const Instruments := preload("res://scripts/creatures/observatory_instruments.gd")
const FOUNTAIN := Vector3(-0.22, 1.36, -1.88)
const FORK := Vector3(-0.22, 1.63, 1.88)
const LENS_L := Vector3(-0.22, 1.68, -1.88)
const LENS_R := Vector3(-0.22, 1.68, 1.88)
const JAR := Vector3(1.7, 1.56, 0)
const PULSES := 3
const PAYOFF := 2.20

var d: CreatureDirector
var phase := 0
var library := false
var frost := false
var completed := -1.0
var opened := -1.0
var targets: Array[Vector3] = []
var progress: Array[int] = [0, 0]
var _art: Instruments
var _next_flash := 0.0
var _next_pulse := 0.0


func start(owner_trial: CreatureDirector) -> void:
	d = owner_trial
	frost = d.activity == "frost"
	targets.assign([FOUNTAIN, FORK] if frost else [LENS_L, LENS_R, JAR])
	for i in targets.size():
		_target(i)
	if not d.yard.headless:
		_art = Instruments.new()
		add_child(_art)
		# Moving multimeshes receive their first pose on the next physics tick.
		_art.build(frost, targets)


func _target(slot: int) -> void:
	var socket := Area3D.new()
	socket.collision_layer = SpellLayers.LAYER_SPELL
	socket.collision_mask = 0
	socket.set_meta("lesson_target", slot)
	var shape := CollisionShape3D.new()
	var volume := CylinderShape3D.new()
	volume.radius = 0.85 if slot != 2 else 0.78
	volume.height = 1.74 if slot != 2 else 1.94
	shape.shape = volume
	socket.add_child(shape)
	add_child(socket)
	socket.position = targets[slot]
	# A wizard can walk around the instruments, but not stand in the plinth.
	var base := StaticBody3D.new()
	base.collision_layer = VoxelPart.LAYER_WORLD
	base.collision_mask = 0
	var foot := CollisionShape3D.new()
	var stone := CylinderShape3D.new()
	stone.radius = 0.57
	stone.height = 0.64
	foot.shape = stone
	base.add_child(foot)
	add_child(base)
	base.position = Vector3(socket.position.x, stone.height * 0.5, socket.position.z)


func focus() -> Vector3:
	return targets[mini(phase, targets.size() - 1)]


func lesson() -> Dictionary:
	if completed >= 0.0:
		return {}
	if frost:
		if phase == 0:
			return {"school": "ice", "bolt": true, "goal": Loc.t("Freeze the fountain with an Ice Bolt.")}
		return {"school": "lightning", "bolt": true, "goal": Loc.t("Power the brass fork with a Lightning Bolt.")}
	if phase < 2:
		return {"school": "lightning", "bolt": false, "beam": true,
				"goal": Loc.t("Keep a Lightning Beam on the left lens.") if phase == 0 else Loc.t("Keep a Lightning Beam on the right lens.")}
	return {"school": "fire", "payload": "water", "bolt": true, "combo": true,
			"goal": Loc.t("Hit the cracked jar with a Fire + Water Bolt.")}


func wall(_field: Dictionary) -> void:
	# A defensive wall can block a shot but cannot charge a lens.
	pass


func hit(slot: int, spec: SpellSpec) -> void:
	if completed >= 0.0 or spec == null or spec.backfire or spec.quality == RecognitionResult.Quality.CRUMBLE:
		return
	if slot != phase or not _fits(spec):
		if d.clock >= _next_flash:
			d.flash(focus(), Color("ffc66c"), 0.18)
			_next_flash = d.clock + 0.42
		return
	if not frost and phase < 2:
		# Three normal 0.33 s pulses, retained even if the hand slips or
		# the beam runs out of mana. Copies cannot charge in a single frame.
		if d.clock < _next_pulse:
			return
		_next_pulse = d.clock + 0.20
		progress[phase] += 1
		if progress[phase] < PULSES:
			d.flash(focus(), Color("fff881"), 0.19)
			return
	d.flash(focus(), Color("8dfff9"), 0.39)
	opened = d.clock
	phase += 1
	if phase >= targets.size():
		completed = d.clock


func _fits(spec: SpellSpec) -> bool:
	if frost:
		return spec.form == "bolt" and spec.subject == ("ice" if phase == 0 else "lightning")
	if phase < 2:
		return spec.form == "beam" and spec.subject == "lightning"
	# Both ordered variants of Steam in interactions.json work, but two
	# unrelated Bolts do not count as a single two-glyph spell.
	return spec.form == "bolt" and ((spec.subject == "fire" and spec.payload == "water") \
			or (spec.subject == "water" and spec.payload == "fire"))


func tick(_dt: float) -> bool:
	if _art:
		_art.pose(d.clock, phase, progress, opened, completed)
	return completed >= 0.0 and d.clock >= completed + PAYOFF
