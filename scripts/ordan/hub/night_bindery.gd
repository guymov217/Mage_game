extends Node3D
## The trial executor owns all spell travel and world cover. A wall must
## actually cross the stream, then stay whole while the sluice engages.
const Art := preload("res://scripts/ordan/hub/night_watch_art.gd")
const GRATE := Vector3(-0.27,0.04,-1.84)
const SOURCE := Vector3(2.47,0,-1.84)
const MAP := Vector3(-2.84,0.45,-1.84)
const PRESS := Vector3(-0.48,1.32,2.24)
const BOILER := Vector3(0.09,1.32,-1.57)
const WING := Vector3(-0.26,1.49,1.36)
const FEET := WING-Vector3(1.61,1.49,0)
const ARCH := Vector3(4.24,1.98,1.36)
const HOLD := 0.57
const LIFT := 1.62
const STOP := "Aim at the gold stripes. Block the ink with an Earth Wall."
const WATER := "Cool the red press with a Water Bolt."
const STEAM := "Hit the kettle with a Fire + Water Bolt."
const STEP := "Stand on the footprints and face the paper bird."
const BLOW := "Send the bird through the arch with an Air Burst."
var d: CreatureDirector
var river := false
var exam := false
var phase := 0
var opened := -1.0
var completed := -1.0
var block_x := 0.0
var holding := -1.0
var art: Art
var _panel: Breakable
var _plate: Area3D
var _casts: Array[Dictionary] = []


func start(trial: CreatureDirector) -> void:
	d = trial
	exam = d.activity=="night_flock"
	river = d.activity=="night_river"
	if exam:
		return
	_plate = Area3D.new()
	_plate.collision_layer = SpellLayers.LAYER_SPELL
	_plate.collision_mask = 0
	_plate.monitoring = false
	_plate.set_meta("lesson_target",0)
	var shape := CollisionShape3D.new()
	shape.shape = Courtyard._box(Vector3(1.04,1.42,1.61))
	_plate.add_child(shape)
	add_child(_plate)
	_plate.position = PRESS if river else BOILER
	d.caster.cast.connect(_released)
	_dress()


func _dress() -> void:
	if not d.yard.headless:
		art = Art.new()
		add_child(art)
		art.build(self)


func _priority() -> Vector3:
	# Same target priority as the existing creature lesson. The arrow is
	# guidance only. It never rotates the camera or changes the aim ray.
	var best := INF
	var ink := false
	var p := Vector3.INF
	for a: Creature in d.active:
		if not a.alive or a.memory.get("state","")=="dried":
			continue
		var drop := a.cid=="ink_drops"
		if ink and not drop:
			continue
		var gap := a.pos().distance_to(d.hand())-float(a.cfg.radius)
		if gap<best or (drop and not ink):
			best = gap
			p = a.pos()
			ink = drop
	return p


func close() -> bool:
	var v := (WING-d.player()).slide(Vector3.UP)
	return v.length()>=0.76 and v.length()<=2.17 and v.normalized().x>0.59


func airborne() -> bool:
	return not river and phase==1 and d.clock>=opened+LIFT


func focus() -> Vector3:
	if completed>=0.0:
		return Vector3.INF
	if exam:
		return _priority()
	if river:
		return GRATE if phase==0 else PRESS
	if phase==0:
		return BOILER
	if not airborne():
		return Vector3.INF
	return WING if close() else FEET+Vector3.UP*0.1


func lesson() -> Dictionary:
	if completed>=0.0 or exam:
		return {}
	if river:
		if phase==0:
			return {"school":"earth","wall":true,"bolt":false,"goal":Loc.t(STOP)}
		return {"school":"water","bolt":true,"goal":Loc.t(WATER)}
	if phase==0:
		return {"school":"fire","combo":true,"payload":"water","bolt":true,"goal":Loc.t(STEAM)}
	if not airborne() or not close():
		return {"goal":Loc.t(STEP),"release":true}
	return {"school":"air","bolt":false,"goal":Loc.t(BLOW)}


