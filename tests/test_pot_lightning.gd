extends "res://tests/campaign_hand.gd"
## Spawn by a real root. Stage the attack and socket timing, never
## the answer. The strokes, payment, flight and first hit are live.
const Green := preload("res://scripts/creatures/greenheart.gd")
const View := preload("res://scripts/creatures/trial_view.gd")


func _room(story := true) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("pot_heart"),true,false,AcademySession.saved_look())
	if story:
		d.set_meta("story_beat",Green.Pod.STORY)
		d.set_meta("course_step",7)
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.yard.caster.capture_mouse = false
	attach(d)
	var a := d.active[0]
	a.next_attack = INF
	var socket: Vector3 = a.memory.anchors[0].global_position
	d.wizard.f.teleport(socket+Vector3.LEFT*1.84,true)
	await _rest(d,0.43)
	return d


func _close(d: CreatureDirector) -> void:
	release_controls()
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


func _near(a: Creature) -> Vector3:
	return a.memory.anchors[0].global_position+Vector3.RIGHT*1.56


func _snare(d: CreatureDirector, a: Creature) -> void:
	a.memory.turn = 1
	a.memory.target = d.player()
	t.check(Green.warn_snare(a) and a.telegraph>0.0,"a real rising root")


func _shot(d: CreatureDirector, school: String, wait_for := Callable()) -> void:
	var total := d.caster.events.size()
	await act(d,{"school":school,"aim":_near(d.active[0]),"size":0.24,"speed":1.56,"noise":0.0,
		"delay":0.01,"release_when":wait_for})
	if t.check(d.caster.events.size()==total+1,"one new stroke for "+school):
		var ev: CastEvent = d.caster.events.back()
		t.check(ev.spec.subject==school and ev.spec.form=="bolt" and ev.mana_before>ev.mana_after
			and ev.spec.quality==RecognitionResult.Quality.CLEAN,"paid clean "+school+" Bolt")


func _contact(a: Creature) -> bool:
	for i in 80:
		if Green.shocked(a):
			break
		await get_tree().physics_frame
	if not t.check(Green.shocked(a),"bolt reached a real root at %.3f"%a.age):
		return false
	var m := a.memory
	var ev: CastEvent = a.director.projectiles.event_for(m.sap_serial)
	t.check(ev!=null and ev.spec.subject=="lightning" and ev==a.director.caster.events.back(),"same paid serial")
	print("ORDAN_SAP ",JSON.stringify({"serial":m.sap_serial,"span":m.spark_until-m.spark_at,
		"at":m.spark_at,"pull":m.drag_until,"stage":m.stage,"heart":m.heart_hits}))
	return true


func test_paid_dry_bolt_cancels_only_a_snare_and_cannot_chain() -> void:
	var d := await _room()
	var a := d.active[0]
	var m := a.memory
	var hud := View.new()
	hud.d = d
	_snare(d,a)
	t.check(d.caster.symbols.has("Z") and not hud._sap_hint(a).is_empty(),"a visible option with the tower glyph")
	await _shot(d,"lightning")
	t.check(m.snare and not Green.shocked(a),"the click itself cannot interrupt")
	if await _contact(a):
		var until: float = m.spark_until
		t.check(not m.snare and a.telegraph==0.0 and m.turn==2 and is_equal_approx(until-m.spark_at,1.5),
			"one warning spent, 1.5 s of still roots")
		t.check(m.heart_hits==0 and m.stage==0 and m.lifted<0 and not hud._sap_hint(a).is_empty(),
			"feedback without lifting or damaging the heart")
		m.turn = 1
		t.check(not Green.warn_snare(a),"all roots share the stun")
		await _rest(d,0.21)
		await _shot(d,"lightning")
		await _rest(d,0.26)
		t.eq(m.spark_until,until,"a second paid hit does not extend the first")
		await _rest(d,maxf(0.02,until-a.age+0.02))
		t.check(Green.warn_snare(a) and hud._sap_hint(a).is_empty(),"snare returns before a new shock is ready")
	hud.free()
	await _close(d)


func test_wet_sap_frees_a_real_shin_after_the_latch() -> void:
	var d := await _room()
	var a := d.active[0]
	var m := a.memory
	await _shot(d,"water")
	await _rest(d,0.45)
	t.check(m.get("wet",0.0)>a.age and not Green.shocked(a),"real water on bark, no stun yet")
	_snare(d,a)
	await _shot(d,"lightning",func(): return m.drag_until>a.age)
	t.check(m.drag_until>a.age and is_instance_valid(m.get("ankle")) and d.has_effect("tremor"),
		"a captured shin and a shaking hand until contact")
	if await _contact(a):
		t.check(is_equal_approx(m.spark_until-m.spark_at,3.0) and not m.has("ankle")
			and m.drag_until==0.0 and not d.has_effect("tremor"),"wet conduction releases the physical pull")
		t.check(m.stage==1 and m.heart_hits==0,"water and lightning loosen a root and tear it, as any two spells do")
	await _close(d)


func test_stab_stops_at_a_different_socket_without_extending_the_jar() -> void:
	var d := await _room()
	var a := d.active[0]
	var m := a.memory
	Green._lift(a,1)
	a.age = m.thirst_until-1.45
	var end: float = m.thirst_until
	await _shot(d,"lightning")
	if await _contact(a):
		t.check(m.thirst_until==end and m.lifted==1 and m.stage==1 and m.spark_until>end,
			"charge reaches the other raised tip without changing the puzzle clock")
		var still := Green.Spark.branches(a,true)
		var live := Green.Spark.branches(a,false)
		t.check(still.size()==Green.Spark.CAP and still!=live and still[27][0].origin.y>1.5,
			"a crown on every branch, one higher than the others")
		var socket: Vector3 = m.anchors[1].global_position
		d.wizard.f.teleport(socket,true)
		await _rest(d,0.24)
		var queue: HitQueue = d.yard.hits
		var n := queue.size()
		a.age = end
		Green.tick(a,1.0/120.0)
		t.check(m.lifted<0 and m.stage==0 and queue.size()==n and m.heart_hits==0,"reseats without the stab")
		# Same grounded foot and real socket, now beyond the short window.
		a.age = m.spark_until+0.1
		Green._lift(a,1)
		a.age = m.thirst_until
		Green.tick(a,1.0/120.0)
		t.check(queue.size()>n,"the original stab still strikes the same foot later")
	await _close(d)


func test_cover_intercepts_and_the_standalone_trial_has_no_new_stun() -> void:
	var d := await _room()
	var a := d.active[0]
	var wall := StaticBody3D.new()
	wall.collision_layer = VoxelPart.LAYER_WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.29,3.4,4.2)
	shape.shape = box
	wall.add_child(shape)
	d.add_child(wall)
	wall.global_position = a.memory.anchors[0].global_position+Vector3.UP*1.3+Vector3.LEFT*0.3
	await _rest(d,0.07)
	t.check(d.projectiles.raycast(d.hand(),_near(a)).get("collider")==wall,"wall on the actual line")
	await _shot(d,"lightning")
	await _rest(d,0.35)
	t.check(not a.memory.has("sap_serial"),"no conduction through a wall")
	await _close(d)
	d = await _room(false)
	a = d.active[0]
	await _shot(d,"lightning")
	await _rest(d,0.35)
	t.check(not a.memory.has("sap_serial"),"standalone trial keeps its attacks")
	await _close(d)
