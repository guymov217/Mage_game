extends Node
const Boss := preload("res://scripts/creatures/boss_ai.gd")
var t


func _open() -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("pot_heart"), true, false, AcademySession.saved_look())
	d.caster.draw_then_aim = true
	d.yard.caster.human = false        # (his hand goes by the game's clock, not the machine's)
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	for i in 3:
		await get_tree().physics_frame
	return d


func _close(d: CreatureDirector) -> void:
	d.yard.queue_free()
	await get_tree().process_frame


func _hit(a: Creature, school: String, part: String, serial: int) -> void:
	a.director.impact(a, school, "bolt", 1.0, a.part_target(part), Vector3.RIGHT, "", part, serial)


func test_anchor_glass_and_regrowth() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	if not t.check(m.has("anchors"), "greenhouse encounter"):
		await _close(d)
		return
	t.eq(m.anchors.size(), 6, "six roots")
	_hit(a, "earth", "glass_pot", 1)
	t.check(m.stage == 0 and not Boss.Green.Acts.thin(a), "the glass is shut while it drinks")
	var air := SpellSpec.new()
	air.subject = "air"
	air.form = "burst"
	air.size_class = RecognitionResult.Size.SMALL
	var root: Area3D = m.anchors[2]
	Boss.updraft(d.active, air, root.global_position)
	t.check(m.stage == 1 and m.lifted == 2, "a gust of any size lifts the nearest socket")
	a.age = m.thirst_until + 0.01
	Boss.tick(a, 0.0)
	t.check(m.stage == 0 and m.lifted == -1, "re-seating restores the shield")
	_hit(a, "levitation", "roots", 2)
	_hit(a, "ice", "glass_pot", 3)
	t.eq(m.stage, 1, "ice freezes the jar")
	_hit(a, "fire", "glass_pot", 4)
	t.eq(m.stage, 2, "frozen glass shatters on contact")
	_hit(a, "fire", "heart", 4)
	t.eq(m.heart_hits, 0, "the same cast cannot solve two steps")
	_hit(a, "fire", "heart", 5)
	t.eq(m.heart_hits, 1, "first hit")
	a.age = m.regrow_until + 0.01
	Boss.tick(a, 0.0)
	t.check(m.stage == 0 and m.heart_hits == 1, "glass regrows without healing the heart")
	_hit(a, "fire", "heart", 6)
	t.check(a.alive, "guarded after regrowth")
	await _close(d)


func _look(cam: MagisterCam, target: Vector3) -> void:
	for i in 5:
		var facing := cam.global_position.direction_to(target)
		cam.yaw = atan2(facing.x, facing.z)
		cam.pitch = clampf(asin(facing.y), deg_to_rad(Tuning.f("camera.pitch_min_deg")), deg_to_rad(Tuning.f("camera.pitch_max_deg")))
		cam.place(0.0)


## `part`: draw, then aim at where that part of it is now.
func _cast(d: CreatureDirector, glyph: String, target: Vector3, part := "") -> void:
	var cam := d.yard.magister
	var pen := d.yard.caster
	_look(cam, target)
	var stroke := StrokeSynth.new(hash(glyph + "bolt") & 0xffff).draw({
		"symbol":glyph, "ending":"burst" if glyph == "spiral" else "bolt", "noise":0.25 if glyph == "spiral" else 0.6, "size":0.25, "events":true,
		"hz":120, "screen":get_viewport().get_visible_rect().size})
	pen.begin(pen.wand_hand())
	var j := 1
	while pen.drawing and pen.stroke_time() < stroke.released_at:
		await get_tree().physics_frame
		while pen.drawing and j < stroke.size() and pen.stroke_time() >= stroke.times[j]:
			pen.pen_to(stroke.crosshair + stroke.points[j] - stroke.points[0])
			j += 1
	pen.release()
	if glyph == "spiral" and t.check(not d.caster.events.is_empty(), "the pen produced a cast"):
		var ev: CastEvent = d.caster.events.back()
		t.check(ev.spec.subject == "air" and ev.spec.form == "burst", "the recognizer read the Air Burst")
		t.check(ev.lock_point.distance_to(target) < 0.85, "the crosshair locked onto the selected root")
	if part != "":
		_look(cam, d.active[0].part_target(part))
	if glyph != "spiral":
		t.check(d.caster.fire(), "charged " + glyph)
	for i in 105:
		await get_tree().physics_frame
		if d.finished:
			break


