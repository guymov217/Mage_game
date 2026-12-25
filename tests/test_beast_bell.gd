extends Node
## The Living Bell on the framework (docs/bestiary/living_bell.md 9; scripts/creatures/bestiary/living_bell.gd), in the real trial room:
## - test_bell_ring: the ring comes every half_swings x 1.0 s (4.0 s on trials); a stroke in progress 6 m away is erased when the wave
##   reaches it (0.375 s after the strike); a stroke at 9 m is not; the blast pushes only within 3 m
## - test_bell_telegraph: the strong tell is the tier's telegraph_s (>= 0.3 s) and the track's last key; the toll's tell is 1.2 s;
##   the countdown band fills over the interval
## - test_bell_clapper: ice on the clapper: no ring for 5 s; a hit on the frozen clapper kills it
## - test_bell_slam: a wizard in the arc at the ring swing is knocked down (dv >= 2.5); at a 6 degree build swing he only staggers
## - test_bell_toll: (normal) the toll comes at 25% of the shell lost, three rings 1.0 s apart

var t


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _room() -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("living_bell"), true)
	d.yard.caster.frame_clock = true
	d.caster.show_placeholder = false
	await _steps(1)
	return d


## Moves the wizard to `dist` m from the bell along -x (his stance kept).
func _place(d: CreatureDirector, a: Creature, dist: float) -> void:
	var w := d.wizard.f
	var to := Vector3(a.home.x - dist, 0.0, a.home.z)
	var off := to - Vector3(w.torso.global_position.x, 0.0, w.torso.global_position.z)
	for p: VoxelPart in w.parts:
		if is_instance_valid(p):
			p.global_position += off


func test_bell_ring() -> void:
	var d := await _room()
	var a: Creature = d.active[0]
	var rings: Array = []
	for i in 120 * 9:
		await get_tree().physics_frame
		var r: Array = a.memory.rings
		if r.size() > rings.size():
			rings.append(float(r.back().at))
	t.check(rings.size() >= 2, "it rings on its beat (%s)" % [rings])
	if rings.size() >= 2:
		t.check(absf(rings[1] - rings[0] - 4.0) <= 1.5 / 120.0, "a ring every half_swings x 1.0 s = 4.0 s (%.4f)" % (rings[1] - rings[0]))
	# a stroke 6 m away is erased when the wave reaches it
	_place(d, a, 6.0)
	await _steps(30)
	var n0 := (a.memory.rings as Array).size()
	var ci = d.yard.caster
	var erased_at := -1.0
	var rang := -1.0
	for i in 120 * 5:
		if not ci.drawing and (a.memory.rings as Array).size() == n0:
			ci.begin(ci.wand_hand())
		await get_tree().physics_frame
		if rang < 0.0 and (a.memory.rings as Array).size() > n0:
			rang = a.age
		if rang >= 0.0 and not ci.drawing:
			erased_at = a.age
			break
	t.check(rang > 0.0 and erased_at > 0.0, "the stroke is erased by the ring")
	var dt := erased_at - rang
	var flight := d.wizard.f.torso.global_position.distance_to(a.part_target("shell")) / 16.0
	t.check(absf(dt - flight) <= 0.05, "when the wave reaches it (%.3f s after the strike; %.3f s of flight at 16 m/s)" % [dt, flight])
	# at 9 m it is not
	_place(d, a, 9.5)
	await _steps(30)
	var n1 := (a.memory.rings as Array).size()
	ci.begin(ci.wand_hand())
	var kept := true
	for i in 120 * 5:
		await get_tree().physics_frame
		if not ci.drawing:
			kept = false
			break
		if (a.memory.rings as Array).size() > n1 and a.age - float((a.memory.rings as Array).back().at) > 0.8:
			break
	t.check(kept, "a stroke past the ring's radius is not erased")
	ci.release()
	d.yard.queue_free()


