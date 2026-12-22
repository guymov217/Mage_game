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
# Levitation holds the type level. A side shot can slide it past the
# left pillar into the catch, then the brass clamp seats it from in front.
const MARK := Vector3(-0.10,0.045,-4.82)
const MOUTH := Vector3(-0.10,2.53,1.40)
const TOLERANCE := 0.36
const TILE_KG := 3.2
const QUICK := 1.47
enum Slide { REST, OUT, BACK, CLAMP, SEATED }
var slide := Slide.REST
var arc_serial := 0
var speed := Vector3.ZERO
var stopped := false
var _distance := 0.0
var _query: PhysicsShapeQueryParameters3D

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
			slide = Slide.REST
			speed = Vector3.ZERO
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


func trick_ready() -> bool:
	return lift and phase==1 and slide==Slide.REST and d.clock-opened>=0.76 and not d.finished \
		and d.caster.symbols.has(d.glyph("arcane"))


func push_letter(area: Area3D, spec: SpellSpec, serial: int, velocity: Vector3) -> void:
	if area!=_letter or serial<=0 or serial==arc_serial or not trick_ready() or spec==null \
			or spec.subject!="arcane" or spec.payload!="" or spec.form!="bolt" or spec.copies!=1 \
			or spec.quality!=RecognitionResult.Quality.CLEAN or spec.backfire or spec.mass_kg<=0.0 \
			or spec.polarity!=RecognitionResult.Polarity.NORMAL or not velocity.is_finite():
		return
	var ev: CastEvent = d.projectiles.event_for(serial)
	if ev==null or ev.spec!=spec or ev.caster!=d.wizard or ev.slot!=0 or ev.mana_before<=ev.mana_after \
			or ev.stroke==null or ev.result==null or ev.result.glyphs.size()!=1 or ev.result.echo \
			or ev.fired_at<0.0 or not d.caster.events.has(ev):
		return
	# Transfer the lateral momentum actually arriving, including a
	# running caster's carry, never a direction inferred from the socket.
	speed = (velocity.slide(Vector3.UP)*spec.mass_kg/TILE_KG).limit_length(7.8)
	if speed.is_zero_approx():
		return
	arc_serial = serial
	slide = Slide.OUT
	_distance = 0.0
	stopped = false
	if _query==null:
		_query = PhysicsShapeQueryParameters3D.new()
		_query.shape = (_letter.get_child(0) as CollisionShape3D).shape
		_query.collision_mask = d.projectiles.BODIES | SpellLayers.LAYER_SPELL
		_query.collide_with_areas = true
		_query.exclude = [_letter.get_rid()]
	d.flash(focus(),Color.WHITE,0.34)


func _clear(to: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	_query.transform = _letter.global_transform
	_query.motion = to-focus()
	if not space.intersect_shape(_query,1).is_empty():
		return false
	return _query.motion.is_zero_approx() or space.cast_motion(_query)[0]>=1.0


func _slide(dt: float) -> void:
	var from := focus()
	var to := from
	if slide==Slide.BACK:
		# A missed shot is drawn back to the first lectern. A moving
		# obstruction can pause it, but Telekinesis still works throughout.
		to = from.move_toward(FLOATING,dt*4.8)
	elif slide==Slide.CLAMP:
		to = from.move_toward(SOCKET,dt*4.8)
	else:
		speed *= exp(-0.42*dt)
		to = from+speed*dt
		if from.z<MOUTH.z and to.z>=MOUTH.z:
			to = from.lerp(to,(MOUTH.z-from.z)/(to.z-from.z))
			to.z = MOUTH.z
		_distance += from.distance_to(to)
	stopped = not _clear(to)
	if stopped:
		if slide!=Slide.BACK:
			d.flash(from,Color("ff9866"),0.25)
			slide = Slide.BACK
			speed = Vector3.ZERO
		return
	_letter.position = to
	match slide:
		Slide.BACK:
			if to.is_equal_approx(FLOATING):
				slide = Slide.REST
		Slide.OUT:
			if to.z>=MOUTH.z and absf(to.x-MOUTH.x)<=TOLERANCE:
				slide = Slide.CLAMP
				speed = Vector3.ZERO
				d.flash(to,Color("fff2b1"),0.43)
			elif to.z>=MOUTH.z or _distance>=3.1 or speed.length()<1.0:
				slide = Slide.BACK
				speed = Vector3.ZERO
		Slide.CLAMP:
			if to.is_equal_approx(SOCKET):
				slide = Slide.SEATED
				progress[1] = 1
				phase = 2
				completed = d.clock
				d.flash(SOCKET,Color("61ffe5"),0.54)


func tick(dt: float) -> bool:
	if lift and phase == 1:
		if slide!=Slide.REST:
			_slide(dt)
		else:
			_letter.position = BASE.lerp(FLOATING, smoothstep(0.0, 0.76, d.clock - opened))
	elif lift and phase == 2 and slide!=Slide.SEATED:
		var t := smoothstep(0.0, 1.14, d.clock - completed)
		_letter.position = _release.lerp(SOCKET, t) + Vector3(-0.46, 0.64, 0) * sin(t * PI)
	if _art:
		var mark := MARK if trick_ready() else Vector3.INF
		_art.pose(d.clock,phase,focus(),cuts,completed,mark,slide==Slide.SEATED)
	return completed>=0.0 and d.clock>=completed+(QUICK if slide==Slide.SEATED else PAYOFF)
