extends "res://tests/bestiary_small_a_kit.gd"
## Real Observatory and Atlas Hall. Isolate a particular move or phase
## without running a title screen, chapter checkpoint or combat bot.
const Storm := preload("res://scripts/creatures/storm_boss.gd")
const Atlas := preload("res://scripts/creatures/master_atlas.gd")


func _open(key: String, hard := true) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of(key),true,false,
			LookData.default_look(),"expert" if hard else "")
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	await steps(5)
	return d


func _close(d: CreatureDirector) -> void:
	d.cancel()
	d.yard.queue_free()
	await steps(2)
	Physique.forced = ""


func _lower(a: Creature) -> void:
	Storm._break(a,a.pos())
	a.age = float(a.memory.recover_until)+0.05


func test_charge_escalates_with_a_fresh_lock_then_ice_grounds_it() -> void:
	var d := await _open("devouring_cloud")
	var a := first(d)
	var m := a.memory
	_lower(a)
	Storm.hit(a,"lightning","bolt",a.pos(),"")
	Storm.tick(a,0.0)
	t.eq(m.storm_move,"storm_bolt","two sparks start ordinary lightning")
	a.telegraph = 0.05
	Storm.hit(a,"lightning","bolt",a.pos(),"")
	t.check(m.storm_move=="chain_storm" and a.telegraph>=1.0,"full charge resets the entire tell")
	var forks := []
	Storm.CloudArt._forks(a,forks)
	t.eq(forks.size(),90,"three lightning forks and three spark columns")
	var at: Vector3 = m.target
	d.wizard.f.teleport(d.player()+Vector3.BACK*2.0)
	Storm.tick(a,0.0)
	t.eq(m.target,at,"stepping away leaves all three warnings behind")
	Storm.hit(a,"ice","bolt",a.pos(),"")
	t.check(m.charges==3 and a.telegraph==0.0 and m.storm_move=="","frost grounds the charge before launch")
	Storm.fire(a)
	t.check(d.projectiles._shots.is_empty(),"no phantom bolts")
	await _close(d)


func test_split_cloud_spends_both_pools_on_one_real_three_bolt_volley() -> void:
	var d := await _open("devouring_cloud")
	var a := d.active[0]
	_lower(a)
	_lower(a)
	var twin := d.active[1]
	twin.age = a.age
	for i in 2:
		Storm.hit(a,"lightning","bolt",a.pos(),"")
	Storm.tick(a,0.0)
	Storm.tick(twin,0.0)
	t.check(a.memory.storm_move=="chain_storm" and twin.telegraph==0.0,"one warning between both cells")
	var target: Vector3 = a.memory.target
	a.telegraph = 0.0
	Storm.fire(a)
	t.check(a.memory.charges==0 and twin.memory.charges==0,"the shared meal is spent")
	var start := a.age
	for tick in [0.19,0.2,0.39,0.4]:
		a.age = start+float(tick)
		twin.age = a.age
		Storm.tick(a,0.0)
		Storm.tick(twin,0.0)
		t.eq(d.projectiles._shots.size(),1+floori(float(tick)*5.0),"real projectiles at 0.2 second intervals")
	for shot: Dictionary in d.projectiles._shots:
		t.check(shot.enemy and shot.school=="lightning" and is_equal_approx(shot.power,1.25),"chain power and ownership")
		t.check((shot.v as Vector3).normalized().dot((shot.pos as Vector3).direction_to(target))>0.999,"same announced line")
	d.challenge.left = 0.0
	d.challenge.tick(0.01)
	t.check(d.challenge.phase=="rest" and twin.telegraph==0.0 and a.memory.chain_left==0,"no twin or floor attack during recovery")
	t.check(float(twin.memory.ready.chain_storm)>=start+11.99,"shared cooldown")
	await _close(d)