func test_bell_telegraph() -> void:
	var Kit := load("res://scripts/creatures/bestiary/beast_kit_b.gd")
	var d := await _room()
	var a: Creature = d.active[0]
	for tier: String in ["trials", "easy", "normal", "hard"]:
		a.memory.difficulty = tier
		var T: float = Kit.tell_for(a, "ring")
		var tr: Dictionary = Kit.stretch(Kit.dig(a.def.raw, "attacks.ring.anim"), T)
		t.check(T >= 0.3 and absf(T - float(Kit.tv(a, "telegraph_s", 0.7))) < 0.0001 and absf(float((tr.anticipation as Array).back().t) - T) < 0.0001,
			"%s: the strong tell is telegraph_s (%.2f s), the track's last key" % [tier, T])
	a.memory.difficulty = "trials"
	t.check(absf(Kit.tell_for(a, "great_toll") - 1.2) < 0.0001, "the toll's tell is 1.2 s")
	var lit_half := false
	for i in 120 * 3:
		await get_tree().physics_frame
		var w := float(a.brain.get("w"))
		if absf(w - 2.0) < 0.02:
			lit_half = true
	t.check(lit_half, "the countdown runs over the interval from the last ring")
	d.yard.queue_free()


func test_bell_clapper() -> void:
	var d := await _room()
	var a: Creature = d.active[0]
	var at: Vector3 = a.brain.call("striker")
	d.impact(a, "ice", "bolt", 0.3, at, Vector3.UP, "", "clapper", 5)
	t.check(float(a.memory.get("clapper_frozen_until", -1.0)) > a.age + 4.9, "ice on the clapper freezes it 5 s (part %s, alive %s, until %.2f, age %.2f, clapper %s)" % [a.last_part, str(a.alive), float(a.memory.get("clapper_frozen_until", -1.0)), a.age, str(a.active_part("clapper"))])
	var n0 := (a.memory.rings as Array).size()
	await _steps(120 * 4)
	t.eq((a.memory.rings as Array).size(), n0, "no ring while it is frozen")
	t.check(a.alive and a.active_part("clapper"), "the ice stills the clapper, it does not take it off")
	d.impact(a, "earth", "bolt", 0.3, a.brain.call("striker"), Vector3.UP, "", "clapper", 6)
	await _steps(2)
	t.check(not a.alive and String(a.memory.get("died", "")) == "clapper_shattered", "a hit on the frozen clapper shatters it (%s)" % a.memory.get("died", ""))
	d.yard.queue_free()


func test_bell_slam() -> void:
	var d := await _room()
	var a: Creature = d.active[0]
	var w := d.wizard.f
	var plane := a.torso.global_basis.x
	plane.y = 0.0
	# under the lip at the bottom of the swing, at the ring's amplitude
	a.brain.set("amp", deg_to_rad(22.0))
	a.brain.set("w", 4.0 - 0.5)   # (cos(pi * 0.5) = 0: the bottom of the swing)
	a.brain.set("swing", 0.0)
	a.brain.target = w
	var lip := a.home + Vector3.UP * a.extent.y * 0.3 + Vector3.DOWN * a.extent.y * 0.75
	var head: VoxelPart = w.by_name["head"]
	var off := lip - head.global_position
	for p: VoxelPart in w.parts:
		if is_instance_valid(p):
			p.global_position += off
	Knockback.current.record.clear()
	a.brain.call("_slam")
	await _steps(2)
	var best := 0.0
	for r: Dictionary in Knockback.current.record:
		if r.get("f") == w:
			best = maxf(best, float(r.dv))
	var J := float((a.memory.get("slam", {}) as Dictionary).get("J", 0.0))
	t.check(absf(J - 122.9) < 0.5, "the ring swing's blow is 122.9 N s (%.1f)" % J)
	t.check(best >= 2.5, "a wizard in the arc at the ring swing is knocked down (dv %.2f)" % best)
	a.brain.set("amp", deg_to_rad(6.0))
	a.brain.set("slam_ready", 0.0)
	a.brain.call("_slam")
	J = float((a.memory.get("slam", {}) as Dictionary).get("J", 0.0))
	t.check(absf(J - 33.6) < 0.5, "at a 6 degree build swing the blow is 33.6 N s (a stagger)")
	d.yard.queue_free()


