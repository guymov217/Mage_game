extends Node
## Real Observatory arena and campaign avatar. No synthetic kill path:
## the end-to-end checks draw, charge and fire every required mixture.
const Storm := preload("res://scripts/creatures/storm_boss.gd")
var t


func _open(hard := false, lanes := false) -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("devouring_cloud"), true, false,
		AcademySession.saved_look(), "expert" if hard else "")
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.yard.caster.frame_clock = true
	if d.challenge and not lanes:
		d.challenge.stop() # isolate forced timings in the direct mechanics check
	for i in 3:
		await get_tree().physics_frame
	d.active[0].memory.plain = true   # (its body and its two old breaks; the parts of the story fight: test_boss_acts.gd)
	return d


func _close(d: CreatureDirector) -> void:
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


## The open eye stands in a wall of hail: he answers it from the calm under it (docs/bestiary/living_bosses.md).
func _into_the_eye(d: CreatureDirector, a: Creature) -> void:
	var wall: Dictionary = preload("res://scripts/creatures/boss_ground.gd").of(a).find("hail_wall")
	if a.memory.stage == 2:
		return   # (two cells on Master keep no eye)
	if t.check(not wall.is_empty(),"hail falls round the open eye"):
		d.wizard.f.teleport(Vector3(wall.at.x-1.3,d.player().y,wall.at.z))


func _hit(a: Creature, school: String, n: int, payload := "") -> void:
	a.director.impact(a,school,"bolt",1.0,a.pos(), Vector3.RIGHT,payload,"vortex",n)


func test_feeding_frost_and_cooldown() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	t.check(m.get("storm",false) and m.break_goal == 2, "chapter version")
	_hit(a,"lightning", 1)
	t.eq(m.charges,2,"lightning counts twice")
	var fed := float(m.fed)
	a.age += 0.2
	_hit(a,"ice", 2)
	t.check(m.charges == 1 and m.fed == fed, "ice removes a node without resetting hunger")
	_hit(a,"fire",3,"water")
	t.eq(m.charges,3,"early steam feeds the cloud")
	Storm.tick(a,0.0)
	t.check(m.storm_move == "storm_bolt" and a.telegraph >= 0.8, "a visible lightning ladder before the shot")
	t.check(Storm.CloudArt.cells(a).size() > 40, "nodes and lock marks follow the caster")
	a.telegraph = 0.0
	Storm.fire(a)
	var shot: Dictionary = d.projectiles._shots.back()
	t.check(shot.enemy and shot.school == "lightning" and is_equal_approx(shot.power,1.75), "spent charges scale a real lightning shot")
	t.eq(m.charges,0,"the discharge spends all nodes")
	var ready := a.next_attack
	_hit(a,"fire",4)
	t.check(a.next_attack >= ready and a.telegraph == 0.0, "feeding never shortens the cooldown")
	a.age = float(m.fed) + float(m.fast_s) + 0.01
	Storm.tick(a,0.0)
	var end := float(m.cool_until)
	t.check(m.hungry and is_equal_approx(end - a.age, 8.0), "normal gets two intervals")
	a.age = end - 0.05
	var ev := CastEvent.new()
	ev.spec = SpellSpec.new()
	ev.spec.form = "bolt"
	ev.spec.subject = "fire"
	ev.spec.payload = "water"
	ev.spec.speed_mps = 18.0
	ev.tip = d.hand()
	Storm.on_release(a,ev)
	a.age = end
	Storm.tick(a,0.0)
	t.check(m.hungry and m.cool_until > end, "allow a late released mixture time to travel")
	a.age = float(m.cool_until) + 0.01
	Storm.tick(a,0.0)
	t.check(not m.hungry and a.telegraph > 0.0, "an expired chance earns a fresh telegraph")
	await _close(d)


func test_hail_returns_solid_matter() -> void:
	var d := await _open()
	var a := d.active[0]
	_hit(a,"earth",7)
	t.eq(a.memory.hail.size(),1,"a captured solid orbits")
	a.age = a.memory.hail.front().ready
	Storm.tick(a,0.0)
	t.eq(a.memory.storm_move,"hail_return","hail has its own tell")
	a.telegraph = 0.0
	Storm.fire(a)
	var shot: Dictionary = d.projectiles._shots.back()
	t.check(shot.enemy and shot.school == "earth" and shot.spec.payload == "ice", "the stone comes back coated in hail")
	t.check(is_equal_approx(shot.spec.mass_kg,2.16) and is_equal_approx(shot.v.length(),14.0), "the stone keeps its mass plus a crust")
	t.eq(a.memory.hail.size(),0,"one return per captured stone")
	await _close(d)


