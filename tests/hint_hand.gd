extends "res://tests/duel_a_kit.gd"
## The hand that does what a hint says (test_hints.gd, test_heart_fair.gd): goes where it leads, draws and sends one spell at the ring.
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const SIZES := {"small":0.15,"medium":0.27}
const STEP_S := 0.3
var _n := 4000


func _open(id: String, beat := -1) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of(id),true,false,AcademySession.saved_look())
	if beat >= 0:
		d.set_meta("story_beat",beat)
		d.set_meta("course_step",1)
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	if d.challenge:
		d.challenge.stop()
	await _steps(0.1)
	return d


func _close(d: CreatureDirector) -> void:
	d.yard.queue_free()
	await frames(2)
	Physique.forced = ""


func _steps(seconds: float) -> void:
	for i in ceili(seconds*Engine.physics_ticks_per_second):
		await get_tree().physics_frame


## The fight's own will is held (nothing hits him), and its rules go on.
func _calm(d: CreatureDirector) -> void:
	for a: Creature in d.active:
		a.next_attack = a.age+999.0
		if a.memory.has("beat_at"):
			a.memory.beat_at = a.age+999.0
	d.wizard.f.blood = 100.0


func _go(d: CreatureDirector, to: Vector3) -> void:
	if to.is_finite():
		d.wizard.f.teleport(Vector3(to.x,d.player().y,to.z),true)
		_look(d,d.clue.focus())   # (and turns to it: his hand is in front of him)
		await _steps(0.5)


func _look(d: CreatureDirector, at: Vector3) -> void:
	var cam := d.yard.magister
	for i in 6:
		var way := cam.global_position.direction_to(at)
		cam.yaw = atan2(way.x,way.z)
		cam.pitch = clampf(asin(way.y),deg_to_rad(Tuning.f("camera.pitch_min_deg")),deg_to_rad(Tuning.f("camera.pitch_max_deg")))
		cam.place(0.0)


## One spell from his wand at `at`, as it is drawn and sent in a fight.
func _throw(d: CreatureDirector, school: String, at: Callable, bolt: bool, size: float, payload := "") -> bool:
	_look(d,at.call())
	_n += 1
	d.caster.pool.mana = 100.0
	d.caster._on_released(stroke(d.glyph(school),"bolt" if bolt else "burst",size,0.1,_n),at.call())
	if d.yard.caster.charged():
		_look(d,at.call())
		d.caster.fire(d.caster.aim_at())
	elif bolt:
		return false
	return true


## Does what the hint says until it has an effect, `most` times at the most. Returns how many blows it took (0: it lied).
func obey(d: CreatureDirector, s: Dictionary, school: String, size: float, most: int, tries := 3) -> int:
	var was: Array = s.done.duplicate(true)
	await _go(d,s.stand)
	for go in most:
		_calm(d)
		var stood: Vector3 = d.clue.focus()
		var sent := await _throw(d,school,func() -> Vector3: return d.clue.focus(),bool(s.bolt) or school != s.school,size)
		if not sent and tries > 0:
			tries -= 1   # (his hand slipped: no spell came)
			return await obey(d,d.Clue.next(d),school,size,most-go,tries)
		for i in 130:
			await get_tree().physics_frame
			_calm(d)
			if d.finished or d.Clue.next(d).get("done",[]) != was:
				return go+1
		var line: Dictionary = d.projectiles.raycast(d.hand(),stood)
		if (d.clue.focus().distance_to(stood) > 0.6 or line.get("collider") is RigidBody3D and line.get("actor") == null) and tries > 0:
			tries -= 1   # (it moved away from under his spell, or a loose piece flew into it: that is a miss, not a lie)
			return await obey(d,d.Clue.next(d),school,size,most-go,tries)
	var at: Vector3 = d.clue.focus()
	var hit: Dictionary = d.projectiles.raycast(d.hand(),at) if at.is_finite() else {}
	print("   HINT_FAILED ",s.id," at ",at.snappedf(0.1)," from ",d.player().snappedf(0.1)," stand ",s.stand," meets ",hit.get("collider")," ",hit.get("part","")," ",hit.get("position","")," mark ",d.yard.magister.unproject_position(at)," sent ",d.caster.events.back().spec.subject if not d.caster.events.is_empty() and d.caster.events.back().spec else "?"," lock ",d.caster.events.back().lock_point," clock ",d.clock," shots ",d.projectiles._shots.map(func(x): return [x.get("school"),x.get("p"),x.get("v")])," fired ",d.caster.events.back().fired_at," part ",d.active.map(func(a): return a.last_part)," refused ",d.clue.refusals," wards ",d.active.map(func(a): return [a.memory.get("guard",""),a.stagger,a.memory.get("stage")]))
	return 0


## Walks the fight by its hints. `other`: with schools the hint only allows (`any`), never the one it shows.
func walk(id: String, size: String, other := false, beat := -1) -> Array:
	var d := await _open(id,beat)
	var seen := []
	var others := ["water","shadow","ice","arcane","nature","metal","lightning"].filter(func(x: String) -> bool: return d.caster.symbols.has(d.glyph(x)))
	var last := ""
	for go in 60:
		_calm(d)
		var s: Dictionary = d.Clue.next(d)
		if d.finished or s.is_empty():
			break
		if s.shut:
			await _steps(0.2)
			continue
		if not s.id in seen:
			seen.append(s.id)
		var school: String = s.school
		if other and s.any:
			school = others[go%others.size()]
		var blows := await obey(d,s,school,float(SIZES[size]),2 if other and s.any else 1)
		if not t.check(blows > 0,"%s, %s: '%s' with a %s %s works (%d)" % [id,s.id,s.say,size,school,blows]):
			break
		await _steps(STEP_S)
		if d.finished:
			break
		var now: Dictionary = d.Clue.next(d)
		t.check(d.clue.step.id == now.id and (now.at as Vector3).distance_to(d.clue.step.at) < 0.4,"%s: the light says %s" % [id,now.id])
		last = s.id
	t.check(d.finished and d.victory,"%s is won by its hints alone (%s, %s; last %s, saw %s)" % [id,size,"other schools" if other else "the shown ones",last,seen])
	await _close(d)
	return seen