func test_bell_toll() -> void:
	var d := await _room()
	var a: Creature = d.active[0]
	load("res://scripts/creatures/bestiary/living_bell.gd").wire(a, "normal")
	t.check(a.moves.list.has("great_toll"), "normal tolls")
	var keys: Array = []
	var n := ceili(float(a._stock.get("shell", 0)) * 0.26)
	for k: Vector3i in a.visual.cells:
		if keys.size() >= n:
			break
		if a._section(k) == "shell":
			keys.append(k)
	a.erase_cells(keys, false, Vector3.UP, "earth")
	var tolled := false
	var n0 := (a.memory.rings as Array).size()
	for i in 120 * 6:
		await get_tree().physics_frame
		if not a.moves.cur.is_empty() and String(a.moves.cur.id) == "great_toll":
			tolled = true
	t.check(a.alive and tolled, "at 25%% of the shell lost it tolls (alive: %s)" % a.alive)
	var tolls := (a.memory.rings as Array).filter(func(r): return String(r.why) == "toll")
	t.eq(tolls.size(), 3, "three rings")
	if tolls.size() == 3:
		t.check(absf(float(tolls[1].at) - float(tolls[0].at) - 1.0) < 0.02, "1.0 s apart")
	d.yard.queue_free()


func _story_bell() -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("living_bell"),true,false,AcademySession.saved_look())
	d.set_meta("story_beat",31)
	d.set_meta("plain",true)     # (the lesson alone; what follows it: test_living_fights.gd)
	d.set_meta("course_step",32)
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	await _steps(12)
	return d


func test_bell_grip_during_tell_and_delayed_cut() -> void:
	var d := await _story_bell()
	var a := d.active[0]
	var m := a.memory
	for i in 5*Engine.physics_ticks_per_second:
		if m.state=="ring_tell":
			break
		await get_tree().physics_frame
	t.check(m.state=="ring_tell","the approaching wave has a tell")
	d.impact(a,"telekinesis","bolt",0.28,a.part_target("shell"),Vector3.RIGHT,"","shell",81)
	t.check(m.clapper_cuts==1 and a.telegraph<=0.0 and a.alive,"one pull strains the strap and interrupts the ring")
	await _steps(16)
	d.impact(a,"telekinesis","bolt",0.28,a.part_target("shell"),Vector3.RIGHT,"","shell",82)
	t.check(m.clapper_cuts==1 and a.alive,"a repeated pull refreshes the hold without a cut")
	await _steps(3*Engine.physics_ticks_per_second+8)
	t.check(m.rings.is_empty() and a.age>m.strap_until and m.clapper_cuts==1,"timer ends, progress remains")
	d.impact(a,"blades","bolt",0.16,a.part_target("shell"),Vector3.RIGHT,"","shell",83)
	t.check(a.alive and m.clapper_cuts==1 and m.bronze_until>a.age,"bronze contact gives feedback, not a win")
	d.impact(a,"blades","bolt",0.16,a.brain.call("striker"),Vector3.RIGHT,"","clapper",84)
	t.check(not a.alive and m.died=="clapper","an actual cut still works after release")
	d.yard.queue_free()
	await _steps(2)


func test_bell_early_ice_still_opens_the_old_solution() -> void:
	var d := await _story_bell()
	var a := d.active[0]
	var at: Vector3 = a.brain.call("striker")
	var contact: Dictionary = d.projectiles.raycast(d.hand(),at)
	t.eq(contact.get("part",""),"clapper","the gold target is visible from the real wand at the start")
	d.impact(a,"ice","bolt",0.2,at,Vector3.RIGHT,"","clapper",91)
	t.check(a.alive and a.memory.clapper_frozen_until>a.age,"ice needs no waiting for a ring")
	d.impact(a,"earth","bolt",0.2,at,Vector3.RIGHT,"","clapper",92)
	t.eq(a.memory.get("died",""),"clapper_shattered","the organ's two counters still work")
	d.yard.queue_free()
	await _steps(2)


func test_bell_campaign_hand_grips_and_cuts() -> void:
	var d := await _story_bell()
	var hand := preload("res://tests/campaign_hand.gd").new()
	var route := preload("res://tests/campaign_input_end.gd").new()
	add_child(hand)
	hand.attach(d)
	hand.current_beat = 31
	var m := d.active[0].memory
	for n in 10:
		if d.finished:
			break
		await hand.act(d,route.next(31,d,n,d.clock))
	t.check(d.finished and d.victory and m.has("strap_until") and m.get("died","")=="clapper","live strokes reach the held clapper")
	hand.release_controls()
	hand.queue_free()
	d.yard.queue_free()
	await _steps(2)
