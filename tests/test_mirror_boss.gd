extends Node
## Test the live campaign avatar and the actual posed mirror. Nothing in
## the wand tests calls impact() or passes a synthetic point to fire().
const Boss := preload("res://scripts/creatures/boss_ai.gd")
const Prism := Boss.Prism
var t


func _open(hard := false) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("mirror_double"),true,false,
		AcademySession.saved_look(),"expert" if hard else "")
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.yard.caster.frame_clock = true
	for i in 4:
		await get_tree().physics_frame
	# He has slipped its blade, so it traces his phrase; its chase is held (test_living_bosses).
	d.active[0].memory.slipped = true
	d.active[0].memory.beat_at = INF
	return d


func _close(d: CreatureDirector) -> void:
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


func _record(a: Creature, school: String, form := "bolt") -> CastEvent:
	var ev := CastEvent.new()
	ev.spec = SpellSpec.new()
	ev.spec.form = form
	ev.spec.subject = school
	ev.spec.speed_mps = 14.0
	ev.spec.radius_m = 0.11
	ev.spec.power = 1.0
	ev.tip = a.director.hand()
	ev.lock_point = Prism.aim(a)
	ev.aim_dir = ev.tip.direction_to(ev.lock_point)
	Prism.release(a,ev)
	return ev


func _contact(a: Creature, ev: CastEvent, serial: int) -> void:
	a.director.projectiles._events[serial] = ev
	a.director.impact(a,ev.spec.subject,ev.spec.form,1.0,Prism.aim(a),ev.aim_dir,"","prism",serial)


func test_story_duplicate_bolts_reflect_without_a_counter_crack() -> void:
	var d := await _open()
	d.set_meta("story_beat",29)
	var a := d.active[0]
	var m := a.memory
	for i in 3:
		_record(a,"ice")
	Prism._preview(a)
	t.check(m.phrase.size()==3 and Prism.in_window(a) and m.needs_variety and m.answer=="","three Ice Bolts return without offering a crack")
	var wrong := _record(a,"fire")
	_contact(a,wrong,121)
	t.check(m.stage==0,"Fire cannot claim the repeated phrase")
	Prism._forget(a)
	for school in ["fire","earth","ice"]:
		_record(a,school)
	Prism._preview(a)
	t.check(not m.needs_variety and m.answer=="water","different Bolts offer their actual counter")
	var answer := _record(a,"water")
	_contact(a,answer,122)
	t.eq(m.stage,1,"one plane for the fresh phrase")
	t.check(m.fresh.size()==1 and m.fresh[0].ev==answer,"the counter starts the next phrase")
	await _close(d)


func test_snapshot_and_single_use() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	if not t.check(m.has("double"),"chapter boss"):
		await _close(d)
		return
	var first := _record(a,"fire")
	Prism.release(a,first)
	_record(a,"earth")
	Prism._preview(a)
	t.check(m.fresh.size()==2 and not Prism.in_window(a),"no copy from two casts or the same release twice")
	_record(a,"ice")
	Prism._preview(a)
	t.check(m.known==["fire","earth","ice"] and m.answer=="water","snapshot and correct counter")
	t.check(Prism.Art.cells(a).size()>90,"a readable preview")
	var water := _record(a,"water")
	t.check("water" not in m.known,"the answer does not count against itself")
	_contact(a,water,73)
	t.check(m.stage==1 and not Prism.in_window(a),"a fresh counter cracks exactly one plane")
	t.check(m.fresh.size()==1 and m.fresh[0].ev==water,"answer leads next phrase")
	_contact(a,water,73)
	t.eq(m.stage,1,"duplicate contact")
	await _close(d)


func test_known_counter_and_glancing_returns() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	for school in ["fire","water","earth"]:
		_record(a,school)
	Prism._preview(a)
	var water := _record(a,"water")
	_contact(a,water,44)
	t.check(m.stage==0 and m.returns.size()==1,"a repeated counter cannot crack its own pattern")
	var direct := -a.torso.global_basis.z
	a.last_part = "prism"
	var normal := Prism._normal(a,Prism.aim(a),direct)
	t.check(direct.bounce(normal).dot(-direct)>0.99,"chest sends it straight back")
	a.last_part = "arm_r"
	normal = Prism._normal(a,a.torso.to_global(Vector3(0.57,0.15,0.24)),direct)
	t.check(direct.bounce(normal).dot(-direct)<0.7,"a sloped shoulder sends it wide")
	a.age += 0.34
	Boss.tick(a,0.0)
	t.eq(m.return_count,0,"a ring gives time to react")
	a.age += 0.02
	Boss.tick(a,0.0)
	t.check(m.return_count==1 and is_equal_approx(d.projectiles._shots.back().power,0.60),"real weaker return")
	t.check(is_equal_approx(water.spec.power,1.0),"the source spell stays intact")
	_contact(a,_record(a,"arcane"),45)
	t.check(m.fresh.is_empty() and m.known.is_empty() and not Prism.in_window(a),"Arcane wipes a trapped pattern")
	await _close(d)


