extends "res://tests/campaign_hand.gd"
## Normal Observatory controls for the two height changes. Smaller fixtures
## isolate the costs, the exact impulse at release, and critical timing.
const Storm := preload("res://scripts/creatures/storm_boss.gd")
const Coach := preload("res://scripts/creatures/trial_view.gd")


func _open() -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("devouring_cloud"),true,false,
		AcademySession.saved_look())
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.yard.caster.capture_mouse = false
	attach(d)
	for frame in 5:
		await get_tree().physics_frame
	d.active[0].memory.plain = true   # (its body, not the parts of the story fight: test_boss_acts.gd)
	return d


func _close(d: CreatureDirector) -> void:
	release_controls()
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


func _tone(a: Creature, color: Color) -> int:
	var cells := Storm.CloudArt.cells(a)
	t.check(cells.size()<=440,"bounded sky, %d voxels" % cells.size())
	var found := 0
	for cell: Array in cells:
		if cell[2]==color:
			found += 1
	return found


func _paid(school: String) -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	t.check(d.caster.symbols.has(d.glyph(school)) and m.break_goal==2,"the story cloud knows "+school)
	var start := a.pos().y
	await act(d,{"school":school,"aim":a.pos,"speed":1.24,"size":0.23,"noise":0.0,"delay":0.03})
	if not t.eq(d.caster.events.size(),1,"one stroke"):
		await _close(d)
		return
	var ev: CastEvent = d.caster.events[0]
	t.check(Storm.steers(ev.spec) and ev.spec.subject==school and ev.mana_after<ev.mana_before,"paid "+school+" Bolt")
	t.eq(Storm.altitude(a),"","no effect before swept contact")
	for frame in 2*Engine.physics_ticks_per_second:
		if Storm.altitude(a)!="" or d.finished:
			break
		await get_tree().physics_frame
	if not t.check(Storm.altitude(a)==school and d.projectiles.event_for(a.last_spell_id)==ev,
			"the registered "+school+" hit the cloud at "+a.last_part):
		await _close(d)
		return
	var deadline: float = m.altitude_until
	t.check(absf(deadline-a.age-4.0)<0.02 and not m.hungry and m.charges==1,"four seconds from a real feeding")
	if school=="gravity":
		t.eq(_tone(a,Storm.CloudArt.IRON),2,"two weights beside the eye")
	else:
		t.check(_tone(a,Storm.CloudArt.LILAC)>=48 and _tone(a,Storm.CloudArt.IRON)==0,"two rising wings")
	await act(d,{"wait":2.70,"guard":true})
	var height := a.pos().y
	print("ORDAN_CLOUD ",JSON.stringify({"school":school,"start_m":start,"after_m":height,
		"cost":ev.mana_before-ev.mana_after,"time_from_hit":4.0-(deadline-a.age),"part":a.last_part,
		"scale":a.torso.part_scale,"bolt_scale":a.body_for("bolt").part_scale,
		"touching":[a.torso.get_contact_count(),a.body_for("bolt").get_contact_count(),a.body_for("vortex").get_contact_count()]}))
	if school=="gravity":
		t.check(a.body_for("bolt").part_scale<a.torso.part_scale and a.rig._links.has("bolt"),
			"folded lightning remains attached while low")
		t.check(height<start-1.35 and absf(height-2.5)<0.50,"heavy cloud physically descended")
	else:
		t.check(height>start+1.20 and absf(height-(a.home.y+2.0))<0.55,"lift raised the physical kernel")
	t.check(not d.finished and m.breaks==0 and not m.hungry and not d.victory,"weight never opens the eye or breaks a phase")
	await act(d,{"wait":1.50,"guard":true})
	t.check(Storm.altitude(a)=="" and _tone(a,Storm.CloudArt.IRON)==0 and _tone(a,Storm.CloudArt.LILAC)==0,
		"only the real hunger timer survives")
	for frame in 4*Engine.physics_ticks_per_second:
		if m.hungry or d.finished:
			break
		await get_tree().physics_frame
	# The altitude spell changed where the eye opened. The playable
	# response now has two steps. Walking comes before casting.
	var wall: Dictionary = Storm.Ground.of(a).find("hail_wall")
	if t.check(m.hungry and not wall.is_empty(), "the moving core opened its real hail ring"):
		var cue := Coach.storm_plan(a)
		t.eq(cue.goal, Loc.t("Step into the calm under its eye."), "outside the ring, close the distance")
		t.check(cue.get("release", false) and not cue.has("school"), "no wasted cast into the hail")
		d.wizard.f.teleport(wall.at + Vector3.UP)
	t.check(m.hungry and Coach.storm_plan(a).get("combo",false),"Fire and Water still required")
	await _close(d)


