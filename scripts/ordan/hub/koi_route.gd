extends Node3D
## A light current carries one fish. Each bounce samples the actual mirror
## orientation at arrival. The crystal emits along local +X in every room.
const Art := preload("res://scripts/ordan/hub/koi_art.gd")
const SOURCE := Vector3(-1.68,1.52,-2.56)
const FIRST := Vector3(2.48,1.52,-2.56)
const SECOND := Vector3(2.48,1.52,2.56)
const EXIT := Vector3(-1.68,1.52,2.56)
const TARGETS := [SOURCE,FIRST,SECOND]
const SPEED := 3.7
const MISS_RANGE := 1.33
const TURN_HINT := "Turn the marked mirror with an Earth Bolt."
const START_HINT := "Fire a Light Bolt at the crystal to send the koi."
const SPRING_HINT := "Light Bolt at the crystal. Turn the last mirror after launch."
const RACE_HINT := "Quick! Earth Bolt at the last mirror!"
const GUIDE := "Guide the koi through the arch of pearls."
var d: CreatureDirector
var stage := 0
var ready_at := -1.0
var completed := -1.0
var _cleared := -1.0
var course_speed := SPEED
var aligned := [false,false]
var running := false
var escaped := false
var leg := 0
var fish := SOURCE
var direction := Vector3.RIGHT
var destination := FIRST
var retries := 0
var art: Art
var _sockets: Array[Area3D] = []
var _shots: Array[SpellSpec] = []


func start(director: CreatureDirector) -> void:
	d = director
	stage = ["koi_pool","koi_eater","koi_whale"].find(d.activity)
	if stage==0:
		_open()


func _open() -> void:
	ready_at = d.clock
	if stage>0:
		# All foes have already gone. Do not let their last spout, our
		# old walls or a stray copy of the solving Bolt hit the new board.
		d.status_until = d.clock
		var p := d.player()
		rotation.y = PI if p.x>0.0 else 0.0
		if absf(p.x)<4.2:
			position.x = -4.3 if p.x>0.0 else 4.3
		# Keep clear of the edge props even when the fight ends in a corner.
		position.z = clampf(p.z,-2.25,2.25)
	for i in (2 if stage==0 else 3):
		var target := Area3D.new()
		target.set_meta("lesson_target",i)
		target.collision_layer = SpellLayers.LAYER_SPELL
		target.collision_mask = 0
		target.monitoring = false
		var col := CollisionShape3D.new()
		col.shape = Courtyard._box(Vector3(0.84,1.55,1.13))
		target.add_child(col)
		add_child(target)
		target.position = TARGETS[i]
		_sockets.append(target)
	d.caster.cast.connect(_release)
	if not d.yard.headless:
		art = Art.new()
		add_child(art)
		art.build(self)


func gate() -> Vector3:
	return SECOND if stage==0 else EXIT


func next_target() -> int:
	if ready_at<0.0 or completed>=0.0 or escaped:
		return -1
	if leg==0 and not aligned[0]:
		return 1
	if stage>0 and not aligned[1] and (stage==1 or running):
		return 2
	return -1 if running else 0


func focus() -> Vector3:
	var i := next_target()
	return to_global(TARGETS[i]) if i>=0 else Vector3.INF


func lesson() -> Dictionary:
	if completed>=0.0 or not d.active.is_empty():
		return {}
	if ready_at<0.0:
		return {"school":"","release":true,"bolt":false,"goal":Loc.t(GUIDE)}
	var i := next_target()
	if i<0:
		return {"school":"","release":true,"bolt":false,"goal":Loc.t(GUIDE)}
	if i==0:
		return {"school":"light","bolt":true,"goal":Loc.t(SPRING_HINT if stage==2 else START_HINT)}
	return {"school":"earth","bolt":true,"goal":Loc.t(RACE_HINT if stage==2 and i==2 else TURN_HINT)}


func wall(_field: Dictionary) -> void:
	pass


