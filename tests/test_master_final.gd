extends "res://tests/bestiary_small_a_kit.gd"
## Master 17–20. Drive individual moves in production rooms. Assertions
## inspect the actual charge, rays, contacts and projectiles.
const Boss := preload("res://scripts/creatures/boss_ai.gd")
const Prism := Boss.Prism
const Lecturer := Boss.Lecturer
const Toad := preload("res://scripts/creatures/bestiary/alchemy_toad.gd")
const Bell := preload("res://scripts/creatures/bestiary/living_bell.gd")


func _open(id: String, hard := true) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of(id),true,false,
			LookData.default_look(),"expert" if hard else "")
	d.caster.show_placeholder = false
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	await steps(6)
	return d


func _close(d: CreatureDirector) -> void:
	d.caster.drop_charge("dropped")
	d.cancel()
	d.yard.queue_free()
	await steps(2)
	Physique.forced = ""


func _cast_at(d: CreatureDirector, school: String, form: String, at: Vector3) -> CastEvent:
	var ev := CastEvent.new()
	ev.caster = d.wizard
	ev.tip = d.hand()
	ev.lock_point = at
	ev.aim_dir = ev.tip.direction_to(at)
	ev.spec = SpellSpec.new()
	ev.spec.subject = school
	ev.spec.form = form
	ev.spec.speed_mps = 14.0
	ev.spec.radius_m = 0.1
	ev.spec.duration_s = 4.0
	return ev


func test_ward_reels_the_toad_and_keeps_the_spell() -> void:
	var d := await _open("alchemy_toad")
	if not t.eq(d.active.size(),2,"a pair of real jars"):
		await _close(d)
		return
	var a := d.active[0]
	var brain := a.brain as Toad
	place(d,a,2.7)
	brain.target = d.wizard.f
	var ev := _cast_at(d,"earth","bolt",a.pos())
	d.caster._charge(ev)
	brain.tick(0.0)
	t.check(a.memory.gape,"a real charged spell draws its attention")
	t.check(a.moves.start("tongue_lash",d.wizard.f),"committed lash")
	brain._begin("tongue_lash")
	t.check(Toad.Kit.paired_busy(d.active[1]),"companion waits during the lash")
	var aim: Vector3 = a.memory.aim
	var before := d.ward_strength
	d.guard_button = MOUSE_BUTTON_RIGHT
	a.moves.tick(a.telegraph+0.01)
	var mouth := d.player()+d.aim()*2.7
	t.check(not brain._block(mouth,mouth.lerp(d.player(),0.1)),"a short tongue does not touch the pane")
	t.check(brain._block(mouth,d.player()),"front Ward catches the tip")
	t.check(brain._block(mouth,d.player()) and is_equal_approx(before-d.ward_strength,12.0),"one cost per lash")
	t.check(aim==a.memory.aim and brain.pull_left==0.0 and d.caster.charge.ev==ev,"the player keeps the spell and is not pulled")
	await steps(2)
	t.check(a.torso.linear_velocity.dot(a.pos().direction_to(d.player()))>0.2,"the toad moves toward its victim")
	await _close(d)


func _draw_against_survivor(d: CreatureDirector) -> Creature:
	var a := d.active[0]
	var brain := a.brain as Toad
	d.yard.caster.begin(d.yard.caster.wand_hand())
	await secs(0.45)
	t.check(d.drawing() and brain.feint == Toad.Feint.PAIRED, "no evasive hop while both jars stand")
	d.defeat(d.active[1])
	var left: float = d.challenge.left
	d.challenge.left = 0.0
	brain.tick(0.0)
	t.check(brain.feint == Toad.Feint.PAIRED, "a due trap has priority")
	d.challenge.left = left
	for i in Engine.physics_ticks_per_second:
		await steps(1)
		if brain.feint == Toad.Feint.WATCH:
			break
	t.check(brain.feint == Toad.Feint.WATCH and is_equal_approx(a.telegraph, 0.85), "one full tell for the survivor")
	return a