func test_paid_gravity_and_levitation_move_the_real_kernel() -> void:
	await _paid("gravity")
	await _paid("levitation")


func _registered(a: Creature, serial: int, school: String) -> CastEvent:
	var ev := CastEvent.new()
	ev.caster = a.director.wizard
	ev.spec = SpellSpec.new()
	ev.spec.form = "bolt"
	ev.spec.subject = school
	ev.mana_before = 66.0
	ev.mana_after = 50.0
	a.director.projectiles._events[serial] = ev
	a.last_spell_id = serial
	return ev


func _near(a: Creature) -> void:
	var spot: Vector3 = a.director.player().slide(Vector3.UP)+Vector3.RIGHT*4.2+Vector3.UP*4.9
	a.set_pose(Transform3D(a.torso.global_basis,spot))


func _gust(case: String, expected: float) -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	_near(a)
	_registered(a,23,"gravity")
	Storm.hit(a,"gravity","bolt",a.pos(),"")
	Storm.tick(a,0.0)
	t.check(m.storm_move=="downdraft" and m.heavy_rain and a.telegraph>=0.70,"close storm commits to a full tell")
	t.eq(_tone(a,Storm.CloudArt.SQUALL),40,"eight arrowheads indicate heavy rain")
	var locked: Vector3 = m.target
	match case:
		"ward": d.guard_button = MOUSE_BUTTON_RIGHT
		"dodge": d.wizard.f.teleport(d.player()+Vector3.BACK*3.7)
		"lift":
			_registered(a,24,"levitation")
			Storm.hit(a,"levitation","bolt",a.pos(),"")
			t.check(a.telegraph==0 and m.storm_move=="" and m.charges==2 and not m.heavy_rain
				and m.ready.get("downdraft",0.0)>a.age and a.next_attack>a.age,"the lift spends the gust but feeds a second charge")
	t.eq(m.target,locked,"no retargeting")
	a.telegraph = 0.0
	Storm.fire(a)
	var force := 0.0
	for row: Dictionary in d.yard.hits._q:
		var hit: HitEvent = row.ev
		if hit.school=="water" and hit.radius_m>0.0:
			force = hit.momentum()
	t.check(is_equal_approx(force,expected),"%s got %.2f N s, expected %.2f" % [case,force,expected])
	t.check(d.has_effect("storm_wet")==bool(case=="open") and m.breaks==0,"wet on an unguarded hit only")
	await _close(d)


func test_downdraft_preserves_ward_evasion_and_a_last_moment_lift() -> void:
	await _gust("open",28.6)
	await _gust("ward",14.3)
	await _gust("dodge",0.0)
	await _gust("lift",0.0)


func test_weight_cannot_stack_or_buff_a_locked_normal_gust() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	Storm._warn(a,"downdraft")
	var wrong := _registered(a,5,"gravity")
	wrong.mana_after = wrong.mana_before
	Storm._weigh(a,"gravity")
	_registered(a,6,"gravity").spec.payload = "fire"
	Storm._weigh(a,"gravity")
	_registered(a,7,"gravity").spec.copies = 3
	Storm._weigh(a,"gravity")
	t.eq(Storm.altitude(a),"","no unpaid, hybrid or copied height effect")
	var valid := _registered(a,8,"gravity")
	t.eq(Coach.storm_plan(a,valid.spec).goal,Coach.altitude_tip("gravity"),"explain the trade before firing")
	Storm.hit(a,"gravity","bolt",a.pos(),"")
	var end: float = m.altitude_until
	t.check(not m.heavy_rain and _tone(a,Storm.CloudArt.SQUALL)==0,"no surprise extra force after the warning")
	a.age += 0.4
	_registered(a,9,"gravity")
	Storm.hit(a,"gravity","bolt",a.pos(),"")
	t.check(m.altitude_until==end and m.charges==2,"feeding twice never extends the same effect")
	Storm._open(a)
	t.check(Coach.storm_plan(a,valid.spec).get("discharge",false),"never encourage feeding an open eye")
	# (Its hail lets a spell through only from the calm under the eye.)
	d.wizard.f.teleport(Vector3(m.eye.x,d.player().y,m.eye.z))
	await get_tree().physics_frame
	a.last_spell_id = 0
	Storm.hit(a,"fire","bolt",a.pos(),"water")
	t.check(m.breaks==1 and Storm.altitude(a)=="" and not m.heavy_rain,"the next phase starts clean")
	await _close(d)
