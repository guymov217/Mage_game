extends "res://tests/bestiary_small_a_kit.gd"
## Master rooms 13–16. Use the production director, charge, physics
## contacts and hostile projectiles, driving a chosen warning by hand.
const Boss := preload("res://scripts/creatures/boss_ai.gd")
const Whale := Boss.Whale
const Mother := Boss.Mother
const Moth := preload("res://scripts/creatures/bestiary/glyph_moth.gd")
const Echo := preload("res://scripts/creatures/bestiary/wandering_echo.gd")


func _open(id: String, master := true) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of(id),true,false,
			LookData.default_look(),"expert" if master else "")
	d.caster.show_placeholder = false
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	await steps(5)
	return d


func _close(d: CreatureDirector) -> void:
	d.caster.drop_charge("dropped")
	d.cancel()
	d.yard.queue_free()
	await steps(2)
	Physique.forced = ""


func _bolt(d: CreatureDirector, school: String) -> CastEvent:
	var ev := CastEvent.new()
	ev.caster = d.wizard
	ev.tip = d.hand()
	ev.spec = SpellSpec.new()
	ev.spec.subject = school
	ev.spec.form = "bolt"
	ev.spec.speed_mps = 12.0
	ev.spec.mass_kg = 1.0
	ev.spec.size_class = RecognitionResult.Size.LARGE
	return ev


func test_last_mouth_alternates_and_locks_the_rise() -> void:
	var d := await _open("ink_whale")
	var a := first(d)
	var m := a.memory
	for i in [1,2,3]:
		var pool: Area3D = m.all_pools[i]
		Whale.seal(a,pool,_bolt(d,"ice").spec,pool.global_position)
	t.check(m.pools.size()==1 and Whale._bank(a).is_zero_approx(),"the first breach is straight")
	m.hits = 1
	Whale._rise(a)
	var offset: Vector3 = m.breach_offset
	var point := Whale._crest(a)
	m.hits = 2
	t.check(offset.z>2.0 and Whale._bank(a).is_equal_approx(-offset),"the next warning will bank left")
	t.eq(Whale._crest(a),point,"a hit during the rise never moves this target")
	t.check(Whale.Art.cells(a,Whale.aim(a)).size()<1300,"four pools and a gilded fin fit")
	await _close(d)


func test_water_washes_just_one_shower() -> void:
	var d := await _open("ink_whale")
	var a := first(d)
	Whale._warn(a,"rain")
	var paint := []
	Whale.Art._threats(paint,a)
	t.check(paint.size()==126 and Whale.Art.cells(a,Whale.aim(a)).size()<1300,"56 drops, shadows and rim strokes")
	var p := d.player()
	d.wizard.f.teleport(p+Vector3.BACK*2.7)
	a.telegraph = 0.0
	Boss.fire(a)
	Whale._hazards(a,0.0)
	t.check(not d.has_effect("ink"),"the shower stays on its mark")
	d.wizard.f.teleport(p)
	d.guard_button = MOUSE_BUTTON_RIGHT
	Whale._hazards(a,0.0)
	t.check(not d.has_effect("ink"),"Ward keeps the ink off")
	d.guard_button = 0
	Whale._hazards(a,0.0)
	t.check(d.effect_left("ink")>4.9,"an uncovered wand is stained")
	var ev := _bolt(d,"water")
	ev.spec.backfire = true
	d._dispatch(ev)
	t.check(d.has_effect("ink"),"a failed release cannot clean the wand")
	var mix := _bolt(d,"air")
	mix.spec.payload = "water"
	d._dispatch(mix)
	Whale._hazards(a,0.0)
	t.check(not d.has_effect("ink"),"a Water payload washes without immediate reapplication")
	a.age += 1.2
	a.memory.rain_until = a.age+1.0
	Whale._hazards(a,0.0)
	t.check(d.has_effect("ink"),"the next shower still stains")
	await _close(d)