func test_last_toad_hops_once_across_the_original_line() -> void:
	var d := await _open("alchemy_toad")
	var a := await _draw_against_survivor(d)
	var brain := a.brain as Toad
	var axis := brain.feint_axis
	var before := a.pos()
	t.check(absf(axis.dot(before.direction_to(d.player()))) < 0.001 and axis.is_normalized(), "sideways, no homing")
	await secs(0.7)
	t.check(a.telegraph > 0.0 and not a.moves.busy() and absf((a.pos() - before).dot(axis)) < 0.15, "no early launch")
	await secs(0.22)
	t.check(brain.feint == Toad.Feint.SPENT and a.torso.linear_velocity.dot(axis) > 0.5, "physical kick in the warned direction")
	t.check(d.drawing() and a.memory.gape and a.age < a.memory.chain_until, "open mouth, no stolen stroke or trap on landing")
	await secs(0.65)
	t.check(brain.feint == Toad.Feint.SPENT and (a.memory.get("cues", []) as Array).count("hop") == 1, "holding the drawing cannot repeat the feint")
	await _close(d)


func test_sidestep_foils_the_hop_but_charge_forward_does_not() -> void:
	var d := await _open("alchemy_toad")
	var a := await _draw_against_survivor(d)
	var brain := a.brain as Toad
	var before := a.pos()
	var forward := (before - d.player()).slide(Vector3.UP).normalized()
	d.wizard.f.teleport(d.player() + forward)
	await steps(2)
	t.check(brain.feint == Toad.Feint.WATCH, "running up the line keeps the warning")
	d.yard.caster.keys.d = true
	await secs(0.8)
	d.yard.caster.keys.d = false
	t.check(d.drawing() and absf((d.player() - brain.feint_origin).dot(brain.feint_axis)) >= 0.75, "sidestep reachable while drawing")
	t.check(brain.feint == Toad.Feint.SPENT and a.telegraph == 0.0, "crossing the line breaks the feint at once")
	await secs(0.2)
	t.check(absf((a.pos() - before).dot(brain.feint_axis)) < 0.15 and not a.moves.busy(), "stationary jar through the original landing window")
	t.check((a.memory.get("cues", []) as Array).count("hop") == 0 and a.age < a.memory.chain_until, "no pending impulse or immediate trap")
	await _close(d)


func test_survivor_overload_supersedes_the_hop() -> void:
	var d := await _open("alchemy_toad")
	var a := await _draw_against_survivor(d)
	var brain := a.brain as Toad
	for i in 3:
		var head := a.part_target("head")
		d.impact(a, "earth", "bolt", 0.08, head, d.player().direction_to(head), "", "head", 101 + i)
	t.check(brain.feint == Toad.Feint.SPENT and is_equal_approx(a.telegraph, 0.8) and a.memory.no_interrupt, "the burst owns its full tell")
	await secs(0.95)
	t.check(d.finished and d.victory, "overloading the last jar still completes the room")
	await _close(d)


func test_blades_cut_in_recovery_leaves_no_tether() -> void:
	var d := await _open("alchemy_toad")
	var a := first(d)
	var brain := a.brain as Toad
	brain.target = d.wizard.f
	a.moves.start("tongue_lash",d.wizard.f)
	brain._begin("tongue_lash")
	a.moves.tick(a.telegraph+0.01)
	a.moves.tick(0.31)
	brain.on_landed("tongue_lash",d.wizard.f,d.wizard.f.torso,4.8)
	a.last_part = "jar"
	brain.hit(a,"blades","bolt",1.0,a.pos(),Vector3.RIGHT,"")
	a.moves.tick(0.7)
	t.check(a.memory.get("no_tongue",false) and brain.pull_left==0.0 and not a.moves.busy(),"cut and recover")
	place(d,a,3.0)
	a.moves.ready_at.clear()
	a.age = 2.0
	t.eq(brain.pick_move(),"","the lost tongue cannot lash again")
	await _close(d)


