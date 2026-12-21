extends Node
## Headless challenge checks use the real courtyard and ward. The probe
## below moves only the sample point to test each escape path independently
## from player acceleration, monster steering and physics interpolation.
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Challenge := preload("res://scripts/creatures/trial_challenge.gd")
const DT := 1.0 / 120.0
var t


class Probe:
	var wizard: Wizard
	var active: Array[Creature]
	var finished := false
	var pen := false
	var rooted := false
	var sample: Vector3
	var contacts := 0

	func _init(d: CreatureDirector) -> void:
		wizard = d.wizard
		active = d.active
		sample = d.player()

	func player() -> Vector3:
		return sample

	func aim() -> Vector3:
		return Vector3.RIGHT

	func has_effect(key: String) -> bool:
		return key == "root" and rooted

	func drawing() -> bool:
		return pen

	func strike_at(_p: Vector3, _school: String, _power: float) -> void:
		contacts += 1

	func flash(_at: Vector3, _color: Color, _size: float) -> void:
		pass


func _steps(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _room(kind := "expert") -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("ink_drops"), true, false, {}, kind)
	for a in d.active:
		a.stagger = 60.0
	return d


func test_every_encounter_has_a_rotation_and_defaults_stay_off() -> void:
	for row in CreatureDirector.encounters():
		var moves: Array = Challenge.SCORE.get(row.id, [])
		t.check(moves.size() >= (3 if row.boss else 2), "%s has a signature and follow-up" % row.id)
		for kind in moves:
			t.check(Challenge.WARN.has(kind) and Challenge.TELL[kind] >= 1.5, "every trap has a readable warning")
	var d := _room("")
	t.check(d.challenge == null and d.difficulty == "trials", "ordinary trials have no challenge hazard")
	d.yard.queue_free()
	await _steps(2)


func test_complete_master_route_arms_twenty_live_encounters() -> void:
	# Use the real restart, AI, setup and signal paths. Supply a win at the
	# director boundary so the route check doesn't need a combat bot.
	var saved: Variant = Save.get_value(Course.MASTER, "")
	var ordinary: Variant = Save.get_value(Course.KEY, "")
	var book: Variant = Save.get_value("ordan_bestiary", {})
	Save.set_value(Course.MASTER, "")
	var course := Course.new()
	add_child(course)
	var returns := []
	course.returned.connect(func(): returns.append(true))
	course.start(true, false, -1, "expert")
	var route := Course.route()
	var chapters := {}
	var live := 0
	for i in route.size():
		var d := course.trial
		if not t.check(is_instance_valid(d) and not d.active.is_empty() and d.challenge is Challenge, "live Master encounter %s" % route[i]):
			break
		var row: Dictionary = CreatureDirector.encounters()[d.room]
		var c: Challenge = d.challenge
		chapters[int(row.stats.chapter.value)] = true
		t.eq(d.get_meta("course_step"), i + 1, "correct HUD step")
		t.eq("ink_and_paper" if d.mixed else row.id, route[i], "encounter matches route")
		t.check(c.phase == "rest" and d.difficulty == "hard" and not d.finished, "new arena and quiet opening")
		# Exercise real MultiMesh updates on the dummy rendering server too.
		c._art = VoxelShape.new()
		c.add_child(c._art)
		c._art.top_level = true
		c._art.hide()
		await _steps(12)
		c.left = 0.0
		c._deferred = 1.2
		await _steps(8)
		t.check(c.phase == "tell" and c._art.visible and c._art.count > 0 and not c.warning().is_empty(), "visible Master tell in %s" % route[i])
		if row.boss:
			await _steps(235)
		live += 1
		d._finish(true)
		t.check(c.phase == "off" and not c._art.visible, "no hazard survives completion")
		t.eq(Course.checkpoint(Course.MASTER), i + 1, "dedicated Master checkpoint")
		t.eq(Save.get_value(Course.KEY, ""), ordinary, "ordinary progress untouched")
		course.press(KEY_ENTER)
		course.press(KEY_ENTER)
		for j in 9:
			await get_tree().process_frame
	t.eq(live, 20, "all Master encounters open")
	t.eq(chapters.size(), 8, "all chapters included")
	t.eq(returns, [true], "return once after the last boss")
	Save.set_value(Course.MASTER, saved)
	Save.set_value("ordan_bestiary", book)
	course.queue_free()
	await get_tree().process_frame
	Physique.forced = ""