func _released(ev: CastEvent) -> void:
	var spec := ev.spec
	if completed>=0.0 or d.finished or not spec or spec.backfire or spec.quality==RecognitionResult.Quality.CRUMBLE:
		return
	if _casts.size()>=12:
		_casts.pop_front()
	_casts.append({"spec":spec,"close":airborne() and close() and ev.aim_dir.x>0.39})


func _spend(spec: SpellSpec) -> Dictionary:
	for i in _casts.size():
		if _casts[i].spec==spec:
			return _casts.pop_at(i)
	return {}


func wall(field: Dictionary) -> void:
	if not river or phase!=0 or completed>=0.0 or d.finished or field.enemy or holding>=0.0:
		return
	var spec: SpellSpec = field.spec
	if _spend(spec).is_empty():
		return
	if spec.form!="wall" or spec.subject!="earth" or not spec.payload.is_empty() or field.panels.is_empty():
		d.note(Loc.t(STOP))
		return
	# The real wall segment follows the local +X of the spawned panel row.
	var axis: Vector3 = field.axis
	var center: Vector3 = field.center
	var tangent := Vector3.UP.cross(axis)
	var offset := (GRATE.z-center.z)/tangent.z if absf(tangent.z)>0.24 else INF
	if absf(offset)+0.085>float(field.reach):
		d.note(Loc.t(STOP))
		return
	var at := center+tangent*offset
	if at.x<MAP.x+0.54 or at.x>SOURCE.x-0.36:
		d.note(Loc.t(STOP))
		return
	var width: float = 2.0*field.reach/field.panels.size()
	var hit := clampi(floori((offset+field.reach)/width),0,field.panels.size()-1)
	_panel = field.panels[hit]
	holding = d.clock
	block_x = at.x
	d.flash(at+Vector3.UP*0.42,Color("ffdc86"),0.37)


func hit(i: int, spec: SpellSpec) -> void:
	if exam or i!=0 or completed>=0.0 or d.finished:
		return
	var cast := _spend(spec)
	if cast.is_empty():
		return
	if river:
		if phase==1 and spec.subject=="water" and spec.payload.is_empty() and spec.form=="bolt":
			_advance(PRESS)
		else:
			d.note(Loc.t(WATER if phase==1 else STOP))
	elif phase==0:
		if spec.subject=="fire" and spec.payload=="water" and spec.form=="bolt":
			_plate.collision_layer = 0
			_advance(BOILER)
		else:
			d.note(Loc.t("Fire first. Hold between symbols, then draw Water."))
	elif airborne() and cast.close and spec.subject=="air" and spec.payload.is_empty() and spec.form=="burst":
		_advance(WING)
	else:
		d.note(Loc.t(BLOW if close() else STEP))


func _advance(where: Vector3) -> void:
	phase += 1
	opened = d.clock
	d.status_until = d.clock
	_casts.clear()
	d.flash(where,Color("94f4e9"),0.43)
	if phase==2:
		completed = d.clock
		_plate.collision_layer = 0


func _finish_flock() -> void:
	d.projectiles.clear()
	completed = d.clock
	# Bring the reveal to the player's current view. Never warp the wizard
	# or bring new collision into the fight. The HUD still gives directions.
	var front := d.aim().slide(Vector3.UP).normalized()
	if front.is_zero_approx():
		front = Vector3.RIGHT
	position = d.player().slide(Vector3.UP)+front*3.9
	rotation.y = atan2(-front.x,-front.z)
	_dress()


func tick(_dt: float) -> bool:
	if exam:
		if not d.active.is_empty():
			return false
		if completed<0.0:
			_finish_flock()
	elif river and phase==0 and holding>=0.0:
		if not is_instance_valid(_panel) or _panel.is_queued_for_deletion() or _panel.broken:
			holding = -1.0
			d.note(Loc.t(STOP))
		elif d.clock>=holding+HOLD:
			_advance(Vector3(block_x,0.42,GRATE.z))
	elif airborne() and completed<0.0 and _plate.collision_layer==0:
		_plate.position = WING
		_plate.collision_layer = SpellLayers.LAYER_SPELL
	if art:
		art.pose()
	return completed>=0.0 and d.clock>=completed+(3.6 if exam else 2.45)