func test_the_three_shards_keep_their_warned_bearings() -> void:
	var d := await _open("mirror_double")
	var a := first(d)
	var m := a.memory
	m.stage = 1
	Prism._warn(a,"shard_volley")
	var rows: Array = m.fan
	var first_ray: Vector3 = (rows[0].aim-rows[0].origin).slide(Vector3.UP)
	var last_ray: Vector3 = (rows[2].aim-rows[2].origin).slide(Vector3.UP)
	t.check(absf(first_ray.angle_to(last_ray)-deg_to_rad(12.0))<0.001,"the announced fan spans twelve degrees")
	d.wizard.f.teleport(d.player()+Vector3.BACK*2.1)
	a.telegraph = 0.0
	Boss.fire(a)
	for i in 3:
		a.age = m.volley_at
		Prism.tick(a,0.0)
		var shot: Dictionary = d.projectiles._shots.back()
		var dir: Vector3 = rows[i].origin.direction_to(rows[i].aim)
		t.check(shot.pos==rows[i].origin and shot.v.normalized().dot(dir)>0.999,"fixed launch "+str(i))
	t.check(m.volley.is_empty() and a.age<m.chain_until,"the last flight keeps its dodge window")
	var glass: Dictionary = d.projectiles._shots[1]
	var gust := _cast_at(d,"air","burst",glass.pos)
	var before: Vector3 = glass.v
	Prism.release(a,gust)
	t.eq(glass.v,before,"out of reach")
	gust = _cast_at(d,"air","burst",glass.pos)
	gust.spec.radius_m = gust.tip.distance_to(glass.pos)+0.1
	Prism.release(a,gust)
	var after: Vector3 = glass.v
	t.check(before.angle_to(after)>0.8 and is_equal_approx(before.length(),after.length()),"gust redirects live glass without losing speed")
	Prism._turn_glass(a,gust)
	t.eq(glass.v,after,"one turn per shard")
	await _close(d)


func test_both_clappers_are_reachable_and_have_independent_counters() -> void:
	var d := await _open("living_bell")
	if not t.eq(d.active.size(),2,"two hanging bells"):
		await _close(d)
		return
	var a := d.active[0]
	var b := d.active[1]
	for actor: Creature in [a,b]:
		var point := (actor.brain as Bell).striker()
		var ray: Dictionary = d.projectiles.raycast(d.hand(),point)
		t.eq(ray.get("part",""),"clapper","reachable from the initial stance")
	d.impact(a,"telekinesis","bolt",0.24,a.part_target("shell"),Vector3.RIGHT,"","shell",81)
	t.check((a.brain as Bell)._gripped() and Bell.Kit.paired_busy(b),"time for the follow-up")
	d.impact(a,"blades","bolt",0.16,(a.brain as Bell).striker(),Vector3.RIGHT,"","clapper",82)
	t.check(not a.alive and b.alive and b.memory.clapper_cuts==0,"straps remain independent")
	var ball := (b.brain as Bell).striker()
	d.impact(b,"ice","bolt",0.20,ball,Vector3.RIGHT,"","clapper",83)
	d.impact(b,"earth","bolt",0.20,ball,Vector3.RIGHT,"","clapper",84)
	await steps(2)
	t.check(d.finished and d.victory,"both solutions complete the pair")
	await _close(d)


func test_the_bells_leave_time_between_waves() -> void:
	var d := await _open("living_bell")
	d.challenge.stop()
	var a := d.active[0]
	var b := d.active[1]
	await secs(5.8)
	if t.check(not a.memory.rings.is_empty() and not b.memory.rings.is_empty(),"both belts reach their downbeat"):
		t.check(absf(a.memory.rings[0].at-b.memory.rings[0].at)>1.3,"no simultaneous erasure")
	await _close(d)