func test_air_burst_from_the_wand() -> void:
	var d := await _open()
	var a := d.active[0]
	var socket: Vector3 = a.memory.anchors[0].global_position
	d.wizard.f.teleport(socket + Vector3.LEFT * 1.5)
	# Settle the third-person camera and the wizard's stance after teleport.
	for i in 48:
		await get_tree().physics_frame
	await _cast(d, "spiral", socket + Vector3.RIGHT * 0.6)
	t.eq(a.memory.stage, 1, "an Air Burst cast beside a glowing tip lifts the root")
	await _close(d)


func test_solve_with_real_wand() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	if not t.check(m.has("anchors"), "six-root boss present"):
		await _close(d)
		return
	# Keep a fixed shooting lane. Seed screens have separate cover tests.
	a.next_attack = INF
	# A root torn once is dead: each opening needs another, from its own side of the tree.
	for n in 3:
		var root: Area3D = m.anchors[n]
		var way: Vector3 = (root.global_position - m.crown).slide(Vector3.UP).normalized()
		if n > 0:
			d.wizard.f.teleport(Vector3(m.crown.x, d.player().y, m.crown.z) + way * 6.6)
			await get_tree().create_timer(0.3).timeout
		await _cast(d, "C", root.global_position - way * 0.85)
		t.eq(m.stage, 1, "telekinesis lifts a real arena anchor (%d)" % n)
		# Round to where the jar hangs.
		var side: Vector3 = (a.part_target("glass_pot") - m.crown).slide(Vector3.UP).normalized()
		d.wizard.f.teleport(Vector3(m.crown.x, d.player().y, m.crown.z) + side * 6.0)
		await get_tree().create_timer(0.3).timeout
		await _cast(d, "square", a.part_target("heart"), "heart")
		t.eq(m.stage, 2, "earth breaks the jar (%d)" % n)
		await _cast(d, "M", a.part_target("heart"), "heart")
		t.eq(m.heart_hits, n + 1, "a bolt reaches the exposed heart (%d)" % n)
	t.check(d.finished and d.victory, "the third hit completes the trial")
	await _close(d)


func _first_heart(a: Creature) -> void:
	_hit(a, "telekinesis", "roots", 301)
	_hit(a, "earth", "glass_pot", 302)
	_hit(a, "fire", "heart", 303)
	t.check(a.alive and a.memory.heart_hits == 1 and a.memory.stage == 0, "first hit immediately shields the heart")
	t.check(a.telegraph == 0.0 and a.next_attack >= a.memory.reel_until, "reeling before the new pattern")
	a.age = a.next_attack + 0.01
	Boss.tick(a, 0.0)


func test_volley_locks_then_uses_real_sweeps() -> void:
	var d := await _open()
	var a := d.active[0]
	_first_heart(a)
	var m := a.memory
	if not t.check(m.phase_move == "thorn_volley" and a.telegraph >= 0.6, "the first new attack gives warning"):
		await _close(d)
		return
	Boss.Green._show_move(a)
	Boss.Green._animate(a, m.phase_move, 0.5)
	t.eq(m.tell.get_child_count(), 7, "a separate warning for every projectile")
	var target: Vector3 = m.target
	a.telegraph = 0.25
	d.wizard.f.teleport(target + Vector3.BACK * 2.0)
	Boss.tick(a, 0.0)
	t.check(m.target == target, "the volley does not track a late sidestep")
	a.telegraph = 0.0
	Boss.fire(a)
	t.eq(d.projectiles._shots.size(), 7, "seven real swept thorns")
	for shot: Dictionary in d.projectiles._shots:
		t.check(shot.enemy and shot.school == "nature" and shot.spec.damage_kind == "stab", "solid needle")
		t.check(is_equal_approx(shot.v.length(),28.0), "author's flight speed")
	for i in 65:
		await get_tree().physics_frame
	t.eq(d.projectiles.lodged_on_wizard(), 0, "moving across the locked cone avoids the volley")
	await _close(d)