func _steam(d: CreatureDirector, a: Creature, hold := false) -> bool:
	var cam := d.yard.magister
	var pen := d.yard.caster
	var target := a.part_target("vortex") if a.active_part("vortex") else a.pos()     # (its flesh, where the bend has it)
	for i in 5:
		var way := cam.global_position.direction_to(target)
		cam.yaw = atan2(way.x, way.z)
		cam.pitch = clampf(asin(way.y),deg_to_rad(Tuning.f("camera.pitch_min_deg")),deg_to_rad(Tuning.f("camera.pitch_max_deg")))
		cam.place(0.0)
	# The lesson teaches Fire then Water. Master deliberately uses the
	# reverse order: both form a steam mixture.
	var glyphs := ["wave","M"] if d.activity == "expert" else ["M","wave"]
	var drawn := StrokeSynth.new(17).draw({"symbols":glyphs,"ending":"bolt","noise":0.25, "size":0.23,
		"speed":1.2,"comma_s":0.55,"events":true,"hz":120,"screen":get_viewport().get_visible_rect().size})
	pen.begin(pen.wand_hand())
	var cursor := 1
	while pen.drawing and pen.stroke_time() < drawn.released_at:
		await get_tree().physics_frame
		while pen.drawing and cursor < drawn.size() and pen.stroke_time() >= drawn.times[cursor]:
			pen.pen_to(drawn.crosshair + drawn.points[cursor] - drawn.points[0])
			cursor += 1
	pen.release()
	if hold:
		return d.yard.caster.charged()
	# Draw, then aim: the cloud has drifted and boiled on while he drew.
	target = a.part_target("vortex") if a.active_part("vortex") else a.pos()
	for i in 5:
		var way := cam.global_position.direction_to(target)
		cam.yaw = atan2(way.x, way.z)
		cam.pitch = clampf(asin(way.y),deg_to_rad(Tuning.f("camera.pitch_min_deg")),deg_to_rad(Tuning.f("camera.pitch_max_deg")))
		cam.place(0.0)
	if not t.check(d.caster.fire(), "the two glyphs charge an aimed shot"):
		return false
	var s: SpellSpec = d.caster.events.back().spec
	t.check(d.glyph(s.subject) == glyphs[0] and d.glyph(s.payload) == glyphs[1], "both schools on the same bolt")
	return true


func _run(hard: bool, goal: int) -> void:
	var d := await _open(hard, true)
	for count in goal:
		d.guard_button = MOUSE_BUTTON_RIGHT
		for i in 1900:
			await get_tree().physics_frame
			if d.finished or d.active[0].memory.hungry:
				break
		if not t.check(not d.finished and d.active[0].memory.hungry, "opening %d (over %s, blood %d)" % [count + 1,d.finished,d.wizard.f.blood]):
			break
		d.guard_button = 0
		await get_tree().physics_frame
		var a := d.active[0]
		_into_the_eye(d,a)
		for i in 24:
			await get_tree().physics_frame
		if not await _steam(d,a):
			break
		for i in 128:
			await get_tree().physics_frame
			if d.finished or (not d.active.is_empty() and d.active[0].memory.breaks > count):
				break
		if count + 1 == goal:
			t.check(d.finished and d.victory, "only the final break ends the fight (breaks %d of %d, struck %s, hungry %s, spell %d)" % [a.memory.breaks,goal,a.last_part,a.memory.hungry,a.last_spell_id])
		elif not t.check(not d.finished and d.active[0].memory.breaks == count + 1, "one aimed steam bolt solves one phase %d" % (count + 1)):
			break
		elif count == 0:
			t.check(a.age < a.memory.recover_until and not a.memory.hungry, "recovery separates consecutive solutions")
		elif count == 1:
			t.eq(d.active.size(), 2, "the hard storm splits into two independently targetable cells")
	await _close(d)


func test_downdraft_and_shared_meal() -> void:
	var d := await _open(true)
	var a := d.active[0]
	var m := a.memory
	a.age = float(m.fast_s) + 0.1
	Storm.tick(a,0.0)
	t.check(m.hungry and is_equal_approx(m.cool_until - a.age,4.0),"one interval on Master")
	_into_the_eye(d,a)
	await get_tree().physics_frame
	_hit(a,"fire",10,"water")
	t.check(m.stage == 1 and m.breaks == 1, "reverse order works")
	d.wizard.f.teleport(a.pos() + Vector3.LEFT * 4.2)
	a.age = m.recover_until + 0.01
	Storm.tick(a,0.0)
	t.eq(m.storm_move,"downdraft","lower phase dives at a nearby wizard")
	t.check(Storm.CloudArt.cells(a).size() >= 150,"a curtain of moving rain")
	a.telegraph = 0.0
	Storm.fire(a)
	t.check(d.has_effect("storm_wet"), "the committed column wets a wizard standing inside")
	a.age = float(m.fed) + float(m.fast_s) + 0.01
	Storm.tick(a,0.0)
	_into_the_eye(d,a)
	await get_tree().physics_frame
	_hit(a,"water",11,"fire")
	if t.eq(d.active.size(),2,"two cells"):
		var twin := d.active[1]
		a.age = m.recover_until + 0.1
		twin.age = a.age
		_hit(twin,"lightning",12)
		t.check(m.charges == 2 and twin.memory.charges == 2,"each meal feeds both")
		_hit(a,"lightning",12)
		t.eq(m.charges,2,"a wide shot counts only once")
		Storm.tick(a,0.0)
		Storm.tick(twin,0.0)
		t.check((a.telegraph > 0.0) != (twin.telegraph > 0.0),"one lock at a time")
	await _close(d)