func test_sound_meets_the_wave_once() -> void:
	var d := await _open("living_bell")
	var a := first(d)
	var bell := a.brain as Bell
	bell._ring(9.0,"ring")
	var wave: Dictionary = bell.waves[0]
	var side: Vector3 = wave.plane.cross(Vector3.UP)
	t.check(is_equal_approx(Bell._reach(wave,side),5.4),"a shorter reach by the side")
	a.age += 3.0/16.0
	var ids: Array[RID] = []
	var origin: Vector3 = wave.at+wave.plane*3.0
	var cells := []
	bell._scales(wave,3.0,cells)
	t.check(not cells.is_empty() and cells.size()<=180,"the crest fits one mesh")
	d.projectiles._shot(origin,Vector3.LEFT*15,0.1,"earth",1.0,null,ids)
	bell._waves(1.0/120.0)
	t.eq(bell.waves.size(),1,"ordinary matter passes through")
	d.projectiles._shot(origin,Vector3.LEFT*15,0.1,"sound",1.0,null,ids)
	bell._waves(1.0/120.0)
	t.check(bell.waves.is_empty() and d.projectiles._shots.back().left==0.0,"the crossing spends exactly one Sound Bolt")
	await _close(d)


func test_chalk_cloud_falls_and_can_be_cleared_locally() -> void:
	var d := await _open("forgotten_lecturer")
	var a := first(d)
	a.memory.stage = 2
	for school in ["air","water","fire"]:
		Lecturer._warn(a,"eraser_clap")
		a.telegraph = 0.0
		Boss.fire(a)
		Lecturer.tick(a,0.0)
		t.check(d.has_effect("ink") and Lecturer.Art.cells(a).size()<1300,"local chalk and bounded paint")
		var far := _cast_at(d,"water","bolt",a.pos())
		far.tip += Vector3.BACK*6.0
		Lecturer.judged(d,far)
		t.check(d.has_effect("ink"),"another aisle cannot rinse this one")
		var sweep := _cast_at(d,school,"nova" if school=="fire" else "burst",a.pos())
		Lecturer.judged(d,sweep)
		t.check(not d.has_effect("ink") and a.memory.dust_until<=a.age,"cleared with "+school)
	await _close(d)


func test_slate_warns_all_three_paths_and_stops_for_a_late_wall() -> void:
	var d := await _open("forgotten_lecturer")
	var a := first(d)
	var m := a.memory
	m.stage = 1
	Lecturer._warn(a,"chalk_stub")
	var marks := []
	Lecturer.Art._threats(a,marks)
	t.check(m.stubs.size()==3 and marks.size()==42,"three distinct arcs")
	d.wizard.f.teleport(d.player()+Vector3.BACK*1.7)
	a.telegraph = 0.0
	Boss.fire(a)
	t.check(m.shots.size()==2 and d.projectiles._shots.back().pos==m.stubs[0].origin,"one chalk stub in flight, two still marked")
	m.shots.clear()
	Lecturer._warn(a,"easel_ram")
	var old: float = m.ram_stop
	var at: Vector3 = (m.ram_from+m.ram_dir*2.6).slide(Vector3.UP)
	var wall := _cast_at(d,"earth","wall",at).spec
	wall.radius_m = 1.2
	d.projectiles._field(wall,at,m.ram_dir)
	await steps(2)
	a.telegraph = 0.0
	Boss.fire(a)
	Lecturer._drive(a,0.0)
	t.check(old>4.8 and m.ram_stop<2.6 and m.ram_stop>0.9,"the new stone stops the ram short of the wizard")
	await _close(d)


func test_ordinary_rooms_remain_single_encounters() -> void:
	for key in ["alchemy_toad","living_bell"]:
		var d := await _open(key,false)
		t.check(d.active.size()==1 and not d.active[0].brain.get("master"),"ordinary "+key)
		if key == "alchemy_toad":
			d.yard.caster.begin(d.yard.caster.wand_hand())
			await secs(1.0)
			var brain := d.active[0].brain as Toad
			t.check(d.drawing() and brain.feint == Toad.Feint.SOLO, "the ordinary toad keeps its usual gape")
		await _close(d)
