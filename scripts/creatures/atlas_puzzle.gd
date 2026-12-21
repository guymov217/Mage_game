extends Node3D
## The movable type follows one real spell-layer body throughout the lift.
## The book accepts a new Rune at the pad only after BOTH ribbons are cut.
const Instruments := preload("res://scripts/creatures/atlas_instruments.gd")
const BASE := Vector3(-0.10, 1.32, -1.32)
const FLOATING := Vector3(-0.10, 2.53, -1.32)
const SOCKET := Vector3(0.84, 2.53, 1.40)
const LEFT := Vector3(0, 1.62, -0.88)
const RIGHT := Vector3(0, 1.62, 0.88)
const SEAL := Vector3(-1.85, 0, 0)
const PAYOFF := 2.48

var d: CreatureDirector
var library := false
var lift := false
var phase := 0
var completed := -1.0
var opened := -1.0
var targets: Array[Vector3] = []
var progress: Array[int] = [0, 0]
var cuts: Array[float] = [-1.0, -1.0]
var _art: Instruments
var _letter: Area3D
var _release := BASE
var _next_flash := 0.0


func start(owner_trial: CreatureDirector) -> void:
	d = owner_trial
	lift = d.activity == "lift"
	if lift:
		targets.assign([BASE, FLOATING, SOCKET])
		_letter = _target(0, Vector3(0.84, 1.56, 1.52))
		_plinth(Vector3(BASE.x, 0.30, BASE.z), Vector3(1.34, 0.60, 1.34))
		_plinth(Vector3(SOCKET.x, 0.34, SOCKET.z), Vector3(1.25, 0.68, 1.54))
	else:
		targets.assign([LEFT, RIGHT, SEAL])
		for i in 2:
			_target(i, Vector3(0.54, 2.38, 1.0))
		_plinth(Vector3(0.45, 0.24, 0), Vector3(0.98, 0.48, 3.1))
	if not d.yard.headless:
		_art = Instruments.new()
		add_child(_art)
		_art.build(lift, targets)


func _target(slot: int, size: Vector3) -> Area3D:
	var socket := Area3D.new()
	socket.collision_layer = SpellLayers.LAYER_SPELL
	socket.collision_mask = 0
	socket.set_meta("lesson_target", slot)
	_box(socket, targets[slot], size)
	return socket


func _plinth(at: Vector3, size: Vector3) -> void:
	var base := StaticBody3D.new()
	base.collision_layer = VoxelPart.LAYER_WORLD
	base.collision_mask = 0
	_box(base, at, size)


func _box(body: CollisionObject3D, at: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var volume := BoxShape3D.new()
	volume.size = size
	collider.shape = volume
	body.add_child(collider)
	body.position = at
	add_child(body)


func focus() -> Vector3:
	if lift:
		return _letter.position
	return SEAL if phase > 0 else (LEFT if progress[0] == 0 else RIGHT)


func lesson() -> Dictionary:
	if completed >= 0.0:
		return {}
	if lift:
		if phase == 0:
			return {"school": "levitation", "bolt": true, "goal": Loc.t("Lift the stone letter with a Levitation Bolt.")}
		return {"school": "telekinesis", "bolt": true, "goal": Loc.t("Align the floating letter with a Telekinesis Bolt.")}
	if phase == 0:
		return {"school": "blades", "bolt": true, "goal": Loc.t("Cut both ribbons with Blades Bolts.")}
	return {"school": "fire", "bolt": false, "rune": true, "goal": Loc.t("Place a Fire Rune on the gold seal.")}


func wall(_field: Dictionary) -> void:
	pass


func _valid(spec: SpellSpec) -> bool:
	return spec != null and not spec.backfire and spec.quality != RecognitionResult.Quality.CRUMBLE


func _hint() -> void:
	if d.clock >= _next_flash:
		d.flash(focus(), Color("ffcb63"), 0.17)
		_next_flash = d.clock + 0.46


func hit(slot: int, spec: SpellSpec) -> void:
	if completed >= 0.0 or not _valid(spec) or slot < 0 or slot > 1:
		return
	var school := ("levitation" if phase == 0 else "telekinesis") if lift else "blades"
	if spec.form != "bolt" or spec.subject != school or (not lift and phase > 0):
		_hint()
		return
	if lift:
		if slot != 0:
			return
		d.flash(focus(), Color("b9feff"), 0.32)
		if phase == 1:
			_release = focus()
			completed = d.clock
		else:
			opened = d.clock
		progress[phase] = 1
		phase += 1
	elif phase == 0 and progress[slot] == 0:
		progress[slot] = 1
		cuts[slot] = d.clock
		d.flash(targets[slot], Color("ffdc77"), 0.34)
		if progress[0] + progress[1] == 2:
			phase = 1
			opened = d.clock


func rune(field: Dictionary) -> bool:
	if lift or completed >= 0.0 or field.enemy or field.has("atlas_checked"):
		return false
	# This hook receives the same live field again on every sweep. A Rune
	# placed under a closed book must not activate later by itself.
	field.atlas_checked = true
	var spec: SpellSpec = field.spec
	var at: Vector3 = field.center
	if phase != 1 or d.clock <= opened or not _valid(spec) or spec.form != "rune" or spec.subject != "fire" or at.distance_to(SEAL) > 1.04:
		_hint()
		return false
	completed = d.clock
	phase = 2
	d.flash(SEAL + Vector3.UP * 0.17, Color("ffab49"), 0.46)
	return true


func tick(_dt: float) -> bool:
	if lift and phase == 1:
		_letter.position = BASE.lerp(FLOATING, smoothstep(0.0, 0.76, d.clock - opened))
	elif lift and phase == 2:
		var t := smoothstep(0.0, 1.14, d.clock - completed)
		_letter.position = _release.lerp(SOCKET, t) + Vector3(-0.46, 0.64, 0) * sin(t * PI)
	if _art:
		_art.pose(d.clock, phase, focus(), cuts, completed)
	return completed >= 0.0 and d.clock >= completed + PAYOFF