func test_root_heave_lane_cover_and_ward() -> void:
	var d := await _open()
	var a := d.active[0]
	_first_heart(a)
	var m := a.memory
	a.telegraph = 0.0
	Boss.fire(a)
	var spot: Vector3 = m.crown + Vector3.LEFT * 6.5
	d.wizard.f.teleport(spot)
	a.age = a.next_attack + 0.01
	Boss.tick(a, 0.0)
	if not t.check(m.phase_move == "root_heave" and a.telegraph >= 0.8, "returning to an anchor invites a telegraphed line attack"):
		await _close(d)
		return
	Boss.Green._show_move(a)
	Boss.Green._animate(a, m.phase_move, 0.5)
	t.check(m.tell.get_child_count() > 2, "the paired roots mark a line")
	var queue: HitQueue = d.yard.hits
	var before := queue.size()
	d.wizard.f.teleport(spot + Vector3.BACK * 2.5)
	a.telegraph = 0.0
	Boss.fire(a)
	t.eq(queue.size(), before, "sidestepping the lane evades the heave")
	d.wizard.f.teleport(spot)
	d.guard_button = MOUSE_BUTTON_RIGHT
	var shield := d.ward_strength
	Boss.Green._heave(a)
	t.check(d.ward_strength < shield and queue.size() == before, "a facing Ward takes the wave")
	d.guard_button = 0
	var panel := StaticBody3D.new()
	panel.collision_layer = VoxelPart.LAYER_WORLD
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	panel.add_child(shape)
	d.add_child(panel)
	panel.global_position = spot + Vector3.RIGHT * 2.0 + Vector3.UP * 0.4
	await get_tree().physics_frame
	Boss.Green._heave(a)
	t.eq(queue.size(), before, "solid cover stops the lane")
	panel.queue_free()
	await get_tree().process_frame
	Boss.Green._heave(a)
	t.check(queue.size() > before, "an unguarded hit reaches actual wizard limbs")
	await _close(d)


## He opened it and was too slow: the glass that grows back bursts by itself when it thirsts again, and burnt thorns stay down.
func test_what_he_opened_stays_begun() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	m.beat = 1
	m.beat_at = a.age + 99.0
	a.next_attack = a.age + 99.0
	m.heart_hits = 2
	var Green := d.Boss.Green
	var hit := func(part: String, school: String) -> void:
		a.last_part = part
		Green.hit(a, school, "bolt", a.pos(), "")
	m.stage = 1
	m.lifted = 0
	m.thirst_until = a.age + 8.0
	hit.call("glass_pot", "earth")
	t.check(m.stage == 2 and Green.Acts.crowned(a), "open, and the thorns close")
	hit.call("heart", "fire")
	a.age = m.regrow_until + 0.01
	m.beat_at = a.age + 99.0
	a.next_attack = a.age + 99.0
	Boss.tick(a, 0.0)
	t.check(m.stage == 0 and Green.Acts.thin(a), "too late: a thin skin of glass is back")
	m.torn = 1
	Green._lift(a, 3)
	t.check(m.stage == 2 and not Green.Acts.crowned(a), "the next root out bursts it, and no thorns close")
	m.burnt_at = -INF
	hit.call("heart", "earth")
	t.check(m.heart_hits == 3, "so one blow is all that is left")
	await _close(d)


## He tore a root out and did not get to the glass in time: the next thirst is longer, up to three times, until he hits its heart.
func test_an_outlasted_thirst_makes_the_next_one_longer() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	m.beat = 1
	var Green := d.Boss.Green
	var long := []
	for go in 5:
		m.beat_at = a.age + 99.0
		a.next_attack = a.age + 99.0
		m.torn = 0
		m.spent = []
		Green._lift(a, 0)
		if not t.check(m.stage == 1, "it thirsts"):
			break
		m.guard_at = INF       # (it does not hold itself turned here, which lengthens a thirst too)
		long.append(roundi(m.thirst_until - a.age))
		a.age = m.thirst_until + 0.01
		m.beat_at = a.age + 99.0
		a.next_attack = a.age + 99.0
		Boss.tick(a, 0.0)
		t.check(m.stage == 0, "and finds its way back")
	var first := roundi(float(Green.Acts.cfg().thirst_s[0]))
	t.eq(long, [first, first+4, first+8, first+12, first+12], "seconds he has")
	Green.Acts.struck(a)
	t.eq(Green.Acts.drier(a), 0.0, "a blow on the heart ends it")
	await _close(d)
