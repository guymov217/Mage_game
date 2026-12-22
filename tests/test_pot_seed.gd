extends "res://tests/duel_a_kit.gd"
## The first heart hit is an isolated setup. The new pod and trellis
## contacts come from the actual player, with camera lock and travel.
const Pod := preload("res://scripts/creatures/pot_seed.gd")


func _room(story := true) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("pot_heart"),true,false,AcademySession.saved_look())
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	if story:
		d.set_meta("story_beat",Pod.STORY)
		d.set_meta("course_step",7)
	var a := d.active[0]
	a.next_attack = INF
	for i in 16:
		await get_tree().physics_frame
	d.impact(a,"telekinesis","bolt",1.0,a.part_target("roots"),Vector3.RIGHT,"","roots",61)
	d.impact(a,"earth","bolt",1.0,a.part_target("glass_pot"),Vector3.RIGHT,"","glass_pot",62)
	d.impact(a,"fire","bolt",1.0,a.part_target("heart"),Vector3.RIGHT,"","heart",63)
	t.check(a.memory.heart_hits==1 and a.memory.stage==0,"the same first hit closes the jar")
	return d


func _close(d: CreatureDirector) -> void:
	d.yard.queue_free()
	await frames(2)
	Physique.forced = ""


func _shot(d: CreatureDirector, at: Vector3) -> void:
	var cam := d.yard.magister
	for i in 6:
		var way := cam.global_position.direction_to(at)
		cam.yaw = atan2(way.x,way.z)
		cam.pitch = asin(way.y)
		cam.place(0.0)
	d.caster._on_released(stroke("M","bolt",0.27,0.12,7181),at)
	t.check(d.yard.caster.charged() and d.caster.fire(d.caster.aim_at()),"recognized Fire Bolt")
	for i in 80:
		await get_tree().physics_frame


func test_intercept_a_live_pod_before_it_sprouts() -> void:
	var d := await _room()
	var m := d.active[0].memory
	await frames(5)
	if t.check(m.has("pod") and m.pod.airborne,"counterattack in the greenhouse"):
		await _shot(d,m.pod.focus())
		t.check(not m.has("pod") and m.seeds.is_empty(),"intercepted in midair")
		for i in 175:
			await get_tree().physics_frame
		t.check(m.seeds.is_empty() and m.heart_hits==1,"no delayed growth or free hit")
	await _close(d)


func test_actual_screen_blocks_in_both_directions_and_burns() -> void:
	var d := await _room()
	var a := d.active[0]
	var m := a.memory
	for i in 255:
		await get_tree().physics_frame
	if t.check(m.has("pod") and not m.pod.airborne,"the unchallenged nut sprouts"):
		var pod: Pod = m.pod
		var screen := pod.screen
		var target := a.part_target("heart")
		var screen_id := screen.get_instance_id()
		var shot: Dictionary = d.projectiles.raycast(d.hand(),target)
		t.check(pod.blocking and shot.get("collider")==screen,"the real jar line now touches wood")
		var back: Dictionary = d.projectiles._sweep(target,d.player()-target,0.04,d.projectiles._parts(a),true)
		t.check(back.get("collider")==screen,"returning thorns also meet the screen")
		t.check(Pod.canopy().size()>100,"a separate woven crown over the timber")
		await _shot(d,pod.focus())
		t.check(not m.has("pod") and not is_instance_id_valid(screen_id),"fire cleared real cover")
		t.check(m.stage==0 and m.heart_hits==1,"no progress without a second root")
	await _close(d)


func test_landing_locks_early_and_never_grows_into_an_apprentice() -> void:
	var d := await _room()
	var a := d.active[0]
	var m := a.memory
	if t.check(m.has("pod"),"watch the projected landing"):
		var pod: Pod = m.pod
		a.age = pod.start+pod.lock_after+0.01
		pod.tick()
		var target := pod.landing
		d.wizard.f.teleport(target+Vector3.UP*0.03,true)
		for i in 38:
			await get_tree().physics_frame
		t.check(pod.landing.is_equal_approx(target),"no late retargeting")
		for i in 206:
			await get_tree().physics_frame
		t.check(not m.has("pod") and m.seeds.is_empty(),"occupied spot cancels growth")
	await _close(d)


func test_flanking_the_wood_restores_the_live_jar_lane() -> void:
	var d := await _room()
	var a := d.active[0]
	var m := a.memory
	for i in 250:
		await get_tree().physics_frame
	if t.check(m.has("pod") and m.pod.blocking,"walled in from spawn"):
		var pod: Pod = m.pod
		var flank := pod.facing.cross(Vector3.UP)*3.85
		d.wizard.f.teleport(pod.landing+pod.facing*2.4+flank,true)
		for i in 45:
			await get_tree().physics_frame
		t.check(not pod.blocking and not pod.screen.broken,"a new firing angle keeps the cover")
	await _close(d)


func test_no_extra_seed_in_standalone_trial() -> void:
	var d := await _room(false)
	t.check(not d.active[0].memory.has("pod"),"standalone trial still uses original attack cadence")
	await _close(d)
