extends Node3D
## The bird's breast is a moving swept contact. The sluice latches only
## after a real, unbroken Earth column reaches the height of its catch.
const Instruments := preload("res://scripts/creatures/ink_instruments.gd")
const Raise := preload("res://scripts/spells/duel_raise.gd")
const NEST := Vector3(0, 1.23, -0.32)
const BREAST := Vector3(0, 1.96, -0.32)
const SEAL := Vector3(-1.46, 0, -1.62)
const LOTUS := Vector3(-0.02, 1.52, 1.58)
const CATCH := 0.68
const PAD := 0.63
const PAYOFF := 2.72

var d: CreatureDirector
var library := false
var bones := false
var phase := 0
var completed := -1.0
var opened := -1.0
var targets: Array[Vector3] = []
var progress: Array[int] = [0, 0]
var _art: Instruments
var _target: Area3D
var _last := -1.0
var _takeoff := BREAST


func start(owner_trial: CreatureDirector) -> void:
	d = owner_trial
	bones = d.activity == "bones"
	targets.assign([NEST, BREAST] if bones else [SEAL, LOTUS])
	_target = Area3D.new()
	_target.collision_layer = SpellLayers.LAYER_SPELL
	_target.collision_mask = 0
	_target.set_meta("lesson_target", 0)
	var volume := SphereShape3D.new()
	volume.radius = 0.80 if bones else 0.71
	var shape := CollisionShape3D.new()
	shape.shape = volume
	_target.add_child(shape)
	_target.position = NEST if bones else LOTUS
	add_child(_target)
	if bones:
		_base(Vector3(0, 0.39, NEST.z), Vector3(1.34, 0.78, 2.35))
	else:
		_base(Vector3(LOTUS.x, 0.31, LOTUS.z), Vector3(1.56, 0.62, 1.56))
		for side in [-1,1]:
			_base(Instruments.GATE + Vector3(0, 1.36, side * 0.94), Vector3(0.45, 2.72, 0.42))
	if not d.yard.headless:
		_art = Instruments.new()
		add_child(_art)
		_art.build(bones, targets)


func _base(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	add_child(body)


func focus() -> Vector3:
	return SEAL if not bones and phase == 0 else _target.position


func lesson() -> Dictionary:
	if completed >= 0.0:
		return {}
	if bones:
		if phase == 0:
			return {"school": "necromancy", "bolt": true, "goal": Loc.t("Awaken the bones with a Necromancy Bolt.")}
		return {"school": "life", "bolt": true, "goal": Loc.t("Give the bird wings with a Life Bolt.")}
	if phase == 0:
		return {"school": "earth", "bolt": false, "raise": true, "goal": Loc.t("Cast Earth Raise on the gold seal.")}
	return {"school": "life", "bolt": true, "goal": Loc.t("Wake the lotus with a Life Bolt.")}


func wall(_field: Dictionary) -> void:
	pass


func _fits(spec: SpellSpec, school: String, form: String) -> bool:
	return spec != null and not spec.backfire and spec.quality != RecognitionResult.Quality.CRUMBLE \
			and spec.subject == school and spec.form == form


func _hint() -> void:
	if d.clock >= _last + 0.56:
		_last = d.clock
		d.flash(focus() + Vector3.UP * 0.12, Color("ffcc75"), 0.21)


func _advance() -> void:
	d.flash(focus() + Vector3.UP * 0.12, Color("75ffce"), 0.34)
	progress[phase] = 1
	if phase == 0:
		opened = d.clock
	else:
		_takeoff = focus()
		completed = d.clock
	phase += 1


func hit(slot: int, spec: SpellSpec) -> void:
	if slot != 0 or completed >= 0.0:
		return
	if phase == 0 and bones and _fits(spec, "necromancy", "bolt"):
		_advance()
	elif phase == 1 and _fits(spec, "life", "bolt"):
		_advance()
	else:
		_hint()


func terrain(field: Dictionary) -> void:
	if bones or phase != 0 or field.enemy or field.has("sluice_checked"):
		return
	if not _fits(field.spec, "earth", "raise"):
		field.sluice_checked = true
		_hint()
		return
	var rising := field.visual.get_node_or_null("Rising") as Raise
	if not is_instance_valid(rising) or rising.retired or rising.fx.reversed:
		return
	# DuelRaise adds its collider when the stone actually pushes through
	# the floor. A decal, an early cast or a Pit never moves the latch.
	var rock := rising.column
	if not is_instance_valid(rock) or rock.broken:
		return
	var volume := rock.whole_shape.shape as CylinderShape3D
	var p := rock.whole_shape.global_position
	if volume == null or p.y + 0.5 * volume.height < CATCH:
		return
	field.sluice_checked = true
	if Vector2(p.x - SEAL.x, p.z - SEAL.z).length() <= PAD + volume.radius:
		_advance()
	else:
		_hint()


func tick(_dt: float) -> bool:
	if bones and phase == 1:
		var age := d.clock - opened
		var hover := Vector3(0, sin(age * 3.0) * 0.083, sin(age * 1.85) * 0.24)
		_target.position = NEST.lerp(BREAST + hover, smoothstep(0.0, 0.79, age))
	elif bones and phase == 2:
		var t := smoothstep(0.32, PAYOFF, d.clock - completed)
		_target.position = _takeoff + Vector3(5.1 * t * t - 0.8 * sin(t * PI),
				t * 1.78 + sin(t * PI * 1.45) * 0.42, 2.0 * sin(t * PI))
	if _art:
		_art.pose(d.clock, _target.position, opened, completed)
	return completed >= 0.0 and d.clock >= completed + PAYOFF