func test_master_warning_and_front_ward() -> void:
	var d := _room()
	await _steps(18)
	var c: Challenge = d.challenge
	t.check(c.phase == "rest" and c.warning() == "" and d.difficulty == "hard", "expert mode waits for an opening")
	c.left = 0
	await _steps(3)
	t.check(c.phase == "tell" and c.warning() == Challenge.WARN.ink, "the ink warning precedes any damage")
	var before := d.ward_strength
	d.guard_button = MOUSE_BUTTON_RIGHT
	await _steps(165)
	t.check(is_equal_approx(before, d.ward_strength), "no early contact during the preview")
	await _steps(140)
	t.check(d.ward_strength < before and c.warning() == "", "one real directional Ward payment disarms the trail")
	t.check(c.phase == "rest" and c.left > 3.0, "a quiet window lets the player draw again")
	d._finish(false)
	t.check(c.phase == "off" and c.lanes.is_empty(), "ending a trial disarms every pending lane")
	d.yard.queue_free()
	await _steps(2)


func test_all_four_motions_have_an_escape_and_one_contact_maximum() -> void:
	var d := _room()
	await _steps(18)
	var c: Challenge = d.challenge
	var probe := Probe.new(d)
	c._d = probe
	for kind in Challenge.WARN:
		for moving in [false, true]:
			probe.contacts = 0
			probe.sample = d.player()
			c._begin(kind)
			var old := c.mark
			var preview := c._draw_lanes()
			t.check(preview.size() > 30 and preview == c._draw_lanes(), "deterministic preview for " + kind)
			if moving:
				match kind:
					"ink": probe.sample += c.side * 1.40
					"cross": probe.sample += (c.forward + c.side) * 1.25
					"volley": probe.sample += c.forward * 1.75
					"thorns": probe.sample = c.gap + Vector3.UP
			var seen := false
			for i in 461:
				c.tick(DT)
				if c.phase == "fire" and not seen and c.left < c._duration - 0.1:
					seen = true
					t.check(not c._draw_lanes().is_empty(), "live front visible for " + kind)
			t.check(seen and c.mark == old, "the warning never chases the wizard")
			t.eq(probe.contacts, 0 if moving else 1, "%s motion=%s" % [kind, moving])
	c._d = d
	d.yard.queue_free()
	await _steps(2)


func test_drawing_grace_root_cancel_and_new_wall() -> void:
	var d := _room()
	await _steps(18)
	var c: Challenge = d.challenge
	var probe := Probe.new(d)
	c._d = probe
	probe.pen = true
	c.left = 0
	for i in 85:
		c.tick(DT)
	t.eq(c.phase, "rest", "a stroke underway gets time to finish")
	for i in 75:
		c.tick(DT)
	t.eq(c.phase, "tell", "holding forever does not bypass the trial")
	probe.rooted = true
	c.tick(DT)
	t.check(c.phase == "fade" and c.warning() == "", "a monster root cancels the pending trap")
	probe.rooted = false
	probe.pen = false
	c._begin("thorns")
	# Build the same spell curtain the trial executor uses, AFTER the tell.
	var curtain := Area3D.new()
	curtain.collision_layer = SpellLayers.LAYER_SPELL
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.22, 2.0, 10.0)
	shape.shape = box
	curtain.add_child(shape)
	d.add_child(curtain)
	curtain.global_position = c.mark + Vector3(1.5, 1, 0)
	await _steps(4)
	for i in 460:
		c.tick(DT)
	t.eq(probe.contacts, 0, "the moving front is stopped by a late wall")
	c._d = d
	d.yard.queue_free()
	await _steps(2)
