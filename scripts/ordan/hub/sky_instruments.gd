extends Node3D
## The same two instruments in the simulation, cues and HUD. Every change
## of state needs a real glyph, the requested form and a swept spell hit.
const Art := preload("res://scripts/ordan/hub/sky_music_art.gd")
const HARP := [Vector3(-0.25,1.39,-2.12),Vector3(-0.25,1.39,2.12)]
const BELLS := [Vector3(0.46,1.44,-2.48),Vector3(0.46,1.44,0),Vector3(0.46,1.44,2.48)]
const PHRASES := [[0,2],[1,2,0]]
const STAFF := Vector3(0.46,3.48,0)
const PERIOD := 11.8
const GOLD := 1.14
const BEAT := 0.91
const GRACE := 0.24

var d: CreatureDirector
var tuning := false
var ready_at := -1.0
var round_i := 0
var spinning := false
var spun_at := 0.0
var completed := -1.0
var note_i := 0
var played := -1.0
var replay := -10.0
var help_at := INF
var last := -1
var struck_at := -10.0
var art: Art
var _sockets: Array[Area3D] = []
var _shots: Array[Dictionary] = []
var _heard := -1


func start(director: CreatureDirector) -> void:
	d = director
	tuning = d.activity=="wind_harp"
	if tuning:
		_open()


func _open() -> void:
	ready_at = d.clock
	played = d.clock
	if not tuning:
		# Players can finish the mirror fight on either side. Face the
		# rack towards their half of the roof and leave room to aim.
		var x := d.player().x
		rotation.y = PI if x>0.0 else 0.0
		if absf(x)<2.60:
			position.x = -2.70 if x>0.0 else 2.70
		help_at = d.clock+9.0
	var stops: Array = HARP if tuning else BELLS
	for i in stops.size():
		var body := Area3D.new()
		body.set_meta("lesson_target",i)
		body.collision_layer = SpellLayers.LAYER_SPELL
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.shape = Courtyard._box(Vector3(0.89,1.67,1.63))
		body.add_child(shape)
		add_child(body)
		body.position = stops[i]
		_sockets.append(body)
	d.caster.cast.connect(_released)
	if not d.yard.headless:
		art = Art.new()
		add_child(art)
		art.build(self)


func axis() -> Vector3:
	return Vector3(1.0,0.0,-0.46 if round_i==0 else 0.46).normalized()


func feet() -> Vector3:
	var point: Vector3 = HARP[mini(round_i,1)]
	return point.slide(Vector3.UP)-axis()*1.68


func close() -> bool:
	var at: Vector3 = HARP[mini(round_i,1)]
	var reach := (at-d.player()).slide(Vector3.UP)
	return reach.length()>=0.95 and reach.length()<=2.24 and reach.normalized().dot(axis())>=0.75


func angle(now: float) -> float:
	var travel := (now-spun_at)*TAU/PERIOD
	return wrapf(travel-PI,-PI,PI)*(1.0 if round_i==0 else -1.0)


func gold(now: float) -> bool:
	return spinning and absf(angle(now))<=GOLD


func phrase() -> Array:
	return PHRASES[mini(round_i,PHRASES.size()-1)]


func sounding() -> int:
	if tuning or completed>=0.0 or played<0.0:
		return -1
	var span := (d.clock-played)/BEAT
	var count := phrase().size()
	var beat := floori(span)%(count+2)
	return beat if beat<count and fposmod(span,1.0)<0.76 else -1


func focus() -> Vector3:
	if completed>=0.0 or ready_at<0.0:
		return Vector3.INF
	if not tuning:
		# Let players read the complete phrase themselves. After two
		# playbacks without progress, point at the next bell directly.
		if d.clock>=help_at:
			return to_global(BELLS[phrase()[note_i]])
		var board := to_global(STAFF)
		return board if d.aim().dot(d.hand().direction_to(board))<0.75 else Vector3.INF
	if not spinning and not close():
		return feet()+Vector3.UP*0.11
	return HARP[round_i]


