extends "res://tests/campaign_hand.gd"
## One uninterrupted four-stroke encounter. The separate boundary tests
## inject contact records to isolate invalid casts and the timing cut-off.
const Whale := preload("res://scripts/creatures/ink_whale_boss.gd")
const View := preload("res://scripts/creatures/trial_view.gd")


func _open() -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("ink_whale"),true,false,AcademySession.saved_look())
	d.set_meta("story_beat",Whale.STORY_BEAT)
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.yard.caster.capture_mouse = false
	attach(d)
	for i in 5:
		await get_tree().physics_frame
	d.active[0].memory.plain = true   # (its body and its old order; the parts of the story fight: test_boss_acts.gd)
	return d


func _close(d: CreatureDirector) -> void:
	release_controls()
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


func _sand(a: Creature) -> int:
	var cells := Whale.Art.cells(a,Whale.aim(a))
	t.check(cells.size()<=1300,"the clocks fit in the existing pool mesh")
	var color := Whale.Art.SAND.srgb_to_linear()
	var count := 0
	for row: Array in cells:
		var dye: Color = row[1]
		if is_equal_approx(dye.r,color.r) and is_equal_approx(dye.g,color.g) and is_equal_approx(dye.b,color.b):
			count += 1
	return count


func test_paid_last_pool_time_then_earth_hits_after_the_normal_spout() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	m.beat_at = INF   # (its hunts would drag it off the mouth the clock runs in)
	t.check(d.caster.symbols.has("hourglass") and d.glyph("time")=="hourglass" and _sand(a)==0,"Time in the vault")
	for i in 2:
		await act(d,{"school":"ice","aim":Whale.aim(a),"noise":0.0,"size":0.23,"speed":1.65,"delay":0.03})
		for tick in Engine.physics_ticks_per_second:
			if m.pools.size()==2-i:
				break
			await get_tree().physics_frame
		if not t.check(m.pools.size()==2-i,"two real Ice seals, shot %d"%(i+1)):
			await _close(d)
			return
	var at: Vector3 = m.current.global_position
	await act(d,{"school":"time","aim":at,"noise":0.0,"size":0.23,"speed":1.5,"delay":0.03})
	t.check(m.sand.is_empty(),"release alone does nothing")
	for tick in Engine.physics_ticks_per_second:
		if not m.sand.is_empty():
			break
		await get_tree().physics_frame
	if not t.check(not m.sand.is_empty(),"Time hit the last mouth at %.2f s in %s"%[a.age,m.mode]):
		await _close(d)
		return
	var time: CastEvent = d.projectiles.event_for(m.sand.serial)
	t.check(d.caster.events.size()==3 and time==d.caster.events[2] and time.spec.subject=="time"
		and time.mana_before>time.mana_after and _sand(a)>=8,"paid clock and visible grains")
	t.check(m.hits==0 and m.pools.size()==1,"Time never seals the last opening or marks the whale")
	var contact: float = m.sand.at
	var below := false
	for tick in 4*Engine.physics_ticks_per_second:
		if m.mode=="breach":
			break
		if m.mode=="surface" and absf(m.rise_at-a.age-0.84)<0.01:
			below = a.pos().y<0.30 and not Whale.rising_target(a)
		await get_tree().physics_frame
	if not t.check(below and m.mode=="breach" and m.move=="spout","slow physical ascent, normal first attack"):
		await _close(d)
		return
	var start: float = m.since
	var span: float = m.up_until-start
	t.check(is_equal_approx(span,4.0) and absf(a.telegraph-0.95)<0.03,"double the exposure, same spout warning")
	await act(d,{"wait":2.04,"guard":true})
	t.check(m.mode=="breach" and m.ready.has("spout"),"the jet still fired")
	m.dazed_until = m.up_until   # (only a dazed whale is marked: living_bosses.md)
	await act(d,{"school":"earth","aim":func(): return Whale.aim(a),"size":0.24,"noise":0.0,"speed":1.35,"delay":0.03})
	for tick in Engine.physics_ticks_per_second:
		if m.hits==1:
			break
		await get_tree().physics_frame
	var strike: CastEvent = d.projectiles.event_for(a.last_spell_id)
	t.check(m.hits==1 and m.scored and not d.finished and m.last_hit_at>start+2.0 and m.last_hit_at<start+span
		and strike!=null and strike.spec.subject=="earth" and strike.mana_before>strike.mana_after,
		"the fourth stroke hit the real body in the extra interval")
	print("ORDAN_HOURGLASS ",JSON.stringify({"pool":_xyz(at),"time_cost":time.mana_before-time.mana_after,
		"contact":contact,"breach":start,"open":span,"hit_after":m.last_hit_at-start,"marks":m.hits}))
	for tick in 2*Engine.physics_ticks_per_second:
		if m.mode=="dive":
			break
		await get_tree().physics_frame
	t.check(m.mode=="dive" and m.sand.is_empty() and _sand(a)==0,"one exposure only")
	await _close(d)