func test_master_chain_and_flank() -> void:
	var d := await _open(true)
	if d.challenge:
		d.challenge.stop()
	var a := d.active[0]
	var m := a.memory
	for school in ["fire","earth","ice"]:
		_record(a,school)
	Prism._preview(a)
	t.check(m.hard and is_equal_approx(a.telegraph,0.55),"hard preview")
	a.telegraph = 0.0
	Boss.fire(a)
	t.check(m.copy_count==1 and d.projectiles._shots.back().school=="fire","first of three")
	for i in 2:
		a.age = m.copy_at+0.001
		Boss.tick(a,0.0)
	t.check(m.copy_count==3 and is_equal_approx(m.window_until-a.age,2.0),"copies once and keeps the last two seconds")
	a.age = m.window_until+6.0
	Boss.tick(a,0.0)
	t.check(m.copy_count==3 and not Prism.in_window(a),"waiting never replays consumed spells")
	m.stage = 1
	_record(a,"earth")
	_record(a,"earth")
	Prism._warn(a,"mirror_pane")
	a.telegraph = 0.0
	Boss.fire(a)
	t.eq(m.pane,"earth","three recent stones make a pane")
	var axis: Vector3 = m.pane_face
	var edge := Vector3.UP.cross(axis)*2.0
	var p: Vector3 = m.pane_at
	t.check(Prism.pane_contact(a,p+axis,p-axis).is_finite(),"front contact")
	t.check(not Prism.pane_contact(a,p+edge+axis,p+edge-axis).is_finite(),"flank bypass")
	t.check(not Prism.pane_contact(a,p-axis,p+axis).is_finite(),"no rear return")
	var tiles := Prism.Art.cells(a)
	t.check(tiles.size()>70 and tiles.size()<1300,"pane and crack share one batch")
	await _close(d)


func _aim(d: CreatureDirector, p: Vector3) -> void:
	var cam := d.yard.magister
	for i in 5:
		var way := cam.global_position.direction_to(p)
		cam.yaw = atan2(way.x,way.z)
		cam.pitch = clampf(asin(way.y),deg_to_rad(Tuning.f("camera.pitch_min_deg")),deg_to_rad(Tuning.f("camera.pitch_max_deg")))
		cam.place(0.0)


func _draw(d: CreatureDirector, a: Creature, glyph: String, answer: bool, form := "bolt") -> bool:
	var pen := d.yard.caster
	var s := StrokeSynth.new(hash(glyph+form) & 0xffff).draw({"symbol":glyph,"ending":form,
		"noise":0.25,"size":0.25,"events":true,"hz":120,"screen":get_viewport().get_visible_rect().size})
	var index := 1
	pen.begin(pen.wand_hand())
	while pen.drawing and pen.stroke_time() < s.released_at:
		await get_tree().physics_frame
		while pen.drawing and index < s.size() and pen.stroke_time() >= s.times[index]:
			pen.pen_to(s.crosshair+s.points[index]-s.points[0])
			index += 1
	pen.release()
	_aim(d,Prism.aim(a) if answer else Vector3(3.3,1.95,6.4))
	if not t.check(d.caster.fire(),"real "+glyph):
		return false
	t.eq(d.caster.events.back().spec.form,form,"recognized form")
	for i in 3:
		await get_tree().physics_frame
	return true


func test_counter_three_real_phrases() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	if not t.check(m.has("double"),"Mirror Hall installed"):
		await _close(d)
		return
	# Every answer counts as the first RELEASE of the following phrase.
	var phrases := [["M","square","triangle"],["square","M"],["square","wave"]]
	var answers := ["wave","triangle","M"]
	for step in 3:
		# Keep enough for two new casts and the answer. Holding the Ward
		# would stall the natural refill, so lower it between phrases.
		for i in 840:
			if d.finished or d.caster.pool.mana >= 51.0:
				break
			await get_tree().physics_frame
		for glyph: String in phrases[step]:
			if not await _draw(d,a,glyph,false):
				await _close(d)
				return
		d.guard_button = MOUSE_BUTTON_RIGHT
		for i in 965:
			if d.finished or Prism.in_window(a):
				break
			await get_tree().physics_frame
		d.guard_button = 0
		await get_tree().physics_frame
		if not t.check(Prism.in_window(a) and m.answer not in m.known,"an open counter for "+str(m.known)):
			break
		if not await _draw(d,a,answers[step],true):
			break
		for i in 175:
			if d.finished or m.stage>step:
				break
			await get_tree().physics_frame
		if not t.eq(m.stage,step+1,"answer at "+str(a.age)+" on "+a.last_part):
			break
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.check(d.finished and d.victory,"all three real counters won")
	await _close(d)
