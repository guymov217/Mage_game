extends Node3D
## Recover one missing piece of type after each real Library encounter.
## CreatureDirector owns combat and calls tick after the last enemy has
## fallen. No target or force exists in the fight itself.
const Art := preload("res://scripts/ordan/hub/library_relay_art.gd")
const HEIGHT := 1.18
const PERIOD := 8.8
const SHUT := 3.35
const WIN_LINGER := 2.2
const TRACKS := [
	[Vector2(-1.65,-0.85),Vector2(1.2,-0.85),Vector2(1.2,1.35)],
	[Vector2(-2.25,1.28),Vector2(0.25,1.28),Vector2(0.25,-1.28),Vector2(3.35,-1.28)],
	[Vector2(-3.05,-1.0),Vector2(-0.65,-1.0),Vector2(-0.65,1.3),Vector2(1.85,1.3),Vector2(1.85,-1.0),Vector2(4.8,-1.0)]
]
var d: CreatureDirector
var stage := 0
var phase := 0
var completed := -1.0
var track: Array[Vector3] = []
var tile: Area3D
var art: Art
var jammed := false
var cleared := false
var moving := false
var reveal := -1.0
var since := 0.0
var rebound := -5.0
var _along := 0.0
var _lateral := 0.0
var _speed := 0.0
var _returning := false
var _blocked := false
var _casts: Array[Dictionary] = []


func start(trial: CreatureDirector, room: int) -> void:
	d = trial
	stage = room
	# A left-handed wizard starts at the opposite margin.
	var side := -1.0 if d.wizard.wand_side()=='L' else 1.0
	for p: Vector2 in TRACKS[stage]:
		track.append(Vector3(p.x,HEIGHT,p.y*side))


func _uncage() -> void:
	tile = Area3D.new()
	tile.collision_mask = 0
	tile.collision_layer = SpellLayers.LAYER_SPELL
	tile.set_meta("lesson_target",0)
	var volume := CollisionShape3D.new()
	volume.shape = Courtyard._box(Vector3(1.08,1.22,1.08))
	tile.add_child(volume)
	add_child(tile)
	tile.position = track[0]
	d.caster.cast.connect(_released)
	_stop_at_mark()
	if not d.yard.headless:
		art = Art.new()
		add_child(art)
		art.build(self)
	var introduction := [Loc.t("Ink stole three letters from the index."),Loc.t("A paper wing carries the second letter."),Loc.t("The ink guards the last letter.")]
	d.note(introduction[stage])


func _stop_at_mark() -> void:
	since = d.clock
	jammed = (stage==0 and phase==0) or (stage==1 and phase==1) or (stage==2 and phase==2)
	cleared = false
	_along = 0.0
	_speed = 0.0
	_returning = false
	_blocked = false
	moving = false
	tile.collision_layer = SpellLayers.LAYER_SPELL
	_casts.clear()


func axis() -> Vector3:
	var i := mini(phase,track.size()-2)
	return track[i].direction_to(track[i+1])


func feet() -> Vector3:
	var gap := 1.64 if stage==1 else 2.68
	return track[phase]-axis()*gap-Vector3.UP*HEIGHT


func aligned() -> bool:
	var offset := (tile.position-d.player()).slide(Vector3.UP)
	return offset.normalized().dot(axis())>=0.78 and offset.length()>=1.04 and (stage!=1 or offset.length()<=2.02)


func tide() -> bool:
	return stage==2 and phase in [1,3,4] and not cleared


func gate_time() -> float:
	return fposmod(d.clock-since,PERIOD)


func gate_closed() -> bool:
	return tide() and gate_time()<SHUT


func focus() -> Vector3:
	if not tile or reveal>=0.0:
		return Vector3.INF
	if not moving and not jammed and not gate_closed() and not aligned():
		return feet()+Vector3.UP*0.14
	return tile.position