func _release(ev: CastEvent) -> void:
	if d.finished or completed>=0.0 or not ev.spec or ev.spec.backfire or ev.spec.quality==RecognitionResult.Quality.CRUMBLE:
		return
	var spec := ev.spec
	if spec.form!="bolt" or spec.subject not in ["earth","light"] or not spec.payload.is_empty():
		return
	if _shots.size()>=12:
		_shots.pop_front()
	_shots.append(spec)


func hit(i: int, spec: SpellSpec) -> void:
	if ready_at<0.0 or completed>=0.0 or d.finished or escaped or not _shots.has(spec):
		return
	_shots.erase(spec) # one release can move at most one mirror, including copies
	if i<0 or i>=_sockets.size():
		return
	if i==0:
		if not running and spec.subject=="light":
			_launch()
		return
	if spec.subject!="earth" or i<=leg:
		return
	if stage==2 and i==2 and not running:
		d.note(Loc.t(SPRING_HINT))
		return
	aligned[i-1] = not aligned[i-1]
	d.status_until = d.clock
	d.flash(to_global(TARGETS[i]),Color("8dfce1") if aligned[i-1] else Color("ff895e"),0.22)


func _launch() -> void:
	running = true
	_shots.clear()
	d.status_until = d.clock
	if stage==2:
		# 4.6 seconds for the moving shot. Two missed runs can extend
		# this to 7.6s, without changing the recipient or firing for you.
		course_speed = (SOURCE.distance_to(FIRST)+FIRST.distance_to(SECOND))/(4.6+minf(3.0,1.5*retries))
	d.flash(to_global(SOURCE),Color("ffdf8a"),0.32)


func _reset() -> void:
	d.flash(to_global(fish),Color("ff9954"),0.34)
	_shots.clear()
	running = false
	escaped = false
	leg = 0
	fish = SOURCE
	direction = Vector3.RIGHT
	destination = FIRST
	if stage==2:
		aligned[1] = false
	retries += 1
	d.note(Loc.t("The koi swam back. Try the crystal again.") if next_target()==0 else Loc.t(TURN_HINT))


func normal(i: int) -> Vector3:
	# A quarter turn interchanges the two possible 45 degree faces.
	var along := (i==0)==bool(aligned[i])
	return (Vector3.RIGHT+Vector3.BACK*(-1.0 if along else 1.0)).normalized()


func _arrive() -> void:
	if escaped:
		_reset()
		return
	if fish.distance_squared_to(gate())<0.001:
		completed = d.clock
		running = false
		_shots.clear()
		for area in _sockets:
			area.collision_layer = 0
		d.flash(to_global(gate()),Color("ffdc78"),0.58)
		return
	direction = direction.bounce(normal(leg)).normalized()
	leg += 1
	var goal := SECOND if leg==1 else EXIT
	escaped = direction.dot(fish.direction_to(goal))<0.99
	destination = fish+direction*MISS_RANGE if escaped else goal
	if leg==2 or escaped:
		course_speed = SPEED
	d.flash(to_global(fish),Color("ff855b") if escaped else Color("fff9c8"),0.18)


func _swim(dt: float) -> void:
	var next := fish.move_toward(destination,course_speed*dt)
	if not d.projectiles._ray(to_global(fish),to_global(next)).is_empty():
		_reset()
		return
	fish = next
	if fish==destination:
		_arrive()


func tick(dt: float) -> bool:
	if not d.active.is_empty():
		return false
	if ready_at<0.0:
		if _cleared<0.0:
			d.projectiles.clear()
			_cleared = d.clock
		# Let the death animation land. Remove the fallen voxels from
		# the targeting sweep before introducing the spell receivers.
		if not d.fallen.is_empty():
			if d.clock<_cleared+1.6:
				return false
			for body: Creature in d.fallen:
				if is_instance_valid(body):
					d.flash(body.pos(),Color("ffdfa4"),0.45)
					body.queue_free()
			d.fallen.clear()
		_open()
	if running:
		_swim(dt)
	if art:
		art.pose()
	return completed>=0.0 and d.clock>=completed+2.4