func lesson() -> Dictionary:
	if ready_at<0.0 or completed>=0.0:
		return {}
	if not tuning:
		return {"school":"lightning","bolt":true,"goal":Loc.t("Repeat the lit chimes in order with Lightning Bolts.")}
	if spinning:
		return {"school":"ice","bolt":true,"goal":Loc.t("Fire an Ice Bolt when the hand points to gold.")}
	var hint := Loc.t("Spin the vane with an Air Burst.") if close() else Loc.t("Stand on the footprints and face the harp.")
	return {"school":"air","bolt":false,"goal":hint}


func wall(_field: Dictionary) -> void:
	pass


func _released(ev: CastEvent) -> void:
	if d.finished or completed>=0.0 or not ev.spec or ev.spec.backfire or ev.spec.quality==RecognitionResult.Quality.CRUMBLE:
		return
	if ev.spec.form not in ["bolt","burst"]:
		return
	if _shots.size()>=12:
		_shots.pop_front()
	var in_arc := gold(d.clock) or gold(d.clock-GRACE)
	var aimed := ev.aim_dir.slide(Vector3.UP).normalized().dot(axis())>0.49
	_shots.append({"spec":ev.spec,"in_arc":in_arc,"aligned":close() and aimed})


func hit(slot: int, spec: SpellSpec) -> void:
	if completed>=0.0 or d.finished or ready_at<0.0:
		return
	var shot := {}
	for i in _shots.size():
		if _shots[i].spec==spec:
			shot = _shots.pop_at(i)
			break
	if shot.is_empty():
		return
	if tuning:
		if slot==round_i:
			_tune(shot)
	elif spec.subject=="lightning" and spec.form=="bolt":
		_ring(slot)


func _tune(shot: Dictionary) -> void:
	var spec: SpellSpec = shot.spec
	var p: Vector3 = HARP[round_i]
	if not spinning and spec.subject=="air" and spec.form=="burst":
		if not shot.aligned:
			d.note(Loc.t("Stand on the footprints and face the harp."))
			return
		spinning = true
		spun_at = d.clock
		_shots.clear()
		d.status_until = d.clock
		d.flash(p,Color("71ebd2"),0.28)
	elif spinning and spec.subject=="ice" and spec.form=="bolt":
		# The hand can enter or leave the arc while a shot is in flight.
		# Keep the wheel turning on a miss so a beginner can try again.
		if not shot.in_arc and not gold(d.clock):
			d.flash(p,Color("fa9564"),0.26)
			return
		_sockets[round_i].collision_layer = 0
		spinning = false
		d.flash(p,Color("c5fbff"),0.54)
		_complete_part()


func _ring(i: int) -> void:
	var order := phrase()
	struck_at = d.clock
	last = i
	_shots.clear()
	if i!=order[note_i]:
		note_i = 0
		replay = d.clock
		played = d.clock
		d.flash(to_global(BELLS[i]),Color("ff9472"),0.21)
		d.note(Loc.t("Listen again. Repeat just this phrase."))
		return
	d.status_until = d.clock
	help_at = d.clock+9.0
	d.flash(to_global(BELLS[i]),Color("93ffe3"),0.34)
	note_i += 1
	if note_i==order.size():
		note_i = 0
		_complete_part()


func _complete_part() -> void:
	round_i += 1
	_shots.clear()
	played = d.clock
	_heard = -1
	if round_i==2:
		completed = d.clock
		for socket in _sockets:
			socket.collision_layer = 0


func tick(_dt: float) -> bool:
	if not d.active.is_empty():
		return false
	if ready_at<0.0:
		_open()
	if art:
		art.pose()
		var j := sounding()
		if j>=0 and _heard!=j:
			art.sound(phrase()[j])
		_heard = j
	return completed>=0.0 and d.clock>=completed+2.35
