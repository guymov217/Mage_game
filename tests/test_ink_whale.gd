extends Node
## Test the live campaign avatar and the actual posed whale. Nothing in
## the wand tests calls impact() or passes a synthetic point to fire().
const Boss := preload("res://scripts/creatures/boss_ai.gd")
const Whale := Boss.Whale
var t


func _open(hard := false) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("ink_whale"),true,false,
		AcademySession.saved_look(),"expert" if hard else "")
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.yard.caster.frame_clock = true
	for i in 4:
		await get_tree().physics_frame
	d.active[0].memory.plain = true   # (its body and its old order; the parts of the story fight: test_boss_acts.gd)
	return d


func _close(d: CreatureDirector) -> void:
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


func _spec(school: String, form := "bolt") -> SpellSpec:
	var spec := SpellSpec.new()
	spec.subject = school
	spec.form = form
	return spec


func test_master_lids_and_counters() -> void:
	var d := await _open(true)
	if d.challenge:
		d.challenge.stop()
	var a := d.active[0]
	var m := a.memory
	if not t.check(m.has("vault"),"chapter variant"):
		await _close(d)
		return
	t.eq(m.pools.size(),4,"Master has an extra mouth")
	var ice: Area3D = m.pools[1]
	var earth: Area3D = m.pools[2]
	var ash: Area3D = m.pools[3]
	Whale.seal(a,ice,_spec("ice"),ice.global_position)
	Whale.seal(a,earth,_spec("earth"),earth.global_position)
	Whale.seal(a,ash,_spec("fire"),ash.global_position)
	t.eq(m.pools.size(),2,"Fire needs sustained heat")
	var fire := _spec("fire","beam")
	for i in 21:
		Whale.seal(a,ash,fire,ash.global_position)
		a.age += 0.1
	t.eq(m.pools.size(),1,"two seconds of continuous heat")
	Whale.seal(a,m.current,_spec("ice"),m.current.global_position)
	t.eq(m.pools.size(),1,"retains an escape route")
	m.retort = true
	Whale._counter(a)
	t.check(m.move=="plug" and a.telegraph>0.0,"stone gets a warning")
	a.telegraph = 0.0
	Boss.fire(a)
	t.check(earth in m.pools and d.projectiles._shots.back().school=="earth","ejects an actual stone")
	for i in 3:
		m.retort = true
		m.ready.clear()
		Whale._counter(a)
		t.check(m.move=="ram" and a.telegraph>0.0 and not m.pools.has(ice),"crack before breaking the ice")
		a.telegraph = 0.0
		Boss.fire(a)
	t.check(ice in m.pools and not ash in m.pools,"three rams break ice but cannot revive ash")
	Whale.raise_lid(d.active,earth.global_position,_spec("life","raise"))
	t.check(not m.pools.has(earth),"a living lid")
	a.age += 4.1
	Boss.tick(a,0.0)
	t.check(m.pools.has(earth),"the living cover wears off")
	await _close(d)


## It has just broken its head on a lid he sealed: only then can it be marked (docs/bestiary/living_bosses.md).
func _rammed(a: Creature) -> void:
	a.memory.beat_at = INF
	for pool: Area3D in a.memory.all_pools:
		if not pool in a.memory.pools:
			Whale._ram_up(a,{"at":Vector3(pool.global_position.x,0.0,pool.global_position.z)})
			return


func test_telegraphs_and_scoring() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	var point := a.pos()
	for id: String in ["tail","rain","spout","undertow","flop"]:
		Whale._warn(a,id)
		var amount := Whale.Art.cells(a,point).size()
		t.check(amount>280 and amount<1300 and a.telegraph>=0.55,id+" has room for a visual warning")
	Whale.hit(a,"earth","",point)
	t.eq(m.hits,0,"no score underwater")
	a.last_part = "whale"
	m.mode = "breach"
	Whale.hit(a,"earth","",point)
	t.eq(m.hits,0,"other ways out")
	for i in [1,2]:
		var pool: Area3D = m.all_pools[i]
		Whale.seal(a,pool,_spec("ice"),pool.global_position)
	Whale.hit(a,"earth","",point)
	t.eq(m.hits,0,"awake, its blubber closes over the blow")
	_rammed(a)
	Whale.hit(a,"earth","",point)
	Whale.hit(a,"earth","",point)
	t.eq(m.hits,1,"at most one mark per normal breach")
	t.check(Whale.Art.cells(a,point).size()>300,"the gilded letter and cracks render together")
	await _close(d)