func lesson() -> Dictionary:
	if not tile:
		# Preserve the ordinary anti-merge and changing-fold hints.
		return d._view._choose_lesson() if d._view else {}
	if reveal>=0.0 or moving:
		return {}
	if jammed:
		return {"school":"fire","bolt":true,"goal":Loc.t("Dry the ink on the letter with a Fire Bolt.")}
	if gate_closed():
		return {"school":"fire","bolt":true,"goal":Loc.t("Wait for the bars to sink or hit the letter with a Fire Bolt.")}
	var goal := Loc.t("Blow the winged letter along the arrows with an Air Burst.") if stage==1 else Loc.t("Push the letter along the arrows with an Earth Bolt.")
	if not aligned():
		goal = Loc.t("Stand on the glowing footprints. Face the letter.")
	return {"school":"air" if stage==1 else "earth","bolt":stage!=1,"goal":goal}


func wall(_field: Dictionary) -> void:
	pass


## Remember immutable launch information, never the camera on impact.
## Only the matching real swept hit can spend it. Discard queued shots
## when a bend changes so one release cannot drive two legs.
func _released(ev: CastEvent) -> void:
	if moving or reveal>=0.0 or d.finished or ev.spec==null or ev.spec.backfire or ev.spec.quality==RecognitionResult.Quality.CRUMBLE:
		return
	if ev.spec.form not in ["bolt","burst"]:
		return
	if _casts.size()>=12:
		_casts.pop_front()
	_casts.append({"spec":ev.spec,"axis":ev.aim_dir.slide(Vector3.UP).normalized(),"closed":gate_closed()})


func hit(slot: int, spec: SpellSpec) -> void:
	if not tile or slot!=0 or moving or reveal>=0.0 or d.finished:
		return
	var shot := {}
	for i in _casts.size():
		if _casts[i].spec==spec:
			shot = _casts.pop_at(i)
			break
	if shot.is_empty():
		return
	if spec.subject=="fire" and spec.form=="bolt" and (jammed or tide()):
		jammed = false
		cleared = true
		d.flash(tile.position,Color("ffb452"),0.51)
		d.status_until = d.clock
		return
	var pushing := (spec.subject=="air" and spec.form=="burst") if stage==1 else (spec.subject=="earth" and spec.form=="bolt")
	if jammed or not pushing:
		d.flash(tile.position,Color("9e77d4"))
		return
	var rail := axis()
	var impulse: Vector3 = shot.axis
	var alignment := impulse.dot(rail)
	if alignment<0.53:
		rebound = d.clock
		d.note(Loc.t("Stand on the glowing footprints. Face the letter."))
		return
	# The channel absorbs side spin. An oblique launch wobbles and takes
	# longer to coast into the receiver. Forgive a gate changing in flight.
	_lateral = impulse.dot(rail.cross(Vector3.UP))*0.41
	_speed = lerpf(3.8,5.15,alignment)
	_blocked = bool(shot.closed) and gate_closed()
	moving = true
	tile.collision_layer = 0
	d.flash(tile.position,Color("9cffe7"),0.33)


func _coast(dt: float) -> void:
	var length := track[phase].distance_to(track[phase+1])
	if _returning:
		_speed -= 7.0*dt
	else:
		_speed -= 2.0*dt
	_along = clampf(_along+_speed*dt,0.0,length)
	if _blocked and not _returning and _along>=length*0.43:
		_returning = true
		_speed = -0.53*_speed
		rebound = d.clock
		d.flash(tile.position,Color("bd7aff"),0.61)
		d.note(Loc.t("Wait for the bars to sink or hit the letter with a Fire Bolt."))
	var progress := _along/length
	var wobble := axis().cross(Vector3.UP)*_lateral+Vector3.UP*(0.31 if stage==1 else 0.12)
	tile.position = track[phase].lerp(track[phase+1],progress)+wobble*sin(progress*PI)
	if _returning and _along<=0.0:
		moving = false
		_blocked = false
		_returning = false
		tile.collision_layer = SpellLayers.LAYER_SPELL
		_casts.clear()
	elif _along>=length:
		phase += 1
		tile.position = track[phase]
		d.flash(tile.position,Color("ffde76"),0.45)
		if phase<track.size()-1:
			_stop_at_mark()
		else:
			moving = false
			reveal = d.clock
			if stage==2:
				d.note(Loc.t("A whale stirs between the lines."))


func tick(dt: float) -> bool:
	if not d.active.is_empty():
		return false
	if tile==null:
		_uncage()
	if moving:
		_coast(dt)
	if reveal>=0.0 and d.clock>=reveal+WIN_LINGER:
		completed = d.clock
	return completed>=0.0