func _fixture(a: Creature, serial: int, school := "time") -> CastEvent:
	var ev := CastEvent.new()
	ev.caster = a.director.wizard
	ev.spec = SpellSpec.new()
	ev.spec.subject = school
	ev.spec.form = "bolt"
	ev.spec.copies = 1
	ev.spec.quality = RecognitionResult.Quality.CLEAN
	ev.mana_before = 54.0
	ev.mana_after = 29.0
	a.director.projectiles._events[serial] = ev
	return ev


func _tag(a: Creature, serial: int, pool: Area3D) -> void:
	var ev: CastEvent = a.director.projectiles.event_for(serial)
	Whale.seal(a,pool,ev.spec,pool.global_position,serial)


func test_clock_obeys_the_final_opening_and_the_ice_rewind() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	var ui := View.new()
	ui.d = d
	var first := _fixture(a,77)
	_fixture(a,78,"ice")
	_tag(a,77,m.current)
	t.check(m.sand.is_empty() and not ui._time_clue(a),"no early trap or hint on arrival")
	_tag(a,78,m.all_pools[1])
	t.check(ui._time_clue(a) and ui._guide().school=="ice","optional cue leaves the main lesson alone")
	_tag(a,78,m.all_pools[2])
	m.mouths[m.all_pools[1]].rams = 2
	_tag(a,77,m.all_pools[1])
	t.check(m.mouths[m.all_pools[1]].rams==0 and m.sand.is_empty(),"Time on ice still repairs it")
	first.mana_after = first.mana_before
	_tag(a,77,m.current)
	t.check(m.sand.is_empty(),"unpaid")
	first.mana_after = 29.0
	first.spec.copies = 2
	_tag(a,77,m.current)
	t.check(m.sand.is_empty(),"no spread")
	first.spec.copies = 1
	d.activity = "koi_whale"
	_tag(a,77,m.current)
	t.check(m.sand.is_empty() and not ui._time_clue(a),"separate optional quest")
	d.activity = ""
	_tag(a,77,m.current)
	# Slowing the last mouth does not daze its owner. The main lesson
	# points to a sealed lid until the whale actually hits it.
	var step := Whale.Acts.next(a)
	var cue := ui._guide()
	t.check(m.sand.get("serial")==77 and not ui._time_clue(a),"the paid clock replaces its optional hint")
	t.check(step.id=="bait" and step.walk and Whale.sealed_near(a,step.stand)!=null
		and cue.goal==Loc.t(step.say) and cue.get("release",false) and not cue.has("school"),
		"lead it onto the ice before preparing a strike")
	Whale._reopen(a,m.all_pools[1])
	t.check(m.sand.is_empty(),"a broken seal spoils a pending slow")
	t.check(ui._guide().get("school")=="ice","repair the opened lid first")
	# A fresh clock and a real lid collision lead to the Earth cue.
	# Only the collision is injected. The ascent and opening run live.
	_tag(a,78,m.all_pools[1])
	_fixture(a,79)
	_tag(a,79,m.current)
	var lid: Area3D = m.all_pools[1]
	Whale._ram_up(a,{"at":lid.global_position})
	t.check(m.sand.get("serial")==79 and m.daze_at>0.0 and not ui._guide().has("school"),
		"wait for the stunned whale to surface")
	for tick in 8*Engine.physics_ticks_per_second:
		if Whale.dazed(a):
			break
		await get_tree().physics_frame
	var strike := ui._guide()
	t.check(m.mode=="breach" and Whale.dazed(a) and Whale.Acts.next(a).id=="belly"
		and not ui._time_clue(a) and strike.get("school")=="earth" and strike.get("bolt",false),
		"prepare a real Earth Bolt only in the opening")
	ui.free()
	await _close(d)


func test_halfway_clock_cannot_stack_relocate_or_linger() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	_fixture(a,77)
	_fixture(a,78,"ice")
	_fixture(a,79)
	for i in [1,2]:
		_tag(a,78,m.all_pools[i])
	m.hits = 1
	Whale._rise(a)
	var bank: Vector3 = m.breach_offset
	var normal: float = m.rise_at-a.age
	a.age += normal*0.5
	_tag(a,77,m.current)
	var end: float = m.rise_at
	t.check(is_equal_approx(end-a.age,normal) and is_equal_approx(end-a.age,a.age-m.since),"only the remaining half slows")
	_tag(a,79,m.current)
	t.check(m.sand.get("serial")==77 and m.rise_at==end and m.breach_offset==bank,"no second payment stacks or changes the bank")
	Whale._dive(a,m.current)
	Whale._rise(a)
	t.check(is_equal_approx(m.rise_at-a.age,normal),"next ascent runs at normal speed")
	a.age = m.rise_at-0.18
	_tag(a,79,m.current)
	t.check(m.sand.is_empty(),"too late once the head is surfacing")
	await _close(d)