func test_rune_order_and_three_safe_to_dodge_marks_survive_a_sidestep() -> void:
	var d := await _open("rune_snake")
	var a := first(d)
	var b := a.brain as RuneSnakeBrain
	if t.check(begin(a,"litany") and b.score.size()==3,"three consecutive living links wind up"):
		t.eq(Atlas.cells(d).size(),132,"each school has its own glyph and line")
		var order := b.score.duplicate(true)
		d.wizard.f.teleport(d.player()+Vector3.BACK*2.4)
		d.challenge.left = 0.0
		await steps(6)
		t.eq(d.challenge.phase,"rest","the ink attack waits for the litany")
		t.eq(b.score[0].at,order[0].at,"the snake does not follow the step")
		var fired := 0
		for i in 245:
			await steps(1)
			if 3-b.score.size()==fired:
				continue
			if not t.check(not d.projectiles._shots.is_empty(),"the announced stone fires"):
				break
			var shot: Dictionary = d.projectiles._shots.back()
			t.eq(shot.school,["fire","water","telekinesis"][fired],"school order")
			t.check((shot.v as Vector3).normalized().dot((shot.pos as Vector3).direction_to(order[fired].at))>0.999,"each school honours its mark")
			fired += 1
			if fired==3:
				break
		t.eq(fired,3,"three launches")
		t.check(Atlas.cells(d).is_empty(),"each shot retires its sign")
	await _close(d)


func test_frozen_litany_leaves_the_counter_window_quiet() -> void:
	var d := await _open("rune_snake")
	var a := first(d)
	var b := a.brain as RuneSnakeBrain
	t.check(begin(a,"litany"),"ripple begins")
	await steps(6)
	b.on_knock({"tier":KnockbackModel.ROCK,"school":"ice"})
	d.challenge.left = 0.0
	await steps(15)
	t.check(b.score.is_empty() and not a.moves.busy() and d.projectiles._shots.is_empty(),"ice cancels all queued links")
	t.check(d.challenge.phase=="rest" and Atlas.busy(a),"time to aim at the head")
	d.impact(a,"water","bolt",0.45,a.part_target("head"),Vector3.RIGHT,"","head",854)
	await steps(4)
	t.check(d.finished and d.victory,"the original head counter still wins")
	await _close(d)


func test_moon_commits_one_orbit_and_one_place() -> void:
	var d := await _open("star_grain")
	var a := first(d)
	var b := a.brain as StarGrainBrain
	if t.check(begin(a,"moon_sling"),"moon winds up"):
		var from := b.orbit_id
		var at := b.aim_at
		t.check(from!="" and Atlas.cells(d).size()==22,"a bright moon and its arc")
		d.wizard.f.teleport(d.player()+Vector3.BACK*1.65)
		await secs(a.telegraph+0.07)
		t.check(b.aim_at==at and at.distance_to(d.player())>1.0,"the landing spot stays behind")
		t.eq(b.moon_gone,int(from.substr(6)),"the announced orbit fires")
		t.check(Atlas.cells(d).is_empty(),"moon arc clears")
	await _close(d)


func test_tug_breaks_on_cover_distance_or_release() -> void:
	for counter in ["wall","step","release"]:
		var d := await _open("star_grain")
		var a := first(d)
		place(d,a,4.2,1.65)
		var b := a.brain as StarGrainBrain
		var pen := d.yard.caster
		pen.begin(pen.wand_hand())
		t.check(b._tug_open() and begin(a,"tug"),"unobstructed writing starts a pull")
		await steps(9)
		t.check(not Atlas.cells(d).is_empty(),"dust points to the wand")
		await secs(a.telegraph+0.05)
		t.check(b.pulling and d.has_effect("gravity"),"real pull on a held line")
		match counter:
			"wall":
				var body := StaticBody3D.new()
				var block := CollisionShape3D.new()
				block.shape = BoxShape3D.new()
				body.collision_layer = VoxelPart.LAYER_WORLD
				body.add_child(block)
				d.add_child(body)
				body.global_position = a.pos().lerp(d.hand(),0.5)
			"step":
				d.wizard.f.teleport(a.pos()+Vector3.LEFT*7.4)
			"release":
				pen.cancel()
				d.guard_button = MOUSE_BUTTON_RIGHT
		await steps(5)
		t.check(not b.pulling and not d.has_effect("gravity"),"break the live tether with "+counter)
		await _close(d)


func test_regular_lessons_do_not_inherit_master_moves() -> void:
	for key in ["devouring_cloud","rune_snake","star_grain"]:
		var d := await _open(key,false)
		var a := first(d)
		if key=="devouring_cloud":
			_lower(a)
			for i in 2:
				Storm.hit(a,"lightning","bolt",a.pos(),"")
			Storm.tick(a,0.0)
			t.check(not Storm._chain_ready(a) and a.memory.storm_move=="storm_bolt","ordinary cloud stays single-shot")
		else:
			t.check(not a.brain.get("master"),"ordinary Atlas lesson unchanged")
		await _close(d)