func test_perch_drains_only_on_contact_then_firing_burns_the_feeder() -> void:
	var d := await _open("glyph_moth")
	var a := first(d)
	var b := a.brain as Moth
	a.age = 1.0
	a.set_pose(Transform3D(Basis.IDENTITY,d.hand()+Vector3.UP))
	d.set_meta("held_orb",{"school":"earth"})
	t.check(not b._can_perch(d.hand()),"a test hint is not a live orb")
	var ev := _bolt(d,"earth")
	ev.spec.charge = 1.25
	d.caster._charge(ev)
	var ch := d.caster.charge
	var fuse := ch.left_s(d.caster.clock)
	b.tick(0.0)
	if not t.check(b.watched==ch and a.telegraph>=0.3,"visible feeder warning"):
		await _close(d)
		return
	a.moves.tick(a.telegraph+0.01)
	b._perch(0.52,d.hand())
	t.eq(ev.spec.charge,1.25,"out of reach")
	a.set_pose(Transform3D(Basis.IDENTITY,d.hand()+Vector3.UP*0.10))
	b._perch(0.49,d.hand())
	t.eq(ev.spec.charge,1.25,"a partial sip leaves the orb intact")
	b._perch(0.02,d.hand())
	t.check(ev.spec.charge==1.0 and is_equal_approx(ev.spec.power,0.80),"first step drinks charge")
	b._perch(0.50,d.hand())
	t.check(ev.spec.size_class==RecognitionResult.Size.MEDIUM and ev.spec.radius_m<0.50 and ev.spec.mass_kg<0.8,"then size")
	t.check(ch.left_s(d.caster.clock)==fuse and d.caster.charge==ch,"same paid orb and fuse")
	var aim := d.hand()+Vector3.RIGHT*6.0
	t.check(d.caster.fire({"point":aim}),"a perched orb still fires")
	await steps(2)
	t.check(d.last_cast==ev and ev.lock_point==aim and not d.active.has(a),"firing that spell burns the passenger")
	await _close(d)


func test_one_feeder_can_commit_in_a_five_moth_flock() -> void:
	var d := await _open("glyph_moth")
	t.eq(d.active.size(),5,"the smaller hard flock")
	d.caster._charge(_bolt(d,"earth"))
	var count := 0
	for a: Creature in d.active:
		a.age = 1.0
		a.set_pose(Transform3D(Basis.IDENTITY,d.hand()+Vector3.UP*0.23*a.serial))
		a.brain.tick(0.0)
		if a.moves.busy():
			count += 1
	t.check(count==1 and d.active[0].moves.cur.get("id","")=="orb_perch","one warning, no competing flutter")
	await _close(d)


func test_perch_respects_ward_and_charge_identity() -> void:
	for response in ["ward","swap"]:
		var d := await _open("glyph_moth")
		var a := first(d)
		var b := a.brain as Moth
		a.set_pose(Transform3D(Basis.IDENTITY,d.hand()+Vector3.UP*0.1))
		d.caster._charge(_bolt(d,"fire"))
		t.check(a.moves.start("orb_perch",d.wizard.f),"perch windup")
		a.moves.tick(a.telegraph+0.01)
		if response=="swap":
			d.caster.drop_charge("fizzled")
			d.caster._charge(_bolt(d,"water"))
		else:
			d.guard_button = MOUSE_BUTTON_RIGHT
		b._perch(0.51,d.hand())
		t.check(a.alive and not a.moves.busy() and b.watched==null,"dislodged by "+response)
		t.eq(d.caster.charge.ev.spec.size_class,RecognitionResult.Size.LARGE,"no free sip")
		await _close(d)


