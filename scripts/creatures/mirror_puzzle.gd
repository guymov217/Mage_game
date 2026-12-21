extends Node3D
## The pendulum is an actual moving ray/sweep target. A Time Bolt captures
## the last three notes and the bells wait for the player to undo each one.
const Instruments := preload("res://scripts/creatures/mirror_instruments.gd")
const HEART := Vector3(0.49, 1.95, 0)
const GLASS_L := Vector3(-0.08, 1.85, -2.17)
const GLASS_R := Vector3(-0.08, 1.85, 2.17)
const PIVOT := Vector3(-0.21, 3.18, 0)
const ROD := 1.97
const BELLS := [Vector3(0.53, 2.43, -2.0), Vector3(0.53, 3.28, 0), Vector3(0.53, 2.43, 2.0)]
const BEAT := 1.19
const PAYOFF := 2.76

var d: CreatureDirector
var library := false
var pulse := false
var targets: Array[Vector3] = []
var progress: Array[int] = []
var stamps: Array[float] = []
var order: Array[int] = []
var phase := 0
var selected := 0
var opened := -1.0
var completed := -1.0
var changed := -1.0
var departed := 0
var sounding := 1
var _hint_due := 0.0
var _art: Instruments
var _areas: Array[Area3D] = []


func start(owner_trial: CreatureDirector) -> void:
	d = owner_trial
	pulse = d.activity == "pulse"
	if pulse:
		targets.assign([HEART, GLASS_L, GLASS_R])
		selected = 1
	else:
		targets.append(_bob(0.0))
		for p: Vector3 in BELLS:
			targets.append(p)
	for i in targets.size():
		progress.append(0)
		stamps.append(-1.0)
		var volume := Vector3(0.82,1.26,1.27)
		if pulse and i != 0:
			volume = Vector3(0.57,2.02,1.37)
		elif not pulse and i == 0:
			volume = Vector3.ONE * 1.28
		_target(i, volume)
		if pulse:
			_stand(targets[i],0.52,0.71 if i else 1.02)
	if not pulse:
		for side: float in [-1.0,1.0]:
			_stand(Vector3(0.76,0,side*2.93),0.24,3.23)
	if not d.yard.headless:
		_art = Instruments.new()
		add_child(_art)
		_art.build(pulse, targets, PIVOT)


func _target(slot: int, volume: Vector3) -> void:
	var area := Area3D.new()
	area.set_meta("lesson_target", slot)
	area.collision_layer = SpellLayers.LAYER_SPELL
	area.collision_mask = 0
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = volume
	collider.shape = box
	area.add_child(collider)
	area.position = targets[slot]
	_areas.append(area)
	add_child(area)


func _stand(point: Vector3, radius: float, height: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	collider.shape = shape
	body.add_child(collider)
	body.position = Vector3(point.x,height * 0.5,point.z)
	add_child(body)


func _bob(clock: float) -> Vector3:
	var angle := 0.32 * sin(clock * PI / BEAT)
	return PIVOT + Vector3.DOWN.rotated(Vector3.RIGHT,angle) * ROD


func focus() -> Vector3:
	return targets[selected]


func lesson() -> Dictionary:
	if completed >= 0.0:
		return {}
	if pulse:
		if phase < 2:
			return {"school":"arcane", "bolt":true, "goal":Loc.t("Erase both reflections with Arcane Bolts.")}
		return {"school":"blood", "bolt":true, "goal":Loc.t("Wake the heart with a Blood Bolt.")}
	if phase == 0:
		return {"school":"time", "bolt":true, "goal":Loc.t("Rewind the pendulum with a Time Bolt.")}
	return {"school":"arcane", "bolt":true, "goal":Loc.t("Silence the glowing bell with an Arcane Bolt.")}


func wall(_field: Dictionary) -> void:
	pass


func hit(slot: int, spec: SpellSpec) -> void:
	if completed >= 0.0 or slot < 0 or slot >= targets.size():
		return
	if spec == null or spec.backfire or spec.quality == RecognitionResult.Quality.CRUMBLE:
		return
	var expected := selected == slot or (pulse and phase == 0 and slot != 0)
	if not expected or spec.form != "bolt" or spec.subject != lesson().school or progress[slot] != 0:
		if d.clock >= _hint_due:
			d.flash(focus(),Color("ffdc80"),0.17)
			_hint_due = d.clock + 0.57
		return
	changed = d.clock
	stamps[slot] = changed
	progress[slot] = 1
	# The rewinding bob otherwise intercepts bolts meant for the side bells.
	_areas[slot].collision_layer = 0
	departed = slot
	phase += 1
	d.flash(targets[slot], Color("ff5064") if pulse and slot == 0 else Color("ffe894"), 0.34)
	if phase == targets.size():
		completed = changed
	elif pulse:
		if phase == 2:
			opened = changed
		selected = 3 - slot if phase == 1 else 0
	else:
		if phase == 1:
			opened = changed
			# Capture exactly what rang on the previous tick, including at
			# a note boundary. The phrase is cyclic, one of each bell.
			for i in 3:
				order.append(1 + posmod(sounding - 1 - i,3))
		selected = order[phase-1]


func tick(_dt: float) -> bool:
	if not pulse:
		var beat_time := d.clock
		if opened < 0.0:
			sounding = 1 + floori(d.clock / BEAT) % 3
		else:
			# A smooth reverse for one cycle, then park out of the way.
			var u := clampf((d.clock - opened) / BEAT,0.0,1.0)
			beat_time = opened - BEAT * (2.0 * u - u * u)
		targets[0] = _bob(beat_time)
		_areas[0].position = targets[0]
	if _art:
		_art.pose(d.clock, selected, sounding, stamps, departed, changed, opened, completed)
	return completed >= 0.0 and d.clock >= completed + PAYOFF
