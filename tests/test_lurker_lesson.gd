extends "res://tests/duel_a_kit.gd"
## Story-only root lesson in the real greenhouse. Use a live wand for
## the solution, real inputs for the exit and contact for isolated wear.
const Lesson := preload("res://scripts/creatures/lurker_lesson.gd")


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _room(story := true) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("root_lurker"),true,false,AcademySession.saved_look())
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	if story:
		d.set_meta("story_beat",Lesson.STORY)
		d.set_meta("plain",true)     # (the lesson alone; what follows it: test_living_fights.gd)
		d.set_meta("course_step",6)
	await _steps(13)
	return d


func _close(d: CreatureDirector) -> void:
	d.yard.queue_free()
	await frames(2)
	Physique.forced = ""


func _up(h: Lesson) -> void:
	for i in 245:
		if not h.moving:
			break
		await get_tree().physics_frame
	await _steps(10)
	t.check(not h.moving and h.a.visual.visible,"root has emerged and can be targeted")


func _bolt(d: CreatureDirector, point: Vector3, symbol: String) -> void:
	var cam := d.yard.magister
	for i in 6:
		var way := cam.global_position.direction_to(point)
		cam.yaw = atan2(way.x,way.z)
		cam.pitch = asin(way.y)
		cam.place(0.0)
	d.caster._on_released(stroke(symbol,"bolt",0.28,0.13,7181),point)
	t.check(d.yard.caster.charged() and d.caster.fire(d.caster.aim_at()),"a real aimed "+symbol)
	await _steps(58)


func test_hunt_and_cut_with_the_real_wand() -> void:
	var d := await _room()
	var a := d.active[0]
	var h: Lesson = a.memory.root_lesson
	var p := h.focus()
	t.check(h.moving and p.y>0.02 and p.y<1.0,"a low living tip moves with the ridge")
	var ridge := Lesson.Art.frame(a,h.b,p,true,false,0.0,true)
	t.check(ridge.size()>45 and ridge.size()<180,"a single bounded ridge")
	await _up(h)
	t.check(a.home.slide(Vector3.UP).distance_to(a.pos().slide(Vector3.UP))>0.65,"real movement")
	t.check(d.projectiles.raycast(d.hand(),h.focus()).get("actor")==a,"the marker is a hittable voxel")
	await _bolt(d,h.focus(),"M")
	if t.check(not d.finished and a.alive and h.glowing(),"one Fire Bolt interrupts but does not defeat"):
		var bracket := Lesson.Art.frame(a,h.b,h.focus(),false,true,0.0,true)
		t.check(bracket.size()>20 and bracket.size()<64,"the opening is marked in reduced motion too")
		await _bolt(d,h.focus(),"square")
		t.check(d.finished and d.victory,"Earth at the neck cuts it")
	await _close(d)


func test_single_burn_chokes_and_water_stops_the_front() -> void:
	for water: bool in [false,true]:
		var d := await _room()
		var a := d.active[0]
		var h: Lesson = a.memory.root_lesson
		await _up(h)
		d.impact(a,"fire","bolt",0.55,h.focus(),Vector3.RIGHT,"","snare",711)
		await _steps(66)
		var early := a.lost_fraction()
		t.check(early>0.04 and h.glowing(),"the burn eats real cells")
		if water:
			d.impact(a,"water","bolt",0.26,a.part_target("root_fan"),Vector3.RIGHT,"","root_fan",712)
			early = a.lost_fraction()
			t.check(not h.glowing(),"water immediately puts out the front")
		await _steps(216)
		t.check(a.alive and not d.finished and not h.glowing(),"a single burn stops")
		if water:
			t.check(is_equal_approx(early,a.lost_fraction()),"no scheduled ash after water")
		else:
			t.check(absf(a.lost_fraction()-0.35)<0.018,"medium shot takes around a third including its crater")
		await _close(d)


func test_wait_for_the_warning_then_pull_away_or_ward() -> void:
	for ward: bool in [false,true]:
		var d := await _room()
		var a := d.active[0]
		var h: Lesson = a.memory.root_lesson
		var warned := false
		for i in 690:
			if a.telegraph>0.0 and a.moves.cur.get("id","")=="ankle_snare":
				warned = true
			if d.has_effect("root"):
				break
			await get_tree().physics_frame
		if t.check(warned and d.has_effect("root"),"the active creature warns before binding"):
			if ward:
				d.guard_button = MOUSE_BUTTON_RIGHT
				await _steps(5)
				d.guard_button = 0
			else:
				d.yard.caster.keys.s = true
				await _steps(39)
				t.check(d.has_effect("root") and h.resist>0.22,"the vine holds for a short pull")
				await _steps(26)
				d.yard.caster.keys.s = false
			t.check(not d.has_effect("root") and not a.memory.has("mount"),"escape restores movement")
			t.check(h.safe_until>a.age+2.8 and h.resist==0.0,"a full recovery window")
		await _close(d)


func test_precise_stone_still_works_and_regular_trial_retains_fire() -> void:
	var d := await _room()
	var a := d.active[0]
	var h: Lesson = a.memory.root_lesson
	await _up(h)
	d.impact(a,"earth","bolt",0.38,a.part_target("root_fan"),Vector3.RIGHT,"","root_fan",734)
	t.check(a.alive and not d.finished,"a body hit alone is not the weak spot")
	d.impact(a,"earth","bolt",1.0,h.focus(),Vector3.RIGHT,"","snare",735)
	await _steps(5)
	t.check(d.finished and d.victory,"precision can skip the burn")
	await _close(d)
	d = await _room(false)
	a = d.active[0]
	t.check(not a.memory.has("root_lesson") and not a.react_row().get("no_sever",false),"no inherited story state")
	d.impact(a,"fire","bolt",0.60,a.part_target("snare"),Vector3.RIGHT,"","snare",736)
	await _steps(5)
	t.check(d.finished and d.victory,"ordinary trial still takes one Fire Bolt")
	await _close(d)
