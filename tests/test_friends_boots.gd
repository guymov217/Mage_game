extends Node
## The glass boots in a friends' room: any seat's rune shoes any foe who steps on it, any seat's mirrored bolt takes them
## off again, and a partner is never shod.
const Kit := preload("res://tests/duel_c_kit.gd")
const Room := preload("res://tests/friends_kit.gd")
var t


func _rune(m: DuelMatch, seat: int, at_seat: int) -> bool:
	var feet := RuneTrap.feet_of(m.wizard(at_seat).f)
	var at: Vector3 = ((feet[0] as Vector3) + (feet[1] as Vector3)) * 0.5
	var ev := await Room.cast(self, m, seat, ["alchemy"], "rune", at)
	return t.check(ev != null and ev.spec.subject == "alchemy" and ev.spec.form == "rune" and ev.spec.quality == Room.CLEAN, "seat %d draws the rune under seat %d" % [seat, at_seat])


func _shod(m: DuelMatch, seat: int, steps := 140) -> bool:
	var home := Room.home(m)
	var id := m.wizard(seat).f.get_instance_id()
	for i in steps:
		await Kit.steps(self, 1)
		if home.lab.glass != null and home.lab.glass.boots.has(id):
			return true
	return false


func test_the_last_seat_shoes_a_foe_and_another_rinses_him() -> void:
	var m := await Room.room(self)
	Room.put(m, 1, Vector3(1.5, 0, 0))
	Room.put(m, 3, Vector3(1.5, 0, 4.5))
	Room.put(m, 2, Vector3(-3.0, 0, 0.5))
	Room.put(m, 0, Vector3(-4.5, 0, -4.5))
	await Kit.steps(self, 60)
	var f := m.wizard(1).f
	var base := float(f.mods.accel)
	if await _rune(m, 3, 1) and t.check(await _shod(m, 1), "his boots are glass"):
		await Kit.steps(self, 2)
		t.check(is_equal_approx(float(f.mods.accel), base * 0.15), "and he cannot stop on them")
		t.check(Room.home(m).lab.glass.boots.size() == 1, "nobody else's")
		await Kit.steps(self, 60)
		var ev := await Room.cast(self, m, 2, ["alchemy"], "bolt", f.torso.global_position, {"polarity":"mirrored"})
		t.check(ev != null and ev.spec.polarity == RecognitionResult.Polarity.MIRRORED, "a third friend mirrors the glyph")
		var before: float = Room.home(m).lab.glass.boots.values()[0].end if not Room.home(m).lab.glass.boots.is_empty() else m.clock
		await Kit.steps(self, 60)
		t.check(Room.home(m).lab.glass.boots.is_empty() and m.clock < before, "rinsed before their time")
		t.check(is_equal_approx(float(f.mods.accel), base) and not RuneTrap.has_status(f, "glassed"), "his step is his own again")
	await Kit.close(self, m)


func test_never_a_partner() -> void:
	var m := await Room.room(self, {"teams":true, "party":false})
	Room.put(m, 2, Vector3(1.5, 0, 0))
	Room.put(m, 3, Vector3(1.5, 0, 4.5))
	Room.put(m, 0, Vector3(-4.5, 0, -4.5))
	Room.put(m, 1, Vector3(-4.5, 0, 0))
	await Kit.steps(self, 60)
	var base := float(m.wizard(2).f.mods.accel)
	if await _rune(m, 3, 2):
		t.check(not await _shod(m, 2), "his partner keeps his boots")
		t.check(is_equal_approx(float(m.wizard(2).f.mods.accel), base) and not RuneTrap.has_status(m.wizard(2).f, "glassed"), "and his step")
	await Kit.close(self, m)


## The student's exercises of the laboratory stay there: a rune in a friends' room binds the boots and nothing else.
func test_no_exercise_of_the_lab() -> void:
	var m := await Room.room(self)
	var ev := await Room.cast(self, m, 1, ["alchemy"], "rune", Vector3(2, 0, 2))
	await Kit.steps(self, 30)
	t.check(ev != null and Room.home(m).lab.contact == null, "no mixed contacts of the lab")
	t.check(m.court.get_node_or_null("SchoolMarks") == null and m.court.get_node_or_null("UniquePairs/Lab") == null, "nor its marks")
	await Kit.close(self, m)


## The joke of it: he steps off and nearly goes, he wants to stop and sits down, once; and he gets up again in time.
func test_the_first_step_slides_and_the_stop_sits_him_down() -> void:
	var m := await Room.room(self)
	Room.put(m, 1, Vector3(0, 0, 0))
	Room.put(m, 3, Vector3(0, 0, 4.5))
	Room.put(m, 0, Vector3(-6.0, 0, -4.5))
	Room.put(m, 2, Vector3(-6.0, 0, 4.5))
	await Kit.steps(self, 60)
	var f := m.wizard(1).f
	var base := float(f.mods.accel)
	if not await _rune(m, 3, 1) or not t.check(await _shod(m, 1), "his boots are glass"):
		await Kit.close(self, m)
		return
	var glass: Node = Room.home(m).lab.glass
	var slips := []
	glass.slipped.connect(func(who, sat): slips.append([who, sat, m.clock]))
	var ci: CasterInput = m.inputs[1]
	m.cams[1].yaw = PI * 0.5
	for i in 600:      # (the burst may have felled him: the glass waits for his feet)
		await Kit.steps(self, 1)
		if f.state == "stand" and f.reel_t <= 0.0 and i > 60 and Knockback.com_velocity(f).length() < 0.2:
			break
	await Kit.steps(self, 24)
	ci.move_axis = Vector2(0, 1)
	await Kit.steps(self, 60)
	t.check(slips.size() == 1 and slips[0][0] == f and not slips[0][1] and f.state == "stand", "the first step runs away with him and he stays up: %s" % [slips])
	if slips.is_empty():
		await Kit.close(self, m)
		return
	t.check(Room.home(m).boots_left(1) > 2.5, "and the glass has not run out while he lay: %.2f" % Room.home(m).boots_left(1))
	for i in 360:      # (he walks the way he slides: safe)
		await Kit.steps(self, 1)
		if not Knockback.guarded(f) and m.clock > slips[0][2] + 1.0:
			break
	t.check(slips.size() == 1, "walking on is safe")
	ci.move_axis = Vector2.ZERO
	var down := 0
	var lost := 0
	for i in 840:
		await Kit.steps(self, 1)
		down = maxi(down, int(f.state == "down"))
		lost += int(f.state != "stand")
	t.check(slips.size() == 2 and slips[-1][1] and down == 1, "the stop takes his feet away: %s" % [slips])
	t.check(f.state == "stand" and lost < 3.5 * 120, "he is up again, %.2f s without his feet" % (lost / 120.0))
	t.check(glass.boots.is_empty() and is_equal_approx(float(f.mods.accel), base), "and his step is his own")
	await Kit.close(self, m)