func _aim(d: CreatureDirector, p: Vector3) -> void:
	var cam := d.yard.magister
	for i in 5:
		var way := cam.global_position.direction_to(p)
		cam.yaw = atan2(way.x,way.z)
		cam.pitch = clampf(asin(way.y),deg_to_rad(Tuning.f("camera.pitch_min_deg")),deg_to_rad(Tuning.f("camera.pitch_max_deg")))
		cam.place(0.0)


func _draw(d: CreatureDirector, a: Creature, glyph: String, form := "bolt") -> bool:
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
	var m := a.memory
	var lids := int(m.pools.size())
	var hits := int(m.hits)
	if glyph=="square":
		for i in 190:
			if m.mode=="breach" or d.finished:
				break
			await get_tree().physics_frame
	_aim(d,Whale.aim(a))
	if not t.check(d.caster.fire(),"fire "+glyph):
		return false
	t.eq(d.caster.events.back().spec.form,form,"recognized form")
	for i in 115:
		await get_tree().physics_frame
		if d.finished or m.hits>hits or m.pools.size()<lids:
			break
	return t.check(m.hits>hits if glyph=="square" else m.pools.size()<lids,"successful "+glyph+" at "+str(a.age)+"s ("+str(m.mode)+")")


func test_visible_head_during_rise() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	for i in [1,2]:
		var pool: Area3D = m.all_pools[i]
		Whale.seal(a,pool,_spec("ice"),pool.global_position)
	_rammed(a)
	for frame in 500:
		if Whale.rising_target(a):
			break
		await get_tree().physics_frame
	if t.check(Whale.rising_target(a),"the head becomes visible before the body clears the ink"):
		var start := d.hand()
		var direction := start.direction_to(a.part_target("whale"))
		var hit: Dictionary = d.projectiles.raycast(start,start+direction*15.0)
		if t.check(hit.get("actor")==a and hit.position.y>0.30 and hit.has("cell"),"only real visible voxels"):
			d.impact(a,"earth","bolt",1.0,hit.position,direction,"",hit.part,11)
			t.check(m.hits==1 and m.scored,"a shot while rising counts")
			for frame in 115:
				if m.mode=="breach":
					break
				await get_tree().physics_frame
			d.impact(a,"earth","bolt",1.0,a.part_target("whale"),direction,"","whale",12)
			t.check(m.hits==1 and m.mode=="breach","the same rise cannot be scored again")
	await _close(d)


func test_five_real_aimed_bolts() -> void:
	await _five_aimed(false)


func test_story_five_real_aimed_bolts_follow_the_bank() -> void:
	await _five_aimed(true)


func _five_aimed(story: bool) -> void:
	var d := await _open()
	if story:
		# AcademyCourse adds this marker after the actors have spawned.
		d.set_meta("story_beat",20)
	var a := d.active[0]
	var m := a.memory
	if not t.check(m.has("vault"),"Ink Vault installed"):
		await _close(d)
		return
	for i in 2:
		if not await _draw(d,a,"triangle"):
			await _close(d)
			return
	for i in 3:
		d.guard_button = MOUSE_BUTTON_RIGHT
		for frame in 915:
			if m.mode=="swim" and m.move=="":
				break
			await get_tree().physics_frame
		_rammed(a)
		for frame in 915:
			if (m.mode=="surface" and m.rise_at-a.age<0.62) or d.finished:
				break
			await get_tree().physics_frame
		d.guard_button = 0
		if not t.check(m.mode=="surface","rising from ink "+str(i)+" at "+str(a.pos())+" "+str(m.mode)):
			break
		var bank: Vector3 = m.breach_offset
		if story and i>0:
			t.check(bank.z>2.0 if i==1 else bank.z< -2.0,"the two later shots lead opposite sides")
			t.check(Whale.Art.cells(a,Whale.aim(a)).size()<1300,"bank warning stays in the existing mesh")
		else:
			t.eq(bank,Vector3.ZERO,"first shot and standalone trials stay centred")
		if not await _draw(d,a,"square"):
			break
		if story and i==1:
			t.check((a.pos()-m.current.global_position).slide(Vector3.UP).dot(bank.normalized())>1.5,
				"the physical whale reached the side that was marked")
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.check(d.finished and d.victory and m.hits==3,"three separate breaches")
	await _close(d)