func test_the_gale_keeps_both_gold_seams_fixed() -> void:
	var d := await _open("moth_mother")
	var a := first(d)
	var m := a.memory
	place(d,a,3.0)
	Mother._warn(a,"wing_gale")
	var origin: Vector3 = m.gale_from
	var axis: Vector3 = m.gale_axis
	var cells := []
	Mother.Art._moves(a,cells)
	if t.eq(cells.size(),75,"two rows of ten seams and fifty-five scales"):
		var edge: Vector3 = (cells[9][0].origin-origin).slide(Vector3.UP).normalized()
		t.check(is_equal_approx(edge.angle_to(axis),deg_to_rad(35.0)),"the rim of the shown cone")
	t.check(Mother.in_gale(a,d.player()) and not Mother.in_gale(a,origin+axis*6.1),"six metre reach")
	var side := origin+axis.rotated(Vector3.UP,deg_to_rad(40.0))*3.0
	d.wizard.f.teleport(side)
	a.telegraph = 0.0
	Boss.fire(a)
	t.check(not d.has_effect("tremor"),"five degrees outside the shown seam is safe")
	d.wizard.f.teleport(origin+axis*3.0)
	Mother._warn(a,"wing_gale")
	a.telegraph = 0.0
	Boss.fire(a)
	t.check(d.has_effect("tremor"),"staying in the fan takes the downbeat")
	await _close(d)


func test_echo_pauses_for_the_lane_then_fires_at_the_traced_spot() -> void:
	var d := await _open("wandering_echo")
	var a := first(d)
	var b := a.brain as Echo
	place(d,a,4.0)
	d._dispatch(_bolt(d,"lightning"))
	b.hit(a,"time","bolt",1.0,a.pos(),Vector3.RIGHT,"")
	t.check(b.pending==null and not a.memory.get("quick",false),"Time clears the fast return too")
	var ev := _bolt(d,"earth")
	d._dispatch(ev)
	d.challenge.phase = "tell"
	b.tick(1.0)
	t.check(not a.moves.busy() and b.pending==ev,"an arena lane takes priority")
	d.challenge.phase = "rest"
	b.tick(1.0)
	if not t.check(a.telegraph>=0.44 and b.aim_spot==d.player(),"full redraw after the lane"):
		await _close(d)
		return
	var warned := d.player()
	d.wizard.f.teleport(warned+Vector3.BACK*2.0)
	a.moves.tick(a.telegraph+0.01)
	var shot: Dictionary = d.projectiles._shots.back()
	var axis: Vector3 = shot.v.normalized()
	t.check(shot.enemy and shot.school=="earth" and shot.power==ev.spec.power,"real full strength hostile Bolt")
	t.check(axis.dot(shot.pos.direction_to(warned))>0.999 and axis.dot(shot.pos.direction_to(d.player()))<0.98,
		"the return follows its guide and misses a sidestep")
	await _close(d)


func test_paired_echoes_answer_in_turn_and_unravel_by_distance() -> void:
	var d := await _open("wandering_echo")
	if not t.eq(d.active.size(),2,"two visible ribbons"):
		await _close(d)
		return
	var near := d.active[0]
	var far := d.active[1]
	var one := near.brain as Echo
	var two := far.brain as Echo
	var first_bolt := _bolt(d,"earth")
	d._dispatch(first_bolt)
	t.check(one.pending==first_bolt and two.pending==null,"one copy per spell")
	one.hit(near,"sound","bolt",1.0,near.pos(),Vector3.RIGHT,"")
	var second_bolt := _bolt(d,"fire")
	d._dispatch(second_bolt)
	t.check(one.pending==null and two.pending==second_bolt,"the other ribbon can pick up the next answer")
	d.yard.caster.begin(d.yard.caster.wand_hand())
	d.yard.caster.cancel("button")
	await steps(2)
	t.check(not d.active.has(near) and d.active.has(far),"only the near one is inside seven metres")
	d.wizard.f.teleport(far.pos()-Vector3.RIGHT*4.5)
	d.yard.caster.begin(d.yard.caster.wand_hand())
	d.yard.caster.cancel("button")
	await steps(3)
	t.check(d.finished and d.victory,"a step in and a second cancel can clear the room")
	await _close(d)


func test_regular_wings_stay_on_their_own_tier() -> void:
	for key in ["glyph_moth","wandering_echo"]:
		var d := await _open(key,false)
		t.check(not d.active[0].brain.get("master") and d.challenge==null,"normal "+key)
		t.eq(d.active.size(),3 if key=="glyph_moth" else 1,"original count")
		await _close(d)