func test_inhale_preserves_charge_and_bends_bolt() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	a.next_attack = INF
	d.wizard.f.teleport(a.pos() + Vector3.LEFT * 5.25)
	for i in 12:
		await get_tree().physics_frame
	if not t.check(await _steam(d,a,true), "a real charged mixture"):
		await _close(d)
		return
	var stored := d.caster.charge
	m.fed = a.age
	a.next_attack = a.age + 0.42
	for i in 95:
		await get_tree().physics_frame
		if m.storm_move == "inhale":
			break
	t.check(m.storm_move == "inhale" and a.telegraph > 0.55, "the inhale gives warning")
	t.check(Storm.CloudArt.cells(a).size() >= 80, "spiralling wind")
	for i in 120:
		await get_tree().physics_frame
		if m.inhale_until > a.age:
			break
	t.check(d.caster.charge == stored and d.projectiles._shots.is_empty(), "nothing stolen or fired")
	var tip := d.hand()
	var target := tip.direction_to(a.pos())
	var aim := target.rotated(Vector3.UP,deg_to_rad(28.0))
	var bent := Storm.bend(d.active,tip,aim)
	t.check(rad_to_deg(bent.angle_to(aim)) > 1.0 and rad_to_deg(bent.angle_to(aim)) <= 15.01 and bent.angle_to(target) < aim.angle_to(target), "bounded tug")
	t.check(d.caster.fire({"point":tip + aim * 10.0}), "the player can fire")
	for i in 4:
		await get_tree().physics_frame
		if not d.projectiles._shots.is_empty():
			break
	# (steam owns its Bolt now, scripts/duel/pairs: its ball leaves the wand as bent as a common shot)
	var home := d.yard.get_node_or_null("UniquePairs")
	if home != null and is_instance_valid(home.last):
		var way: Vector3 = home.last.ev.aim_dir
		t.check(way.slide(Vector3.UP).angle_to(bent.slide(Vector3.UP)) < 0.03, "the pair's Bolt bends at release (actual %s, expected %s)" % [way, bent])
	elif t.check(not d.projectiles._shots.is_empty(),"player launch"):
		var shot: Dictionary = d.projectiles._shots.back()
		# Momentum and arc lift are added after the bend. Compare the
		# horizontal heading, independent of the wizard's stance.
		var carry: Vector3 = Grammar.extras(shot.spec).get("carry_lateral",Vector3.ZERO)
		var heading: Vector3 = (shot.v - carry).slide(Vector3.UP)
		t.check(not shot.enemy and heading.angle_to(bent.slide(Vector3.UP)) < 0.03,
			"the travelling Bolt bends at release (actual %s, expected %s, original %s)" % [heading.normalized(),bent,aim])
	await _close(d)


func test_inhale_limits() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	a.next_attack = a.age
	Storm.tick(a,0.0)
	t.eq(m.storm_move,"storm_bolt","opens with lightning from ten metres")
	a.telegraph = 0.0
	m.storm_move = ""
	m.inhale_until = a.age + 1.5
	var aim := Vector3.BACK
	t.eq(Storm.bend(d.active,a.pos() + Vector3.LEFT * 7.5,aim),aim,"outside the pull")
	m.hungry = true
	t.eq(Storm.bend(d.active,a.pos() + Vector3.LEFT * 5.0,aim),aim,"no tug during hunger")
	await _close(d)


func test_chapter_through_the_wand() -> void:
	await _run(false,2)


func test_master_through_the_wand() -> void:
	await _run(true,4)


## Thrown down, his wand lies on the stone: a bolt that rises from there flies, and one aimed into the stone lands in it.
func test_a_bolt_rises_from_a_wand_on_the_floor() -> void:
	var d := await _open()
	var tip := Vector3(-3.0,0.06,2.0)
	for up in [true,false]:
		var way := Vector3(0.3,1.0 if up else -1.0,0.2).normalized()*17.0
		var from: Vector3 = d.projectiles._clear(tip,way,0.15)
		t.eq(d.projectiles._sweep(from,way/120.0,0.15,[],false).is_empty(),up,"rising %s" % up)
	await _close(d)