func test_story_tell_is_locked_and_the_flop_lane_follows_the_whale() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	d.set_meta("story_beat",20)
	m.hits = 1
	t.eq(Whale._bank(a),Vector3.ZERO,"no bank before the pools are sealed")
	for i in [1,2]:
		var pool: Area3D = m.all_pools[i]
		Whale.seal(a,pool,_spec("ice"),pool.global_position)
	for task in ["expert","koi_whale"]:
		d.activity = task
		t.eq(Whale._bank(a),Vector3.ZERO,"special activities keep their normal breach")
	d.activity = ""
	var old_aim := Whale.aim(a)
	var start := a.pos()
	Whale._rise(a)
	var offset: Vector3 = m.breach_offset
	t.eq(a.pos(),start,"a warning does not teleport the body")
	t.check((Whale.aim(a)-old_aim).is_equal_approx(offset),"aim cue leads the committed crest")
	var opening: Vector3 = m.current.global_position
	var crossing := start.lerp(Whale._crest(a),inverse_lerp(start.y,Whale._crest(a).y,opening.y))
	t.check(crossing.distance_to(opening)<m.radius,"the diagonal still crosses the last open pool")
	var tell := []
	Whale.Art._mouth(tell,a,m.current)
	var plain := []
	m.breach_offset = Vector3.ZERO
	Whale.Art._mouth(plain,a,m.current)
	m.breach_offset = offset
	t.check(tell.size()>plain.size() and (tell[0][0].origin-opening).dot(offset)>0.0,
		"gilt fin on the rising side from the first warning frame")
	m.hits += 1
	t.eq(Whale._crest(a).slide(Vector3.UP),(opening+offset).slide(Vector3.UP),
		"a hit during the rise cannot flip the current breach")
	Whale._warn(a,"flop")
	var line: Vector3 = m.flop_dir
	var origin := opening+offset
	t.check(line.is_equal_approx((d.player()-origin).slide(Vector3.UP).normalized()),"flop starts at the bank")
	var warning := []
	Whale.Art._threats(warning,a)
	var middle: Vector3 = (warning[0][0].origin+warning[1][0].origin)*0.5
	t.check((middle-origin).slide(Vector3.UP).normalized().is_equal_approx(line),"paint and hit lane share their origin")
	Whale._dive(a,m.current)
	t.eq(m.breach_offset,Vector3.ZERO,"the next swim starts without the old tell")
	var side: Area3D = m.all_pools[1]
	Whale._reopen(a,side)
	Whale.seal(a,m.current,_spec("ice"),opening)
	t.check(m.current==side and Whale._bank(a).x< -2.0 and Whale._bank(a).z==0.0,"a side pool banks along the vault")
	await _close(d)


## Up after its leap it hangs where its own rules hold it. (The box of its ink, left on the stone, once stood it on a pillar 2.5 m
## high, with its eye out of reach.)
func test_nothing_holds_it_up_but_itself() -> void:
	var d := await _open()
	var a := d.active[0]
	var worst := 0.0
	var seen := 0
	for i in 1500:
		await get_tree().physics_frame
		if a.memory.mode == "breach" and a.memory.move == "" and a.memory.flop_from <= 0.0:
			seen += 1
			if seen > 24:
				worst = maxf(worst, a.pos().y - d.Boss.Whale._crest(a).y)
		elif seen > 24:
			break
	t.check(seen > 24, "it came up and rested there")
	t.check(worst < 0.35, "no higher than it means to be: %.2f m over" % worst)
	d.yard.queue_free()
	await get_tree().process_frame
